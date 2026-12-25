"""Recorta os personagens das pranchas, ja ampliadas quatro vezes. Serve a todos.

Nada e redesenhado: a cor vem da prancha. So a transparencia e calculada, e na beirada a cor do papel
e retirada do traco preto, para nao sobrar fio claro em volta.

1. Ampliar as pranchas com o Real-ESRGAN, em .tools/realesrgan (45 MB, nao vai para o repositorio). Usar
   os PNG de `originais/` do pacote Santo-Andre-em-Jogo-Pranchas-v3.zip, e nao os JPG desta pasta; do Cadu
   e do Valdir, os arquivos daqui, em PNG; do Ze, Barao, Rei e Madame, os de docs/design/pranchas:
   realesrgan-ncnn-vulkan.exe -i <pranchas .png> -o <ampliadas> -n realesrgan-x4plus-anime -s 4
2. python recortar.py <ampliadas> <client/art> [personagem...]
   Com --ver <pasta> no fim, grava tambem uma folha de conferencia com os vaos fechados numerados.

Precisa de Pillow e NumPy.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

Z = 4
PAPER, RED = "paper", "red"
FACES = ["calm", "wary", "rage", "shock", "smug", "loss"]


def row(top, foot, *sides):
    return {pose: (left, top, right, foot) for pose, (left, right) in zip(FACES, sides)}


# Boxes in pixels of the sheet before enlarging. The foot of a face is where the drawing ends.
SHEETS = {
    "biel": ("biel_liceuzao", {**row(440, 638, (516, 695), (697, 881), (884, 1060), (1072, 1240), (1246, 1438), (1438, 1652)),
        "body": (612, 30, 775, 370), "joy": (1354, 700, 1644, 920)}),
    "lurdes": ("lurdes_neblina_v2", {**row(424, 624, (506, 695), (697, 882), (884, 1064), (1074, 1252), (1254, 1442), (1444, 1642)),
        "body": (590, 32, 782, 350), "joy": (1326, 700, 1664, 864)}),
    "cleiton": ("cleiton_panfleto", {**row(452, 648, (542, 718), (720, 893), (893, 1070), (1074, 1236), (1242, 1417), (1416, 1614)),
        "body": (560, 26, 806, 386), "joy": (1066, 726, 1384, 934)}),
    "doidinho": ("doidinho_redesign_v2", {**row(468, 650, (532, 692), (710, 874), (878, 1066), (1084, 1242), (1264, 1432), (1450, 1648)),
        "body": (552, 26, 826, 390), "joy": (1090, 694, 1388, 922)}),
    "gilvao": ("gilvao_obra", {**row(416, 612, (536, 714), (716, 884), (884, 1062), (1078, 1238), (1244, 1426), (1438, 1662)),
        "body": (574, 28, 797, 350), "joy": (1050, 692, 1292, 922)}),
    "ro": ("ro_beco_diana", {**row(464, 657, (496, 699), (697, 890), (888, 1076), (1078, 1264), (1264, 1458), (1458, 1664)),
        "body": (590, 30, 794, 394), "joy": (1356, 708, 1664, 926)}),
    "tonho": ("tonho_cptrem_v2", {**row(442, 638, (512, 716), (710, 890), (884, 1084), (1072, 1260), (1254, 1446), (1440, 1652)),
        "body": (562, 30, 838, 370), "joy": (722, 728, 958, 924)}),
    "operario": ("valdir_volquis_v2", {
        "calm": (1000, 46, 1150, 171), "wary": (1168, 46, 1318, 172), "rage": (998, 202, 1150, 325), "shock": (1156, 202, 1318, 328),
        "smug": (996, 358, 1140, 484), "loss": (1152, 358, 1330, 486), "body": (466, 50, 616, 436), "joy": (526, 532, 730, 732)}),
    "cadu": ("cadu_bct", {
        "calm": (1000, 50, 1140, 171), "wary": (1168, 50, 1318, 172), "rage": (998, 202, 1132, 324), "shock": (1156, 202, 1318, 328),
        "smug": (996, 356, 1140, 482), "loss": (1152, 358, 1330, 486), "body": (326, 56, 466, 436), "joy": (800, 526, 962, 732)}),
    # The secret ones. The key is the first action, the fist toward whoever looks.
    "vitor": ("ficha-amigo-01", {**row(436, 660, (438, 642), (642, 830), (831, 1036), (1027, 1220), (1204, 1424), (1403, 1644)),
        "body": (598, 4, 798, 400), "joy": (1232, 682, 1560, 927), "key": (510, 682, 790, 935)}),
    "juninho": ("sz-boys-juninho", {**row(436, 660, (432, 640), (639, 826), (822, 1026), (1012, 1217), (1203, 1417), (1394, 1640)),
        "body": (598, 4, 798, 400), "joy": (1245, 682, 1541, 925), "key": (490, 682, 772, 925)}),
    "lucas": ("sz-boys-lucas-alonso", {**row(436, 661, (428, 633), (632, 827), (819, 1027), (1010, 1214), (1199, 1419), (1384, 1644)),
        "body": (598, 4, 798, 400), "joy": (1227, 682, 1597, 925), "key": (488, 682, 788, 931)}),
    "baiano": ("sz-boys-baiano", {**row(436, 662, (422, 632), (632, 824), (815, 1026), (1006, 1211), (1196, 1427), (1380, 1647)),
        "body": (598, 4, 798, 400), "joy": (840, 682, 1116, 926), "key": (488, 682, 788, 926)}),
    "suzu": ("sz-boys-suzu", {**row(436, 664, (414, 623), (618, 831), (810, 1041), (1006, 1204), (1187, 1424), (1384, 1655)),
        "body": (598, 4, 798, 400), "joy": (803, 682, 1217, 931), "key": (452, 682, 800, 931)}),
    "matheus": ("sz-boys-matheus-sodre", {**row(436, 666, (413, 628), (615, 832), (800, 1035), (1015, 1229), (1200, 1415), (1376, 1652)),
        "body": (598, 4, 798, 400), "joy": (825, 682, 1158, 931), "key": (448, 682, 799, 931)}),
    "chines": ("sz-boys-chines", {**row(436, 669, (415, 631), (615, 837), (812, 1041), (1011, 1232), (1199, 1418), (1386, 1666)),
        "body": (598, 4, 798, 400), "joy": (793, 682, 1225, 931), "key": (442, 682, 791, 931)}),
    "stone": ("sz-boys-stone", {**row(436, 672, (420, 623), (610, 826), (804, 1036), (1010, 1232), (1199, 1422), (1371, 1666)),
        "body": (598, 4, 798, 400), "joy": (1221, 682, 1626, 932), "key": (439, 682, 799, 932)}),
    "tarcitani": ("sz-boys-tarcitani", {**row(436, 673, (414, 619), (606, 829), (798, 1039), (1010, 1232), (1199, 1426), (1374, 1663)),
        "body": (598, 4, 798, 400), "joy": (1231, 682, 1640, 932), "key": (430, 682, 792, 932)}),
    # The first sheets, 1536 pixels wide.
    "barao": ("barao", {"calm": (449, 500, 631, 683), "wary": (632, 500, 785, 683), "rage": (799, 480, 969, 683), "shock": (982, 474, 1149, 683),
        "smug": (1151, 490, 1333, 683), "loss": (1336, 480, 1521, 683), "body": (516, 6, 730, 408), "joy": (648, 798, 852, 994)}),
    "rei": ("rei", {"calm": (446, 470, 637, 666), "wary": (638, 470, 808, 666), "rage": (814, 455, 985, 666), "shock": (990, 450, 1156, 666),
        "smug": (1164, 468, 1336, 666), "loss": (1341, 452, 1520, 666), "body": (482, 8, 700, 386), "joy": (534, 770, 816, 1009)}),
    "madame": ("madame", {"calm": (444, 480, 625, 673), "wary": (623, 466, 798, 673), "rage": (804, 455, 981, 673), "shock": (987, 452, 1163, 673),
        "smug": (1167, 468, 1337, 673), "loss": (1341, 466, 1525, 673), "body": (489, 1, 690, 390), "joy": (1232, 783, 1532, 1014)}),
    "ze": ("ze", {"calm": (338, 580, 530, 739), "wary": (540, 578, 726, 741), "rage": (730, 582, 916, 737), "shock": (324, 768, 514, 974),
        "smug": (522, 776, 728, 969), "loss": (747, 800, 948, 969), "body": (444, 50, 684, 477)}),
}
# On these sheets the faces stand on panels of a flat colour.
RED = (184, 38, 40)
PANELS = {name: dict.fromkeys(FACES, [RED]) for name in ("operario", "cadu")}
PANELS["ze"] = {**dict.fromkeys(FACES, [(150, 34, 42), (195, 74, 64)]), "smug": [(74, 106, 104), (36, 78, 84)], "loss": [(150, 146, 140), (96, 94, 90), (66, 64, 62)]}
# How far from these colours a pixel may be. The panels of Ze have a coarse grain.
LOOSE = {"ze": 42}
# These have a scene of their own on the stage, made by docs/design/pranchas/ampliar.py.
FRAMED = {"ze", "barao", "rei", "madame"}
# Closed gaps where the paper shows through, by a point inside, in pixels of the sheet.
GAPS = {
    "vitor/loss": [(1566, 602)], "juninho/loss": [(1568, 616)], "lucas/loss": [(1568, 618)], "baiano/loss": [(1570, 608)],
    "suzu/loss": [(1570, 609)], "matheus/loss": [(1564, 609)], "chines/loss": [(1574, 613)], "stone/loss": [(1564, 619)], "tarcitani/loss": [(1568, 613)],
    "vitor/body": [(703, 268), (689, 340)], "juninho/body": [(676, 149), (689, 330)], "lucas/body": [(691, 331), (676, 145)],
    "baiano/body": [(674, 143), (704, 266), (692, 341)], "suzu/body": [(705, 264), (691, 340)], "matheus/body": [(688, 343)],
    "chines/body": [(698, 263), (688, 337)], "stone/body": [(682, 328)], "tarcitani/body": [(676, 348)],
    "juninho/joy": [(1444, 881)], "lucas/joy": [(1522, 870)], "suzu/joy": [(1074, 847)], "chines/joy": [(922, 853), (1094, 874), (931, 789)],
    "chines/key": [(614, 822)], "tarcitani/key": [(577, 834)],
    "barao/body": [(633, 378)], "rei/body": [(562, 169), (590, 332)], "rei/joy": [(622, 990)],
    "madame/body": [(572, 347), (606, 378), (653, 244), (546, 136), (574, 148)], "ze/calm": [(378, 616), (374, 732)], "ze/rage": [(762, 718)], "ze/body": [(553, 434), (528, 223)],
    "biel/loss": [(1576, 584)], "biel/body": [(727, 153), (686, 288), (681, 329)], "biel/joy": [(1515, 844), (1481, 713)],
    "lurdes/body": [(666, 311), (628, 327)],
    "cleiton/body": [(667, 289), (659, 324), (656, 359)], "cleiton/joy": [(1129, 886)],
    "doidinho/body": [(655, 329), (650, 361), (749, 369)],
    "doidinho/loss": [(1587, 617)], "doidinho/smug": [(1370, 607)], "gilvao/loss": [(1592, 558)],
    "doidinho/joy": [(1313, 742), (1292, 752), (1141, 874)],
    "gilvao/body": [(681, 264), (674, 313)],
    "ro/body": [(654, 162), (643, 379), (715, 379)], "ro/joy": [(1368, 924)],
    "tonho/body": [(674, 302), (666, 341)], "tonho/joy": [(877, 845), (896, 861)],
    "operario/body": [(496, 233), (495, 254), (586, 232), (588, 251)],
    "operario/joy": [(576, 707)],
    "cadu/body": [(393, 324)], "cadu/joy": [(916, 632)], "cadu/loss": [(1274, 472), (1211, 379)], "cadu/wary": [(1215, 67)],
}
# Here the ink of a light sleeve or of white hair has a break, so the outside passes only through wide gaps.
BROKEN = {"rei/body": 3, "madame/body": 3, "barao/joy": 3, "doidinho/body": 3, "lurdes/body": 3, "lurdes/joy": 3, "lurdes/wary": 3}
# Outlines, in pixels of the sheet. KEEP is of the person though it has the colour of the paper; DROP is not.
KEEP = {
    "lucas/key": ["678,908 750,908 750,926 678,926"],
    "chines/wary": ["626,665 632,658 650,647 665,645 690,652 712,671 630,671"], "chines/rage": ["827,654 845,648 870,650 890,660 903,671 837,671"],
    "chines/shock": ["1029,654 1045,648 1065,650 1090,671 1038.5,671"], "chines/smug": ["1220.5,658 1235,650 1255,652 1277,671 1231,671"],
    "chines/loss": ["1397,654.5 1415,638 1440,640 1470,671 1412,671"],
    "madame/body": ["596,44 604,41 619,40 615,47 611,48 604,44"],
    "rei/calm": ["446,634 470,615 482,618 482,668 448,668", "601,666 607,650 613,648 622,654 627,661 625,666"],
    "rei/wary": ["640,621 655,616 672,620 672,664 641,666", "772,666 791,627 804,631 804,666"],
    "rei/rage": ["813,610 822,604 852,628 852,668 818,668 817,628", "954,650 964,640 981,652 982,666 950,666"],
    "rei/shock": ["991,629 1008,616 1022,620 1022,666 992,668", "1136,645 1140,637 1150,642 1153,650 1153,668 1126,668"],
    "rei/smug": ["1165,611 1175,601 1190,612 1205,650 1205,668 1167,668", "1302,610 1316,614 1322,624 1328,622 1333,630 1333,668 1288,668"],
    "rei/loss": ["1339,600 1345,598 1365,612 1385,640 1385,668 1344,668 1344,612", "1500,617 1516,627 1517,655 1510,645"],
    "rei/body": ["530,87 541,80.5 548,73.5 556,73 570,77 590,87 600,92 610,98 620,99.5 626,108 612,110 600,104 575,92 550,88 530,92", "622,80 630,83 641,88 640,92 628,106 620,100 621,88"],
    "biel/rage": ["886,637 889,628 896,615 905,607 912,608 922,616 930,630 935,640 886,640"],
    "gilvao/rage": ["892,579 903,585 911,595 918,609 919,614 932,614 930,602 922,586 912,572 900,572 893,577"],
    "doidinho/loss": ["1493,505 1498,509 1505,513 1506,506 1511,506 1512,498 1515,495 1526,502 1525,490 1528,484 1532,481 1536,483 1539,490 1546,493 "
        "1555,495 1571,499 1566,491 1564,487 1578,496 1585,501 1590,508 1592,520 1588,530 1580,533 1574,529 1550,522 1549,536 1540,545 1520,545 "
        "1500,540 1490,533 1485,526 1497,530 1510,526 1494,520"],
}
DROP = {
    # Shoulders of the neighbours.
    "baiano/wary": ["817.5,657 822,646 826,646 826,664 820,664 820,660"],
    "baiano/rage": ["814,652 819,658.5 818,664 814,664", "1010.5,659 1016,650 1028,636 1028,664 1013,664 1013,661.5"],
    "baiano/shock": ["1005,652 1012.5,660 1011.5,664 1005,664", "1200.5,658.5 1204,650 1212,640 1213,640 1213,664 1203,664 1202.5,661"],
    "baiano/smug": ["1195,650 1202.3,660 1201.5,664 1195,664", "1383,658 1386,650 1392,638 1430,610 1430,664 1385,664 1385,661"],
    "baiano/loss": ["1379,652 1385,660 1384.3,664 1379,664"],
    "suzu/smug": ["1186,636 1190.8,636 1191,640 1204.5,666 1186,666"], "suzu/loss": ["1383,642 1389.5,645.5 1404.5,666 1383,666"],
    "vitor/key": ["490,927.8 591,927.8 591,936 490,936", "608.4,927.8 800,927.8 800,936 608.4,936"],
    "baiano/key": ["590,680 800,680 800,690 590,690"],
    "lucas/key": ["480,926.3 579.8,926.3 579.8,934 480,934", "593.6,926.3 800,926.3 800,934 593.6,934"],
    "tarcitani/calm": ["410,610 425.6,610 425.6,651.5 437.5,674 410,674"],
    "madame/joy": ["1232,783 1296,783 1296,788 1232,792"],
    "ze/calm": ["372,604 388,606.3 381.5,616 375.5,626 371,634.5 366,634"], "ze/shock": ["489,831 508,839 507,841 497,840.2 492,837"],
    "operario/loss": ["1274,461 1269.5,468 1268.5,470.7 1276,473.5 1281.3,478 1276.5,471 1274.6,466"],
    "tonho/body": ["822,150 840,150 840,285 822,285"],
    "lurdes/joy": ["1612,812 1664,812 1664,870 1620.5,870 1628,842 1610,833"],
}
# The lens past the cheek shows the red panel through it. In the game it shows whatever is behind.
GLASS = {
    "cadu/calm": "1118.2,98 1122,102 1124.6,109 1122.5,117 1118.7,121", "cadu/wary": "1285,104 1289,108 1291.2,112.5 1289.5,120 1285,125",
    "cadu/rage": "1118.5,256 1123,260 1125.5,266 1123,274 1118,279", "cadu/shock": "1284.5,265.5 1289,269 1291.5,276 1289,282 1283.5,286",
    "cadu/smug": "1116,414 1120,418 1121.5,424 1119,431 1115,435",
}
# Who comes along on the stage: a point inside.
COMPANY = {"doidinho": (765, 330)}
# In these, loose locks close small rings around paper. Every light area this near the outside is a gap too, down to
# this line of the sheet: under it are light clothes.
LOCKS = {"vitor": 588, "juninho": 600, "lucas": 600, "baiano": 602, "suzu": 575, "matheus": 588, "chines": 578, "stone": 588, "tarcitani": 584}
LOCKS_BODY = {"stone": 48, "chines": 50}
LOCKS_ACTION = {
    "vitor/joy": 790, "juninho/joy": 780, "lucas/joy": 780, "baiano/joy": 838, "suzu/joy": 762, "matheus/joy": 770, "chines/joy": 688,
    "stone/joy": 760, "tarcitani/joy": 780, "vitor/key": 800, "juninho/key": 785, "lucas/key": 785, "baiano/key": 845, "suzu/key": 790,
    "matheus/key": 780, "chines/key": 800, "stone/key": 780, "tarcitani/key": 800,
}
REACH = 22
# Lenses, teeth and jewels that would pass for that, as boxes of the sheet.
SOLID = {
    "vitor/calm": [(612, 516, 640, 554)], "vitor/wary": [(796, 504, 826, 547)], "vitor/rage": [(998, 520, 1028, 554)],
    "vitor/shock": [(1184, 506, 1213, 547)], "vitor/smug": [(1382, 528, 1413, 570)], "vitor/body": [(728, 30, 760, 50), (716, 47, 742, 58)],
    "vitor/joy": [(1436, 735, 1462, 772)], "vitor/key": [(716, 745, 742, 782)],
    "juninho/calm": [(612, 512, 636, 550)], "juninho/wary": [(804, 510, 828, 548)], "juninho/rage": [(1001, 520, 1026, 554)],
    "juninho/shock": [(1192, 512, 1218, 547)], "juninho/smug": [(1388, 542, 1416, 574)], "juninho/body": [(728, 30, 760, 52)],
    "juninho/joy": [(1432, 740, 1456, 780)], "juninho/key": [(714, 742, 736, 778)],
    "lucas/calm": [(604, 508, 632, 548)], "lucas/wary": [(800, 504, 828, 545)], "lucas/rage": [(1002, 524, 1028, 555)],
    "lucas/shock": [(1186, 508, 1215, 544)], "lucas/smug": [(1388, 536, 1419, 570)], "lucas/body": [(724, 25, 760, 48)],
    "lucas/joy": [(1434, 744, 1462, 778)], "lucas/key": [(716, 744, 740, 776)],
    "baiano/calm": [(590, 512, 610, 547)], "baiano/wary": [(790, 506, 806, 542)], "baiano/rage": [(984, 528, 1007, 556)],
    "baiano/shock": [(1170, 502, 1191, 536)], "baiano/smug": [(1378, 526, 1402, 560)], "baiano/loss": [(1548, 572, 1578, 598)], "baiano/body": [(724, 26, 745, 46)],
    "baiano/joy": [(1012, 748, 1029, 776)], "baiano/key": [(714, 756, 734, 782), (586, 800, 605.5, 856)],
    "suzu/calm": [(590, 508, 610, 542), (596, 560, 612, 576)], "suzu/wary": [(786, 499, 807, 536), (790, 556, 812, 580)],
    "suzu/rage": [(984, 536, 1007, 568), (896, 566, 908, 584)], "suzu/shock": [(1172, 500, 1196, 530), (1178, 548, 1198, 568)],
    "suzu/smug": [(1384, 518, 1404, 556), (1372, 562, 1392, 590)], "suzu/body": [(722, 24, 745, 44)], "suzu/joy": [(1022, 744, 1048, 775), (1120, 700, 1220, 830)],
    "suzu/key": [(706, 732, 726, 762)],
    "matheus/calm": [(588, 508, 614, 546)], "matheus/wary": [(782, 504, 806, 544)], "matheus/rage": [(984, 534, 1008, 575)],
    "matheus/shock": [(1174, 500, 1198, 538)], "matheus/smug": [(1384, 526, 1415, 562)], "matheus/body": [(722, 24, 750, 46)],
    "matheus/joy": [(1012, 768, 1036, 800)], "matheus/key": [(706, 734, 728, 768)],
    "stone/key": [(440, 730, 590, 850)], "suzu/loss": [(1466, 560, 1484, 588)],
    "tarcitani/calm": [(476, 516, 520, 604)], "tarcitani/wary": [(772, 502, 796, 540)], "tarcitani/shock": [(1172, 492, 1198, 530)],
    "tarcitani/smug": [(1376, 522, 1404, 560)], "tarcitani/rage": [(990, 536, 1000, 570), (862, 556, 900, 600)], "tarcitani/loss": [(1468, 552, 1500, 600)], "tarcitani/body": [(715, 24, 745, 46)],
    "tarcitani/joy": [(1334, 744, 1372, 790)], "tarcitani/key": [(698, 728, 724, 770), (440, 735, 584, 802)],
}
# The heading of each row and its line touch these heads.
HEADINGS = {"calm": "400,430 713,430 707,449.7 400,449.7", "key": "430,680 607.5,680 592,725 430,725"}
# Pieces of a picture that float beside the person: a point inside each one.
FLOATING = {"matheus/joy": [(1097, 824), (1131, 792)]}
# The picture of the stage, twice the size of client/scripts/casting/cast_stage.gd, and where the feet stand.
STAGE, FEET, TALLEST = (1600, 1512), (756, 1432), 1330


def grown(mask, by):
    image = Image.fromarray((mask * 255).astype(np.uint8))
    while by > 0:
        step = min(by, 3)
        image = image.filter(ImageFilter.MaxFilter(step * 2 + 1))
        by -= step
    return np.asarray(image) > 127


def labelled(mask, diagonal=False):
    """Numbers every piece of the mask that holds together. Works by stretches of each line."""
    high, wide = mask.shape
    edge = np.diff(np.pad(mask, ((0, 0), (1, 1))).astype(np.int8), axis=1)
    starts, ends = np.argwhere(edge == 1), np.argwhere(edge == -1)
    parent = list(range(len(starts)))

    def root(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    first = np.searchsorted(starts[:, 0], np.arange(high + 1))
    reach = 1 if diagonal else 0
    left, right = starts[:, 1].tolist(), ends[:, 1].tolist()
    for y in range(1, high):
        a, b = int(first[y - 1]), int(first[y])
        while a < first[y] and b < first[y + 1]:
            if left[a] < right[b] + reach and left[b] < right[a] + reach:
                parent[root(b)] = root(a)
            if right[a] < right[b]:
                a += 1
            else:
                b += 1
    names = {}
    label = np.zeros((high, wide), np.int32)
    for n, (y, x) in enumerate(starts.tolist()):
        label[y, x : right[n]] = names.setdefault(root(n), len(names) + 1)
    return label, np.bincount(label.ravel(), minlength=len(names) + 1)


def reached(start, open_):
    label, _ = labelled(open_)
    found = np.unique(label[start & open_])
    return np.isin(label, found[found > 0])


def share_of(color, back):
    """How much of `back` shows in each pixel, and how far the pixel is from being only back and ink."""
    share = color @ back / (back @ back)
    return share, np.sqrt(((color - share[..., None] * back) ** 2).sum(-1))


def run(mask, size, axis):
    """Keeps what lasts at least `size` pixels along the axis."""
    total = np.cumsum(np.insert(mask.astype(np.int32), 0, 0, axis), axis)
    reach = mask.shape[axis] - size + 1
    full = np.take(total, range(size, size + reach), axis) - np.take(total, range(reach), axis) == size
    marks = np.zeros([n + (1 if k == axis else 0) for k, n in enumerate(mask.shape)], np.int32)
    first = [slice(None), slice(None)]
    last = [slice(None), slice(None)]
    first[axis], last[axis] = slice(0, reach), slice(size, size + reach)
    marks[tuple(first)] += full
    marks[tuple(last)] -= full
    kept = np.cumsum(marks, axis) > 0
    return np.take(kept, range(mask.shape[axis]), axis)


def ruled(open_):
    """The thin level lines that the sheet draws behind who is standing."""
    solid = ~open_
    return run(solid & ~run(solid, 11, 0), 36, 1)


def outline(points, box, shape):
    image = Image.new("L", (shape[1], shape[0]))
    ImageDraw.Draw(image).polygon([((float(x) - box[0]) * Z, (float(y) - box[1]) * Z) for x, y in (p.split(",") for p in points.split())], 255)
    return np.asarray(image) > 127


def cut(sheet, box, name, pose, company=None):
    color = np.asarray(sheet.crop([v * Z for v in box])).astype(float)
    high, wide, _ = color.shape
    paper = np.median(np.asarray(sheet.crop((900 * Z, 430 * Z, 930 * Z, 436 * Z))).reshape(-1, 3), 0)
    backs = [np.array([252.0, 230.0, 193.0]) if paper.min() < 150 else paper]
    panels = PANELS.get(name, {}).get(pose, [])
    if panels:
        backs += [np.array(panel, float) for panel in panels]
    elif pose == "body" and name not in FRAMED:
        # The red heading of the sheet, right above the head.
        backs.append(np.array([150.0, 8.0, 24.0]))
    open_ = np.zeros((high, wide), bool)
    shares = []
    for n, back in enumerate(backs):
        share, far = share_of(color, back)
        shares.append((share, far))
        # Beside the ink the paper gets lighter, never darker.
        found = (share > ((0.5 if name in LOOSE else 0.55) if n else 0.74)) & (share < 1.25) & (far < (LOOSE.get(name, 30) if n else np.where(share > 0.92, 32, 17)))
        if n and pose == "body":
            found[24 * Z :] = False
        open_ |= found
    for points in KEEP.get(f"{name}/{pose}", []):
        open_ &= ~outline(points, box, open_.shape)
    lines = ruled(open_) if pose == "body" else np.zeros_like(open_)
    if name in FRAMED:
        # The ground line is also the sole of the shoes.
        lines[-10 * Z :] = False
    if name in LOCKS:
        # Blue lines of the sheet, level and darker than any cloth.
        blue = grown((color[..., 2] - color[..., 0] > 70) & (color[..., 2] > 105), 2)
        top = 684 * Z - box[1] * Z
        if pose == "body":
            # Beside the person nothing hides the lines, so there they tell their rows and colour.
            side = color[:, -10 * Z :]
            rows = np.flatnonzero((~open_[:, -10 * Z :]).mean(1) > 0.8)
            for y in rows:
                lines[y] |= np.sqrt(((color[y] - np.median(side[y], 0)) ** 2).sum(-1)) < 70
            # The lowest line of the sheet passes at 363. What is level under it are the soles.
            lines[(369 - box[1]) * Z :] = False
        elif pose in ("joy", "key") and top >= 0:
            strip = np.zeros_like(open_)
            strip[top : top + 13 * Z] = True
            lines |= (ruled(open_) | blue) & strip
    # The outside comes in from the borders, but not from where a bust was cut.
    rim = np.zeros_like(open_)
    rim[0], rim[:, 0], rim[:, -1] = True, True, True
    rim[-1] = pose == "body"
    way = open_ | grown(lines, 3 if name in LOCKS else 1)
    if name in LOCKS:
        # A line is thin from top to bottom. The outline that it touches is not.
        way &= open_ | ~run(color.max(-1) < 66, 15, 0)
    tight = BROKEN.get(f"{name}/{pose}", 1)
    out = grown(reached(rim, ~grown(~way, tight) | (rim & way)), tight + 1) & way
    if tight > 1:
        # The narrow corners that were left beside the outside are paper too, when they are small.
        label, sizes = labelled(way & ~out)
        beside = np.unique(label[grown(out, 1)])
        out |= np.isin(label, [n for n in beside if n and sizes[n] < 900])
    open_ = way
    label, sizes = labelled(open_ & ~out)
    gaps = []
    for x, y in GAPS.get(f"{name}/{pose}", []):
        spot = label[int((y - box[1]) * Z), int((x - box[0]) * Z)]
        if spot:
            out |= label == spot
        else:
            print("  no gap at", name, pose, x, y)
    if name in LOCKS:
        if pose in HEADINGS:
            out |= outline(HEADINGS[pose], box, open_.shape)
        foot = LOCKS_BODY.get(name, 58) if pose == "body" else LOCKS_ACTION.get(f"{name}/{pose}", LOCKS[name])
        near = grown(out, REACH)
        solid = np.zeros_like(near)
        near[(foot - box[1]) * Z :] = False
        for left, over, right, under in SOLID.get(f"{name}/{pose}", []):
            near[max(over - box[1], 0) * Z : (under - box[1]) * Z, int(max(left - box[0], 0) * Z) : int((right - box[0]) * Z)] = False
            solid[max(over - box[1], 0) * Z : (under - box[1]) * Z, int(max(left - box[0], 0) * Z) : int((right - box[0]) * Z)] = True
        # Between two strokes the enlarger makes the paper whiter than it is.
        share, far = shares[0]
        light = (share > 0.7) & (share < 1.3) & (far < 75) & (color[..., 1] > color[..., 0] * 0.81) & (color[..., 2] > color[..., 0] * 0.52) & ~out
        rings, spans = labelled(light)
        for n in np.unique(rings[near]):
            if n and 24 <= spans[n] < 9000 and np.median(share[rings == n]) > 0.82 and solid[rings == n].mean() < 0.5:
                out |= rings == n
    dropped = np.zeros_like(out)
    for points in DROP.get(f"{name}/{pose}", []):
        dropped |= outline(points, box, open_.shape)
    out |= dropped
    for n in np.argsort(-sizes[1:])[:40] + 1:
        if sizes[n] > 160:
            where = np.argwhere(label == n)
            middle = where[np.abs(where - where.mean(0)).sum(1).argmin()]
            gaps.append((middle, sizes[n], out[tuple(middle)]))
    # Beside the outside, what is only back mixed with ink gives the back away.
    alpha = (~out).astype(float)
    near = grown(out, 5) & ~out
    fixed = color.copy()
    for n, (share, far) in enumerate(shares):
        beside = near & (far < 26) & (share > 0.1)
        if name in LOCKS:
            # Glass, teeth and light cloth keep their own edge.
            beside &= ~open_ & ~grown(dropped, 6)
        beside &= far <= np.min([other for _, other in shares], 0)
        left = np.clip((share - 0.1) / 0.72, 0, 1)
        alpha[beside] = 1.0 - left[beside]
        ink = (color - share[..., None] * backs[n]) / np.maximum(1.0 - share, 0.25)[..., None]
        fixed[beside] = np.clip(ink, 0, 60)[beside]
    if name in LOCKS:
        # Crumbs of paper that stayed where a line of the sheet met the outline.
        share, far = shares[0]
        crumbs, spans = labelled((alpha > 0.1) & (share > 0.45) & (far < 75) & (color[..., 2] > color[..., 0] * 0.6), True)
        for n in np.unique(crumbs[grown(out, 1)]):
            if n and spans[n] < 220:
                alpha[crumbs == n] = 0.0
    # Only the person stays: neighbours and strokes of the air are other pieces.
    label, sizes = labelled(alpha > 0.4, True)
    main = label == int(np.argmax(sizes[1:]) + 1)
    if company:
        main |= label == label[int((company[1] - box[1]) * Z), int((company[0] - box[0]) * Z)]
    for x, y in FLOATING.get(f"{name}/{pose}", []):
        main |= label == label[int((y - box[1]) * Z), int((x - box[0]) * Z)]
    alpha *= grown(main, 2)
    alpha[grown(~main, 1) & main] = np.minimum(alpha, np.asarray(Image.fromarray((alpha * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))) / 255.0)[grown(~main, 1) & main]
    if name in LOCKS and pose in FACES:
        # Where the next portrait cuts a sleeve there is no ink. The same stroke of the drawing closes it.
        cloth = np.zeros_like(main)
        cloth[int(alpha.shape[0] * 0.78) :] = True
        bare = grown(alpha < 0.5, 9) & (alpha > 0) & cloth & (color.max(-1) > 48)
        fixed[bare] = 10.0
    if f"{name}/{pose}" in GLASS:
        lens = outline(GLASS[f"{name}/{pose}"], box, open_.shape)
        ink = np.clip((130.0 - color.max(-1)) / 90.0, 0, 1)
        whole = ink + (1.0 - ink) * 0.3
        alpha[lens] = whole[lens]
        fixed[lens] = (((1.0 - ink) * 0.3 / whole)[..., None] * 250.0 + (ink / whole)[..., None] * 15.0)[lens]
    picture = np.dstack([fixed, alpha * 255]).round().clip(0, 255).astype(np.uint8)
    y, x = np.nonzero(alpha > 0.1)
    # The foot stays where the drawing was cut, so nobody floats.
    trim = (x.min(), y.min(), x.max() + 1, y.max() + 1)
    return Image.fromarray(picture).crop(trim), trim, gaps


def on_stage(picture):
    """Standing at the point where everybody stands on the stage."""
    zoom = min(TALLEST / picture.height, 1.0)
    if zoom < 1.0:
        picture = picture.resize((round(picture.width * zoom), round(picture.height * zoom)), Image.LANCZOS)
    shoes = np.nonzero(np.asarray(picture)[int(picture.height * 0.9) :, :, 3].max(0) > 200)[0]
    result = Image.new("RGBA", STAGE)
    result.paste(picture, (FEET[0] - int(shoes.min() + shoes.max()) // 2, FEET[1] - picture.height))
    return result


def view(picture, trim, gaps, box, label):
    ground = Image.new("RGBA", picture.size, (225, 70, 205, 255))
    ground.alpha_composite(picture)
    pen = ImageDraw.Draw(ground)
    for (y, x), size, open_ in gaps:
        at = (x - trim[0], y - trim[1])
        text = f"{box[0] + x // Z},{box[1] + y // Z}"
        pen.text(at, text, fill=(0, 190, 0) if open_ else (0, 60, 255), anchor="mm", font_size=17, stroke_width=2, stroke_fill="white")
    pen.text((4, 4), label, fill="white", font_size=26, stroke_width=3, stroke_fill="black")
    return ground.convert("RGB")


def save(picture, path, **how):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    picture.save(path, **how)


def main():
    words = sys.argv[1:]
    see = words[words.index("--ver") + 1] if "--ver" in words else ""
    words = words[: words.index("--ver")] if see else words
    source, art = words[0], words[1]
    for name in words[2:] or SHEETS:
        file, boxes = SHEETS[name]
        sheet = Image.open(os.path.join(source, file + ".png")).convert("RGB")
        views = []
        for pose, box in boxes.items():
            picture, trim, gaps = cut(sheet, box, name, pose)
            half = picture.resize((picture.width // 2, picture.height // 2), Image.LANCZOS)
            if see:
                views.append(view(picture, trim, gaps, box, pose))
            if art != "-":
                if pose in ("joy", "key"):
                    save(picture, os.path.join(art, "cast", name, pose + ".webp"), quality=94, method=6)
                    continue
                if pose == "body" and name not in FRAMED:
                    group = cut(sheet, box, name, pose, COMPANY[name])[0] if name in COMPANY else picture
                    save(on_stage(group), os.path.join(art, "stage", name, "hero.webp"), quality=94, method=6)
                save(picture, os.path.join(art, "fichas_hd", name, pose + ".png"), optimize=True)
                save(half, os.path.join(art, "fichas", name, pose + ".png"), optimize=True)
        if see:
            for part, group in enumerate((views[:3], views[3:6], views[6:])):
                folha = Image.new("RGB", (sum(v.width for v in group) + 20, max(v.height for v in group)))
                x = 0
                for v in group:
                    folha.paste(v, (x, 0))
                    x += v.width + 10
                folha.save(os.path.join(see, f"{name}-{part}.png"))


if __name__ == "__main__":
    main()
