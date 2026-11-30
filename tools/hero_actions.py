"""Збирає assets/player.png з базових кадрів (assets/player_base.png) і домальовує дії:
скляну банку в руці, замах, кидок. Також малює assets/jar.png (снаряд) і assets/rod.png (вудка).

Запуск: python3 tools/hero_actions.py   (потрібні pillow, numpy)

Кадри player.png (48x64, усі дивляться ПРАВОРУЧ; вліво гра дзеркалить; зверху 16 px запасу):
  0 стоїть   1-2 крок   3-5 біцепс
  6 стоїть з банкою   7-8 крок з банкою   9 замах банкою   10 кидок (рука вперед)
  11 стоїть з псом на плечах   12-13 йде з псом на плечах   (пес береться з assets/dog.png)
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "assets")
F = 48
OUTLINE = (24, 20, 28, 255)


def jar_image():
    """Порожня прозора скляна банка з металевою кришкою, 10x13."""
    j = np.zeros((13, 10, 4), dtype=np.uint8)
    LID, LID_HI, LID_DK = (186, 190, 200, 255), (232, 234, 240, 255), (112, 116, 128, 255)
    j[0, 2:8] = OUTLINE
    j[1, 1:9] = LID; j[1, 2:5] = LID_HI; j[1, 8] = LID_DK
    j[2, 1:9] = LID_DK
    EDGE = (92, 132, 150, 255)
    GLASS = (196, 234, 244, 95)
    j[3, 2:8] = EDGE  # горлечко
    for y in range(4, 13):
        x0, x1 = (1, 9) if y < 12 else (2, 8)
        j[y, x0:x1] = GLASS
        j[y, x0] = EDGE; j[y, x1 - 1] = EDGE
    j[12, 2:8] = EDGE
    j[11, 2:8] = (150, 205, 222, 190)  # товсте дно
    for y in range(5, 10):
        j[y, 2] = (255, 255, 255, 215)  # відблиск
    j[5, 6] = (255, 255, 255, 160); j[6, 6] = (255, 255, 255, 110)
    return j


def rod_image():
    """Вудка 7x46, ручка внизу. Точка хвату — (3, 40)."""
    r = np.zeros((46, 7, 4), dtype=np.uint8)
    for y in range(0, 36):
        w = 1 if y < 22 else 2
        r[y, 3:3 + w] = (44, 44, 54, 255)
        if y % 9 == 4:
            r[y, 2] = (200, 204, 214, 255)  # кільця
    r[0, 3] = (220, 60, 60, 255)
    r[36:46, 2:5] = (150, 108, 66, 255)  # коркова ручка
    r[36:46, 2] = (180, 136, 90, 255)
    r[38:41, 5:7] = (170, 174, 184, 255)  # котушка
    r[39, 6] = (90, 94, 104, 255)
    a = r[..., 3] > 0
    n = np.zeros_like(a)
    n[1:] |= a[:-1]; n[:-1] |= a[1:]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
    r[n & ~a] = OUTLINE
    return r


def comp(dst, src, x, y):
    """Накладає src (RGBA numpy) на dst з альфа-змішуванням."""
    h, w = src.shape[:2]
    for yy in range(h):
        for xx in range(w):
            sa = src[yy, xx, 3] / 255
            if sa == 0:
                continue
            X, Y = x + xx, y + yy
            if not (0 <= X < dst.shape[1] and 0 <= Y < dst.shape[0]):
                continue
            da = dst[Y, X, 3] / 255
            oa = sa + da * (1 - sa)
            for c in range(3):
                dst[Y, X, c] = int((src[yy, xx, c] * sa + dst[Y, X, c] * da * (1 - sa)) / max(oa, 1e-6))
            dst[Y, X, 3] = int(oa * 255)


def skin_mask(fr):
    r, g, b, a = [fr[..., i].astype(int) for i in range(4)]
    return (a > 0) & (r > 150) & (r - b > 40) & (g > 90)


def hand_box(fr, right_side, ymin=18):
    m = skin_mask(fr)
    m[:ymin] = False
    if right_side:
        m[:, :24] = False
    else:
        m[:, 24:] = False
    ys, xs = np.nonzero(m)
    return xs.min(), ys.min(), xs.max(), ys.max(), m


def with_jar(fr, right_side=True, above=False):
    """Банка в руці: малюємо банку, а потім пальці поверх неї — ніби тримає."""
    fr = fr.copy()
    x0, y0, x1, y1, m = hand_box(fr, right_side)
    fist = fr.copy()
    jar = jar_image()
    cx = (x0 + x1) // 2
    if above:
        comp(fr, jar, cx - 5, y0 - 11)
    else:
        comp(fr, jar, cx - 5, y0 + 1)
    fr[m] = fist[m]
    return fr


def throw_frame(fr):
    """Кидок: права рука витягнута вперед (тату, кулак), опущена рука прибрана."""
    fr = fr.copy()
    x0, y0, x1, y1, m = hand_box(fr, True)
    for (y, x) in zip(*np.nonzero(m)):  # прибираємо опущений кулак
        fr[y, x] = fr[y, x - 3] if not skin_mask(fr[y:y + 1, x - 3:x - 2]).any() else (30, 30, 36, 255)
    row = 21
    sx = max(x for x in range(F) if fr[row, x, 3] > 0) - 1
    new = np.zeros_like(fr)
    SLEEVE, SLEEVE_HI = (30, 30, 36, 255), (56, 56, 66, 255)
    TAT = [(120, 128, 142, 255), (84, 94, 110, 255), (150, 140, 132, 255), (104, 112, 126, 255)]
    SKIN, SKIN_DK, SKIN_HI = (232, 172, 142, 255), (196, 132, 110, 255), (246, 200, 172, 255)
    for y in range(19, 24):
        for x in range(sx, sx + 4):
            new[y, x] = SLEEVE_HI if y == 19 else SLEEVE
        for x in range(sx + 4, sx + 10):
            new[y, x] = TAT[(x * 3 + y * 5) % 4]
        for x in range(sx + 10, sx + 13):
            new[y, x] = SKIN_HI if y == 19 else (SKIN_DK if y == 23 else SKIN)
    new[20:23, sx + 13] = SKIN_DK
    a = new[..., 3] > 0
    n = np.zeros_like(a)
    n[1:] |= a[:-1]; n[:-1] |= a[1:]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
    fr[a] = new[a]
    fr[n & ~a & (fr[..., 3] == 0)] = OUTLINE
    # рисочки руху
    for k, y in enumerate((17, 21, 25)):
        for x in range(sx + 16 + k, min(F, sx + 21 + k)):
            fr[y, x] = (255, 255, 255, 150)
    return fr, (sx + 12, 21)


PAD = 16  # запас зверху під пса на плечах


def jeans_row(fr):
    """Перший рядок, де починаються джинси (талія)."""
    r, g, b, a = [fr[..., i].astype(int) for i in range(4)]
    jeans = (a > 0) & (b > r + 8) & (r < 80)
    for y in range(20, F):
        if jeans[y].sum() >= 4:
            return y
    return 32


def keep_leg_pixel(fr, x, y):
    """Лишаємо тільки джинси, кросівки і їхній контур — без звислих рук."""
    r, g, b = [int(v) for v in fr[y, x, :3]]
    if y >= F - 7:
        return True
    if b > r + 8 and r < 80:
        return True
    if r + g + b < 150:  # темний контур — тільки поряд з джинсами
        for xx in (x - 1, x + 1):
            if 0 <= xx < F and fr[y, xx, 3]:
                rr, gg, bb = [int(v) for v in fr[y, xx, :3]]
                if bb > rr + 8 and rr < 80:
                    return True
    return False


def body_center(fr, y):
    xs = np.nonzero(fr[y, :, 3] > 0)[0]
    return (xs.min() + xs.max()) / 2


def carry_frame(upper_src, lower_src, dog, bob):
    """Пес на плечах: верх — поза «руки вгору» (тримає пса), низ — ноги з кроку."""
    up = np.zeros((F + PAD, F, 4), dtype=np.uint8)
    up[PAD:] = upper_src
    if lower_src is not None:
        # усі кадри вирівняні по ногах — зшиваємо по фіксованому рядку: верх з пози, ноги з кроку
        seam = 36
        dx = int(round(body_center(upper_src, seam - 4) - body_center(lower_src, seam - 4)))
        up[PAD + seam:] = 0
        for y in range(seam - 2, F):
            for x in range(F):
                if lower_src[y, x, 3] and 0 <= x + dx < F and keep_leg_pixel(lower_src, x, y):
                    up[PAD + y, x + dx] = lower_src[y, x]
    out = up.copy()
    # пес лежить на плечах: живіт на лінії плечей, голова пса праворуч
    head_cols = (16, 32)
    shoulder = PAD + 19
    dh, dw = dog.shape[:2]
    ys, xs = np.nonzero(dog[..., 3])
    top, bot = ys.min(), ys.max()
    dx0 = (F - dw) // 2 + 1
    dy0 = shoulder + 1 - bot + bob
    comp(out, dog, dx0, dy0)
    # голова героя — поверх пса (пес за головою), кулаки — поверх лап (тримає)
    for y in range(PAD, shoulder):
        for x in range(head_cols[0], head_cols[1]):
            if up[y, x, 3]:
                out[y, x] = up[y, x]
    m = skin_mask(up)
    m[shoulder + 6:] = False
    m[:, head_cols[0]:head_cols[1]] = False
    out[m] = up[m]
    return out


def main():
    base = np.asarray(Image.open(os.path.join(ASSETS, "player_base.png")).convert("RGBA")).copy()
    frames = [base[:, i * F:(i + 1) * F].copy() for i in range(6)]
    frames[0] = frames[0][:, ::-1].copy()  # на референсі стоїть обличчям вліво — розвертаємо
    idle, walk_a, walk_b, flex_a = frames[0], frames[1], frames[2], frames[3]
    throw, hand = throw_frame(walk_a)
    frames += [with_jar(idle), with_jar(walk_a), with_jar(walk_b), with_jar(flex_a, above=True), throw]
    frames = [np.concatenate([np.zeros((PAD, F, 4), dtype=np.uint8), f]) for f in frames]
    dog_sheet = np.asarray(Image.open(os.path.join(ASSETS, "dog.png")).convert("RGBA"))
    dog = dog_sheet[:, 0:40].copy()
    frames += [carry_frame(flex_a, None, dog, 0),
               carry_frame(flex_a, walk_a, dog, 1),
               carry_frame(flex_a, walk_b, dog, 0)]
    sheet = np.concatenate(frames, axis=1)
    Image.fromarray(sheet, "RGBA").save(os.path.join(ASSETS, "player.png"))
    Image.fromarray(jar_image(), "RGBA").save(os.path.join(ASSETS, "jar.png"))
    Image.fromarray(rod_image(), "RGBA").save(os.path.join(ASSETS, "rod.png"))
    # де права рука стоячого героя (для вудки) — щоб підставити в player.gd
    x0, y0, x1, y1, _ = hand_box(idle, True)
    print("frames:", len(frames), "| рука для вудки:", ((x0 + x1) // 2, (y0 + y1) // 2), "| кидок з руки:", hand)


if __name__ == "__main__":
    main()
