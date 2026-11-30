"""Графіка поїздки: пікап ззаду (вікно кунга прозоре — гра малює туди вантаж), міна, протитанковий їжак,
троє українських військових і фон сцени подяки.
Запуск: python3 tools/gen_drive.py   (pillow, numpy)"""
import math, os, random, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_world import C, canvas, save, rect, px, sphere, ellipse, polygon, line, outline, shadow, ramp_pick

OLIVE = [C(40, 44, 26), C(60, 66, 38), C(82, 90, 52), C(108, 116, 70), C(140, 148, 96)]
SNOW = [C(206, 220, 238), C(232, 240, 250), C(252, 253, 255)]

# вікно кунга на спрайті пікапа (його гра заповнює вантажем) — те саме в scripts/drive.gd
WIN = (22, 15, 68, 21)


def pickup_rear():
    W, H = 112, 76
    c = canvas(W, H)
    for wx in (8, 88):  # колеса
        rect(c, wx, 54, 16, 18, C(22, 22, 24))
        for y in range(55, 72, 3):
            rect(c, wx + 1, y, 14, 1, C(46, 46, 50))
    polygon(c, [(6, 40), (106, 40), (109, 62), (3, 62)], OLIVE[2])  # задня частина кузова
    for y in range(40, 62):
        for x in range(3, 110):
            if c[y, x, 3] and tuple(c[y, x][:3]) == tuple(OLIVE[2][:3]):
                c[y, x] = ramp_pick(OLIVE[1:4], 0.7 - (y - 40) * 0.02 - abs(x - 56) * 0.004, x, y)
    rect(c, 22, 44, 68, 15, OLIVE[3]); rect(c, 22, 44, 68, 1, OLIVE[4]); rect(c, 22, 58, 68, 1, OLIVE[1])  # борт
    rect(c, 51, 47, 10, 2, C(176, 180, 190))  # ручка борту
    for tx in (6, 94):  # стопи
        rect(c, tx, 42, 12, 12, C(150, 20, 26)); rect(c, tx + 2, 44, 8, 3, C(240, 90, 90)); rect(c, tx + 2, 50, 8, 2, C(240, 200, 200))
    rect(c, 3, 62, 106, 6, C(34, 34, 38)); rect(c, 3, 62, 106, 1, C(70, 70, 76))  # бампер
    rect(c, 44, 63, 24, 4, C(222, 226, 230))  # місце для номера (порожнє)
    # кунг: задня стінка з великим вікном
    polygon(c, [(14, 11), (98, 11), (102, 40), (10, 40)], OLIVE[1])
    x0, y0, w, h = WIN
    rect(c, x0 - 2, y0 - 2, w + 4, h + 4, C(26, 28, 20))  # рамка вікна
    c[y0:y0 + h, x0:x0 + w] = 0  # прозоре вікно — гра малює туди вантаж
    # дах кунга і кабіни, рейлінги, сніг
    polygon(c, [(20, 3), (92, 3), (98, 11), (14, 11)], OLIVE[3])
    line(c, 22, 5, 90, 5, C(176, 180, 190)); line(c, 18, 9, 94, 9, C(176, 180, 190))
    for x in range(20, 93):
        h_ = 2 + (1 if (x * 7) % 5 == 0 else 0)
        for k in range(h_):
            c[3 + k, x] = SNOW[2] if k == 0 else SNOW[1]
    # дзеркала кабіни видніють з боків
    rect(c, 0, 18, 6, 6, OLIVE[2]); rect(c, 106, 18, 6, 6, OLIVE[2])
    outline(c)
    shadow(c, 56, 71, 54, 5, 100)
    save(c, "pickup_rear.png")


def mine():
    c = canvas(30, 16)
    ellipse(c, 15, 9, 13, 6, C(52, 62, 40))          # корпус ТМ
    ellipse(c, 15, 8, 12, 5, C(78, 92, 56))
    ellipse(c, 14, 7, 7, 2.5, C(104, 118, 74))
    rect(c, 13, 3, 5, 4, C(46, 54, 36)); rect(c, 14, 3, 3, 1, C(120, 130, 90))  # підривник
    for x in (4, 25):
        px(c, x, 10, C(30, 34, 24))
    outline(c)
    for (x, y) in [(5, 12), (22, 13), (9, 14), (26, 11)]:  # сніжок довкола
        px(c, x, y, SNOW[1])
    save(c, "mine.png")


def hedgehog():
    c = canvas(26, 22)
    for (a, b) in [((3, 20), (22, 3)), ((3, 3), (22, 20)), ((13, 1), (13, 21))]:
        for d in (-1, 0, 1):
            line(c, a[0] + d, a[1], b[0] + d, b[1], C(70, 64, 60) if d else C(110, 100, 92))
    for (x, y) in [(3, 2), (21, 2), (12, 0)]:
        rect(c, x, y, 3, 2, SNOW[2])
    outline(c)
    save(c, "hedgehog.png")


# ---------------------------------------------------------------- військові
CAMO = [C(70, 80, 52), C(96, 104, 70), C(130, 136, 96), C(52, 58, 40)]
SKIN = [C(196, 136, 110), C(226, 172, 142), C(244, 196, 166)]


def camo_fill(c, pts, rng):
    tmp = canvas(c.shape[1], c.shape[0])
    polygon(tmp, pts, C(255, 0, 255))
    ys, xs = np.nonzero(tmp[..., 3])
    for y, x in zip(ys, xs):
        v = math.sin(x * 0.9 + y * 0.4) + math.sin(x * 0.3 - y * 0.8) + rng.uniform(-0.6, 0.6)
        c[y, x] = CAMO[0] if v > 1.0 else CAMO[2] if v < -1.0 else CAMO[3] if v > 0.6 else CAMO[1]


def soldier(kind, seed):
    rng = random.Random(seed)
    W, H = 44, 74
    c = canvas(W, H)
    camo_fill(c, [(14, 44), (21, 44), (21, 66), (14, 66)], rng)    # ноги
    camo_fill(c, [(23, 44), (30, 44), (30, 66), (23, 66)], rng)
    rect(c, 13, 66, 9, 5, C(44, 38, 32)); rect(c, 22, 66, 9, 5, C(44, 38, 32))  # черевики
    camo_fill(c, [(11, 24), (33, 24), (34, 46), (10, 46)], rng)   # куртка
    polygon(c, [(13, 25), (31, 25), (32, 42), (12, 42)], C(78, 86, 56))  # плитоноска
    for x in (14, 20, 26):
        rect(c, x, 34, 5, 7, C(64, 72, 46)); rect(c, x, 34, 5, 1, C(96, 104, 70))  # підсумки
    rect(c, 12, 43, 20, 2, C(40, 40, 36))  # пояс
    # шеврон з прапором на плечі
    rect(c, 31, 27, 5, 2, C(40, 110, 210)); rect(c, 31, 29, 5, 2, C(250, 210, 40))
    # руки
    if kind == "wave":
        camo_fill(c, [(33, 26), (37, 26), (41, 8), (37, 8)], rng)
        rect(c, 37, 3, 5, 6, SKIN[1])  # долоня
        camo_fill(c, [(7, 26), (11, 26), (11, 44), (7, 44)], rng)
        rect(c, 7, 44, 4, 4, SKIN[1])
    elif kind == "thumb":
        camo_fill(c, [(33, 26), (37, 26), (40, 36), (36, 36)], rng)
        rect(c, 36, 34, 6, 6, SKIN[1]); rect(c, 39, 29, 2, 5, SKIN[2])  # великий палець вгору
        camo_fill(c, [(7, 26), (11, 26), (11, 44), (7, 44)], rng)
        rect(c, 7, 44, 4, 4, SKIN[1])
    else:  # прапор
        camo_fill(c, [(7, 26), (11, 26), (11, 44), (7, 44)], rng)
        rect(c, 7, 40, 4, 4, SKIN[1])
        rect(c, 5, 0, 2, 50, C(120, 90, 60))  # древко
        for y in range(1, 9):
            for x in range(7, 23):
                wav = int(math.sin(x * 0.5) * 1.2)
                c[y + wav, x] = C(40, 110, 210) if y < 5 else C(250, 210, 40)
        camo_fill(c, [(33, 26), (37, 26), (37, 44), (33, 44)], rng)
        rect(c, 33, 44, 4, 4, SKIN[1])
    # голова: обличчя, шолом у кавері, окуляри на шоломі
    for y in range(12, 24):
        for x in range(16, 28):
            c[y, x] = ramp_pick(SKIN, 0.7 - (x - 16) * 0.03, x, y)
    rect(c, 18, 17, 2, 2, C(40, 34, 40)); rect(c, 24, 17, 2, 2, C(40, 34, 40))
    if seed % 2 == 0:  # борода
        for y in range(20, 25):
            rect(c, 17, y, 10, 1, C(90, 70, 50))
    else:
        rect(c, 20, 21, 4, 1, C(170, 100, 90))  # усмішка
    camo_fill(c, [(14, 13), (16, 6), (22, 4), (28, 6), (30, 13)], rng)  # шолом
    rect(c, 15, 10, 14, 2, C(40, 40, 44)); rect(c, 18, 9, 3, 3, C(90, 110, 130)); rect(c, 23, 9, 3, 3, C(90, 110, 130))
    outline(c)
    shadow(c, 22, 71, 14, 2)
    return c


def soldiers():
    sheet = canvas(44 * 3, 74)
    for i, kind in enumerate(["wave", "thumb", "flag"]):
        sheet[:, i * 44:(i + 1) * 44] = soldier(kind, i)
    save(sheet, "soldiers.png")


def thanks_bg():
    rng = random.Random(3)
    W, H = 480, 270
    c = canvas(W, H)
    for y in range(H):  # небо → сніг
        for x in range(W):
            if y < 120:
                t = y / 120
                c[y, x] = (int(150 + 70 * t), int(180 + 50 * t), int(220 + 25 * t), 255)
            else:
                c[y, x] = ramp_pick(SNOW, 0.55 + rng.uniform(-0.25, 0.25), x, y)
    for k in range(60):  # лісосмуга
        x = k * 8 + rng.randint(-3, 3)
        h = rng.randint(18, 34)
        polygon(c, [(x, 120), (x + 6, 120 - h), (x + 12, 120)], C(40, 62, 52))
        px(c, x + 6, 120 - h, SNOW[2])
    rect(c, 0, 118, W, 4, C(200, 214, 232))
    # бліндаж з мішків з піском
    for row in range(4):
        for k in range(14):
            x = 30 + k * 30 + (15 if row % 2 else 0)
            y = 214 - row * 10
            if 20 < x < 460:
                ellipse(c, x, y, 15, 6, C(150, 132, 96)); ellipse(c, x, y - 2, 13, 3, C(176, 158, 118))
                rect(c, x - 10, y - 6, 20, 2, SNOW[1])
    save(c, "thanks_bg.png")


if __name__ == "__main__":
    pickup_rear(); mine(); hedgehog(); soldiers(); thanks_bg()
    print("ok")
