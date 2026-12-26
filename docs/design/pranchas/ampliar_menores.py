"""Amplia o que ficou menor que o resto do elenco: as caras do Seu Valdir, do Cadu e do Doidinho e nove cenarios.

Parte sempre das imagens do commit SOURCE, entao pode rodar de novo. O programa so amplia; ninguem e redesenhado.

Uso, na raiz do projeto: python docs/design/pranchas/ampliar_menores.py .tools/realesrgan/realesrgan-ncnn-vulkan.exe <pasta de trabalho>
Precisa de Pillow e Git.
"""
import io
import os
import subprocess
import sys

from PIL import Image

SOURCE = "265788a"
ART = "client/art"
# How much each one grows to be as large as the others.
FACES = {"operario": 1.75, "cadu": 1.85, "doidinho": 1.25}
POSES = ["calm", "wary", "rage", "shock", "smug", "loss"]
SCENES = ["biel", "cadu", "cleiton", "doidinho", "gilvao", "lurdes", "operario", "ro", "tonho"]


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

    for who in FACES:
        for pose in POSES:
            picture = before(f"fichas_hd/{who}/{pose}.png")
            leave(f"{who}-{pose}", Image.merge("RGB", picture.split()[:3]))
            leave(f"{who}-{pose}-alpha", picture.getchannel("A"))
    for who in SCENES:
        leave(f"{who}-back", before(f"stage/{who}/back.webp"))
    subprocess.run([program, "-i", small, "-o", large, "-n", "realesrgan-x4plus-anime", "-s", "4", "-f", "png"], capture_output=True, check=True)

    for who, share in FACES.items():
        for pose in POSES:
            wide, tall = before(f"fichas_hd/{who}/{pose}.png").size
            for folder, part in (("fichas_hd", share), ("fichas", share / 2)):
                size = (round(wide * part), round(tall * part))
                picture = fetch(f"{who}-{pose}", size)
                picture.putalpha(fetch(f"{who}-{pose}-alpha", size, "L"))
                picture.save(f"{ART}/{folder}/{who}/{pose}.png", optimize=True)
    for who in SCENES:
        wide, tall = before(f"stage/{who}/back.webp").size
        fetch(f"{who}-back", (wide * 2, tall * 2)).save(f"{ART}/stage/{who}/back.webp", quality=90, method=6)


if __name__ == "__main__":
    main()
