"""Малює піксель-арт світу в стилі героя (темний контур, світло зліва-зверху, об'ємні тіні).
Запуск: python3 tools/gen_world.py   (потрібні pillow, numpy)
Усе зберігається в assets/. Будь-який файл можна замінити своїм малюнком того ж розміру."""
import math, os, random
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
OUTLINE = (24, 20, 28, 255)
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def C(*rgb):
    return np.array(list(rgb) + [255] * (4 - len(rgb)), dtype=np.uint8)


def canvas(w, h):
    return np.zeros((h, w, 4), dtype=np.uint8)


def save(c, name):
    Image.fromarray(c, "RGBA").save(os.path.join(OUT, name))


def rect(c, x, y, w, h, col):
    H, W = c.shape[:2]
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 > x0 and y1 > y0:
        c[y0:y1, x0:x1] = col


def px(c, x, y, col):
    if 0 <= y < c.shape[0] and 0 <= x < c.shape[1]:
        c[y, x] = col


def ramp_pick(ramp, v, x, y):
    """v у [0,1] -> колір з рампи з ordered-dither, як у класичному піксель-арті."""
    v = min(max(v, 0.0), 0.999)
    f = v * len(ramp)
    i = int(f)
    if f - i > BAYER[y % 4, x % 4] and i + 1 < len(ramp):
        i += 1
    return ramp[min(i, len(ramp) - 1)]


def sphere(c, cx, cy, r, ramp, edge=None, rng=None, noise=0.0, ry=None):
    ry = ry or r
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            nx, ny = (x + 0.5 - cx) / r, (y + 0.5 - cy) / ry
            d = nx * nx + ny * ny
            if d > 1 or not (0 <= y < c.shape[0] and 0 <= x < c.shape[1]):
                continue
            nz = math.sqrt(1 - d)
            light = -0.55 * nx - 0.65 * ny + 0.55 * nz
            v = 0.5 + 0.5 * light
            if rng is not None and noise:
                v += rng.uniform(-noise, noise)
            if edge is not None and d > (1 - 1.6 / r) ** 2 and ny > -0.2:
                c[y, x] = edge
            else:
                c[y, x] = ramp_pick(ramp, v, x, y)


def ellipse(c, cx, cy, rx, ry, col):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1 and 0 <= y < c.shape[0] and 0 <= x < c.shape[1]:
                c[y, x] = col


def polygon(c, pts, col):
    H, W = c.shape[:2]
    ys = [p[1] for p in pts]
    for y in range(max(0, int(min(ys))), min(H, int(max(ys)) + 1)):
        xs = []
        n = len(pts)
        for i in range(n):
            (x1, y1), (x2, y2) = pts[i], pts[(i + 1) % n]
            if (y1 <= y + 0.5 < y2) or (y2 <= y + 0.5 < y1):
                xs.append(x1 + (y + 0.5 - y1) * (x2 - x1) / (y2 - y1))
        xs.sort()
        for a, b in zip(xs[::2], xs[1::2]):
            for x in range(max(0, int(round(a))), min(W, int(round(b)))):
                c[y, x] = col


def line(c, x0, y0, x1, y1, col):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / max(n, 1)
        px(c, int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t)), col)


def outline(c, col=OUTLINE):
    a = c[..., 3] > 0
    n = np.zeros_like(a)
    n[1:] |= a[:-1]; n[:-1] |= a[1:]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
    c[n & ~a] = col
    return c


def shadow(c, cx, cy, rx, ry, alpha=80):
    """Напівпрозора тінь на землі — малюється ПІСЛЯ контуру і тільки під об'єктом."""
    for y in range(int(cy - ry), int(cy + ry + 1)):
        for x in range(int(cx - rx), int(cx + rx + 1)):
            if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1 and 0 <= y < c.shape[0] and 0 <= x < c.shape[1]:
                if c[y, x, 3] == 0:
                    c[y, x] = (10, 20, 10, alpha)


# ---------------------------------------------------------------- палітри
GRASS = [C(46, 84, 40), C(62, 106, 48), C(80, 128, 56), C(104, 152, 64), C(138, 180, 80)]
LEAF = [C(30, 66, 44), C(42, 88, 50), C(60, 114, 56), C(86, 142, 62), C(126, 176, 78)]
PINE = [C(22, 52, 46), C(30, 70, 56), C(44, 92, 66), C(66, 120, 76)]
BARK = [C(58, 38, 30), C(84, 56, 40), C(112, 78, 54)]
STONE = [C(84, 82, 88), C(112, 110, 114), C(146, 142, 140), C(182, 178, 170)]
WATER = [C(34, 70, 108), C(44, 92, 132), C(60, 120, 156), C(86, 152, 178)]
SAND = [C(168, 140, 96), C(196, 170, 122), C(220, 198, 150)]
WOOD = [C(86, 54, 34), C(118, 78, 48), C(150, 104, 64), C(178, 132, 84)]
CREAM = [C(196, 180, 154), C(220, 206, 180), C(238, 228, 206)]
TERRA = [C(110, 44, 36), C(146, 62, 46), C(178, 86, 58), C(206, 116, 78)]
GLASS = [C(52, 76, 104), C(76, 112, 146), C(116, 156, 190), C(176, 212, 232)]


# ---------------------------------------------------------------- тайли землі (32x32, безшовні)
def periodic_noise(rng, n=9, size=32):
    yy, xx = np.mgrid[0:size, 0:size]
    v = np.zeros((size, size))
    for _ in range(n):
        fx, fy = rng.randint(-4, 4), rng.randint(1, 4)
        v += rng.uniform(0.4, 1) * np.sin(2 * np.pi * (fx * xx + fy * yy) / size + rng.uniform(0, 6.3))
    return v / n


def grass_tile(seed, flowers=0):
    rng = random.Random(seed)
    c = canvas(32, 32)
    v = periodic_noise(rng)
    for y in range(32):
        for x in range(32):
            c[y, x] = ramp_pick(GRASS[1:4], 0.5 + v[y, x] * 1.4 + rng.uniform(-0.12, 0.12), x, y)
    for _ in range(18):  # травинки
        x, y = rng.randrange(32), rng.randrange(32)
        h = rng.choice([2, 3])
        for k in range(h):
            c[(y - k) % 32, x] = GRASS[3] if k < h - 1 else GRASS[4]
        c[(y + 1) % 32, x] = GRASS[0]
    for _ in range(flowers):
        x, y = rng.randrange(1, 31), rng.randrange(1, 31)
        col = rng.choice([C(240, 236, 220), C(240, 206, 70), C(186, 140, 220), C(230, 110, 120)])
        for dx, dy in [(0, -1), (-1, 0), (1, 0), (0, 1)]:
            c[(y + dy) % 32, (x + dx) % 32] = col
        c[y, x] = C(250, 220, 90) if col[1] != 206 else C(200, 120, 40)
        c[(y + 2) % 32, x] = GRASS[0]
    return c


def cobble_tile(seed):
    rng = random.Random(seed)
    pts = [(rng.uniform(0, 32), rng.uniform(0, 32)) for _ in range(13)]
    shades = [rng.uniform(-0.12, 0.12) for _ in pts]
    c = canvas(32, 32)
    for y in range(32):
        for x in range(32):
            ds = []
            for i, (sx, sy) in enumerate(pts):
                dx = min(abs(x - sx), 32 - abs(x - sx)); dy = min(abs(y - sy), 32 - abs(y - sy))
                # знак зміщення для освітлення каменя
                ox = ((x - sx + 16) % 32) - 16; oy = ((y - sy + 16) % 32) - 16
                ds.append((math.hypot(dx, dy), i, ox, oy))
            ds.sort()
            d0, i, ox, oy = ds[0]
            if ds[1][0] - d0 < 1.3:
                c[y, x] = C(98, 88, 78)
            else:
                v = 0.5 - 0.06 * ox - 0.07 * oy + shades[i] + rng.uniform(-0.05, 0.05)
                c[y, x] = ramp_pick([C(118, 106, 94), C(146, 134, 118), C(172, 160, 140), C(196, 186, 164)], v, x, y)
    return c


def paver_tile():
    c = canvas(32, 32)
    rng = random.Random(3)
    ramp = [C(96, 96, 104), C(122, 122, 130), C(146, 146, 154), C(170, 170, 176)]
    for row in range(4):
        off = 8 if row % 2 else 0
        for col in range(-1, 3):
            x0, y0 = col * 16 + off, row * 8
            base = rng.uniform(0.35, 0.65)
            for y in range(y0, y0 + 8):
                for x in range(x0, x0 + 16):
                    lx, ly = x - x0, y - y0
                    xx = x % 32
                    if ly == 7 or lx == 15:
                        c[y, xx] = C(72, 72, 78)
                    elif ly == 0 or lx == 0:
                        c[y, xx] = ramp[3]
                    elif ly == 6 or lx == 14:
                        c[y, xx] = ramp[0]
                    else:
                        c[y, xx] = ramp_pick(ramp[1:3], base + rng.uniform(-0.1, 0.1), xx, y)
    return c


def dirt_tile(seed):
    rng = random.Random(seed)
    c = canvas(32, 32)
    v = periodic_noise(rng)
    ramp = [C(118, 88, 60), C(140, 106, 72), C(160, 124, 86), C(182, 148, 106)]
    for y in range(32):
        for x in range(32):
            c[y, x] = ramp_pick(ramp, 0.5 + v[y, x], x, y)
    for _ in range(6):
        x, y = rng.randrange(32), rng.randrange(32)
        c[y, x] = C(196, 172, 132); c[(y + 1) % 32, x] = C(100, 74, 50)
    return c


def ground():
    tiles = [grass_tile(1), grass_tile(2), grass_tile(3), grass_tile(4),
             grass_tile(5, 3), grass_tile(6, 5), cobble_tile(7), cobble_tile(8), paver_tile(), dirt_tile(9)]
    sheet = canvas(32 * len(tiles), 32)
    for i, t in enumerate(tiles):
        sheet[:, i * 32:(i + 1) * 32] = t
    save(sheet, "ground.png")


# ---------------------------------------------------------------- рослинність і камені
def tree_oak(seed):
    rng = random.Random(seed)
    W, H = 80, 104
    c = canvas(W, H)
    # стовбур з корінням
    for y in range(58, 98):
        w = 7 + (3 if y > 92 else 0) + (2 if y > 95 else 0)
        for x in range(40 - w, 40 + w):
            t = (x - (40 - w)) / (2 * w)
            v = 0.75 - t * 0.7 + (0.15 if (x * 7 + y // 3) % 9 == 0 else 0)
            c[y, x] = ramp_pick(BARK, v, x, y)
    for y in range(64, 96, 5):  # тріщини кори
        line(c, 37 + rng.randint(-1, 1), y, 38, y + 3, BARK[0])
    # крона: купа «кульок» листя, від задніх до передніх
    blobs = [(40, 26, 22), (22, 38, 16), (58, 38, 16), (30, 52, 17), (52, 52, 17), (40, 44, 20), (40, 18, 14), (24, 24, 12), (56, 24, 12)]
    for (bx, by, r) in sorted(blobs, key=lambda b: b[1]):
        sphere(c, bx + rng.uniform(-1, 1), by, r, LEAF, edge=LEAF[0], rng=rng, noise=0.12)
    for _ in range(70):  # дрібні листочки-відблиски
        x, y = rng.randrange(10, 70), rng.randrange(6, 66)
        if c[y, x, 3] and tuple(c[y, x][:3]) != tuple(LEAF[0][:3]):
            c[y, x] = LEAF[4] if rng.random() < 0.4 and y < 40 else LEAF[1]
    outline(c)
    shadow(c, 40, 98, 26, 5)
    return c


def tree_pine(seed):
    rng = random.Random(seed)
    W, H = 64, 112
    c = canvas(W, H)
    rect(c, 28, 86, 8, 20, BARK[1]); rect(c, 28, 86, 2, 20, BARK[2]); rect(c, 34, 86, 2, 20, BARK[0])
    tiers = [(14, 30, 92), (10, 24, 72), (6, 18, 52), (2, 11, 32)]
    for (top, half, bottom) in tiers[::-1][::-1]:
        pass
    for k, (top, half, bottom) in enumerate([(4, 12, 40), (18, 18, 60), (34, 24, 80), (50, 29, 96)]):
        pass
    layers = [(50, 29, 96), (34, 24, 78), (18, 18, 58), (4, 12, 38)]
    for (top, half, bottom) in layers:
        for y in range(top, bottom):
            t = (y - top) / (bottom - top)
            w = half * t + 2
            for x in range(int(32 - w), int(32 + w) + 1):
                lx = (x - 32) / max(w, 1)
                v = 0.55 - 0.45 * lx - 0.3 * t + rng.uniform(-0.12, 0.12)
                if y > bottom - 4 and (x + y) % 5 < 2:
                    v -= 0.4
                c[y, x] = ramp_pick(PINE, v, x, y)
    outline(c)
    shadow(c, 32, 106, 22, 4)
    return c


def bush(seed):
    rng = random.Random(seed)
    c = canvas(40, 32)
    for (bx, by, r) in [(12, 18, 9), (28, 18, 9), (20, 13, 10), (20, 20, 9)]:
        sphere(c, bx, by, r, LEAF, edge=LEAF[0], rng=rng, noise=0.12)
    for _ in range(7):
        x, y = rng.randrange(8, 32), rng.randrange(8, 24)
        if c[y, x, 3]:
            px(c, x, y, C(200, 50, 60)); px(c, x + 1, y, C(240, 110, 110))
    outline(c)
    shadow(c, 20, 28, 16, 3)
    return c


def rock(seed):
    rng = random.Random(seed)
    c = canvas(30, 22)
    sphere(c, 13, 13, 11, STONE, rng=rng, noise=0.08, ry=8)
    sphere(c, 21, 15, 7, STONE, rng=rng, noise=0.08, ry=5)
    for _ in range(4):
        x, y = rng.randrange(6, 22), rng.randrange(8, 18)
        if c[y, x, 3]:
            px(c, x, y, STONE[0]); px(c, x + 1, y + 1, STONE[0])
    for x in range(6, 14):  # мох
        if c[7, x, 3]:
            px(c, x, 7, LEAF[2])
    outline(c)
    shadow(c, 15, 20, 13, 2)
    return c


def flowers(seed):
    rng = random.Random(seed)
    c = canvas(24, 18)
    for _ in range(5):
        x, y = rng.randrange(3, 21), rng.randrange(4, 14)
        line(c, x, y, x, y + 4, LEAF[1])
        col = rng.choice([C(240, 236, 220), C(240, 206, 70), C(186, 140, 220), C(230, 110, 120)])
        for dx, dy in [(0, -1), (-1, 0), (1, 0), (0, 1)]:
            px(c, x + dx, y + dy, col)
        px(c, x, y, C(250, 210, 80))
    return c


def nature():
    save(tree_oak(11), "tree_oak.png")
    save(tree_oak(12), "tree_oak2.png")
    save(tree_pine(13), "tree_pine.png")
    save(bush(14), "bush.png")
    save(rock(15), "rock.png")
    sheet = canvas(24 * 3, 18)
    for i in range(3):
        sheet[:, i * 24:(i + 1) * 24] = flowers(20 + i)
    save(sheet, "flowers.png")


# ---------------------------------------------------------------- ставок
POND_W, POND_H = 400, 272


def pond_r(theta):
    # така сама формула є в scripts/pond.gd — форма берега
    return 1 + 0.07 * math.sin(3 * theta + 0.6) + 0.05 * math.cos(5 * theta)


def pond():
    rng = random.Random(30)
    W, H = POND_W, POND_H
    cx, cy, ax, ay = W / 2, H / 2, W / 2 - 22, H / 2 - 22
    c = canvas(W, H)
    for y in range(H):
        for x in range(W):
            dx, dy = (x + 0.5 - cx) / ax, (y + 0.5 - cy) / ay
            d = math.hypot(dx, dy) / pond_r(math.atan2(dy, dx))
            if d < 1.0:
                v = 0.12 + 0.88 * (d ** 1.8) + rng.uniform(-0.05, 0.05)
                if dy < -0.85 * pond_r(math.atan2(dy, dx)) and d > 0.9:
                    v -= 0.25  # тінь від північного берега
                c[y, x] = ramp_pick(WATER, v, x, y)
            elif d < 1.07:
                c[y, x] = ramp_pick(SAND, 0.2 + (d - 1) * 10 + rng.uniform(-0.15, 0.15), x, y)
            elif d < 1.10:
                c[y, x] = ramp_pick([GRASS[0], GRASS[1]], rng.random(), x, y)
    # відблиски хвиль
    for _ in range(70):
        x, y = rng.randrange(40, W - 40), rng.randrange(30, H - 30)
        dx, dy = (x - cx) / ax, (y - cy) / ay
        if math.hypot(dx, dy) / pond_r(math.atan2(dy, dx)) < 0.85:
            L = rng.randint(3, 7)
            for k in range(L):
                px(c, x + k, y, WATER[3] if 0 < k < L - 1 else WATER[2])
            if rng.random() < 0.3:
                px(c, x + L // 2, y, C(210, 236, 244))
    # латаття
    for (lx, ly) in [(110, 160), (128, 172), (285, 96), (300, 110), (250, 190)]:
        ellipse(c, lx, ly, 7, 4, LEAF[2]); ellipse(c, lx - 1, ly - 1, 5, 2.5, LEAF[3])
        polygon(c, [(lx, ly), (lx + 7, ly - 2), (lx + 7, ly + 1)], WATER[1])
        if (lx + ly) % 3 == 0:
            ellipse(c, lx - 2, ly - 2, 2.2, 2, C(240, 170, 200)); px(c, lx - 2, ly - 2, C(250, 220, 100))
    # каміння на березі
    for k in range(16):
        th = rng.uniform(0, 2 * math.pi)
        if 0.3 < th < 1.6:
            continue  # південний берег вільний — там рибалять
        r = pond_r(th) * 1.03
        x, y = cx + math.cos(th) * ax * r, cy + math.sin(th) * ay * r
        s = rng.randint(4, 7)
        sphere(c, x, y, s, STONE, rng=rng, noise=0.06, ry=s * 0.7)
    # очерет
    for base_th in [2.6, 2.85, 3.1, 5.6, 5.85]:
        for k in range(6):
            th = base_th + rng.uniform(-0.08, 0.08)
            r = pond_r(th) * rng.uniform(0.93, 1.0)
            x, y = int(cx + math.cos(th) * ax * r), int(cy + math.sin(th) * ay * r)
            h = rng.randint(14, 24)
            line(c, x, y, x + rng.randint(-2, 2), y - h, LEAF[1])
            line(c, x + 1, y, x + 1, y - h + 4, LEAF[3])
            if rng.random() < 0.6:
                rect(c, x - 1, y - h - 1, 3, 6, C(110, 70, 40)); px(c, x - 1, y - h, C(150, 100, 60))
    save(c, "pond.png")


# ---------------------------------------------------------------- будинок з терасою
def plaster(c, x, y, w, h, rng):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            c[yy, xx] = ramp_pick(CREAM, 0.6 + rng.uniform(-0.18, 0.12), xx, yy)


def window(c, x, y, w=22, h=28, shutters=True):
    if shutters:
        for sx in (x - 6, x + w):
            rect(c, sx, y, 6, h, C(52, 96, 82))
            for yy in range(y + 2, y + h - 1, 3):
                rect(c, sx + 1, yy, 4, 1, C(36, 72, 62))
            rect(c, sx, y, 1, h, C(78, 128, 108))
    rect(c, x, y, w, h, C(238, 236, 228))
    for yy in range(y + 2, y + h - 2):
        for xx in range(x + 2, x + w - 2):
            t = (yy - y) / h
            c[yy, xx] = ramp_pick(GLASS, 0.85 - t * 0.7, xx, yy)
    for k in range(-h, w, 9):  # відблиск
        for j in range(h):
            xx = x + 3 + k + j // 2
            if x + 2 <= xx < x + w - 2 and (j % 9) < 4:
                px(c, xx, y + 2 + j if y + 2 + j < y + h - 2 else y, GLASS[3])
    rect(c, x + w // 2 - 1, y + 2, 2, h - 4, C(238, 236, 228))
    rect(c, x + 2, y + h // 2 - 1, w - 4, 2, C(238, 236, 228))
    rect(c, x - 1, y + h, w + 2, 2, C(206, 200, 190))
    # ящик з квітами
    rect(c, x, y + h + 2, w, 5, WOOD[1]); rect(c, x, y + h + 2, w, 1, WOOD[3])
    rng = random.Random(x * 31 + y)
    for xx in range(x + 1, x + w - 1, 3):
        col = rng.choice([C(220, 60, 80), C(240, 130, 160), C(250, 200, 70)])
        px(c, xx, y + h, col); px(c, xx + 1, y + h + 1, col); px(c, xx, y + h + 1, LEAF[2]); px(c, xx + 1, y + h, LEAF[3])


def house():
    rng = random.Random(40)
    W, H = 240, 224
    c = canvas(W, H)
    wall_top, wall_bot = 124, 212
    # стіни
    plaster(c, 18, wall_top, 204, wall_bot - wall_top, rng)
    for x in (18, 216):  # кутові балки
        rect(c, x, wall_top, 6, wall_bot - wall_top, WOOD[1]); rect(c, x, wall_top, 2, wall_bot - wall_top, WOOD[2])
    rect(c, 18, wall_top, 204, 6, C(150, 130, 108))  # тінь від даху
    # цоколь з каменю
    for yy in range(200, wall_bot):
        for xx in range(18, 222):
            lx = (xx + (6 if (yy - 200) // 6 % 2 else 0)) % 12
            c[yy, xx] = C(80, 78, 84) if lx == 0 or (yy - 200) % 6 == 5 else ramp_pick(STONE[1:], 0.4 + rng.uniform(-0.15, 0.15), xx, yy)
    # дах (вальмовий, черепиця)
    roof_top, roof_bot = 22, 128
    pts = [(40, roof_top), (200, roof_top), (236, roof_bot), (4, roof_bot)]
    polygon(c, pts, TERRA[1])
    for yy in range(roof_top, roof_bot):
        t = (yy - roof_top) / (roof_bot - roof_top)
        xl, xr = 40 - 36 * t, 200 + 36 * t
        row = (yy - roof_top) // 8
        ly = (yy - roof_top) % 8
        for xx in range(int(xl), int(xr) + 1):
            lx = (xx + (7 if row % 2 else 0)) % 14
            if ly == 7:
                col = TERRA[0]
            elif lx == 0:
                col = TERRA[0]
            elif ly <= 1:
                col = TERRA[3]
            elif lx >= 11:
                col = TERRA[1]
            else:
                col = ramp_pick(TERRA[1:4], 0.6 - ly * 0.06 + rng.uniform(-0.1, 0.1), xx, yy)
            # бокові схили темніші
            if xx < 40 + (xl - 40) * 0 and False:
                pass
            if xx < xl + (40 - xl) * 0.999 or xx > xr - (xr - 200) * 0.999:
                col = (col.astype(int) * 0.78).astype(np.uint8); col[3] = 255
            px(c, xx, yy, col)
    rect(c, 40, roof_top - 4, 161, 5, C(96, 38, 32)); rect(c, 40, roof_top - 4, 161, 1, TERRA[3])  # гребінь
    rect(c, 4, roof_bot, 233, 4, WOOD[2]); rect(c, 4, roof_bot + 3, 233, 1, WOOD[0])  # карниз
    # мансардне вікно
    dx0 = 100
    plaster(c, dx0, 52, 40, 40, rng)
    polygon(c, [(dx0 - 6, 54), (dx0 + 20, 34), (dx0 + 46, 54)], TERRA[2])
    line(c, dx0 - 6, 54, dx0 + 20, 34, TERRA[0]); line(c, dx0 + 20, 34, dx0 + 46, 54, TERRA[0])
    window(c, dx0 + 9, 60, 22, 22, shutters=False)
    # димар
    for yy in range(4, 50):
        for xx in range(176, 194):
            brick = ((xx + (4 if (yy // 4) % 2 else 0)) % 8 == 0) or yy % 4 == 3
            c[yy, xx] = C(92, 50, 42) if brick else ramp_pick([C(136, 70, 54), C(160, 88, 66)], 0.5 + rng.uniform(-0.3, 0.3), xx, yy)
    rect(c, 174, 2, 22, 5, C(70, 66, 72)); rect(c, 174, 2, 22, 1, C(120, 118, 124))
    # вікна
    for wx in (34, 74, 146, 186):
        window(c, wx, 146, 22, 28)
    # двері з ганком
    rect(c, 106, 140, 28, 64, WOOD[0])
    for yy in range(143, 204):
        for xx in range(109, 131):
            c[yy, xx] = ramp_pick(WOOD[1:], 0.55 - (xx - 109) * 0.012 + rng.uniform(-0.06, 0.06), xx, yy)
    for (px0, py0) in [(112, 148), (121, 148), (112, 176), (121, 176)]:
        rect(c, px0, py0, 7, 22, WOOD[1]); rect(c, px0, py0, 7, 1, WOOD[0]); rect(c, px0, py0 + 21, 7, 1, WOOD[3])
    rect(c, 126, 172, 2, 3, C(232, 196, 90))
    # ліхтар біля дверей
    rect(c, 138, 150, 6, 9, C(40, 36, 40)); rect(c, 139, 152, 4, 5, C(255, 224, 140)); rect(c, 140, 147, 2, 3, C(40, 36, 40))
    outline(c)
    save(c, "house.png")


def terrace():
    rng = random.Random(41)
    W, H = 288, 88
    floor = canvas(W, H)
    for yy in range(0, 78):
        row = yy // 6
        for xx in range(W):
            seam = (xx + row * 37) % 72 == 0
            if yy % 6 == 5 or seam:
                floor[yy, xx] = WOOD[0]
            else:
                grain = 0.08 * math.sin(xx * 0.3 + row * 2.1)
                floor[yy, xx] = ramp_pick(WOOD[1:], 0.5 + grain + (0.15 if yy % 6 == 0 else 0) + rng.uniform(-0.06, 0.06), xx, yy)
    rect(floor, 0, 78, W, 6, WOOD[0]); rect(floor, 0, 78, W, 1, WOOD[2])
    # сходи посередині
    for k, yy in enumerate((78, 82)):
        rect(floor, 120, yy, 48, 4, WOOD[2 - k]); rect(floor, 120, yy, 48, 1, WOOD[3])
    # бокові перила (вид зверху — лінія стовпчиків)
    for xx in (0, W - 5):
        rect(floor, xx, 0, 5, 78, WOOD[1]); rect(floor, xx, 0, 1, 78, WOOD[3])
        for yy in range(0, 78, 16):
            rect(floor, xx - 1, yy, 7, 5, WOOD[2]); rect(floor, xx - 1, yy, 7, 1, WOOD[3])
    save(floor, "terrace_floor.png")

    rail = canvas(W, 30)
    gap = (118, 170)
    for xx in range(2, W - 2):
        if gap[0] <= xx < gap[1]:
            continue
        rect(rail, xx, 2, 1, 4, WOOD[2]); px(rail, xx, 2, WOOD[3]); px(rail, xx, 5, WOOD[0])
        rect(rail, xx, 22, 1, 3, WOOD[1])
        if xx % 7 == 0:
            rect(rail, xx, 6, 2, 16, WOOD[2]); px(rail, xx + 1, 6, WOOD[1])
    for xx in list(range(0, gap[0], 36)) + [gap[0] - 6, gap[1]] + list(range(gap[1] + 36, W - 6, 36)) + [W - 7]:
        rect(rail, xx, 0, 7, 28, WOOD[1]); rect(rail, xx, 0, 2, 28, WOOD[3]); rect(rail, xx + 5, 0, 2, 28, WOOD[0])
        rect(rail, xx - 1, 0, 9, 3, WOOD[2])
    outline(rail)
    save(rail, "terrace_rail.png")

    # стіл, стільці і парасоля
    f = canvas(80, 84)
    for sx in (10, 58):  # стільці
        rect(f, sx, 50, 12, 4, WOOD[2]); rect(f, sx, 40, 12, 10, WOOD[1])
        for yy in range(41, 50, 3):
            rect(f, sx + 1, yy, 10, 1, WOOD[3])
        rect(f, sx + 1, 54, 2, 12, WOOD[0]); rect(f, sx + 9, 54, 2, 12, WOOD[0])
    rect(f, 39, 20, 2, 46, C(200, 200, 200))  # жердина парасолі
    ellipse(f, 40, 56, 20, 7, WOOD[2]); ellipse(f, 40, 55, 18, 5, WOOD[3])
    rect(f, 30, 61, 3, 12, WOOD[0]); rect(f, 47, 61, 3, 12, WOOD[0])
    rect(f, 34, 50, 4, 5, C(240, 240, 240)); rect(f, 35, 48, 2, 2, C(240, 240, 240))  # чашки
    rect(f, 44, 51, 5, 4, C(200, 70, 60))
    for yy in range(2, 24):  # парасоля
        t = (yy - 2) / 22
        half = 4 + 34 * t ** 0.7
        for xx in range(int(40 - half), int(40 + half) + 1):
            stripe = int((xx - 40) / max(half, 1) * 4 + 4) % 2
            base = [C(196, 50, 50), C(236, 230, 220)][stripe]
            if yy > 20:
                base = (base.astype(int) * 0.8).astype(np.uint8); base[3] = 255
            f[yy, xx] = base
    outline(f)
    save(f, "terrace_furniture.png")

    pot = canvas(22, 32)
    polygon(pot, [(4, 18), (18, 18), (16, 30), (6, 30)], TERRA[2])
    rect(pot, 3, 17, 16, 3, TERRA[3]); rect(pot, 13, 20, 3, 10, TERRA[1])
    for (bx, by, r) in [(8, 12, 5), (14, 11, 5), (11, 7, 5)]:
        sphere(pot, bx, by, r, LEAF, edge=LEAF[0], rng=rng, noise=0.1)
    px(pot, 9, 8, C(240, 120, 150)); px(pot, 14, 6, C(240, 120, 150))
    outline(pot)
    save(pot, "plant_pot.png")


# ---------------------------------------------------------------- пікап болотного кольору
def car():
    """Пікап з подвійною кабіною і кунгом на кузові, болотний (оливковий). Вид збоку-згори, носом праворуч."""
    W_, H_ = 164, 84
    c = canvas(W_, H_)
    BODY = [C(40, 44, 26), C(60, 66, 38), C(82, 90, 52), C(108, 116, 70), C(150, 158, 104)]
    DARK = C(24, 24, 22)
    CHROME = [C(120, 124, 132), C(176, 180, 190), C(226, 230, 238)]
    # нижня частина кузова (високий кліренс)
    polygon(c, [(6, 40), (14, 34), (150, 34), (160, 42), (160, 60), (154, 64), (8, 64), (4, 56)], BODY[1])
    for yy in range(34, 64):
        for xx in range(4, 161):
            if c[yy, xx, 3]:
                v = 0.7 - (yy - 34) / 30 * 0.6 + (0.2 if 37 <= yy <= 38 else 0)
                c[yy, xx] = ramp_pick(BODY[:4], v, xx, yy)
    line(c, 10, 44, 156, 44, BODY[4])  # блиск уздовж борту
    # кунг (жорстка кришка над кузовом) — задня частина, вище кабіни ззаду
    polygon(c, [(6, 34), (8, 16), (60, 15), (62, 34)], BODY[2])
    for yy in range(16, 34):
        for xx in range(7, 62):
            if tuple(c[yy, xx][:3]) == tuple(BODY[2][:3]):
                c[yy, xx] = ramp_pick(BODY[1:4], 0.65 - (yy - 16) * 0.02, xx, yy)
    polygon(c, [(12, 31), (14, 19), (54, 18), (56, 31)], C(34, 44, 56))  # бокове вікно кунга
    line(c, 14, 20, 54, 19, C(90, 110, 130))
    line(c, 60, 15, 62, 34, BODY[0])
    # подвійна кабіна
    polygon(c, [(62, 34), (66, 12), (112, 10), (130, 34)], BODY[2])
    for yy in range(10, 34):
        for xx in range(62, 131):
            if tuple(c[yy, xx][:3]) == tuple(BODY[2][:3]):
                c[yy, xx] = ramp_pick(BODY[1:4], 0.7 - (yy - 10) * 0.015, xx, yy)
    for (x0, x1) in ((67, 88), (92, 122)):  # два вікна (задні й передні двері)
        top = 14
        polygon(c, [(x0, 32), (x0 + (2 if x0 == 67 else 0), top), (x1 - (12 if x1 == 122 else 0), top), (x1, 32)], C(30, 40, 54))
    for yy in range(14, 33):
        for xx in range(66, 124):
            if tuple(c[yy, xx][:3]) == (30, 40, 54):
                v = 0.3 + (33 - yy) / 30 + (0.35 if ((xx + yy) // 5) % 6 == 0 else 0)
                c[yy, xx] = ramp_pick([C(26, 34, 46), C(44, 58, 78), C(72, 92, 120), C(120, 144, 170)], v, xx, yy)
    rect(c, 89, 13, 3, 21, BODY[0])  # стійка між дверима
    rect(c, 70, 8, 40, 2, CHROME[0]); rect(c, 72, 7, 2, 2, CHROME[1]); rect(c, 106, 7, 2, 2, CHROME[1])  # рейлінги
    line(c, 66, 11, 112, 9, BODY[4])
    # капот
    polygon(c, [(126, 34), (130, 27), (152, 30), (160, 40), (150, 34)], BODY[2])
    line(c, 132, 29, 152, 32, BODY[4])
    # двері: шви, ручки, дзеркало (хром)
    for xx in (90, 124):
        line(c, xx, 34, xx - 1, 58, BODY[0])
    line(c, 62, 34, 62, 58, BODY[0])
    rect(c, 78, 40, 6, 2, CHROME[1]); rect(c, 108, 40, 6, 2, CHROME[1])
    rect(c, 122, 26, 8, 6, CHROME[1]); rect(c, 123, 26, 6, 1, CHROME[2]); rect(c, 122, 31, 8, 1, CHROME[0])
    # фари, решітка, протитуманка, бампер
    polygon(c, [(148, 38), (159, 41), (158, 45), (147, 43)], C(230, 232, 210)); px(c, 156, 42, C(255, 255, 240))
    rect(c, 156, 46, 5, 8, DARK); line(c, 156, 46, 156, 53, CHROME[0])
    ellipse(c, 155, 58, 2.5, 2, CHROME[1]); px(c, 155, 58, C(250, 250, 230))
    rect(c, 2, 40, 5, 6, C(170, 30, 30)); rect(c, 3, 40, 2, 2, C(240, 100, 90))  # стоп-сигнал
    rect(c, 2, 56, 8, 5, DARK)
    # розширювачі арок і колеса (великі, позашляхові)
    for wx in (34, 132):
        ellipse(c, wx, 62, 17, 15, DARK)
        ellipse(c, wx, 64, 14, 14, C(18, 18, 18))
        for k in range(12):  # протектор
            a_ = k * math.pi / 6
            px(c, int(wx + math.cos(a_) * 13), int(64 + math.sin(a_) * 13), C(48, 48, 48))
        ellipse(c, wx, 64, 8.5, 8.5, CHROME[0])
        ellipse(c, wx - 1, 63, 7, 7, CHROME[1])
        for k in range(6):
            a_ = k * math.pi / 3 + 0.2
            line(c, wx, 64, wx + math.cos(a_) * 7, 64 + math.sin(a_) * 7, CHROME[0])
        ellipse(c, wx, 64, 2, 2, C(60, 62, 70))
    rect(c, 50, 60, 66, 3, DARK)  # поріг
    outline(c)
    shadow(c, 84, 78, 78, 6, 90)
    save(c, "car.png")


# ---------------------------------------------------------------- персонажі та предмети
def slime():
    sheet = canvas(64, 28)
    GOO = [C(30, 100, 60), C(56, 150, 70), C(96, 196, 84), C(160, 230, 120)]
    for fr in range(2):
        c = canvas(32, 28)
        rx, ry = (12, 10) if fr == 0 else (14, 8)
        cy = 26 - ry
        rng = random.Random(60)
        sphere(c, 16, cy, rx, GOO, rng=rng, noise=0.05, ry=ry)
        rect(c, 16 - rx + 2, 25, 2 * rx - 4, 1, GOO[0])
        ellipse(c, 11, cy - ry * 0.45, 3, 2, GOO[3]); px(c, 10, int(cy - ry * 0.6), C(240, 255, 240))
        for ex in (12, 20):
            rect(c, ex - 1, int(cy) - 1, 3, 4, C(250, 250, 250)); rect(c, ex, int(cy), 2, 3, C(20, 20, 30))
        rect(c, 14, int(cy) + 4, 4, 1, GOO[0])
        outline(c)
        shadow(c, 16, 26, rx + 1, 2)
        sheet[:, fr * 32:(fr + 1) * 32] = c
    save(sheet, "slime.png")


def npc():
    """Дід Петро — сусід з квестом і скупник риби."""
    sheet = canvas(64, 52)
    SK = [C(196, 136, 110), C(226, 172, 142), C(244, 196, 166)]
    for fr in range(2):
        c = canvas(32, 52)
        b = 1 if fr else 0
        rect(c, 9, 46, 6, 4, C(52, 36, 28)); rect(c, 17, 46, 6, 4, C(52, 36, 28))  # чоботи
        for yy in range(32, 46):  # штани
            rect(c, 10, yy, 5, 1, C(70, 76, 96)); rect(c, 17, yy, 5, 1, C(70, 76, 96))
            px(c, 14, yy, C(50, 54, 72)); px(c, 17, yy, C(86, 92, 112))
        for yy in range(17 + b, 33):  # сорочка в клітинку
            for xx in range(7, 25):
                chk = ((xx // 2) + (yy // 2)) % 2
                c[yy, xx] = C(170, 50, 46) if chk else C(120, 34, 36)
        for yy in range(17 + b, 33):  # жилетка
            rect(c, 7, yy, 5, 1, C(52, 84, 58)); rect(c, 20, yy, 5, 1, C(52, 84, 58))
            px(c, 7, yy, C(72, 110, 76))
        rect(c, 7, 31, 18, 2, C(60, 40, 30)); rect(c, 15, 31, 2, 2, C(200, 170, 80))
        for (ax, sh) in ((3, 0), (25, 1)):  # руки
            for yy in range(18 + b, 30):
                for xx in range(ax, ax + 4):
                    c[yy, xx] = C(150, 42, 40) if ((xx + yy) // 2) % 2 else C(110, 32, 34)
            rect(c, ax, 30, 4, 3, SK[1])
        for yy in range(4 + b, 18 + b):  # голова
            for xx in range(9, 23):
                v = 0.7 - (xx - 9) * 0.035
                c[yy, xx] = ramp_pick(SK, v, xx, yy)
        rect(c, 12, 10 + b, 2, 2, C(40, 34, 40)); rect(c, 18, 10 + b, 2, 2, C(40, 34, 40))
        px(c, 12, 10 + b, C(240, 240, 240))
        rect(c, 15, 11 + b, 2, 3, SK[0])
        for yy in range(13 + b, 21 + b):  # біла борода
            w = 7 - max(0, yy - (17 + b))
            rect(c, 16 - w, yy, 2 * w, 1, C(232, 232, 226))
            px(c, 16 - w, yy, C(196, 196, 192))
        rect(c, 13, 14 + b, 6, 1, C(200, 200, 196))
        rect(c, 8, 2 + b, 16, 5, C(92, 82, 70)); rect(c, 8, 2 + b, 16, 1, C(120, 108, 92))  # кашкет
        rect(c, 14, 6 + b, 12, 2, C(70, 62, 54))
        outline(c)
        shadow(c, 16, 50, 10, 2)
        sheet[:, fr * 32:(fr + 1) * 32] = c
    save(sheet, "npc.png")


def bottle():
    """Пуста 2-літрова пластикова пляшка (баклажка)."""
    c = canvas(12, 28)
    PET = [C(76, 40, 18), C(112, 64, 28), C(150, 94, 40), C(196, 140, 70)]
    rect(c, 4, 1, 4, 3, C(200, 40, 40)); rect(c, 4, 1, 4, 1, C(240, 100, 90))  # кришка
    rect(c, 4, 4, 4, 2, PET[2])
    polygon(c, [(4, 6), (8, 6), (10, 11), (2, 11)], PET[1])
    for yy in range(11, 26):
        for xx in range(2, 10):
            c[yy, xx] = ramp_pick(PET, 0.75 - (xx - 2) * 0.09, xx, yy)
    rect(c, 2, 14, 8, 6, C(236, 220, 160)); rect(c, 2, 16, 8, 2, C(200, 40, 40))  # етикетка
    rect(c, 3, 11, 1, 13, C(226, 186, 120))  # відблиск
    rect(c, 2, 25, 8, 1, PET[0])
    outline(c)
    save(c, "bottle.png")


def fish_icons():
    """Іконки улову: карась, окунь, щука, сом, старий кросівок."""
    sheet = canvas(32 * 5, 16)

    def fish(ox, body, belly, fin, length, height, stripes=False, spots=False, whiskers=False):
        c = canvas(32, 16)
        cx = 15
        ellipse(c, cx, 8, length / 2, height / 2, body)
        for xx in range(int(cx - length / 2), int(cx + length / 2) + 1):
            for yy in range(8, 12):
                if c[yy, xx, 3]:
                    c[yy, xx] = belly
        polygon(c, [(cx - length / 2 + 2, 8), (cx - length / 2 - 5, 3), (cx - length / 2 - 5, 13)], fin)
        polygon(c, [(cx - 3, 8 - height / 2 + 1), (cx + 1, 8 - height / 2 - 3), (cx + 4, 8 - height / 2 + 1)], fin)
        if stripes:
            for k in range(3):
                line(c, cx - 4 + k * 4, 5, cx - 5 + k * 4, 10, C(40, 60, 40))
        if spots:
            for (sx, sy) in [(cx - 5, 6), (cx, 7), (cx + 4, 6), (cx - 2, 9)]:
                px(c, sx, sy, C(200, 210, 140))
        if whiskers:
            line(c, cx + length / 2, 9, cx + length / 2 + 3, 12, C(40, 40, 40))
        px(c, int(cx + length / 2 - 3), 7, C(250, 250, 250)); px(c, int(cx + length / 2 - 3), 8, C(10, 10, 10))
        outline(c)
        sheet[:, ox:ox + 32] = c

    fish(0, C(196, 160, 60), C(230, 200, 110), C(200, 120, 60), 16, 9)
    fish(32, C(90, 130, 70), C(200, 200, 140), C(210, 70, 50), 16, 8, stripes=True)
    fish(64, C(70, 110, 70), C(190, 200, 150), C(90, 120, 70), 24, 6, spots=True)
    fish(96, C(60, 60, 70), C(120, 118, 120), C(50, 50, 60), 22, 8, whiskers=True)
    c = canvas(32, 16)  # кросівок
    polygon(c, [(6, 6), (14, 4), (18, 8), (26, 10), (26, 13), (6, 13)], C(40, 40, 48))
    rect(c, 6, 12, 21, 2, C(220, 224, 230)); line(c, 12, 6, 16, 9, C(200, 200, 200))
    outline(c)
    sheet[:, 128:160] = c
    save(sheet, "fish.png")


def small_items():
    c = canvas(14, 14)  # монета
    sphere(c, 7, 7, 6, [C(170, 110, 30), C(220, 160, 40), C(250, 210, 80), C(255, 244, 170)])
    rect(c, 6, 4, 2, 6, C(180, 120, 30))
    outline(c)
    save(c, "coin.png")
    b = canvas(8, 12)  # поплавок
    rect(b, 3, 0, 2, 3, C(240, 240, 240))
    ellipse(b, 4, 6, 3, 3, C(220, 40, 40)); rect(b, 1, 7, 6, 2, C(240, 240, 240))
    outline(b)
    save(b, "bobber.png")
    h = canvas(24, 11)  # серця для інтерфейсу: повне і порожнє
    shape = ["01100110", "11111111", "11111111", "11111111", "01111110", "00111100", "00011000"]
    for k, (col, hi) in enumerate([(C(220, 50, 70), C(255, 150, 160)), (C(60, 50, 70), C(90, 80, 100))]):
        for y, row in enumerate(shape):
            for x, ch in enumerate(row):
                if ch == "1":
                    h[y + 2, k * 12 + x + 2] = col
        h[3, k * 12 + 3] = hi; h[4, k * 12 + 3] = hi
    outline(h)
    save(h, "heart.png")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ground(); nature(); pond(); house(); terrace(); car()
    slime(); npc(); fish_icons(); small_items()
    print("ok")
