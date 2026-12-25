"""Diz ao Godot como guardar as figuras dos personagens: comprimidas na placa de video (BC7) e com
versoes menores prontas. Sem isso, o elenco inteiro ocuparia mais de 1 GB de memoria.

Uso, na raiz do projeto, depois de criar figuras e de o Godot importar uma vez:
python docs/design/pranchas-novas/importar.py
"""
import glob
import re

WANTED = {"compress/mode": "2", "compress/high_quality": "true", "mipmaps/generate": "true"}

changed = 0
for folder in ("cast", "fichas", "fichas_hd", "stage"):
    for path in glob.glob(f"client/art/{folder}/*/*.import"):
        with open(path, encoding="utf-8", newline="") as file:
            text = file.read()
        # The old bodies in vector are not pictures of the cast any more.
        if ".svg" in path or 'importer="texture"' not in text:
            continue
        new = text
        for key, value in WANTED.items():
            new = re.sub(rf"^{re.escape(key)}=.*?(\r?)$", rf"{key}={value}\1", new, flags=re.M)
        if new != text:
            with open(path, "w", encoding="utf-8", newline="") as file:
                file.write(new)
            changed += 1
print(changed, "figuras mudaram de formato")
