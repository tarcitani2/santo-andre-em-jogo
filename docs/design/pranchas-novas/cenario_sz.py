"""Monta os dois cenarios dos personagens secretos com o painel esquerdo das pranchas deles.

A torre, os predios e as arvores sao recortados das pranchas ampliadas quatro vezes. So os raios, a
reticula e a calcada sao desenhados aqui.

Uso: python cenario_sz.py <pranchas ampliadas> <client/art>
Grava stage/sz/back.webp, atras de quem esta no palco, e stage/sz/city.webp, a cidade de ponta a ponta
com o ceu transparente. Precisa de Pillow e NumPy.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

from recortar import Z, grown, labelled, outline

RED, BLUE, CREAM, INK = (238, 58, 50), (24, 74, 196), (252, 228, 192), (8, 10, 14)
# The dark of the leaves in the sheet of the tower. The others are brought to it.
LEAF = np.array([4.0, 36.0, 50.0])
# How far the mirrored edge of a tuft of leaves is, in pixels of the sheet.
TUFT_WIDE = 78
# What to take: sheet, box and a loose outline, in pixels of the sheet before enlarging. The outline may run
# through the sky, which goes away by itself, but not through anybody.
PIECES = {
    "tower": ("sz-boys-stone", (0, 270, 182, 580), "0,270 60,270 85,400 130,425 178,474 180.6,480 180.6,498 166,503 158,519 150,521 117,556 60,565 0,576 0,406 3.4,400 3.8,362 0,358"),
    "hall": ("sz-boys-stone", (71, 430, 182, 562), "74.5,436 100,430 178,474 180.6,480 180.6,498 166,503 158,519 150,521 117,556 74.5,562"),
    "school": ("sz-boys-lucas-alonso", (70, 430, 166, 520), "74,436 100,430 162.6,452 162.6,472 159,500 146,500 130,516 74,519"),
    "shop": ("ficha-amigo-01", (315, 470, 416, 606), "317.4,494 356,474 400,470 409,500 405,560 396,606 384,606 372,588 345,570 317.4,560"),
    "crown": ("ficha-amigo-01", (350, 376, 446, 534), "392,392 436,376 445,381 440,405 428,470 419,520 404,533 378,531 372,520 353,508 350,500 356,494 355,455 370,430"),
}


def piece(source, name):
    """One piece at four times the size, without the sky behind it."""
    file, box, points = PIECES[name]
    sheet = Image.open(os.path.join(source, file + ".png")).convert("RGB")
    color = np.asarray(sheet.crop([v * Z for v in box])).astype(float)
    r, g, b = color[..., 0], color[..., 1], color[..., 2]
    inside = outline(points, box, color.shape[:2])
    red, blue = (r > 170) & (g < 125) & (b < 125), (b > 118) & (b > r * 1.7) & (b > g * 1.45)
    # On this sheet the windows are blue as well, but small.
    label, sizes = labelled(red | blue)
    sky = np.isin(label, np.flatnonzero(sizes > (3500 if file.endswith("stone") else 40))) & (label > 0)
    if name == "crown":
        # Between the leaves there are walls too.
        dark, yellow = color.max(-1) < 95, (r > 190) & (g > 120) & (b < 135)
        keep = inside & (dark | yellow)
        label, sizes = labelled(~keep)
        keep |= np.isin(label, np.flatnonzero(sizes < 260)) & inside
        color[keep & (r > 150) & (g < 176) & (b < 190)] = LEAF
        shade = np.clip((95.0 - color.max(-1)) / 60.0, 0, 1)[..., None]
        color = color + (LEAF - np.median(color[dark & inside], 0)) * shade
    else:
        keep = inside & ~sky
    # Between two rays there is a hair of ink.
    keep &= grown(~grown(~keep, 2), 3)
    label, sizes = labelled(keep, True)
    keep = label == int(np.argmax(sizes[1:]) + 1)
    alpha = keep.astype(float)
    if name != "crown":
        # Where the sheet was cut the wall ends in ink, like every other wall.
        for by in (7, -7):
            color[keep & ~np.roll(keep, by, 1) & np.roll(keep, 12, 0)] = INK
    # On the rim the ink is mixed with the sky: it stays ink, only thinner.
    for tone, near in ((np.array([255.0, 85, 72]), red & sky), (np.array([10.0, 80, 214]), blue & sky)):
        rim = grown(near, 3) & keep
        share = np.clip(color @ tone / (tone @ tone), 0, 1)
        mixed = rim & (np.sqrt(((color - share[..., None] * tone) ** 2).sum(-1)) < 60) & (share > 0.12)
        alpha[mixed] = np.minimum(alpha, 1.0 - share)[mixed]
        color[mixed] = INK
    return Image.fromarray(np.dstack([color, alpha * 255]).round().clip(0, 255).astype(np.uint8))


def tuft(crown):
    """A tuft of leaves with a live edge all around. The sheet cuts the tree on the right with a straight line,
    so there the edge is the one of the left, in the mirror."""
    pixels = np.asarray(crown)
    wide = pixels.shape[1]
    starts = np.where(pixels[..., 3].max(1) > 128, (pixels[..., 3] > 128).argmax(1), wide)
    ends = TUFT_WIDE * Z - np.roll(starts, 9 * Z)
    shape = np.arange(wide)[None] <= ends[:, None]
    picture = pixels.copy()
    picture[..., 3] = pixels[..., 3] * shape
    label, sizes = labelled(picture[..., 3] > 128)
    picture[..., 3] *= label == int(np.argmax(sizes[1:]) + 1)
    result = Image.fromarray(picture)
    return result.crop(result.getchannel("A").getbbox())


def tree(tuft_, seed):
    """Tufts of every size, turned at random, from the back to the front."""
    luck = np.random.default_rng(seed)
    side, room = 150 * Z, 230 * Z
    result = Image.new("RGBA", (room, room))
    for ring, count, size in ((0.27, 9, 0.8), (0.15, 6, 0.85), (0.03, 2, 0.95)):
        for n in range(count):
            angle = 2 * np.pi * (n + luck.uniform(-0.2, 0.2)) / count
            share = size * luck.uniform(0.85, 1.15)
            leaf = tuft_.resize((round(tuft_.width * share), round(tuft_.height * share)), Image.LANCZOS)
            if luck.integers(2):
                leaf = leaf.transpose(Image.FLIP_LEFT_RIGHT)
            leaf = leaf.rotate(luck.uniform(-50, 50) + 180 * int(luck.integers(2)), Image.BICUBIC, expand=True)
            x = room / 2 + np.cos(angle) * ring * side - leaf.width / 2
            y = room / 2 + np.sin(angle) * ring * side * 0.9 - leaf.height / 2
            layer = Image.new("RGBA", result.size)
            layer.paste(leaf, (round(x), round(y)))
            result.alpha_composite(layer)
    return result.crop(result.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())


def put(on, sprite, at, scale, mirror=False):
    """`at` is where the lower left corner goes and `scale` is in pixels for each pixel of the sheet."""
    size = (round(sprite.width * scale / Z), round(sprite.height * scale / Z))
    picture = sprite.resize(size, Image.LANCZOS)
    if mirror:
        picture = picture.transpose(Image.FLIP_LEFT_RIGHT)
    layer = Image.new("RGBA", on.size)
    layer.paste(picture, (round(at[0]), round(at[1]) - size[1]))
    on.alpha_composite(layer)


def bushes(on, trees, foot, scale, seed, shown=0.5, step=0.55):
    """A row of leaves that hides where the pieces end."""
    luck = np.random.default_rng(seed)
    x = -0.4 * trees[0].width * scale / Z
    while x < on.width:
        one = trees[int(luck.integers(len(trees)))]
        size = scale * luck.uniform(0.84, 1.12)
        put(on, one, (x, foot + one.height * size / Z * (1.0 - shown * luck.uniform(0.86, 1.1))), size, bool(luck.integers(2)))
        x += one.width * scale / Z * step * luck.uniform(0.85, 1.1)


def dots(shape, step, radius):
    """Halftone at 45 degrees. `radius` says, for each pixel, the size of the dot in shares of the step."""
    y, x = np.mgrid[0 : shape[0], 0 : shape[1]].astype(np.float32)
    u, v = (x + y) / np.sqrt(2) / step, (x - y) / np.sqrt(2) / step
    away = np.hypot(u - np.round(u), v - np.round(v))
    return np.clip((radius - away) * step + 0.5, 0, 1)


def blend(under, tone, share):
    return under + (np.array(tone, np.float32) - under) * share[..., None]


def sunburst(size, middle):
    """Red and blue shards that open from the light, with dots that grow outwards."""
    wide, tall = size
    big = Image.new("RGB", (wide * 2, tall * 2), RED)
    pen = ImageDraw.Draw(big)
    luck = np.random.default_rng(1553)
    count = 13
    center = (middle[0] * 2, middle[1] * 2)
    for n in range(count):
        from_ = (n + luck.uniform(-0.12, 0.12)) * 2 * np.pi / count + 0.13
        opening = np.pi / count * luck.uniform(0.72, 1.02)
        far = 5200
        pen.polygon([center] + [(center[0] + np.cos(a) * far, center[1] + np.sin(a) * far) for a in (from_, from_ + opening)], fill=BLUE)
        if n % 3:
            continue
        # A splinter of the other colour inside the wide red ones.
        a, near = from_ + opening * 1.5, luck.uniform(1050, 1500)
        tip = (center[0] + np.cos(a) * near, center[1] + np.sin(a) * near)
        pen.polygon([tip] + [(center[0] + np.cos(a + d) * far, center[1] + np.sin(a + d) * far) for d in (-0.035, 0.03)], fill=BLUE)
    ground = np.asarray(big.resize(size, Image.LANCZOS)).astype(np.float32)
    y, x = np.mgrid[0:tall, 0:wide].astype(np.float32)
    away = np.hypot(x - middle[0], y - middle[1])
    shape = (tall, wide)
    ground = blend(ground, (0, 0, 0), dots(shape, 9.0, np.clip((away - 420) / 1500, 0, 0.36)) * 0.34)
    # The light: yellow and then cream, made of dots at the rim.
    ground = blend(ground, (255, 206, 92), dots(shape, 13.0, np.clip((640 - away) / 330, 0, 1.0)))
    return blend(ground, (255, 240, 208), dots(shape, 11.0, np.clip((350 - away) / 250, 0, 1.0)))


def back(pieces):
    size = (1600, 1512)
    scene = Image.fromarray(sunburst(size, (756, 600)).round().clip(0, 255).astype(np.uint8)).convert("RGBA")
    floor = 1322
    trees = pieces["trees"]
    bushes(scene, trees, floor, 2.0, 21, 0.72)
    put(scene, trees[1], (1262, floor - 210), 2.4)
    put(scene, pieces["tower"], (-14, floor + 26), 3.4)
    put(scene, pieces["school"], (1290, floor - 60), 4.0, True)
    put(scene, pieces["shop"], (1010, floor + 20), 3.6)
    put(scene, trees[0], (1106, floor - 214), 2.3)
    bushes(scene, trees, floor, 2.1, 7, 0.42)
    bushes(scene, trees, floor, 1.7, 5, 0.3)
    pen = ImageDraw.Draw(scene)
    # The pavement, with a kerb and joints that run to the light.
    pen.rectangle((0, floor, size[0], size[1]), fill=CREAM)
    pen.rectangle((0, floor, size[0], floor + 30), fill=RED)
    pen.rectangle((0, floor - 5, size[0], floor + 4), fill=INK)
    pen.rectangle((0, floor + 28, size[0], floor + 35), fill=INK)
    for n in range(-9, 10):
        top, foot = 756 + n * 150, 756 + n * 214
        pen.line((top, floor, top, floor + 30), fill=INK, width=5)
        pen.line((top, floor + 32, foot, size[1]), fill=INK, width=5)
    pen.line((0, 1428, size[0], 1428), fill=INK, width=4)
    pixels = np.asarray(scene.convert("RGB")).astype(np.float32)
    y, _ = np.mgrid[0 : size[1], 0 : size[0]].astype(np.float32)
    ground = (y > floor + 36) & (pixels.min(-1) > 150)
    pixels = blend(pixels, (214, 160, 112), dots(pixels.shape[:2], 10.0, np.clip((y - floor - 30) / 620, 0, 0.34)) * ground)
    return Image.fromarray(pixels.round().clip(0, 255).astype(np.uint8))


def city(pieces):
    scene = Image.new("RGBA", (2560, 900))
    foot = scene.height
    trees = pieces["trees"]
    # From the back to the front.
    for n, (x, y, scale) in enumerate(((-150, 250, 2.5), (470, 300, 2.2), (800, 250, 2.6), (1240, 320, 2.3), (1560, 270, 2.7), (1950, 250, 2.2), (2290, 310, 2.6))):
        put(scene, trees[n % len(trees)], (x, foot - y), scale, n % 2 == 1)
    bushes(scene, trees, foot, 2.0, 4, 0.8, 0.5)
    put(scene, pieces["hall"], (-70, foot - 60), 3.0, True)
    put(scene, pieces["school"], (720, foot - 110), 3.7)
    put(scene, pieces["shop"], (1300, foot - 40), 3.2, True)
    put(scene, pieces["hall"], (1000, foot - 50), 3.2)
    put(scene, pieces["school"], (1980, foot - 110), 3.6, True)
    put(scene, pieces["shop"], (2270, foot - 40), 3.2)
    put(scene, pieces["hall"], (1598, foot - 60), 3.3, True)
    put(scene, pieces["tower"], (230, foot - 20), 2.8)
    for n, (x, y, scale) in enumerate(((1250, 290, 2.0), (2360, 280, 2.1), (700, 100, 1.5), (40, 80, 1.8), (640, 60, 1.6), (1210, 90, 2.0), (1520, 60, 1.5), (1880, 70, 1.8), (2400, 160, 2.0))):
        put(scene, trees[(n + 1) % len(trees)], (x, foot - y), scale, n % 2 == 0)
    ImageDraw.Draw(scene).rectangle((0, foot - 60, scene.width, foot), fill=(*LEAF.astype(int).tolist(), 255))
    bushes(scene, trees, foot, 2.0, 11, 0.42, 0.5)
    bushes(scene, trees, foot, 1.6, 3, 0.28, 0.5)
    return scene


def main():
    source, art = sys.argv[1], sys.argv[2]
    pieces = {name: piece(source, name) for name in PIECES}
    leaves = tuft(pieces["crown"])
    pieces["trees"] = [tree(leaves, seed) for seed in (3, 8, 15)]
    folder = os.path.join(art, "stage", "sz")
    os.makedirs(folder, exist_ok=True)
    if "--pecas" in sys.argv:
        pieces.update({f"tree{n}": one for n, one in enumerate(pieces.pop("trees"))}, tuft=leaves)
        for name, picture in pieces.items():
            picture.save(os.path.join(folder, name + ".png"))
        return
    back(pieces).save(os.path.join(folder, "back.webp"), quality=92, method=6)
    city(pieces).save(os.path.join(folder, "city.webp"), quality=92, method=6)


if __name__ == "__main__":
    main()
