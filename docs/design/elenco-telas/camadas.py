"""Separa cada tela de personagem em cenario (back.webp) e personagem (hero.webp).

O contorno solto de LOOSE diz onde a pessoa esta; dentro dele, o fundo e apagado ate encostar no
traco preto. O que ficou escondido atras da pessoa e dos letreiros e preenchido com as cores em volta.

Uso: python camadas.py <pasta das telas .webp> <client/art/stage> [personagem...]
Precisa de Pillow e NumPy.
"""
import os
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

WIDE, TALL, ZOOM = 800, 756, 2
LOOSE = {
    "rei": "240,58 295,60 300,80 268,150 300,122 296,88 322,58 375,56 402,92 408,118 430,140 392,162 452,156 458,184 488,218 500,228 530,192 552,192 548,212 576,210 572,232 534,256 536,276 552,300 548,330 512,368 478,352 464,345 470,372 484,448 480,600 470,602 470,636 485,656 532,688 540,714 420,716 414,690 428,640 428,596 330,596 318,640 318,714 285,714 258,682 256,640 274,600 283,480 308,400 316,350 292,350 286,397 245,382 170,354 190,302 165,287 149,240 163,180 173,130 208,98",
    "doidinho": "262,140 290,110 280,80 335,58 400,46 430,60 446,90 457,130 457,146 437,155 442,185 432,220 452,222 500,262 540,268 555,240 533,215 575,188 607,203 612,235 657,310 657,332 625,360 530,332 540,312 525,310 495,352 470,352 482,400 477,422 460,427 472,450 472,590 468,636 490,656 537,688 541,716 425,716 420,690 435,650 415,590 328,590 318,640 307,660 308,714 280,724 243,690 250,653 262,648 270,600 345,484 345,460 270,484 213,457 228,400 243,365 203,337 193,287 153,262 123,220 138,203 190,220 190,188 217,193 237,245 285,220 310,185 290,182 263,167 253,150",
    "operario": "316,110 323,60 365,34 407,42 439,78 438,92 427,102 420,130 418,158 410,172 442,180 482,196 507,245 512,300 492,332 457,337 457,352 472,365 488,430 474,462 472,480 484,580 486,640 487,658 522,688 530,718 430,719 418,690 425,655 405,645 402,590 345,590 340,640 335,660 337,714 285,722 266,690 268,655 260,640 270,590 282,480 288,420 296,360 300,332 260,332 244,300 246,250 256,203 288,180 338,163 343,150 326,140",
    "madame": "238,160 260,100 263,83 285,98 293,58 340,40 394,43 422,73 442,100 448,138 456,143 442,167 450,182 442,217 407,230 417,240 450,262 446,226 506,224 520,226 547,243 555,262 543,310 555,330 565,372 558,395 567,440 582,465 580,492 480,600 472,650 460,756 262,756 266,650 273,610 235,612 242,662 225,658 193,640 178,600 198,500 223,472 205,474 163,432 142,410 163,380 193,330 212,303 170,333 88,314 108,266 140,260 213,260 243,230 298,223 308,215 268,207 243,192",
    "barao": "302,62 330,43 382,40 412,58 432,90 430,130 463,147 442,172 464,178 482,193 517,250 541,285 541,312 523,332 548,400 562,450 585,470 584,560 587,612 511,657 507,612 470,616 467,658 508,693 502,714 400,714 393,660 393,618 332,618 327,660 312,690 310,714 276,730 263,690 273,622 250,616 243,600 143,590 140,650 48,532 58,503 128,400 188,330 213,290 223,250 246,193 298,183 328,165 288,150 343,130 323,110 311,90",
    "ze": "316,110 343,58 390,36 427,46 454,72 440,95 451,110 448,152 432,165 502,183 543,250 533,285 558,300 527,362 502,387 482,402 502,460 507,590 507,650 542,678 557,716 435,718 430,680 440,655 415,645 400,600 358,600 350,650 330,665 330,718 285,724 248,690 260,660 256,625 268,600 253,482 273,440 298,402 253,377 243,340 193,310 228,270 206,255 253,178 343,163 340,155 318,162 306,130",
}
# Lettering over the picture, which the game writes again: name, nickname, balloon and key.
SIGNS = [
    "112,484 160,482 616,438 622,470 632,508 590,560 300,600 170,628 100,600",
    "480,60 530,44 660,40 712,80 710,150 620,175 560,176 500,212 484,180",
    "24,740 44,676 290,676 280,740",
]
EXTRA = {
    "barao": ["-10,-10 298,-10 290,95 110,122 100,100 -10,115"], "madame": ["84,534 262,512 420,502 660,474 655,574 480,612 260,650 80,634"],
    "rei": ["100,500 560,446 596,426 672,424 672,442 640,450 640,560 540,600 160,630 90,602"], "operario": ["100,500 628,430 632,560 520,590 210,624 90,606"],
}
# Her name is written lower, so it never covers the hand on the belt.
LOW = {"madame"}
RED_EDGE = "794,-4 812,-4 812,760 682,760 710,590 726,470 726,90 780,86"
# The light behind each person, where the rays come from.
GLOW = {"rei": (252, 190, 104), "doidinho": (252, 226, 150), "operario": (252, 218, 122), "madame": (232, 140, 74), "barao": (248, 170, 70), "ze": (254, 218, 104)}


# Light parts whose outline has gaps: these are the person for sure.
SURE = {
    "rei": ["195,299 178,337 184,344 176,355 234,398 236,362 266,388 279,344 262,330 240,305", "274,600 330,600 313,650 314,668 309,700 296,712 276,715 290,684 252,682 252,666 262,640 272,636",
            "420,594 462,594 462,630 474,632 480,662 500,676 535,690 542,706 500,714 425,708 419,690 421,645 434,640", "316,78 345,62 380,60 378,76 395,90 402,104 425,134 404,146 402,160 336,160 306,122 304,100"],
    "doidinho": ["372,100 425,108 432,140 444,144 440,156 425,158 424,198 428,216 400,222 366,190 352,160 360,110", "316,560 345,560 343,596 333,632 326,660 315,650 314,628",
                 "400,556 458,556 460,650 476,652 480,665 520,686 532,698 530,712 500,713 428,700 424,690 430,664 434,652 428,625"],
    "ze": ["402,592 490,588 500,600 494,642 490,656 512,676 538,688 543,712 500,716 440,700 438,690 440,656 424,652 420,626"],
}
# Dark scenery that touches the outline.
NEVER = {
    "barao": ["30,395 126,395 98,438 72,478 54,510 45,535 60,575 30,575", "589,430 700,430 700,700 591,700"], "madame": ["584,440 700,440 700,650 584,650"],
}


# Under the shoes the shadow is as black as the outline.
FLOOR = "-5,717 805,717 805,760 -5,760"


def mask(outline, zoom=1):
    image = Image.new("L", (WIDE * zoom, TALL * zoom))
    ImageDraw.Draw(image).polygon([(float(a) * zoom, float(b) * zoom) for a, b in (p.split(",") for p in outline.split())], 255)
    return np.asarray(image) > 127


def grown(area, by):
    image = Image.fromarray((area * 255).astype(np.uint8))
    while by > 0:
        image = image.filter(ImageFilter.MaxFilter(min(by, 4) * 2 + 1))
        by -= 4
    return np.asarray(image) > 127


def reached(start, open_):
    seen = start & open_
    queue = deque(map(tuple, np.argwhere(seen)))
    high, wide = open_.shape
    while queue:
        y, x = queue.popleft()
        for a, b in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= a < high and 0 <= b < wide and open_[a, b] and not seen[a, b]:
                seen[a, b] = True
                queue.append((a, b))
    return seen


def person(picture, name):
    """The person at twice the size, with the edge on the ink line."""
    side = (WIDE * ZOOM, TALL * ZOOM)
    big = picture.resize(side, Image.LANCZOS)
    light = np.asarray(big.convert("L")).astype(int)
    loose = grown(mask(LOOSE[name], ZOOM), 14) & ~mask(FLOOR, ZOOM)
    signs = np.zeros_like(loose)
    for sign in ([] if name in LOW else [SIGNS[0]]) + [SIGNS[2]] + EXTRA.get(name, [])[-1:]:
        signs |= mask(sign, ZOOM)
    signs = grown(signs, 10)
    tight = mask(LOOSE[name], ZOOM)
    # There the edge is the hand-made outline.
    loose &= tight | ~signs
    if name == "madame":
        loose |= mask("266,700 458,700 456,756 262,756", ZOOM)
    # Under the lettering there is no line to stop at, so there the loose outline is the edge.
    paper = loose & (light > 58) & ~signs
    rim = grown(~loose, 2) & loose
    for shape in SURE.get(name, []):
        paper &= ~mask(shape, ZOOM)
    body = loose & ~reached(rim, paper)
    for shape in NEVER.get(name, []):
        body &= ~mask(shape, ZOOM)
    image = Image.fromarray((body * 255).astype(np.uint8))
    # Opening drops thin rays that touch the outline.
    image = image.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))
    whole = np.asarray(image) > 127
    main = reached(mask("340,300 380,300 380,360 340,360", ZOOM), whole)
    soft = Image.fromarray((main * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.1))
    crisp = np.array(big.filter(ImageFilter.UnsharpMask(radius=2.2, percent=90, threshold=2)))
    # The lettering painted over the body gives way to the colours of the body around it.
    written = signs & main
    known = main & ~grown(signs, 6)
    crisp[written | (main & ~known)] = fill(crisp, ~known)[written | (main & ~known)].astype(np.uint8)
    result = Image.fromarray(crisp).convert("RGBA")
    result.putalpha(soft)
    return result, main


def fill(pixels, hole):
    """Paints the hole with what is around it, from coarse to fine."""
    color = pixels.astype(float) * ~hole[..., None]
    weight = (~hole).astype(float)
    levels = [(color, weight)]
    while min(levels[-1][1].shape) > 2:
        c, w = levels[-1]
        c = np.pad(c, ((0, c.shape[0] % 2), (0, c.shape[1] % 2), (0, 0)), mode="edge")
        w = np.pad(w, ((0, w.shape[0] % 2), (0, w.shape[1] % 2)), mode="edge")
        half = lambda a: a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]
        c, w = half(c), half(w)
        scale = np.maximum(w, 1.0)
        levels.append((c / scale[..., None], w / scale))
    c, w = levels[-1]
    low = c / np.maximum(w, 1e-6)[..., None]
    for c, w in levels[-2::-1]:
        channels = [np.asarray(Image.fromarray(low[..., k].astype(np.float32)).resize((c.shape[1], c.shape[0]), Image.BICUBIC)) for k in range(3)]
        low = c + np.dstack(channels) * (1.0 - np.clip(w, 0, 1))[..., None]
    return np.clip(low, 0, 255)


def scenery(picture, name, body):
    pixels = np.asarray(picture)
    hole = grown(np.asarray(Image.fromarray((body * 255).astype(np.uint8)).resize((WIDE, TALL), Image.BOX)) > 20, 7)
    for sign in SIGNS[1 if name in LOW else 0:] + EXTRA.get(name, []) + [RED_EDGE]:
        hole |= grown(mask(sign), 6)
    painted = fill(pixels, hole)
    y, x = np.mgrid[0:TALL, 0:WIDE]
    soft = np.asarray(Image.fromarray((hole * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14))).astype(float) / 255.0
    light = np.exp(-(((x - 378) / 235.0) ** 2 + ((y - 300) / 230.0) ** 2) ** 1.3) * soft * 0.92
    painted += (np.array(GLOW[name]) - painted) * light[..., None]
    # The same tooth of printing as the rest, so the filled part does not look out of focus.
    grain = np.random.default_rng(7).normal(0, 5, (TALL, WIDE, 1))
    dots = (np.cos((x + y) * 0.9) + np.cos((x - y) * 0.9)) * 4.0
    painted += (grain + dots[..., None]) * hole[..., None]
    return Image.fromarray(np.clip(painted, 0, 255).astype(np.uint8))


def main():
    source, target = sys.argv[1], sys.argv[2]
    for name in sys.argv[3:] or LOOSE:
        path = next(p for p in (os.path.join(source, name + e) for e in (".webp", ".png")) if os.path.exists(p))
        picture = Image.open(path).convert("RGB").crop((0, 0, WIDE, TALL))
        hero, body = person(picture, name)
        folder = os.path.join(target, name)
        os.makedirs(folder, exist_ok=True)
        hero.save(os.path.join(folder, "hero.webp"), quality=93, method=6)
        scenery(picture, name, body).save(os.path.join(folder, "back.webp"), quality=90, method=6)


if __name__ == "__main__":
    main()
