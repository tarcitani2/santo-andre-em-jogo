"""Cuts the characters out of the design sheets: paper or panel off, grain off, four times larger."""
import sys
from collections import deque
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
K = 4
CREAM = (243, 226, 195)
RED, TEAL, GREY = (150, 28, 40), (36, 78, 84), (96, 92, 92)
S = {
 "operario": ("operario", [CREAM, (158, 24, 34)], {
  "calm": (1240, 58, 1424, 213), "wary": (1450, 56, 1640, 215), "rage": (1238, 253, 1412, 406), "shock": (1442, 252, 1622, 409), "smug": (1236, 442, 1425, 604), "loss": (1434, 448, 1640, 606),
  "joy": (384, 674, 580, 921)}),
 "ze": ("ze", [CREAM, (150, 34, 42), TEAL, GREY], {
  "calm": (342, 584, 520, 741), "wary": (548, 582, 732, 741), "rage": (734, 586, 912, 739), "shock": (326, 766, 510, 968), "smug": (546, 776, 730, 966), "loss": (752, 796, 955, 968)}),
 "barao": ("barao", [CREAM], {
  "calm": (450, 512, 628, 684), "wary": (634, 508, 792, 684), "rage": (800, 498, 970, 684), "shock": (985, 498, 1145, 684), "smug": (1153, 498, 1322, 684), "loss": (1338, 510, 1518, 684),
  "joy": (652, 800, 846, 994)}),
 "doidinho": ("doidinho", [CREAM], {
  "calm": (464, 480, 641, 667), "wary": (648, 472, 812, 667), "rage": (814, 462, 978, 667), "shock": (994, 472, 1156, 667), "smug": (1162, 472, 1332, 667), "loss": (1336, 472, 1526, 667),
  "joy": (950, 760, 1224, 1006)}),
 "rei": ("rei", [CREAM], {
  "calm": (448, 470, 636, 667), "wary": (640, 474, 807, 667), "rage": (816, 466, 985, 667), "shock": (992, 468, 1154, 667), "smug": (1166, 474, 1334, 667), "loss": (1343, 474, 1518, 667),
  "joy": (536, 774, 814, 1009)}),
 "madame": ("madame", [CREAM], {
  "calm": (446, 482, 624, 674), "wary": (624, 468, 797, 674), "rage": (806, 468, 980, 674), "shock": (988, 468, 1160, 674), "smug": (1169, 468, 1338, 674), "loss": (1343, 478, 1524, 674),
  "joy": (1244, 784, 1528, 1014)}),
}

def spread(open_, seeds):
    h, w = open_.shape; seen = np.zeros_like(open_); q = deque()
    for y, x in seeds:
        if open_[y, x] and not seen[y, x]: seen[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for a, b in ((y+1,x),(y-1,x),(y,x+1),(y,x-1)):
            if 0 <= a < h and 0 <= b < w and open_[a, b] and not seen[a, b]: seen[a, b] = True; q.append((a, b))
    return seen

def biggest(solid):
    left = solid.copy(); best = None
    while left.any():
        y, x = np.argwhere(left)[0]; part = spread(left, [(y, x)]); left &= ~part
        if best is None or part.sum() > best.sum(): best = part
    return best

def palette(a, n, seed=3):
    r = np.random.default_rng(seed); p = a.reshape(-1, 3).astype(float); p = p[r.choice(len(p), min(9000, len(p)), False)]
    c = [p[0]]
    for _ in range(n - 1):
        d = np.min([((p - k) ** 2).sum(1) for k in c], 0); c.append(p[r.choice(len(p), p=d / d.sum())])
    c = np.array(c)
    for _ in range(25):
        i = ((p[:, None] - c[None]) ** 2).sum(-1).argmin(1)
        c = np.array([p[i == k].mean(0) if (i == k).any() else c[k] for k in range(n)])
    keep = []
    for k in sorted(range(n), key=lambda k: -(i == k).sum()):
        if all(((c[k] - c[j]) ** 2).sum() > 30 ** 2 for j in keep): keep.append(k)
    return c[keep]

# The street vendor stands on panels of the same reds he wears: outlined by hand, over a crop
# of (320, 570) enlarged three times.
HAND = {
 "calm": "150,205 215,110 290,52 370,85 475,47 515,65 528,95 505,165 525,185 522,215 508,230 520,252 550,265 545,285 530,290 566,398 452,432 440,520 230,520 238,478 175,470 165,445 95,437 125,395 72,330 88,300 110,290 85,262 95,245 150,262 160,250",
 "wary": "722,207 780,130 865,63 960,95 1100,40 1138,55 1130,110 1090,190 1112,210 1085,245 1088,262 1142,275 1138,300 1152,350 1105,370 1110,395 1150,470 1142,520 690,520 705,490 770,484 838,498 842,470 738,446 750,410 685,395 690,370 720,350 695,310 697,280 708,258 765,272",
 "rage": "1290,183 1355,105 1410,62 1450,58 1500,78 1545,58 1668,55 1720,140 1765,262 1745,292 1708,285 1700,330 1700,400 1680,487 1560,470 1540,520 1415,520 1342,476 1355,440 1330,430 1320,405 1262,398 1290,365 1238,330 1240,295 1260,285 1250,215 1325,240 1310,235",
 "shock": "75,815 155,710 235,630 318,655 385,608 480,605 518,622 505,700 485,755 510,785 558,810 552,850 540,885 555,1085 445,1098 420,1200 26,1200 90,1130 160,1122 218,1130 225,1105 160,1100 155,1070 80,1060 100,1030 32,1005 80,965 38,915 115,890",
 "smug": "762,828 840,715 912,644 1015,672 1120,635 1180,645 1195,690 1140,775 1148,815 1195,830 1190,848 1180,855 1226,965 1128,1018 1120,1140 1230,1200 664,1200 720,1110 800,1085 905,1088 912,1065 830,1072 760,1060 728,1060 740,1020 700,980 697,920 780,915 795,895",
 "loss": "1480,830 1530,735 1640,706 1655,692 1675,705 1760,735 1812,795 1800,895 1880,960 1885,1000 1860,1020 1800,1010 1815,1060 1785,1105 1842,1200 1288,1200 1312,1040 1410,1015 1440,995 1370,985 1385,965 1335,950 1350,935 1330,900 1395,880 1380,830 1400,810"}

def shape(m, f, n): return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(f(n))) > 127

def cut(im, box, backs, key):
    raw = im.crop(box); soft = raw.filter(ImageFilter.MedianFilter(3)); a = np.asarray(soft).astype(float); h, w, _ = a.shape
    if key[0] == "ze":
        m = Image.new("L", (w * 4, h * 4)); pts = [tuple(map(float, p.split(","))) for p in HAND[key[1]].split()]
        ImageDraw.Draw(m).polygon([((320 + x / 3 - box[0]) * 4, (570 + y / 3 - box[1]) * 4) for x, y in pts], 255)
        m = np.asarray(m.resize((w, h), Image.BOX)) > 127
        # Paper that the outline let in, between two locks.
        paper = np.sqrt(((a - np.array(CREAM)) ** 2).sum(-1)) < 60
        paper[: int(h * .4)] = False  # The front of his cap is of the same cream.
        return raw, soft, biggest(~spread(paper | ~m, [(y, x) for y in range(h) for x in (0, w - 1)] + [(0, x) for x in range(w)]))
    tol, low = (34, .74) if key[0] == "rei" else (46, .93)
    back = np.zeros((h, w), bool)
    for c in backs: back |= np.sqrt(((a - np.array(c)) ** 2).sum(-1)) < tol
    solid = ~spread(back, [(0, x) for x in range(w)] + [(y, x) for y in range(int(h * low)) for x in (0, w - 1)])
    # Opening drops stray lines of the panel; then one pixel of paper goes away.
    pad = np.pad(solid, 6, mode="edge"); pad = biggest(shape(shape(pad, ImageFilter.MinFilter, 3), ImageFilter.MaxFilter, 3))
    return raw, soft, shape(pad, ImageFilter.MinFilter, 3)[6:-6, 6:-6]

def clean(soft, body, pal):
    w, h = soft.size
    big = soft.resize((w * K, h * K), Image.BICUBIC).filter(ImageFilter.GaussianBlur(K * .36))
    a = np.asarray(big).astype(float)
    idx = ((a[:, :, None] - pal[None, None]) ** 2).sum(-1).argmin(-1)
    score = np.stack([np.asarray(Image.fromarray(((idx == i) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(K * .38))).astype(float) for i in range(len(pal))])
    flat = pal[score.argmax(0)]
    flat = np.asarray(Image.fromarray(flat.astype(np.uint8)).filter(ImageFilter.GaussianBlur(.9)))
    m = Image.fromarray((body * 255).astype(np.uint8)).resize((w * K, h * K), Image.BICUBIC).filter(ImageFilter.GaussianBlur(K * .6))
    m = np.clip((np.asarray(m).astype(float) - 128) * 2.2 + 110, 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([flat, m]))

if __name__ == "__main__":
    only = sys.argv[1:] or list(S)
    for name in only:
        n, backs, boxes = S[name]; im = Image.open(f"{n}.webp").convert("RGB")
        parts = {k: cut(im, b, backs, (name, k)) for k, b in boxes.items()}
        pal = palette(np.concatenate([np.asarray(s)[m] for _, s, m in parts.values()]), 26)
        sheet = Image.new("RGB", (4 * 480, 2 * 480), (70, 110, 190))
        for i, (k, (_, soft, m)) in enumerate(parts.items()):
            out = clean(soft, m, pal); out.save(f"out-{name}-{k}.png")
            t = out.copy(); t.thumbnail((470, 470)); sheet.paste(t, ((i % 4) * 480, (i // 4) * 480 + 470 - t.height), t)
        sheet.save(f"see-{name}.png"); print(name, len(pal))
