"""Measures the faces of client/art and writes client/scripts/look/heads.gd: where the head is in each
small one and the room that the large ones of each person need.

The cut-outs keep whatever the shoulders and hands take, so the head is rarely in the middle.
Run it again after adding or changing a face: python tools/measure_heads.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
FACES = ["calm", "wary", "rage", "shock", "smug", "loss", "bored", "laugh", "sweat", "cheer"]
# The head is in this part of the height. Below it there are only shoulders.
HEAD_SHARE = 0.58
# A column belongs to the head when it has at least this share of the fullest one.
SOLID = 0.3


def measure(path: Path) -> tuple[float, float]:
    alpha = np.asarray(Image.open(path).convert("RGBA"))[..., 3] > 128
    height, width = alpha.shape
    top = int(np.argmax(alpha.any(axis=1)))
    columns = alpha[top : int(height * HEAD_SHARE)].sum(axis=0)
    solid = np.flatnonzero(columns >= SOLID * columns.max())
    return (solid[0] + solid[-1]) / 2 / width, (solid[-1] - solid[0]) / width


def main() -> None:
    lines = [
        "class_name Heads",
        "extends RefCounted",
        "## Where the head is in each small face: its middle and its width, as shares of the picture.",
        "## Written by tools/measure_heads.py. Do not edit by hand.",
        "",
        "const PLACES: Dictionary[String, Vector2] = {",
    ]
    for folder in sorted((ROOT / "client/art/fichas").iterdir()):
        for face in FACES:
            path = folder / f"{face}.png"
            if path.exists():
                middle, wide = measure(path)
                lines.append(f'\t"{folder.name}/{face}": Vector2({middle:.3f}, {wide:.3f}),')
    lines += [
        "}",
        "## The largest width and the largest height among the enlarged faces of each person.",
        "const ROOMS: Dictionary[String, Vector2] = {",
    ]
    for folder in sorted((ROOT / "client/art/fichas_hd").iterdir()):
        sizes = [Image.open(folder / f"{face}.png").size for face in FACES if (folder / f"{face}.png").exists()]
        wide, tall = (max(side) for side in zip(*sizes))
        lines.append(f'\t"{folder.name}": Vector2({wide}, {tall}),')
    text = "\n".join([*lines, "}", ""])
    (ROOT / "client/scripts/look/heads.gd").write_text(text, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
