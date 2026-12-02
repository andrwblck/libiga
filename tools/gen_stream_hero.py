"""Герой у худі для кімнати стріму (вид з камери): assets/stream_head.png і stream_torso.png.
Голова (каптур, маска, очі) — з референсу tools/hero_ref/hoodie_sheet.jpg, тулуб у чорному худі
домальовуємо: рукави тягнуться до кистей, що лежать на мишці й клавіатурі (кисті — на фоні кімнати).

Запуск: python3 tools/gen_stream_hero.py   (потрібні pillow, numpy, scipy)
Друкує прямокутники для scripts/stream.gd (HEAD_RECT, TORSO_RECT, NECK)."""
import os
import numpy as np
from PIL import Image

import hero_hoodie as hh

ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
HEAD_W = 88                     # ширина голови в кімнаті (як у попереднього стрімера)
NECK = (244, 178)               # де шия на фоні кімнати
TORSO = (174, 168, 144, 64)     # x, y, w, h шару тулуба на фоні кімнати
HANDS = [((186, 220), (198, 188)), ((290, 220), (290, 188))]   # (кисть, плече) лівої і правої руки

BLACK, BLACK_L, BLACK_LL = (28, 28, 34, 255), (46, 46, 56, 255), (70, 70, 84, 255)
INK = (14, 12, 18, 255)
STRING = (176, 178, 188, 255)


def head():
    src = hh.cut_frames()[0]                     # стоїть, анфас-3/4
    h, w = src.shape[:2]
    a = src[..., 3] > 0
    # голова — верхня частина до плечей: шукаємо рядок, де фігура різко ширшає (плечі)
    widths = a.sum(axis=1)
    top = np.nonzero(widths)[0][0]
    cut = top + int(h * 0.36)
    hd = src[top:cut]
    xs = np.nonzero(hd[..., 3].any(axis=0))[0]
    hd = hd[:, xs.min():xs.max() + 1]
    scale = hd.shape[1] / HEAD_W
    if scale >= 1.0:
        small = hh.shrink(hd, scale)
    else:  # референс менший — збільшуємо «по пікселях»
        im = Image.fromarray(hd, "RGBA").resize((HEAD_W, round(hd.shape[0] / scale)), Image.NEAREST)
        small = np.asarray(im).copy()
        small[..., 3] = np.where(small[..., 3] > 127, 255, 0)
    small = hh.outline(np.pad(small, ((1, 1), (1, 1), (0, 0))))
    return small


def thick_line(im, a, b, r, col):
    (x0, y0), (x1, y1) = a, b
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    H, W = im.shape[:2]
    for i in range(n + 1):
        t = i / max(n, 1)
        cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        for y in range(int(cy - r), int(cy + r) + 1):
            for x in range(int(cx - r), int(cx + r) + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and 0 <= x < W and 0 <= y < H:
                    im[y, x] = col


def torso():
    X, Y, W, H = TORSO
    im = np.zeros((H, W, 4), np.uint8)
    loc = lambda p: (p[0] - X, p[1] - Y)
    cx = NECK[0] - X
    # корпус: від шиї плечі розходяться донизу, до стола
    for y in range(4, H - 6):
        half = min(58, 22 + y * 2.0)
        im[y, max(0, int(cx - half)):min(W, int(cx + half))] = BLACK
    im[18:H - 6, cx - 52:cx - 48] = BLACK_L                         # світло зліва
    # руки: від плечей уздовж тіла до кистей, з темною лінією-згином, щоб відділялись від корпусу
    for k, (hand, sh) in enumerate(HANDS):
        inner = 7 if k == 0 else -7          # згин руки — з боку тіла
        hx, hy = loc(hand)
        sx, sy = loc(sh)
        thick_line(im, (sx + inner, sy + 6), (hx + inner, hy - 9), 0.6, BLACK_LL)
        thick_line(im, (sx - inner // 2, sy + 2), (hx - inner // 2, hy - 9), 0.6, BLACK_L)
        im[hy - 9:hy - 4, hx - 7:hx + 8] = BLACK_LL                 # манжет
        im[hy - 9, hx - 7:hx + 8] = (96, 96, 110, 255)
    # каптур на плечах і шнурки
    thick_line(im, (cx - 20, 8), (cx + 20, 8), 5, BLACK_L)
    thick_line(im, (cx - 13, 11), (cx + 13, 11), 3, BLACK)
    for dx in (-6, 6):
        for y in range(12, 32):
            im[y, cx + dx] = STRING
        im[31:34, cx + dx - 1:cx + dx + 2] = STRING
    im[40, cx - 17:cx + 17] = BLACK_LL                               # кишеня-кенгуру
    im[40:H - 8, cx - 17] = BLACK_LL
    im[40:H - 8, cx + 16] = BLACK_LL
    a = im[..., 3] > 0
    n = np.zeros_like(a)
    n[1:] |= a[:-1]; n[:-1] |= a[1:]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
    im[n & ~a] = INK
    return im


def main():
    hd = head()
    Image.fromarray(hd, "RGBA").save(os.path.join(ASSETS, "stream_head.png"))
    to = torso()
    Image.fromarray(to, "RGBA").save(os.path.join(ASSETS, "stream_torso.png"))
    hx = NECK[0] - hd.shape[1] // 2
    hy = NECK[1] + 4 - hd.shape[0]
    print("HEAD_RECT := Rect2(%d, %d, %d, %d)" % (hx, hy, hd.shape[1], hd.shape[0]))
    print("TORSO_RECT := Rect2(%d, %d, %d, %d)" % TORSO)


if __name__ == "__main__":
    main()
