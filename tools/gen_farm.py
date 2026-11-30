"""Малює все для городу: ґрунт, 6 культур x 4 стадії, бур'ян, колорадського жука, іконки,
паркан, бочку, опудало, вивіску, інструменти і Бабу Галю.
Запуск: python3 tools/gen_farm.py   (pillow, numpy). Використовує помічники з gen_world.py."""
import math, os, random, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_world import (C, canvas, save, rect, px, ramp_pick, sphere, ellipse, polygon, line,
                       outline, shadow, LEAF, WOOD, STONE, OUTLINE)

# порядок культур — такий самий, як у scripts/game.gd (CROPS)
CROPS = ["radish", "cucumber", "zucchini", "tomato", "potato", "watermelon"]
SOIL = [C(70, 46, 30), C(96, 64, 40), C(122, 84, 54), C(146, 106, 70)]
WET = [C(46, 32, 26), C(62, 44, 34), C(80, 58, 44), C(98, 74, 58)]
YELLOW_LEAF = [C(84, 82, 30), C(120, 116, 44), C(160, 150, 60), C(196, 184, 90)]
CW, CH = 32, 44  # кадр рослини


# ---------------------------------------------------------------- ґрунт
def soil_tiles():
    rng = random.Random(1)
    sheet = canvas(96, 32)
    # 0 — утоптана земля (ще не скопано)
    for y in range(32):
        for x in range(32):
            sheet[y, x] = ramp_pick([C(132, 104, 72), C(150, 120, 84), C(166, 136, 98)], 0.5 + rng.uniform(-0.3, 0.3), x, y)
    for _ in range(5):  # тріщини
        x, y = rng.randrange(4, 28), rng.randrange(4, 28)
        line(sheet, x, y, x + rng.randint(-4, 4), y + rng.randint(2, 5), C(110, 84, 58))
    # 1 — скопана суха, 2 — скопана мокра (борозни)
    for k, ramp in ((1, SOIL), (2, WET)):
        ox = k * 32
        for y in range(32):
            for x in range(32):
                ly = (y - 2) % 7
                v = [0.15, 0.45, 0.8, 0.9, 0.7, 0.5, 0.3][ly] + rng.uniform(-0.08, 0.08)
                sheet[y, ox + x] = ramp_pick(ramp, v, x, y)
        for _ in range(10):
            x, y = rng.randrange(32), rng.randrange(32)
            sheet[y, ox + x] = ramp[3]
        # край грядки
        rect(sheet, ox, 0, 32, 1, ramp[0]); rect(sheet, ox, 31, 32, 1, ramp[0])
        rect(sheet, ox, 0, 1, 32, ramp[0]); rect(sheet, ox + 31, 0, 1, 32, ramp[0])
        if k == 2:
            for _ in range(6):  # відблиски води
                x, y = rng.randrange(3, 28), rng.randrange(3, 28)
                rect(sheet, ox + x, y, 2, 1, C(120, 150, 170))
    save(sheet, "soil.png")


# ---------------------------------------------------------------- рослини
def leaf(c, x, y, r, rng, ramp=LEAF, ry=None):
    sphere(c, x, y, r, ramp, edge=ramp[0], rng=rng, noise=0.1, ry=ry)


def stem(c, x0, y0, x1, y1):
    line(c, x0, y0, x1, y1, LEAF[1])
    line(c, x0 + 1, y0, x1 + 1, y1, LEAF[2])


def seedling(c, rng, h=6):
    stem(c, 16, 40, 16, 40 - h)
    leaf(c, 13, 40 - h, 3, rng, ry=2)
    leaf(c, 19, 40 - h, 3, rng, ry=2)


def small_plant(c, rng, spread=5):
    stem(c, 16, 40, 16, 31)
    for (dx, dy, r) in [(-spread, -8, 4), (spread, -8, 4), (0, -12, 4), (-2, -4, 3), (3, -4, 3)]:
        leaf(c, 16 + dx, 40 + dy, r, rng)


def stake(c, h):
    rect(c, 23, 40 - h, 2, h, WOOD[2]); rect(c, 23, 40 - h, 1, h, WOOD[3])


def flowers(c, rng, pts, col=C(250, 214, 60), center=C(220, 140, 40)):
    for (x, y) in pts:
        for dx, dy in [(0, -1), (-1, 0), (1, 0), (0, 1)]:
            px(c, x + dx, y + dy, col)
        px(c, x, y, center)


def draw_crop(name, stage):
    rng = random.Random(hash((name, stage)) % 1000)
    c = canvas(CW, CH)
    if stage == 0:
        seedling(c, rng, 4 if name in ("radish", "watermelon") else 6)
    elif name == "radish":
        for (dx, dy, r) in [(-6, -5, 4), (6, -5, 4), (0, -9, 4), (-3, -3, 3), (4, -3, 3)][: 3 + stage]:
            leaf(c, 16 + dx, 40 + dy, r + stage * 0.6, rng)
        if stage == 3:
            for bx in (10, 17, 23):
                ellipse(c, bx, 39, 3.5, 3, C(210, 40, 70)); px(c, bx - 1, 38, C(250, 120, 140))
                px(c, bx, 42, C(240, 236, 230))
    elif name == "cucumber":
        stake(c, 14 + stage * 7)
        line(c, 16, 40, 22, 40 - 12 * stage, LEAF[1])
        for k in range(2 + stage * 2):
            leaf(c, 18 + (k % 2) * 6 - 3, 38 - k * 5, 4.5, rng)
        if stage >= 2:
            flowers(c, rng, [(13, 26), (26, 20), (14, 16)][: stage])
        if stage == 3:
            for (cx, cy) in [(11, 30), (24, 25), (17, 35)]:
                ellipse(c, cx, cy, 2.6, 6, OUTLINE)
                ellipse(c, cx, cy, 1.8, 5.2, C(26, 84, 36))
                rect(c, cx - 1, cy - 4, 1, 7, C(90, 160, 80))
                for k in (-3, 0, 3):
                    px(c, cx + 1, cy + k, C(200, 236, 170))  # пухирці
    elif name == "zucchini":
        for (dx, dy, r) in [(-8, -6, 6), (8, -6, 6), (0, -11, 7), (-4, -2, 5), (5, -2, 5)][: 2 + stage]:
            k = 0.6 + min(stage, 2) * 0.2
            leaf(c, 16 + dx, 40 + dy - (5 if stage == 3 else 0), r * k, rng, ry=r * (0.5 + min(stage, 2) * 0.15))
        if stage >= 2:
            flowers(c, rng, [(9, 32), (24, 30)], C(250, 190, 40), C(230, 120, 30))
        if stage == 3:
            for (cx, cy, ang) in [(9, 38, 0.25), (23, 40, -0.2)]:
                for t in range(-7, 8):
                    x = cx + t * math.cos(ang); y = cy + t * math.sin(ang)
                    ellipse(c, x, y, 3.4, 3.2, OUTLINE)
                for t in range(-7, 8):
                    x = cx + t * math.cos(ang); y = cy + t * math.sin(ang)
                    ellipse(c, x, y, 2.5, 2.3, C(34, 72, 34))
                for t in range(-6, 7, 2):  # «Цукеша» — у світлу цятку
                    px(c, int(cx + t * math.cos(ang)), int(cy - 1 + t * math.sin(ang)), C(190, 226, 150))
    elif name == "tomato":
        stake(c, 12 + stage * 8)
        stem(c, 16, 40, 18, 40 - 9 * stage)
        for k in range(2 + stage * 2):
            leaf(c, 16 + (5 if k % 2 else -5), 37 - k * 4, 4, rng)
        if stage >= 2:
            flowers(c, rng, [(12, 22), (21, 26)])
        if stage == 3:
            for (cx, cy, r) in [(11, 30, 4.5), (21, 24, 5), (16, 35, 4)]:  # «Пузата хата» — пузаті рожеві
                sphere(c, cx, cy, r, [C(150, 30, 40), C(200, 50, 60), C(230, 90, 100), C(250, 160, 160)], ry=r * 1.1)
                px(c, int(cx), int(cy - r), LEAF[2])
    elif name == "potato":
        ramp = YELLOW_LEAF if stage == 3 else LEAF
        for (dx, dy, r) in [(-6, -6, 5), (6, -6, 5), (0, -12, 6), (-3, -16, 4), (4, -15, 4)][: 2 + stage]:
            leaf(c, 16 + dx, 40 + dy, r, rng, ramp)
        if stage == 2:
            flowers(c, rng, [(12, 24), (20, 23), (16, 20)], C(236, 230, 245), C(240, 200, 60))
        if stage == 3:
            for (cx, cy) in [(8, 40), (16, 42), (24, 40)]:
                sphere(c, cx, cy, 3.5, [C(150, 110, 70), C(190, 150, 100), C(220, 186, 136)], ry=2.8)
                px(c, cx, cy, C(120, 86, 56))
    elif name == "watermelon":
        for k in range(1 + stage * 2):
            x = 6 + k * 4
            leaf(c, x, 37 - (k % 2) * 3, 3.5, rng)
        line(c, 4, 39, 28, 37, LEAF[1])
        if stage >= 2:
            flowers(c, rng, [(10, 33), (22, 31)])
        if stage == 3:
            sphere(c, 17, 36, 9, [C(30, 80, 40), C(50, 110, 50), C(80, 150, 70), C(140, 200, 110)], ry=6.5)
            for k in range(-2, 3):
                line(c, 17 + k * 3, 30, 17 + k * 3 + (1 if k > 0 else -1 if k < 0 else 0), 42, C(28, 64, 34))
    outline(c)
    return c


def crops():
    sheet = canvas(CW * 4, CH * len(CROPS))
    for r, name in enumerate(CROPS):
        for s in range(4):
            sheet[r * CH:(r + 1) * CH, s * CW:(s + 1) * CW] = draw_crop(name, s)
    save(sheet, "crops.png")


def overlays():
    rng = random.Random(9)
    # бур'ян
    w = canvas(CW, CH)
    for (x, h) in [(4, 9), (7, 6), (26, 10), (29, 7), (10, 5)]:
        line(w, x, 42, x - 1, 42 - h, C(70, 120, 40)); line(w, x + 1, 42, x + 2, 42 - h + 2, C(100, 150, 50))
    leaf(w, 27, 34, 3, rng, ry=2)
    flowers(w, rng, [(6, 33), (27, 31)], C(250, 220, 40), C(220, 170, 20))  # кульбабки
    outline(w)
    save(w, "weeds.png")
    # колорадський жук
    b = canvas(CW, CH)
    for (x, y) in [(10, 24), (20, 30), (15, 18)]:
        ellipse(b, x, y, 2.6, 2.1, C(236, 196, 70))
        for k in (-1, 1):
            px(b, x + k, y - 1, C(30, 24, 20)); px(b, x + k, y + 1, C(30, 24, 20))
        px(b, x, y - 2, C(200, 90, 40))
    outline(b)
    save(b, "pest.png")


def icon(draw):
    c = canvas(16, 16)
    draw(c)
    outline(c)
    return c


def produce_icons():
    def radish(c):
        ellipse(c, 8, 10, 4.5, 4, C(210, 40, 70)); px(c, 6, 8, C(250, 130, 150)); px(c, 8, 14, C(240, 236, 230))
        line(c, 8, 6, 6, 1, LEAF[2]); line(c, 8, 6, 10, 1, LEAF[3])

    def cucumber(c):
        for t in range(-5, 6):
            ellipse(c, 8 + t * 0.5, 8 + t * 0.7, 2.6, 2.4, C(40, 100, 44))
        px(c, 7, 6, C(150, 210, 120)); px(c, 9, 10, C(150, 210, 120))

    def zucchini(c):
        for t in range(-6, 7):
            ellipse(c, 8 + t * 0.7, 8 - t * 0.4, 2.8, 2.6, C(40, 84, 40))
        px(c, 6, 9, C(130, 180, 110)); rect(c, 12, 3, 2, 2, C(110, 150, 70))

    def tomato(c):
        sphere(c, 8, 9, 5.5, [C(150, 30, 40), C(200, 50, 60), C(230, 90, 100), C(250, 160, 160)])
        rect(c, 7, 3, 3, 1, LEAF[2]); px(c, 8, 2, LEAF[3])

    def potato(c):
        sphere(c, 8, 9, 5, [C(150, 110, 70), C(190, 150, 100), C(220, 186, 136)], ry=4)
        px(c, 6, 8, C(120, 86, 56)); px(c, 10, 10, C(120, 86, 56))

    def watermelon(c):
        sphere(c, 8, 8, 6.5, [C(30, 80, 40), C(50, 110, 50), C(80, 150, 70), C(140, 200, 110)], ry=5.5)
        for k in (-1, 0, 1):
            line(c, 8 + k * 3, 3, 8 + k * 3, 13, C(28, 64, 34))

    draws = [radish, cucumber, zucchini, tomato, potato, watermelon]
    sheet = canvas(16 * len(draws), 16)
    for i, d in enumerate(draws):
        sheet[:, i * 16:(i + 1) * 16] = icon(d)
    save(sheet, "produce.png")
    # пакетики насіння: паперовий пакет з малюнком врожаю
    seeds = canvas(16 * len(draws), 16)
    for i, d in enumerate(draws):
        c = canvas(16, 16)
        rect(c, 2, 1, 12, 14, C(236, 226, 196)); rect(c, 2, 1, 12, 2, C(200, 60, 50))
        rect(c, 2, 13, 12, 2, C(214, 200, 164))
        mini = icon(d)
        small = np.zeros_like(c)
        # зменшений малюнок по центру пакета
        for y in range(16):
            for x in range(16):
                if mini[y, x, 3] and x % 2 == 0 and y % 2 == 0:
                    small[4 + y // 2, 4 + x // 2] = mini[y, x]
        m = small[..., 3] > 0
        c[m] = small[m]
        outline(c)
        seeds[:, i * 16:(i + 1) * 16] = c
    save(seeds, "seeds.png")


# ---------------------------------------------------------------- декор городу
def fence():
    c = canvas(32, 28)
    for x in range(1, 32, 6):  # штахети з гострим верхом
        rect(c, x, 4, 4, 22, WOOD[2]); rect(c, x, 4, 1, 22, WOOD[3]); rect(c, x + 3, 4, 1, 22, WOOD[1])
        px(c, x + 1, 2, WOOD[2]); px(c, x + 2, 2, WOOD[2]); rect(c, x, 3, 4, 1, WOOD[2])
    for y in (9, 19):
        rect(c, 0, y, 32, 3, WOOD[1]); rect(c, 0, y, 32, 1, WOOD[3])
    outline(c)
    save(c, "fence.png")
    v = canvas(10, 32)  # бокова частина паркану (вид зверху)
    rect(v, 3, 0, 4, 32, WOOD[1]); rect(v, 3, 0, 1, 32, WOOD[3])
    for y in (2, 18):
        rect(v, 1, y, 8, 8, WOOD[2]); rect(v, 1, y, 8, 1, WOOD[3])
    outline(v)
    save(v, "fence_v.png")


def barrel():
    c = canvas(26, 32)
    for y in range(6, 30):
        bulge = 1 if 10 < y < 26 else 0
        for x in range(4 - bulge, 22 + bulge):
            c[y, x] = ramp_pick(WOOD[1:], 0.8 - (x - 3) * 0.035, x, y)
    for y in (9, 22):
        rect(c, 3, y, 20, 2, C(90, 94, 104)); rect(c, 3, y, 20, 1, C(160, 164, 176))
    ellipse(c, 13, 6, 9, 3, WOOD[0]); ellipse(c, 13, 6, 7.5, 2.2, C(60, 120, 156)); px(c, 10, 5, C(170, 220, 236))
    outline(c)
    shadow(c, 13, 30, 11, 2)
    save(c, "barrel.png")


def scarecrow():
    c = canvas(40, 60)
    rect(c, 19, 14, 3, 44, WOOD[1])
    rect(c, 6, 22, 29, 3, WOOD[1])
    polygon(c, [(11, 22), (30, 22), (32, 40), (9, 40)], C(70, 90, 170))  # синя куртка
    for y in range(24, 40, 3):
        rect(c, 12, y, 17, 1, C(50, 66, 140))
    rect(c, 20, 23, 1, 17, C(240, 240, 240))  # блискавка
    rect(c, 3, 21, 6, 5, C(70, 90, 170)); rect(c, 32, 21, 6, 5, C(70, 90, 170))
    for (x, y) in [(2, 24), (38, 24), (14, 41), (26, 41)]:
        line(c, x, y, x + random.Random(x).randint(-2, 2), y + 3, C(220, 190, 90))  # солома
    sphere(c, 20, 13, 6, [C(170, 140, 90), C(206, 176, 120), C(228, 204, 150)])
    px(c, 18, 12, OUTLINE); px(c, 22, 12, OUTLINE); line(c, 18, 15, 22, 15, OUTLINE)
    rect(c, 12, 6, 17, 2, C(40, 40, 44)); rect(c, 15, 1, 11, 6, C(40, 40, 44)); rect(c, 15, 5, 11, 1, C(200, 50, 50))  # капелюх
    outline(c)
    shadow(c, 20, 58, 8, 2)
    save(c, "scarecrow.png")


def sign():
    c = canvas(40, 34)
    rect(c, 18, 16, 4, 17, WOOD[1])
    rect(c, 2, 3, 36, 15, WOOD[2]); rect(c, 2, 3, 36, 1, WOOD[3]); rect(c, 2, 17, 36, 1, WOOD[0])
    # «ГОРОД» піксельними літерами 3x5
    font = {"Г": ["111", "100", "100", "100", "100"], "О": ["111", "101", "101", "101", "111"],
            "Р": ["111", "101", "111", "100", "100"], "Д": ["011", "011", "011", "111", "101"]}
    x0 = 6
    for ch in "ГОРОД":
        for y, row in enumerate(font[ch]):
            for x, b in enumerate(row):
                if b == "1":
                    px(c, x0 + x * 1, 8 + y, C(250, 240, 210))
        x0 += 6
    outline(c)
    save(c, "garden_sign.png")


def tools():
    h = canvas(10, 32)  # сапа: ручка + металеве лезо зверху
    rect(h, 4, 6, 2, 26, WOOD[2]); rect(h, 4, 6, 1, 26, WOOD[3])
    rect(h, 1, 2, 8, 5, C(150, 154, 164)); rect(h, 1, 2, 8, 1, C(210, 214, 224)); rect(h, 1, 6, 8, 1, C(90, 94, 104))
    outline(h)
    save(h, "hoe.png")
    w = canvas(22, 18)  # лійка
    polygon(w, [(5, 5), (15, 5), (16, 16), (4, 16)], C(70, 150, 80))
    rect(w, 5, 5, 2, 11, C(110, 190, 120))
    polygon(w, [(15, 10), (21, 3), (21, 5), (16, 13)], C(60, 130, 70))
    rect(w, 19, 1, 3, 3, C(90, 94, 104))
    line(w, 6, 4, 10, 1, C(40, 44, 50)); line(w, 10, 1, 14, 4, C(40, 44, 50))
    outline(w)
    save(w, "can.png")
    s = canvas(12, 20)  # обприскувач
    rect(s, 2, 7, 8, 12, C(230, 230, 236)); rect(s, 2, 12, 8, 4, C(220, 60, 50)); rect(s, 3, 8, 1, 10, C(255, 255, 255))
    rect(s, 4, 3, 4, 4, C(60, 60, 70)); rect(s, 8, 3, 3, 1, C(60, 60, 70)); rect(s, 1, 5, 3, 1, C(60, 60, 70))
    outline(s)
    save(s, "spray.png")


def baba_galya():
    """Баба Галя: хустка в горошок, кофта, фартух, калоші."""
    sheet = canvas(64, 52)
    SK = [C(196, 136, 110), C(226, 172, 142), C(244, 196, 166)]
    for fr in range(2):
        c = canvas(32, 52)
        b = 1 if fr else 0
        rect(c, 9, 46, 6, 4, C(40, 60, 110)); rect(c, 17, 46, 6, 4, C(40, 60, 110))  # калоші
        polygon(c, [(8, 30 + b), (24, 30 + b), (26, 47), (6, 47)], C(90, 60, 110))  # спідниця
        for y in range(32, 46, 4):
            rect(c, 8, y, 16, 1, C(110, 76, 130))
        for y in range(17 + b, 32):
            rect(c, 7, y, 18, 1, C(200, 120, 60))  # кофта
        polygon(c, [(10, 22 + b), (22, 22 + b), (23, 44), (9, 44)], C(236, 230, 214))  # фартух
        for (x, y) in [(13, 28), (18, 34), (12, 39), (20, 41)]:
            px(c, x, y, C(220, 80, 90))
        for ax in (3, 25):
            rect(c, ax, 18 + b, 4, 11, C(180, 104, 50)); rect(c, ax, 29 + b, 4, 3, SK[1])
        for y in range(5 + b, 18 + b):
            for x in range(9, 23):
                c[y, x] = ramp_pick(SK, 0.7 - (x - 9) * 0.035, x, y)
        rect(c, 12, 11 + b, 2, 2, C(40, 34, 40)); rect(c, 18, 11 + b, 2, 2, C(40, 34, 40))
        rect(c, 14, 15 + b, 4, 1, C(180, 90, 90))
        px(c, 11, 14 + b, C(230, 140, 140)); px(c, 20, 14 + b, C(230, 140, 140))
        polygon(c, [(7, 9 + b), (16, 1 + b), (25, 9 + b), (24, 12 + b), (8, 12 + b)], C(200, 40, 50))  # хустка
        rect(c, 7, 9 + b, 2, 9, C(200, 40, 50)); rect(c, 23, 9 + b, 2, 9, C(200, 40, 50))
        polygon(c, [(13, 18 + b), (19, 18 + b), (16, 22 + b)], C(200, 40, 50))
        for (x, y) in [(11, 5), (16, 3), (20, 6), (14, 8), (19, 9), (8, 13), (24, 14)]:
            px(c, x, y + b, C(250, 250, 250))
        outline(c)
        shadow(c, 16, 50, 10, 2)
        sheet[:, fr * 32:(fr + 1) * 32] = c
    save(sheet, "baba.png")


if __name__ == "__main__":
    soil_tiles(); crops(); overlays(); produce_icons()
    fence(); barrel(); scarecrow(); sign(); tools(); baba_galya()
    print("ok")
