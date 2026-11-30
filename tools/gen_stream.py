"""Іконки кнопок стріму (лайк/бан) + запасний намальований варіант кімнати.
Запуск: python3 tools/gen_stream.py
Героя для камери вирізаємо з великої фігури на референсі (та сама картинка, що для cut_reference.py)."""
import math, os, random, sys
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gen_world import C, canvas, save, rect, px, ramp_pick, sphere, ellipse, polygon, line, outline, OUTLINE

W, H = 480, 270
PINK = [C(70, 16, 52), C(120, 26, 86), C(196, 46, 140), C(255, 90, 200), C(255, 170, 236)]
WALL = [C(34, 14, 36), C(48, 20, 50), C(62, 26, 64), C(80, 34, 82)]


def glow(c, x, y, w, h, col, radius=10, strength=0.55):
    """М'яке неонове світіння навколо прямокутника."""
    H_, W_ = c.shape[:2]
    for yy in range(max(0, y - radius), min(H_, y + h + radius)):
        for xx in range(max(0, x - radius), min(W_, x + w + radius)):
            dx = max(x - xx, 0, xx - (x + w - 1))
            dy = max(y - yy, 0, yy - (y + h - 1))
            d = math.hypot(dx, dy)
            if d < radius:
                k = strength * (1 - d / radius) ** 2
                c[yy, xx, :3] = np.clip(c[yy, xx, :3] * (1 - k) + np.array(col[:3]) * k, 0, 255)


def room():
    rng = random.Random(4)
    c = canvas(W, H)
    for y in range(H):  # стіна: темна, рожевіє до низу
        for x in range(W):
            v = 0.25 + 0.45 * (y / H) + 0.08 * math.sin(x * 0.02) + rng.uniform(-0.04, 0.04)
            c[y, x] = ramp_pick(WALL, v, x, y)
    rect(c, 0, 0, 64, 270, C(40, 22, 44))  # двері зліва
    for y in range(20, 250, 3):
        rect(c, 4, y, 56, 1, C(46, 26, 50))
    glow(c, 0, 0, 6, 270, PINK[3], 22, 0.6)
    # біла дошка зліва з каракулями
    rect(c, 70, 40, 90, 70, C(206, 200, 214)); rect(c, 70, 40, 90, 2, C(240, 236, 244)); rect(c, 70, 108, 90, 2, C(140, 130, 150))
    for k in range(6):
        x0 = 78 + k * 13
        for j in range(5):
            line(c, x0 + j * 2, 60 + (j % 2) * 4, x0 + j * 2 + 2, 64 - (j % 2) * 4, C(150, 60, 70))
    for k in range(5):
        x0 = 80 + k * 15
        for j in range(5):
            line(c, x0 + j * 2, 82 + (j % 2) * 4, x0 + j * 2 + 2, 86 - (j % 2) * 4, C(150, 60, 70))
    # неонова «зірка» на стіні
    cx, cy = 186, 54
    for k in range(16):
        a = k * math.pi / 8
        r = 18 if k % 2 == 0 else 9
        line(c, cx, cy, cx + math.cos(a) * r, cy + math.sin(a) * r, C(90, 110, 220) if k % 2 else C(240, 170, 60))
    ellipse(c, cx, cy, 5, 5, C(60, 70, 160))
    # постер по центру (абстрактний, неоновий)
    rect(c, 214, 4, 54, 50, C(30, 18, 40)); rect(c, 218, 8, 46, 42, C(70, 30, 80))
    polygon(c, [(222, 46), (241, 12), (260, 46)], C(170, 50, 140)); polygon(c, [(232, 46), (241, 28), (250, 46)], C(255, 120, 210))
    glow(c, 214, 4, 54, 50, PINK[2], 8, 0.35)
    # полиці з LED справа
    for sx, sy, w, h in [(300, 40, 120, 26), (300, 72, 120, 26), (300, 104, 120, 26), (300, 136, 120, 26)]:
        rect(c, sx, sy, w, h, C(24, 10, 26))
        rect(c, sx, sy + h - 3, w, 3, C(250, 120, 220))
        glow(c, sx, sy + h - 3, w, 3, PINK[3], 9, 0.5)
        for k in range(4):  # дрібнички на полицях
            ix = sx + 8 + k * 28 + rng.randint(0, 6)
            ih = rng.randint(8, 16)
            col = rng.choice([C(80, 60, 90), C(140, 120, 70), C(60, 90, 120), C(150, 60, 80)])
            rect(c, ix, sy + h - 3 - ih, rng.randint(6, 12), ih, col)
    # коробки і пакети внизу справа
    for bx, by, bw, bh in [(300, 190, 60, 40), (352, 200, 70, 50), (420, 180, 60, 70), (330, 160, 50, 32)]:
        rect(c, bx, by, bw, bh, C(150, 104, 70)); rect(c, bx, by, bw, 3, C(186, 140, 96)); rect(c, bx + bw // 2 - 2, by, 4, bh, C(196, 176, 140))
    polygon(c, [(380, 170), (440, 160), (446, 196), (372, 204)], C(210, 50, 60))  # червоний пакет
    for k in range(4):
        line(c, 386 + k * 12, 176, 392 + k * 12, 196, C(250, 240, 240))
    # вазон з пальмою справа
    rect(c, 448, 214, 26, 40, C(40, 34, 40)); rect(c, 448, 214, 26, 3, C(70, 64, 70))
    for k in range(9):
        a = -math.pi / 2 + (k - 4) * 0.33
        L = 60 + rng.randint(-10, 14)
        for t in range(L):
            x = 461 + math.cos(a) * t + math.sin(t * 0.1) * 3
            y = 214 + math.sin(a) * t + (t / L) ** 2 * 26
            px(c, int(x), int(y), C(20, 50, 30)); px(c, int(x) + 1, int(y), C(30, 70, 40))
            if t % 4 == 0:
                line(c, x, y, x + math.cos(a + 1.2) * 6, y + math.sin(a + 1.2) * 6 + 3, C(26, 64, 36))
                line(c, x, y, x + math.cos(a - 1.2) * 6, y + math.sin(a - 1.2) * 6 + 3, C(26, 64, 36))
    # рожеве LED-світло з кутів
    glow(c, 290, 0, 10, 270, PINK[3], 26, 0.35)
    # спинка ігрового крісла за героєм
    polygon(c, [(186, 60), (294, 60), (300, 200), (180, 200)], C(20, 18, 24))
    rect(c, 200, 70, 80, 6, C(36, 32, 40))
    save(c, "stream_room.png")


def hero(ref):
    """Великий герой з референсу: голова і торс, ~150 px заввишки."""
    a = np.asarray(Image.open(ref).convert("RGB")).astype(int)
    sat = a.max(2) - a.min(2)
    lum = a.mean(2)
    lab, _ = ndimage.label((sat < 16) & (lum > 128))
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    fg = ndimage.binary_opening(~np.isin(lab, list(edge)), iterations=2)
    figs, n = ndimage.label(fg)
    sizes = ndimage.sum(fg, figs, range(1, n + 1))
    big = int(np.argmax(sizes)) + 1
    sl = ndimage.find_objects(figs)[big - 1]
    y0, y1 = sl[0].start, sl[0].start + int((sl[0].stop - sl[0].start) * 0.62)  # голова + торс + руки
    x0, x1 = sl[1].start, sl[1].stop
    crop = np.dstack([a[y0:y1, x0:x1], (figs[y0:y1, x0:x1] == big) * 255]).astype(float)
    crop[..., :3] *= crop[..., 3:4] / 255
    h = 160
    w = round(crop.shape[1] * h / crop.shape[0])
    small = np.asarray(Image.fromarray(crop.astype(np.uint8), "RGBA").resize((w, h), Image.BOX)).astype(float)
    al = small[..., 3:4]
    rgb = np.where(al > 0, small[..., :3] * 255 / np.maximum(al, 1), 0)
    c = np.dstack([np.clip(rgb, 0, 255), (al[..., 0] > 110) * 255]).astype(np.uint8)
    # рожеве підсвічування з боків (як у кімнаті)
    for x in range(w):
        k = max(0.0, (abs(x - w / 2) / (w / 2)) - 0.55) * 0.5
        m = c[:, x, 3] > 0
        c[m, x, :3] = np.clip(c[m, x, :3] * (1 - k) + np.array([255, 90, 200]) * k, 0, 255).astype(np.uint8)
    # навушники: дуга над головою і чашки на вухах
    out = np.zeros((h + 10, w + 20, 4), dtype=np.uint8)
    out[10:, 10:w + 10] = c
    ys, xs = np.nonzero(c[:70, :, 3] > 0)
    top = ys.min()
    head = xs[ys < top + 40]
    hx0, hx1 = head.min() + 10, head.max() + 10
    hcx = (hx0 + hx1) / 2
    hr = (hx1 - hx0) / 2 + 3
    for t in range(0, 181, 2):
        ang = math.radians(t)
        x = hcx - math.cos(ang) * hr
        y = 10 + top + 22 - math.sin(ang) * (hr * 0.75)
        rect(out, int(x) - 1, int(y) - 1, 4, 4, C(28, 26, 32))
    for sx in (hx0 - 3, hx1 - 6):
        rect(out, int(sx), 10 + top + 22, 10, 18, C(22, 20, 26)); rect(out, int(sx) + 2, 10 + top + 24, 2, 12, C(70, 66, 80))
    outline(out)
    save(out, "stream_hero.png")
    print("герой у камері:", out.shape[1], "x", out.shape[0])


def desk_and_mic():
    c = canvas(W, 70)
    rect(c, 0, 20, W, 50, C(20, 18, 26))  # стіл
    rect(c, 0, 20, W, 2, C(60, 54, 70))
    # килимок з «хвилями»
    for y in range(28, 70):
        for x in range(40, 440):
            v = 0.5 + 0.3 * math.sin(x * 0.03 + y * 0.12) + 0.2 * math.sin(x * 0.011 - y * 0.05)
            c[y, x] = ramp_pick([C(20, 26, 70), C(40, 56, 130), C(70, 100, 190), C(130, 160, 230)], v * 0.7, x, y)
    rect(c, 40, 27, 400, 1, C(90, 110, 170))
    # руки героя на столі
    for hx in (150, 300):
        sphere(c, hx, 40, 13, [C(180, 120, 100), C(220, 160, 134), C(240, 190, 160)], ry=9)
        for k in range(4):
            line(c, hx - 8 + k * 5, 34, hx - 8 + k * 5, 46, C(170, 110, 92))
    # аркуш паперу в руках (як на скриншоті)
    polygon(c, [(170, 46), (300, 30), (310, 62), (180, 70)], C(220, 214, 240))
    for k in range(6):
        line(c, 190, 50 + k * 3, 290, 38 + k * 3, C(150, 146, 180))
    save(c, "stream_desk.png")
    m = canvas(140, 120)  # мікрофон на кронштейні (зліва)
    line(m, 0, 30, 70, 20, C(30, 28, 34)); line(m, 0, 31, 70, 21, C(30, 28, 34)); line(m, 0, 32, 70, 22, C(50, 48, 56))
    line(m, 70, 20, 100, 60, C(30, 28, 34)); line(m, 71, 20, 101, 60, C(50, 48, 56))
    for y in range(52, 112):
        w = 9 if y < 100 else 7
        rect(m, 96 - w // 2 + (y - 52) // 12, y, w * 2, 1, C(26, 24, 30) if y % 4 else C(46, 44, 52))
    ellipse(m, 104, 56, 10, 6, C(46, 44, 52))
    outline(m)
    save(m, "stream_mic.png")


def icons():
    like = canvas(32, 32)  # великий палець вгору
    rect(like, 6, 14, 6, 14, C(240, 250, 240))
    polygon(like, [(12, 14), (17, 4), (21, 5), (20, 13), (27, 13), (28, 17), (26, 28), (12, 28)], C(250, 255, 250))
    for y in (17, 21, 25):
        rect(like, 20, y, 8, 1, C(170, 200, 170))
    outline(like)
    save(like, "icon_like.png")
    ban = canvas(32, 32)  # молоток бану
    polygon(ban, [(4, 9), (14, 3), (20, 13), (10, 19)], C(250, 240, 240))
    line(ban, 15, 13, 27, 27, C(250, 240, 240)); line(ban, 16, 12, 28, 26, C(250, 240, 240)); line(ban, 14, 14, 26, 28, C(250, 240, 240))
    outline(ban)
    save(ban, "icon_ban.png")


if __name__ == "__main__":
    # кімнату тепер ріже tools/gen_stream_room.py з референсу; тут — лише іконки кнопок
    # (room/hero/desk_and_mic лишились як запасний намальований варіант)
    icons()
    print("ok")
