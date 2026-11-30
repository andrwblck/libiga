"""ЗИМА. Спершу малює літній світ (gen_world.py + gen_farm.py), потім засипає все снігом
і домальовує зимові речі: сніговика, ялинку, мишей, нори, Бурчуна.

Запуск: python3 tools/gen_winter.py   (pillow, numpy)  — генерує ВСІ картинки світу.
"""
import math, os, random, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen_world as W
import gen_farm as FARM
from gen_world import C, canvas, rect, px, ramp_pick, sphere, ellipse, polygon, line, outline, shadow, OUTLINE

A = W.OUT
SNOW = [C(176, 196, 222), C(206, 220, 238), C(230, 238, 248), C(250, 252, 255)]
SNOW_EDGE = C(120, 138, 168)
ICE = [C(120, 170, 200), C(150, 198, 222), C(186, 222, 238), C(226, 244, 252)]


def load(name):
    return np.asarray(Image.open(os.path.join(A, name)).convert("RGBA")).copy()


def store(c, name):
    W.save(c, name)


# ---------------------------------------------------------------- снігові шапки на будь-якому спрайті
def snow_cap(c, seed=0, depth=(2, 4), speckle=0.0, speckle_top=0.6):
    rng = random.Random(seed)
    h, w = c.shape[:2]
    a = c[..., 3] > 0
    out = c.copy()
    for x in range(w):
        for y in range(h):
            if not a[y, x] or (y > 0 and a[y - 1, x]):
                continue
            # верхній край: контур — синюватий, під ним шар снігу
            if c[y, x, 3] == 255:
                out[y, x] = SNOW_EDGE
            d = rng.randint(*depth)
            for k in range(1, d + 1):
                if y + k < h and a[y + k, x] and c[y + k, x, 3] == 255:
                    out[y + k, x] = SNOW[3] if k == 1 else (SNOW[2] if k < d else SNOW[1])
    if speckle:
        ys, xs = np.nonzero(a)
        if len(ys):
            top, bot = ys.min(), ys.max()
            for y, x in zip(ys, xs):
                if y < top + (bot - top) * speckle_top and rng.random() < speckle and c[y, x, 3] == 255:
                    out[y, x] = SNOW[rng.randint(2, 3)]
    return out


def frost(c, k=0.45):
    """Холодна, приглушена зелень: зелені пікселі сірішають і синіють."""
    rgb = c[..., :3].astype(float)
    green = (c[..., 3] > 0) & (rgb[..., 1] > rgb[..., 0] + 8) & (rgb[..., 1] > rgb[..., 2])
    lum = rgb.mean(2, keepdims=True)
    cold = lum * np.array([0.82, 0.95, 1.05])
    rgb[green] = rgb[green] * (1 - k) + cold[green] * k
    c[..., :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    return c


def cap_file(name, frosty=False, **kw):
    c = load(name)
    if frosty:
        c = frost(c)
    store(snow_cap(c, **kw), name)


# ---------------------------------------------------------------- земля
def snow_tile(seed, tufts=0):
    rng = random.Random(seed)
    c = canvas(32, 32)
    v = W.periodic_noise(rng)
    for y in range(32):
        for x in range(32):
            c[y, x] = ramp_pick(SNOW[1:], 0.6 + v[y, x] * 0.5 + rng.uniform(-0.06, 0.06), x, y)
    for _ in range(6):  # іскорки
        x, y = rng.randrange(32), rng.randrange(32)
        c[y, x] = C(255, 255, 255)
    for _ in range(tufts):  # травинки з-під снігу
        x, y = rng.randrange(1, 31), rng.randrange(3, 31)
        line(c, x, y, x, y - 2, C(90, 120, 70)); px(c, x + 1, y - 1, C(120, 150, 80))
    return c


def ground():
    g = load("ground.png")
    tiles = [snow_tile(1), snow_tile(2), snow_tile(3), snow_tile(4), snow_tile(5, 4), snow_tile(6, 6)]
    for i, t in enumerate(tiles):
        g[:, i * 32:(i + 1) * 32] = t
    rng = random.Random(7)
    # бруківка і плитка: шви засипані снігом, камені присипані
    for i in (6, 7, 8):
        t = g[:, i * 32:(i + 1) * 32]
        lum = t[..., :3].astype(int).sum(2)
        dark = lum < lum.mean() * 0.8
        t[dark] = SNOW[2]
        for _ in range(90):
            x, y = rng.randrange(32), rng.randrange(32)
            t[y, x] = SNOW[rng.randint(2, 3)]
    # земля → мерзла з латками снігу
    t = g[:, 9 * 32:10 * 32]
    t[..., :3] = (t[..., :3].astype(int) * 0.55 + np.array([200, 212, 228]) * 0.45).astype(np.uint8)
    for _ in range(110):
        x, y = rng.randrange(32), rng.randrange(32)
        t[y, x] = SNOW[rng.randint(1, 3)]
    store(g, "ground.png")


# ---------------------------------------------------------------- ставок: крига по краях, ополонка в центрі
def pond():
    rng = random.Random(30)
    Wd, Hd = W.POND_W, W.POND_H
    cx, cy, ax, ay = Wd / 2, Hd / 2, Wd / 2 - 22, Hd / 2 - 22
    c = canvas(Wd, Hd)
    for y in range(Hd):
        for x in range(Wd):
            dx, dy = (x + 0.5 - cx) / ax, (y + 0.5 - cy) / ay
            d = math.hypot(dx, dy) / W.pond_r(math.atan2(dy, dx))
            if d < 0.64:  # ополонка — тут рибалять (поплавок падає на d≈0.5)
                c[y, x] = ramp_pick(W.WATER[:3], 0.2 + d * 0.8 + rng.uniform(-0.05, 0.05), x, y)
            elif d < 0.68:
                c[y, x] = ICE[3]  # край криги
            elif d < 1.0:
                c[y, x] = ramp_pick(ICE, 0.35 + (d - 0.68) * 1.4 + rng.uniform(-0.12, 0.12), x, y)
            elif d < 1.1:
                c[y, x] = ramp_pick(SNOW[1:], 0.5 + rng.uniform(-0.3, 0.3), x, y)
    for _ in range(14):  # тріщини на кризі
        th = rng.uniform(0, 2 * math.pi)
        r0 = rng.uniform(0.7, 0.95)
        x0, y0 = cx + math.cos(th) * ax * r0, cy + math.sin(th) * ay * r0
        for k in range(rng.randint(3, 5)):
            x1, y1 = x0 + rng.uniform(-9, 9), y0 + rng.uniform(-6, 6)
            line(c, x0, y0, x1, y1, C(236, 250, 255))
            x0, y0 = x1, y1
    for _ in range(40):  # блиск на воді
        x, y = rng.randrange(int(cx - ax * 0.55), int(cx + ax * 0.55)), rng.randrange(int(cy - ay * 0.5), int(cy + ay * 0.5))
        dx, dy = (x - cx) / ax, (y - cy) / ay
        if math.hypot(dx, dy) < 0.55:
            rect(c, x, y, rng.randint(2, 4), 1, W.WATER[3])
    for k in range(14):  # засніжене каміння на березі
        th = rng.uniform(0, 2 * math.pi)
        if 0.3 < th < 1.6:
            continue
        r = W.pond_r(th) * 1.03
        x, y = cx + math.cos(th) * ax * r, cy + math.sin(th) * ay * r
        s = rng.randint(4, 7)
        sphere(c, x, y, s, W.STONE, rng=rng, noise=0.06, ry=s * 0.7)
        ellipse(c, x - 1, y - s * 0.45, s * 0.8, s * 0.35, SNOW[3])
    for base_th in [2.6, 2.9, 5.7]:  # сухий очерет
        for k in range(5):
            th = base_th + rng.uniform(-0.08, 0.08)
            r = W.pond_r(th) * rng.uniform(0.93, 1.0)
            x, y = int(cx + math.cos(th) * ax * r), int(cy + math.sin(th) * ay * r)
            hgt = rng.randint(12, 20)
            line(c, x, y, x + rng.randint(-2, 2), y - hgt, C(150, 120, 70))
            rect(c, x - 1, y - hgt - 1, 3, 5, C(110, 70, 40)); px(c, x, y - hgt - 2, SNOW[3])
    store(c, "pond.png")


# ---------------------------------------------------------------- хата під снігом
def house():
    c = load("house.png")
    h, w = c.shape[:2]
    roof_bottom = 132
    for y in range(0, roof_bottom):
        for x in range(w):
            r, g, b, a = [int(v) for v in c[y, x]]
            if a == 0:
                continue
            if r > g + 30 and r > b + 30 and not (174 <= x <= 196):  # черепиця (не димар)
                lum = (r + g + b) / 3
                c[y, x] = SNOW_EDGE if lum < 70 else ramp_pick(SNOW, (lum - 60) / 90, x, y)
    snowy = snow_cap(c, seed=3, depth=(2, 3))
    c = snowy
    rng = random.Random(4)
    for x in range(8, 232, 4):  # бурульки
        L = rng.randint(1, 5)
        for k in range(L):
            px(c, x, 133 + k, ICE[3] if k == 0 else ICE[2])
    colors = [C(255, 80, 80), C(255, 220, 80), C(90, 220, 120), C(90, 160, 255)]
    for i, x in enumerate(range(10, 232, 7)):  # гірлянда
        sag = int(2 * math.sin((x % 28) / 28 * math.pi))
        px(c, x, 131 + sag, C(40, 40, 40))
        rect(c, x, 132 + sag, 2, 2, colors[i % 4])
    store(c, "house.png")


# ---------------------------------------------------------------- зимові речі
def snowman(seed):
    rng = random.Random(seed)
    c = canvas(36, 50)
    for (cx, cy, r) in [(18, 38, 11), (18, 23, 8), (18, 11, 6)]:
        sphere(c, cx, cy, r, SNOW, rng=rng, noise=0.04)
    for y in (21, 25, 29):
        rect(c, 17, y, 2, 2, C(30, 30, 36))
    rect(c, 15, 9, 2, 2, C(20, 20, 24)); rect(c, 20, 9, 2, 2, C(20, 20, 24))
    polygon(c, [(18, 11), (26, 12), (18, 13)], C(240, 130, 40))  # морква
    for (x, y) in [(15, 15), (17, 16), (19, 16), (21, 15)]:
        px(c, x, y, C(30, 30, 36))
    rect(c, 10, 17, 16, 3, C(200, 40, 50)); rect(c, 21, 17, 3, 8, C(200, 40, 50))  # шарф
    for x in range(10, 26, 3):
        px(c, x, 18, C(240, 220, 220))
    rect(c, 12, 0, 12, 6, C(90, 94, 110)); rect(c, 10, 5, 16, 2, C(70, 74, 90))  # відро на голові
    rect(c, 13, 1, 2, 4, C(140, 146, 164))
    line(c, 10, 23, 2, 16, C(96, 64, 40)); line(c, 3, 17, 1, 13, C(96, 64, 40))  # руки-гілки
    line(c, 26, 23, 34, 18, C(96, 64, 40)); line(c, 32, 19, 34, 15, C(96, 64, 40))
    outline(c)
    shadow(c, 18, 48, 12, 2)
    return c


def xmas_tree():
    c = snow_cap(W.tree_pine(13), seed=8, depth=(1, 3), speckle=0.15)
    rng = random.Random(5)
    cols = [C(230, 50, 60), C(250, 210, 60), C(80, 160, 250), C(240, 120, 220), C(255, 255, 255)]
    ys, xs = np.nonzero(c[..., 3] > 0)
    for _ in range(26):
        k = rng.randrange(len(ys))
        y, x = ys[k], xs[k]
        if 14 < y < 92 and c[y, x, 1] > c[y, x, 0]:
            col = rng.choice(cols)
            rect(c, x, y, 2, 2, col)
            px(c, x, y, C(255, 255, 255))
    polygon(c, [(32, 0), (34, 4), (38, 4), (35, 6), (36, 10), (32, 8), (28, 10), (29, 6), (26, 4), (30, 4)], C(255, 220, 60))
    return c


def mouse():
    """Миша-злодюжка: 4 кадри 24x16 (2 біг, 2 гризе). Дивиться праворуч."""
    sheet = canvas(96, 16)
    GREY = [C(90, 90, 104), C(122, 122, 136), C(156, 156, 170), C(196, 196, 206)]
    for fr in range(4):
        c = canvas(24, 16)
        bob = 1 if fr in (1, 3) else 0
        nib = fr >= 2
        line(c, 4, 11, 0, 8 + bob, C(220, 150, 160))  # хвіст
        line(c, 0, 8 + bob, 1, 5, C(220, 150, 160))
        sphere(c, 11, 10 - bob, 7, GREY, ry=4.5)
        sphere(c, 17 + (1 if nib else 0), 9 - bob + (1 if nib else 0), 4, GREY)
        ellipse(c, 15, 5 - bob, 2.2, 2.2, C(230, 160, 170)); ellipse(c, 15, 5 - bob, 1.2, 1.2, C(250, 200, 205))
        px(c, 19 + (1 if nib else 0), 8 - bob + (1 if nib else 0), C(20, 20, 24))
        px(c, 21 + (1 if nib else 0), 10 - bob + (1 if nib else 0), C(240, 140, 160))
        for lx in ((8, 13) if fr % 2 == 0 else (9, 14)):
            rect(c, lx, 14 - bob, 2, 1, C(220, 150, 160))
        outline(c)
        sheet[:, fr * 24:(fr + 1) * 24] = c
    store(sheet, "mouse.png")
    h = canvas(20, 12)  # нора в снігу
    ellipse(h, 10, 6, 9, 5, SNOW[1]); ellipse(h, 10, 7, 6, 3.5, C(30, 24, 30)); ellipse(h, 10, 8, 4, 2, C(14, 10, 16))
    store(h, "mouse_hole.png")


def grouch():
    """Бурчун — гостровухий зелений буркотун у «позиченому» костюмі Санти, з торбою вкрадених подарунків."""
    sheet = canvas(64, 58)
    FUR = [C(46, 90, 40), C(70, 124, 50), C(98, 156, 64), C(130, 182, 84)]
    RED = [C(120, 20, 30), C(170, 34, 40), C(210, 56, 56), C(236, 100, 96)]
    WHITE = [C(200, 206, 220), C(232, 236, 244), C(252, 252, 255)]
    for fr in range(2):
        rng = random.Random(70 + fr)
        c = canvas(32, 58)
        b = fr
        # торба з подарунками за спиною
        sphere(c, 7, 30 + b, 7, [C(110, 80, 50), C(146, 108, 70), C(176, 136, 92)], ry=9)
        rect(c, 4, 20 + b, 3, 3, C(90, 200, 120)); rect(c, 8, 21 + b, 3, 3, C(250, 210, 60))
        # худі зелені ноги і червоні капці
        for x0 in (12, 18):
            rect(c, x0, 44, 3, 9, FUR[1]); rect(c, x0, 44, 1, 9, FUR[2])
        rect(c, 10, 52, 6, 3, RED[1]); rect(c, 18, 52, 6, 3, RED[1]); px(c, 9, 51, RED[2]); px(c, 24, 51, RED[2])
        # червоний кожух з білим хутром
        polygon(c, [(9, 22 + b), (23, 22 + b), (26, 44), (6, 44)], RED[1])
        for y in range(22 + b, 44):
            for x in range(6, 27):
                if tuple(c[y, x][:3]) == tuple(RED[1][:3]):
                    c[y, x] = ramp_pick(RED, 0.75 - (x - 6) * 0.025 + rng.uniform(-0.05, 0.05), x, y)
        for x in range(6, 27):
            c[42 + rng.randint(0, 1), x] = WHITE[rng.randint(1, 2)]; c[44, x] = WHITE[1]
        rect(c, 15, 23 + b, 2, 20, WHITE[1])  # хутро по центру
        rect(c, 8, 34 + b, 17, 2, C(30, 26, 30)); rect(c, 15, 34 + b, 3, 2, C(230, 200, 80))  # пояс
        for ax in (5, 25):  # рукави, зелені пальці
            rect(c, ax - 1, 24 + b, 4, 11, RED[1]); rect(c, ax - 1, 35 + b, 4, 2, WHITE[1])
            rect(c, ax, 37 + b, 2, 3, FUR[2])
        # голова: кругла, з гострими вухами врізнобіч
        polygon(c, [(8, 13 + b), (0, 9 + b), (9, 16 + b)], FUR[1])
        polygon(c, [(24, 13 + b), (31, 9 + b), (23, 16 + b)], FUR[1])
        sphere(c, 16, 14 + b, 8, FUR, rng=rng, noise=0.15, ry=8)
        rect(c, 9, 20 + b, 14, 3, WHITE[1])  # комір
        ellipse(c, 13, 12 + b, 2.2, 1.6, C(250, 240, 120)); ellipse(c, 19, 12 + b, 2.2, 1.6, C(250, 240, 120))
        px(c, 13, 12 + b, C(30, 30, 20)); px(c, 19, 12 + b, C(30, 30, 20))
        line(c, 10, 9 + b, 14, 11 + b, C(30, 50, 26)); line(c, 22, 9 + b, 18, 11 + b, C(30, 50, 26))  # насуплений
        rect(c, 15, 14 + b, 2, 2, FUR[0])  # ніс
        line(c, 12, 18 + b, 20, 18 + b, C(30, 40, 24)); px(c, 12, 17 + b, C(30, 40, 24))  # кривий рот (бурчить)
        px(c, 18, 19 + b, C(250, 250, 240))  # зуб
        # шапка Санти, кінчик звисає набік
        polygon(c, [(8, 8 + b), (24, 8 + b), (22, 1 + b), (12, 0 + b)], RED[1])
        polygon(c, [(22, 1 + b), (28, 4 + b), (24, 7 + b)], RED[1])
        rect(c, 7, 6 + b, 18, 3, WHITE[1])
        ellipse(c, 28, 5 + b, 2.4, 2.4, WHITE[2])
        outline(c)
        shadow(c, 16, 56, 11, 2)
        sheet[:, fr * 32:(fr + 1) * 32] = c
    store(sheet, "grouch.png")


def flowers_to_snow():
    c = canvas(72, 18)
    rng = random.Random(3)
    for i in range(3):  # маленькі кучугури і сліди
        ellipse(c, i * 24 + 12, 12, 9 - i, 3.5, SNOW[2]); ellipse(c, i * 24 + 10, 11, 5, 2, SNOW[3])
        for _ in range(3):
            px(c, i * 24 + rng.randrange(4, 20), rng.randrange(8, 15), C(255, 255, 255))
    store(c, "flowers.png")


def soil():
    s = load("soil.png")  # нескопана лунка — під снігом
    t = s[:, 0:32]
    rng = random.Random(2)
    for y in range(32):
        for x in range(32):
            if rng.random() < 0.8:
                t[y, x] = ramp_pick(SNOW[1:], 0.5 + rng.uniform(-0.3, 0.3), x, y)
    store(s, "soil.png")


def main():
    # 1) літо
    W.ground(); W.nature(); W.pond(); W.house(); W.terrace(); W.car()
    W.fish_icons(); W.small_items()
    FARM.soil_tiles(); FARM.crops(); FARM.overlays(); FARM.produce_icons()
    FARM.fence(); FARM.barrel(); FARM.scarecrow(); FARM.sign(); FARM.tools()
    # 2) зима
    ground(); pond(); house(); soil(); flowers_to_snow()
    for name, kw in {
        "tree_oak.png": dict(seed=1, speckle=0.45, speckle_top=0.75, frosty=True),
        "tree_oak2.png": dict(seed=2, speckle=0.45, speckle_top=0.75, frosty=True),
        "tree_pine.png": dict(seed=3, depth=(1, 3), speckle=0.2, frosty=True),
        "bush.png": dict(seed=4, speckle=0.35, frosty=True),
        "rock.png": dict(seed=5), "car.png": dict(seed=6, depth=(2, 3)), "terrace_rail.png": dict(seed=7),
        "terrace_furniture.png": dict(seed=8), "plant_pot.png": dict(seed=9), "fence.png": dict(seed=10),
        "fence_v.png": dict(seed=11), "barrel.png": dict(seed=12), "scarecrow.png": dict(seed=13),
        "garden_sign.png": dict(seed=14),
    }.items():
        cap_file(name, **kw)
    fl = load("terrace_floor.png")  # на терасі намело
    rng = random.Random(15)
    for _ in range(900):
        x, y = rng.randrange(fl.shape[1]), rng.randrange(fl.shape[0])
        if fl[y, x, 3] and (x < 50 or x > fl.shape[1] - 50 or rng.random() < 0.3):
            fl[y, x] = SNOW[rng.randint(1, 3)]
    store(fl, "terrace_floor.png")
    store(snowman(1), "snowman.png")
    store(xmas_tree(), "xmas_tree.png")
    mouse()
    grouch()
    print("зима готова")


if __name__ == "__main__":
    main()
