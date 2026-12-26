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
# Points of each side that have to be full, and where a shoulder may start.
EDGE = 3
SHOULDER_FROM = 0.55


def opaque(path: Path) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGBA"))[..., 3] > 128


def shoulders(path: Path) -> tuple[float, float]:
    """From which height down the left and the right edge are shoulder. One when they never are: hair and
    glasses may touch the edge too, but nothing goes on from them to the foot."""
    alpha = opaque(path)
    height = len(alpha)
    starts = []
    for column in (alpha[:, :EDGE].all(axis=1), alpha[:, -EDGE:].all(axis=1)):
        empty = np.flatnonzero(~column[: height - EDGE])
        start = (empty[-1] + 2) / height if len(empty) else 0.0
        starts.append(start if SHOULDER_FROM < start < 0.97 else 1.0)
    return starts[0], starts[1]


def measure(path: Path) -> tuple[float, float]:
    alpha = opaque(path)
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
        "## From which height down the left and the right side of each small face are shoulder, or 1.",
        "const SHOULDERS: Dictionary[String, Vector2] = {",
    ]
    for folder in sorted((ROOT / "client/art/fichas").iterdir()):
        for face in FACES:
            path = folder / f"{face}.png"
            if path.exists():
                left, right = shoulders(path)
                lines.append(f'\t"{folder.name}/{face}": Vector2({left:.3f}, {right:.3f}),')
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
