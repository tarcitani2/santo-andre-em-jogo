"""Acerta o recorte das fichas. So a transparencia muda: nenhuma cor do desenho e tocada.

- tira o fio de papel que sobrou na borda;
- devolve, dos pixels originais, o que a mascara automatica comeu (cabelo, calca, blusa);
- tira o painel atras das expressoes do Operario e do Ze, porque no jogo o fundo e a cor da pessoa.

Uso: python limpar.py <pasta do pacote> <pasta client/art> [personagem...]
Le cast/, hd/, originais/ e manifest.json do pacote e as pranchas desta pasta. Grava em fichas/ e
fichas_hd/. Precisa de Pillow e NumPy.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from recortar import CREAM, S as CAST, cut

PAPER = np.array([243, 226, 195.0])
FACES = {"calm", "wary", "rage", "shock", "smug", "loss"}
LARGE = FACES | {"body"}
# In the sheet the big figure covers a leg of this view, so the game uses the front one.
INSTEAD = {"operario": {"body": "front"}}
# Behind their faces the sheet has a panel. In the game the ground is the colour of the person.
PANELS = {"operario", "ze"}
# Outlines in pixels of the sheet, where cloth and paper have the same colour. "add" belongs to the
# person; "cut" is paper seen between an arm and the body.
FIXES = {
    "rei/calm": {"add": ["446,634 470,615 482,618 482,668 448,668", "601,666 607,650 613,648 622,654 627,661 625,666"]},
    "rei/wary": {"add": ["640,621 655,616 672,620 672,664 641,666", "772,666 791,627 804,631 804,666"]},
    "rei/rage": {"add": ["813,610 822,604 852,628 852,668 818,668 817,628", "954,650 964,640 981,652 982,666 950,666"]},
    "rei/shock": {"add": ["991,629 1008,616 1022,620 1022,666 992,668", "1136,645 1140,637 1150,642 1153,650 1153,668 1126,668"]},
    "rei/smug": {"add": ["1165,611 1175,601 1190,612 1205,650 1205,668 1167,668", "1302,610 1316,614 1322,624 1328,622 1333,630 1333,668 1288,668"]},
    "rei/loss": {"add": ["1339,600 1345,598 1365,612 1385,640 1385,668 1344,668 1344,612", "1500,617 1516,627 1517,655 1510,645"]},
    "rei/body": {"add": ["622,80 630,83 641,88 640,92 628,106 620,100 621,88"], "cut": ["549,149 562,156 576,163 576,180 571,191 551,172", "639,179 644,181 648,191 641,191"]},
    "madame/wary": {"add": ["757,650 795,672 795,675 770,675"]},
    "madame/smug": {"add": ["1303,647 1335,664 1335,676 1306,676"]},
    "madame/loss": {"add": ["1384,639 1400,647 1422,659 1422,676 1405,676", "1445,654 1476,666 1476,676 1446,676"]},
    "madame/body": {"cut": ["534,132 544,126 555,130 555,142 538,143", "569,144 574,141 580,148 572,152", "645,236 657,234 657,252 645,252"]},
    "doidinho/rage": {"add": ["812,624 822,636 830,656 826,668 818,668 816,640"]},
    "doidinho/body": {"add": [
        "591,320 606,322 600,352 584,352", "582,350 600,352 601,378 566,378 568,368", "651,320 667,322 665,352 650,358",
        "651,357 662,360 668,350 674,352 676,360 692,366 708,370 710,379 644,379 643,362"]},
    "doidinho/loss": {"cut": ["1441,614 1455,601 1463,590 1470,616 1477,626 1446,619", "1467,642 1479,629 1483,646"]},
    "operario/front": {"cut": ["606,226 632,226 632,278 606,278", "712,226 736,226 736,276 712,276"]},
    "ze/body": {"cut": ["513,203 536,238 534,244 515,216"]},
}
HERE = os.path.dirname(os.path.abspath(__file__))


def grown(mask, by):
    image = Image.fromarray((mask * 255).astype(np.uint8))
    return np.asarray(image.filter(ImageFilter.MaxFilter(by * 2 + 1))) > 127


def parts(mask):
    """Labels of the pieces that touch each other, the biggest one first."""
    label = np.zeros(mask.shape, int)
    sizes = []
    for y, x in np.argwhere(mask):
        if label[y, x]:
            continue
        name = len(sizes) + 1
        label[y, x] = name
        stack = [(y, x)]
        count = 0
        while stack:
            a, b = stack.pop()
            count += 1
            for c in range(max(a - 1, 0), min(a + 2, mask.shape[0])):
                for d in range(max(b - 1, 0), min(b + 2, mask.shape[1])):
                    if mask[c, d] and not label[c, d]:
                        label[c, d] = name
                        stack.append((c, d))
        sizes.append(count)
    return label, (int(np.argmax(sizes)) + 1 if sizes else 0)


def whole(name, pose, box, given):
    """What belongs to the person: the mask that came, plus what it had eaten."""
    sheet = Image.open(os.path.join(HERE, name + ".webp")).convert("RGB")
    area = (box[0], box[1], box[0] + box[2], box[1] + box[3])
    face = pose in FACES
    backs = CAST[name][1] if face else [CREAM]
    ours = cut(sheet, area, backs, (name if face else "", pose))[2]
    if face and name in PANELS:
        return ours
    label, main = parts(given)
    lost = ours & ~given
    if not face:
        # Between an arm and the body there is real paper, which must stay out.
        color = np.asarray(sheet.crop(area)).astype(float)
        pieces, _ = parts(lost)
        for piece in range(1, pieces.max() + 1):
            spot = pieces == piece
            if np.sqrt(((color[spot].mean(0) - PAPER) ** 2).sum()) < 34:
                lost &= ~spot
    # Only what touches the person comes back, never a neighbour on the sheet.
    pieces, _ = parts(lost)
    near = np.unique(pieces[grown(label == main, 1) & lost])
    return given | np.isin(pieces, near[near > 0])


def drawn(outline, box):
    """Mask of an outline given in pixels of the sheet."""
    points = [tuple(map(float, point.split(","))) for point in outline.split()]
    image = Image.new("L", (box[2] * 4, box[3] * 4))
    ImageDraw.Draw(image).polygon([((x - box[0] + 0.5) * 4, (y - box[1] + 0.5) * 4) for x, y in points], 255)
    return np.asarray(image.resize((box[2], box[3]), Image.BOX)) > 127


def fixed(name, pose, box, solid, color):
    fix = FIXES.get(f"{name}/{pose}", {})
    sure = np.zeros_like(solid)
    for outline in fix.get("add", []):
        sure |= drawn(outline, box)
    solid = solid | sure
    paper = np.sqrt(((color.astype(float) - PAPER) ** 2).sum(-1)) < 70
    for outline in fix.get("cut", []):
        solid = solid & ~(drawn(outline, box) & paper)
    return solid, sure


def clean(pixels, solid, sure):
    """New transparency, from 0 to 1, for one picture at its original size."""
    color = pixels[..., :3].astype(float)
    # How much of each pixel is paper showing through black ink.
    paper = np.clip((color @ PAPER) / (PAPER @ PAPER), 0, 1)
    ink = paper < 0.16
    # Outside is what is transparent plus the line under the picture, where the sheet went on.
    out = np.pad(~solid, 1)
    out[-1, :] = True
    edge = grown(out, 2)[1:-1, 1:-1] & solid
    # Only a light edge beside the outline is a leftover. Light cloth without outline stays.
    stain = edge & grown(ink & solid, 2) & (paper > 0.16) & ~sure
    alpha = solid.astype(float)
    alpha[stain] = np.clip(1.0 - (paper[stain] - 0.16) / 0.3, 0, 1)
    # Loose strokes around the head keep their ink and lose the paper between them.
    label, main = parts(solid)
    loose = solid & (label != main)
    light = np.sqrt(((color - PAPER) ** 2).sum(-1))
    alpha[loose] = np.minimum(alpha[loose], np.clip((light[loose] - 60) / 60, 0, 1))
    return alpha


def main():
    pack, art = sys.argv[1], sys.argv[2]
    with open(os.path.join(pack, "manifest.json"), encoding="utf-8") as file:
        manifest = json.load(file)
    for name in sys.argv[3:] or manifest:
        for target, entry in manifest[name].items():
            pose = INSTEAD.get(name, {}).get(target, target)
            entry = manifest[name][pose]
            read = lambda folder: np.array(Image.open(os.path.join(pack, folder, name, pose + ".png")).convert("RGBA"))
            small, source = read("cast"), read("originais")
            assert small.shape == source.shape, (name, pose)
            given = small[..., 3] > 127
            solid = whole(name, pose, entry["source"], given) if entry["type"] != "Acoes" else given
            solid, sure = fixed(name, pose, entry["source"], solid, source[..., :3])
            small[..., :3] = source[..., :3]
            small[..., 3] = (clean(small, solid, sure) * 255).round().astype(np.uint8)
            left, top, right, _ = Image.fromarray(small[..., 3]).point(lambda v: 255 if v > 20 else 0).getbbox()
            save(small[top:, left:right], art, "fichas", name, target)
            if target not in LARGE:
                continue
            big = read("hd")
            size = (big.shape[1], big.shape[0])
            # Same enlargement of the package, only for the pixels it did not bring.
            again = np.asarray(Image.fromarray(source[..., :3]).resize(size, Image.BICUBIC))
            missing = big[..., 3] < 250
            big[missing, :3] = again[missing]
            big[..., 3] = np.asarray(Image.fromarray(small[..., 3]).resize(size, Image.BICUBIC))
            save(big[top * 3 :, left * 3 : right * 3], art, "fichas_hd", name, target)


def save(pixels, art, folder, name, pose):
    os.makedirs(os.path.join(art, folder, name), exist_ok=True)
    Image.fromarray(np.ascontiguousarray(pixels)).save(os.path.join(art, folder, name, pose + ".png"), optimize=True)


if __name__ == "__main__":
    main()
