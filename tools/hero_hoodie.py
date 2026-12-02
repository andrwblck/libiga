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


HIP_Y = 34                       # зверху ноги ховаються під худі
SOLE_Y = 46                      # нижній рядок кросівок у кадрі 48x48
# цикл кроку на 6 кадрів для задньої ноги (передня — зі зсувом на 3 кадри):
# зміщення стопи від стегна і підйом стопи (нога переноситься в повітрі)
STEP_DX = [-4, -2, 1, 4, 2, -1]
STEP_LIFT = [0, 2, 3, 0, 0, 0]
BOB = [0, -1, 0, 0, -1, 0]


def _leg_sprite(idle, x0, x1):
    """Справжня нога героя з кадру «стоїть» (штанина + кросівок), без чорного контуру."""
    leg = idle[HIP_Y:SOLE_Y + 1, x0:x1].copy()
    ol = (leg[..., :3].astype(int) - np.array(ha.OUTLINE[:3])).__abs__().sum(axis=2) < 6
    leg[ol] = 0
    return leg


def _put_leg(fr, leg, x0, dx, lift, dark=False, light=False):
    """Ставимо ногу з нахилом: стегно на місці, стопа зсунута на dx і піднята на lift."""
    h, w = leg.shape[:2]
    for r in range(h):
        t = r / (h - 1)
        off = int(round(dx * t))
        up = int(round(lift * t))
        y = HIP_Y + r - up
        for c in range(w):
            if leg[r, c, 3]:
                px = leg[r, c].copy()
                if dark:
                    px[:3] = (px[:3] * 0.8).astype(np.uint8)
                if light:
                    px[:3] = np.minimum(255, px[:3].astype(int) * 13 // 10 + 6).astype(np.uint8)
                X = x0 + c + off
                if 0 <= X < F and 0 <= y < F:
                    fr[y, X] = px
        if up and r > 0:                                    # піднята стопа: заповнюємо розрив у штанині
            prev_off = int(round(dx * (r - 1) / (h - 1)))
            if lift and r == h - 1:
                pass


def passing(idle, lift_front, lift=2):
    """Кадр «ноги проходять одна повз одну»: ноги разом, одна стопа піднята, корпус трохи вгору."""
    back = _leg_sprite(idle, 13, 25)
    front = _leg_sprite(idle, 27, 37)
    upper = idle.copy()
    ol = (upper[..., :3].astype(int) - np.array(ha.OUTLINE[:3])).__abs__().sum(axis=2) < 6
    upper[ol] = 0
    upper[HIP_Y + 2:] = 0
    fr = np.zeros_like(idle)
    _put_leg(fr, back, 15, 0, 0 if lift_front else lift, dark=True)
    backm = fr[..., 3] > 0
    fl = np.zeros_like(fr)
    _put_leg(fl, front, 24, 0, lift if lift_front else 0)
    fm = fl[..., 3] > 0
    ring = np.zeros_like(fm)
    ring[1:] |= fm[:-1]; ring[:-1] |= fm[1:]; ring[:, 1:] |= fm[:, :-1]; ring[:, :-1] |= fm[:, 1:]
    ring &= ~fm & backm
    ring[:HIP_Y + 3] = False
    fr[ring] = ha.OUTLINE
    fr[fm] = fl[fm]
    body = np.zeros_like(idle)
    body[0:HIP_Y + 1] = upper[1:HIP_Y + 2]                  # корпус на 1 px вище
    m = body[..., 3] > 0
    fr[m] = body[m]
    return outline(fr)


def synth_walk(idle, ref_walk):
    """6 кадрів: два широкі кроки з референсу → ноги разом (піднята задня) →
    ще два широкі кроки → ноги разом (піднята передня). Без кадрів «ноги разом» хода виглядала б тупцюванням."""
    return [ref_walk[0], ref_walk[1], passing(idle, False),
            ref_walk[2], ref_walk[3], passing(idle, True)]

def main():
    src = cut_frames()
    assert len(src) == 13, len(src)
    scale = src[0].shape[0] / HERO_H
    small = []
    for s in src:
        sm = shrink(s, scale)
        small.append(place(sm, head_cx(sm)))
    idle, poses, hands = small[0], small[6:9], small[9:13]
    walk = synth_walk(idle, small[2:6])   # у референсі немає кадрів «ноги разом» — домальовуємо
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
