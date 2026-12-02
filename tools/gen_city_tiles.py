"""Текстури землі для міста (assets/city/tiles.png): рядок = тип землі (як у gen_city.py), 4 варіанти по 32x32.
Бортики й береги малює шейдер (scripts/city_ground.gdshader). Запуск: python3 tools/gen_city_tiles.py"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(HERE, "..", "assets")
T = 32
TYPES = 11
EDGED = {1, 2, 3, 4, 5}
rng = np.random.default_rng(11)
ground = np.asarray(Image.open(os.path.join(A, "ground.png")).convert("RGB")).astype(int)
gtile = lambda i: ground[:, i * T:(i + 1) * T].copy()


def noise_tile(base, spread, k=1):
    t = np.zeros((T, T, 3), int) + np.array(base)
    n = rng.integers(-spread, spread + 1, size=(T // k, T // k, 1))
    n = np.repeat(np.repeat(n, k, 0), k, 1)
    return np.clip(t + n, 0, 255)


def speckle(t, col, p):
    m = rng.random((T, T)) < p
    t[m] = col
    return t


def road(i):
    t = noise_tile((80, 84, 94), 4, 2)
    return speckle(t, (226, 232, 240), 0.05)


def street(i):
    t = noise_tile((196, 202, 212), 4, 2)                  # укатаний сніг
    m = rng.random((T, T)) < 0.05
    t[m] = (172, 178, 192)                                  # сліди
    return speckle(t, (236, 240, 246), 0.06)


def paver(i):
    t = gtile(8)                                            # плитка з ground.png
    return speckle(t, (240, 244, 250), 0.12)


def track(i):
    t = gtile(9)
    return speckle(t, (236, 240, 246), 0.2)


def ice(i):
    t = noise_tile((172, 208, 232), 3, 4)
    yy, xx = np.mgrid[0:T, 0:T]
    for _ in range(2):                                      # тріщини
        a, b = rng.uniform(-1, 1), rng.integers(0, T)
        line = np.abs(yy - (a * (xx - 16) + b)) < 0.6
        t[line] = (214, 234, 246)
    m = rng.random((T, T)) < 0.04
    t[m] = (236, 244, 250)                                   # снігові латки
    return t


def field(i):
    t = gtile(i % 4)
    for y in range(3, T, 8):                                 # борозни під снігом
        t[y, :] = (206, 214, 224)
        t[y + 1, ::3] = (184, 172, 160)
    return t


def grass(i):
    return gtile(4 + i % 2) if i % 2 == 0 else gtile(5)


def forest(i):
    t = gtile(i % 4)
    m = rng.random((T, T)) < 0.05
    t[m] = (190, 198, 214)                                   # тіні від дерев
    for _ in range(2):
        x, y = rng.integers(2, T - 6), rng.integers(2, T - 3)
        t[y, x:x + 4] = (112, 86, 66)                         # гілочки
    return t


def yard(i):
    t = noise_tile((184, 188, 196), 3, 2)
    t[::16, :] = (156, 160, 170)
    t[:, ::16] = (156, 160, 170)
    return speckle(t, (234, 238, 244), 0.1)


def cemetery(i):
    t = gtile(i % 4)
    if i % 2 == 0:                                           # хрестик
        x, y = 12 + i, 8
        t[y:y + 10, x:x + 2] = (90, 84, 92)
        t[y + 3:y + 5, x - 3:x + 5] = (90, 84, 92)
        t[y + 10:y + 12, x - 2:x + 4] = (230, 236, 244)
    return t


def snow(i):
    return gtile(i % 4)


MAKERS = [snow, road, street, paver, track, ice, field, grass, forest, yard, cemetery]
BANK = (234, 240, 248)
BANK_SH = (206, 214, 228)
SHORE_SH = (150, 176, 200)


def edged(base, mask, is_ice):
    """Сніговий бортик (або берег) з тих боків, де сусід іншого типу."""
    t = base.copy()
    edge = np.zeros((T, T), bool)
    sh = np.zeros((T, T), bool)
    wob = rng.integers(0, 2, size=T)
    w = 4
    for bit, sel in ((1, lambda d: (slice(0, d), slice(None))), (4, lambda d: (slice(T - d, T), slice(None))),
                     (8, lambda d: (slice(None), slice(0, d))), (2, lambda d: (slice(None), slice(T - d, T)))):
        if mask & bit:
            continue
        for k in range(T):
            d = w + wob[k]
            if bit in (1, 4):
                ys = range(0, d) if bit == 1 else range(T - d, T)
                for y in ys:
                    edge[y, k] = True
                sh[(d if bit == 1 else T - d - 1), k] = True
            else:
                xs = range(0, d) if bit == 8 else range(T - d, T)
                for x in xs:
                    edge[k, x] = True
                sh[k, (d if bit == 8 else T - d - 1)] = True
    t[sh & ~edge] = SHORE_SH if is_ice else BANK_SH
    t[edge] = BANK
    sp = edge & (rng.random((T, T)) < 0.08)
    t[sp] = (214, 222, 236)
    return t


def main():
    atlas = np.zeros((TYPES * T, 4 * T, 3), np.uint8)
    for ty, make in enumerate(MAKERS):
        for col in range(4):
            base = make(col)
            atlas[ty * T:(ty + 1) * T, col * T:(col + 1) * T] = np.clip(base, 0, 255)
    os.makedirs(os.path.join(A, "city"), exist_ok=True)
    Image.fromarray(atlas, "RGB").save(os.path.join(A, "city", "tiles.png"))
    print("ok", atlas.shape)


if __name__ == "__main__":
    main()
