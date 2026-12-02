"""Герой у чорному худі з маскою — з референсу tools/hero_ref/hoodie_sheet.jpg
(13 кадрів на «картатому» фоні). Вирізає кадри, зменшує до розміру героя в грі
(~47 px заввишки), дає банку в руку і збирає assets/player.png, jar.png, rod.png.

Запуск: python3 tools/hero_hoodie.py   (потрібні pillow, numpy, scipy)

Кадри player.png (48x64, усі дивляться ПРАВОРУЧ; вліво гра дзеркалить):
  0 стоїть   1-6 крок (ноги домальовані циклом кроку)   7-9 пози (7 — радіє улову)
  10 стоїть з банкою   11-16 крок з банкою   17 замах банкою   18 кидок (рука вперед)
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

import hero_actions as ha

HERE = os.path.dirname(os.path.abspath(__file__))
REF = os.path.join(HERE, "hero_ref", "hoodie_sheet.jpg")
ASSETS = os.path.join(HERE, "..", "assets")
F, FH = 48, 64          # кадр у грі
HERO_H = 47             # зріст героя в пікселях гри (як у попереднього)


def cut_frames():
    """Кадри з референсу: маска = темне (худі) + шкіра, закриті дірки (кросівки в контурі)."""
    im = np.asarray(Image.open(REF).convert("RGB")).astype(int)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    m = ((r + g + b) / 3 < 95) | ((r - b > 35) & (r > 110))
    m = nd.binary_fill_holes(nd.binary_closing(m, iterations=3))
    lab, n = nd.label(m)
    sizes = nd.sum(m, lab, range(1, n + 1))
    objs = nd.find_objects(lab)
    keep = [i for i in range(n) if sizes[i] > 3000]
    keep.sort(key=lambda i: (objs[i][0].start // 150, objs[i][1].start))   # рядками, зліва направо
    out = []
    for i in keep:
        sl = objs[i]
        rgba = np.zeros((sl[0].stop - sl[0].start, sl[1].stop - sl[1].start, 4), np.uint8)
        rgba[..., :3] = im[sl]
        rgba[..., 3] = np.where(lab[sl] == i + 1, 255, 0)
        out.append(rgba)
    return out   # 0-1 стоїть, 2-5 крок, 6-8 пози, 9-12 руки (тримає, кулаки)


def shrink(fr, scale):
    """Зменшення без розмиття: для кожної клітинки — найчастіший колір серед непрозорих."""
    h, w = fr.shape[:2]
    H, W = max(1, round(h / scale)), max(1, round(w / scale))
    out = np.zeros((H, W, 4), np.uint8)
    for Y in range(H):
        for X in range(W):
            cell = fr[int(Y * scale):int((Y + 1) * scale), int(X * scale):int((X + 1) * scale)]
            a = cell[..., 3] > 0
            if a.mean() < 0.45:
                continue
            cols = cell[a][:, :3] // 12 * 12                          # схожі відтінки — разом
            keys, counts = np.unique(cols, axis=0, return_counts=True)
            k = keys[counts.argmax()]
            pick = cell[a][:, :3][(cols == k).all(axis=1)].mean(axis=0)
            out[Y, X, :3] = pick
            out[Y, X, 3] = 255
    return out


def outline(fr):
    a = fr[..., 3] > 0
    n = np.zeros_like(a)
    n[1:] |= a[:-1]; n[:-1] |= a[1:]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
    fr[n & ~a] = ha.OUTLINE
    return fr


def place(small, cx_head):
    """У кадр 48x48: ноги внизу, голова по центру (щоб кадри не «стрибали» вбік)."""
    fr = np.zeros((F, F, 4), np.uint8)
    h, w = small.shape[:2]
    x0 = int(round(24 - cx_head))
    y0 = F - 1 - h
    for y in range(h):
        for x in range(w):
            if small[y, x, 3] and 0 <= x0 + x < F and 0 <= y0 + y < F:
                fr[y0 + y, x0 + x] = small[y, x]
    return outline(fr)


def head_cx(fr):
    """Центр голови (верхні 25% фігури) — опорна точка кадру."""
    a = fr[..., 3] > 0
    top = int(fr.shape[0] * 0.25)
    xs = np.nonzero(a[:top])[1]
    return (xs.min() + xs.max()) / 2.0


def hand_box(fr, ymin=20, fallback=None):
    """Передня (права) рука: найправіша пляма шкіри нижче обличчя."""
    r, g, b, al = [fr[..., k].astype(int) for k in range(4)]
    m = (al > 0) & (r - b > 30) & (r > 110)
    m[:ymin] = False
    lab, n = nd.label(m)
    if n == 0:
        x, y = fallback
        return x - 1, y - 1, x + 1, y + 1, np.zeros_like(m)
    best = max(range(1, n + 1), key=lambda k: np.nonzero(lab == k)[1].mean())
    m = lab == best
    ys, xs = np.nonzero(m)
    return xs.min(), ys.min(), xs.max(), ys.max(), m


HAND_IDLE = None   # рука в кадрі «стоїть» — запасна точка, якщо руку не видно


def with_jar(fr, above=False):
    """Банка в руці: малюємо банку, а потім пальці поверх неї — ніби тримає."""
    fr = fr.copy()
    x0, y0, x1, y1, m = hand_box(fr, fallback=HAND_IDLE)
    fist = fr.copy()
    cx = (x0 + x1) // 2
    ha.comp(fr, ha.jar_image(), cx - 5, y0 - 11 if above else y0 + 1)
    fr[m] = fist[m]
    return fr


def motion_lines(fr):
    fr = fr.copy()
    a = fr[..., 3] > 0
    for k, y in enumerate((16, 20, 24)):
        xs = np.nonzero(a[y])[0]
        if len(xs) == 0:
            continue
        x1 = xs.max() + 2 + k
        fr[y, x1:min(F, x1 + 5)] = (255, 255, 255, 150)
    return fr


HIP_Y = 36                       # з цього рядка (у кадрі 48x48) починаються штани
PANTS_F, PANTS_B = (38, 40, 52, 255), (18, 20, 28, 255)      # передня нога світліша, задня темніша
PANTS_F_HI = (60, 62, 76, 255)
# кросівок (носок праворуч): . — порожньо, L — світлий верх, M — сірий, S — біла підошва, D — темний край
SHOE_ART = ["..LL...",
            ".LLLLL.",
            "MMMLLLL",
            "SSSSSSS"]
SHOE_COL = {"L": (200, 206, 212, 255), "M": (140, 148, 158, 255), "S": (236, 238, 240, 255)}
SHOE_COL_B = {"L": (150, 156, 164, 255), "M": (104, 110, 120, 255), "S": (176, 180, 186, 255)}
# цикл кроку на 6 кадрів для задньої ноги (передня — зі зсувом на 3 кадри):
# зміщення стопи від стегна, підйом стопи; поки нога в повітрі — коліно зігнуте вперед
STEP_DX = [-6, -3, 1, 5, 2, -2]
STEP_LIFT = [0, 2, 3, 0, 0, 0]
BOB = [0, -1, 0, 0, -1, 0]


def _limb(fr, a, b, col, w=3):
    n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1]))) * 2 + 1
    for i in range(n + 1):
        t = i / n
        cx = a[0] + (b[0] - a[0]) * t
        cy = a[1] + (b[1] - a[1]) * t
        x0 = int(round(cx - w / 2))
        fr[int(round(cy)), x0:x0 + w] = col


def _leg(fr, hip_x, dx, lift, pants, shoe_col, hi=None):
    sole = F - 2 - lift                                   # рядок підошви
    ax = hip_x + dx                                       # щиколотка
    ay = sole - 3
    if lift > 0:                                          # нога в повітрі: коліно вперед, гомілка назад
        knee = (hip_x + max(dx, 0) + 3, HIP_Y + 4)
    else:
        knee = ((hip_x + ax) / 2 + 0.5, (HIP_Y + ay) / 2)
    _limb(fr, (hip_x, HIP_Y), knee, pants)
    _limb(fr, knee, (ax, ay), pants)
    if hi is not None:
        _limb(fr, (hip_x + 1, HIP_Y), (knee[0] + 1, knee[1]), hi, 1)
    for r, row in enumerate(SHOE_ART):
        for c, ch in enumerate(row):
            if ch != ".":
                fr[sole - 3 + r, ax - 3 + c] = shoe_col[ch]


def synth_walk(idle):
    """Ходьба з «стоїть»: верх лишаємо, ноги малюємо циклом кроку (одна в опорі, друга переноситься)."""
    frames = []
    upper = idle.copy()
    upper[HIP_Y:] = 0
    for k in range(6):
        fr = np.zeros_like(idle)
        b = BOB[k]
        fr[max(0, b):HIP_Y + b] = upper[max(0, -b):HIP_Y]   # корпус трохи підскакує
        fk = (k + 3) % 6
        _leg(fr, 21, STEP_DX[k], STEP_LIFT[k], PANTS_B, SHOE_COL_B)                 # задня нога
        _leg(fr, 25, STEP_DX[fk], STEP_LIFT[fk], PANTS_F, SHOE_COL, PANTS_F_HI)     # передня нога
        frames.append(outline(fr))
    return frames

def main():
    src = cut_frames()
    assert len(src) == 13, len(src)
    scale = src[0].shape[0] / HERO_H
    small = []
    for s in src:
        sm = shrink(s, scale)
        small.append(place(sm, head_cx(sm)))
    idle, poses, hands = small[0], small[6:9], small[9:13]
    walk = synth_walk(idle)   # у референсі ноги в усіх кадрах ходьби однаково розставлені — домальовуємо
    global HAND_IDLE
    x0, y0, x1, y1, _ = hand_box(idle)
    HAND_IDLE = ((x0 + x1) // 2, y0)
    cheer = hands[1]                                                    # кулаки вгору — радіє
    frames = [idle] + walk + [cheer, poses[0], poses[2]]               # 0, 1-6, 7-9
    frames += [with_jar(idle)] + [with_jar(w) for w in walk]      # 10, 11-16
    frames += [with_jar(hands[0], above=True), motion_lines(hands[2])]  # 17, 18
    pad = lambda f: np.concatenate([np.zeros((FH - F, F, 4), np.uint8), f])
    sheet = np.concatenate([pad(f) for f in frames], axis=1)
    Image.fromarray(sheet, "RGBA").save(os.path.join(ASSETS, "player.png"))
    Image.fromarray(ha.jar_image(), "RGBA").save(os.path.join(ASSETS, "jar.png"))
    Image.fromarray(ha.rod_image(), "RGBA").save(os.path.join(ASSETS, "rod.png"))
    x0, y0, x1, y1, _ = hand_box(idle)
    hx, hy = (x0 + x1) // 2, (y0 + y1) // 2
    print("frames:", len(frames), "| рука (для вудки) відносно ніг:", (hx - 24, hy - (F - 1)))


if __name__ == "__main__":
    main()
