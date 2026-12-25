"""Amplia o que o Ze, o Barao, o Rei e a Madame tem fora das pranchas: o palco e as quatro caras de espera.

Os rostos, os corpos e a comemoracao deles saem de docs/design/pranchas-novas/recortar.py. Aqui parte sempre
das imagens do commit SOURCE, entao pode rodar de novo.

Uso, na raiz do projeto: python docs/design/pranchas/ampliar.py <realesrgan-ncnn-vulkan.exe> <pasta de trabalho>
Precisa de Pillow e Git.
"""
import io
import os
import subprocess
import sys

from PIL import Image

SOURCE = "55b86ca"
ART = "client/art"
CAST = ["ze", "barao", "rei", "madame"]
# These were three times the size of the sheet; the other faces are now four times.
FACES = ["bored", "laugh", "sweat", "cheer"]


def before(path):
    data = subprocess.run(["git", "show", f"{SOURCE}:{ART}/{path}"], capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(data)).convert("RGBA")


def main():
    program, work = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
    small, large = os.path.join(work, "de"), os.path.join(work, "para")
    os.makedirs(small, exist_ok=True)
    os.makedirs(large, exist_ok=True)

    def leave(name, picture):
        picture.convert("RGB").save(os.path.join(small, name + ".png"))

    def fetch(name, size, mode="RGB"):
        return Image.open(os.path.join(large, name + ".png")).convert(mode).resize(size, Image.LANCZOS)

    for who in CAST:
        for pose in FACES:
            picture = before(f"fichas_hd/{who}/{pose}.png")
            leave(f"{who}-{pose}", Image.merge("RGB", picture.split()[:3]))
            leave(f"{who}-{pose}-alpha", picture.getchannel("A"))
        back, hero = before(f"stage/{who}/back.webp"), before(f"stage/{who}/hero.webp")
        leave(f"{who}-back", back)
        # Over the scenery, so the edge of the person has the right colours around.
        scene = back.copy()
        scene.alpha_composite(hero.resize(back.size, Image.LANCZOS))
        leave(f"{who}-hero", scene)
    subprocess.run([program, "-i", small, "-o", large, "-n", "realesrgan-x4plus-anime", "-s", "4", "-f", "png"], capture_output=True, check=True)

    for who in CAST:
        for pose in FACES:
            wide, tall = before(f"fichas_hd/{who}/{pose}.png").size
            for folder, share in (("fichas_hd", 4 / 3), ("fichas", 2 / 3)):
                size = (round(wide * share), round(tall * share))
                picture = fetch(f"{who}-{pose}", size)
                picture.putalpha(fetch(f"{who}-{pose}-alpha", size, "L"))
                picture.save(f"{ART}/{folder}/{who}/{pose}.png", optimize=True)
        hero = before(f"stage/{who}/hero.webp")
        picture = fetch(f"{who}-hero", hero.size)
        picture.putalpha(hero.getchannel("A"))
        picture.save(f"{ART}/stage/{who}/hero.webp", quality=94, method=6)
        fetch(f"{who}-back", hero.size).save(f"{ART}/stage/{who}/back.webp", quality=90, method=6)


if __name__ == "__main__":
    main()
