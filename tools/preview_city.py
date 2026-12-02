"""Прев'ю шматка міста без Godot: та сама логіка, що в scripts/city_ground.gdshader (+ будівлі й дерева спрощено).
Запуск: python3 tools/preview_city.py X Y [W H] [out.png]   (X, Y — пікселі світу, лівий верхній кут)"""
import json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(HERE, "..", "assets", "city")
TEX = 32 / 3
BANK = np.array([234, 240, 248]); BANK_SH = np.array([200, 208, 224]); SHORE_SH = np.array([146, 172, 198])


def group(t):
    g = np.zeros_like(t)
    g[(t == 1) | (t == 2)] = 1; g[t == 3] = 2; g[t == 4] = 3; g[t == 5] = 4
    return g


def ground(x0, y0, w, h):
    m = np.asarray(Image.open(os.path.join(A, "map.png"))).astype(int)
    at = np.asarray(Image.open(os.path.join(A, "tiles.png")).convert("RGB")).astype(int)
    yy, xx = np.mgrid[y0:y0 + h, x0:x0 + w]
    cx = np.floor((xx + 0.5) / TEX).astype(int); cy = np.floor((yy + 0.5) / TEX).astype(int)
    k = lambda dx, dy: m[np.clip(cy + dy, 0, m.shape[0] - 1), np.clip(cx + dx, 0, m.shape[1] - 1)]
    t = k(0, 0)
    v = ((xx // 32) * 7 + (yy // 32) * 13) % 4
    col = at[t * 32 + yy % 32, v * 32 + xx % 32]
    g = group(t)
    fx = xx + 0.5 - cx * TEX; fy = yy + 0.5 - cy * TEX
    top, bot, lft, rgt = fy, TEX - fy, fx, TEX - fx
    d = np.full(t.shape, 99.0)
    for (dx, dy), dist in (((0, -1), top), ((0, 1), bot), ((-1, 0), lft), ((1, 0), rgt),
                           ((-1, -1), np.maximum(top, lft)), ((1, -1), np.maximum(top, rgt)),
                           ((-1, 1), np.maximum(bot, lft)), ((1, 1), np.maximum(bot, rgt))):
        diff = group(k(dx, dy)) != g
        d = np.where(diff, np.minimum(d, dist), d)
    edged = g > 0
    col = np.where((edged & (d < 3))[..., None], BANK, col)
    sh = edged & (d >= 3) & (d < 4)
    col = np.where((sh & (t == 5))[..., None], SHORE_SH, col)
    col = np.where((sh & (t != 5))[..., None], BANK_SH, col)
    return col.astype(np.uint8)


if __name__ == "__main__":
    x0, y0 = int(sys.argv[1]), int(sys.argv[2])
    w = int(sys.argv[3]) if len(sys.argv) > 3 else 960
    h = int(sys.argv[4]) if len(sys.argv) > 4 else 540
    out = sys.argv[5] if len(sys.argv) > 5 else "preview.png"
    Image.fromarray(ground(x0, y0, w, h)).save(out)


# ---------------------------------------------------------------- будівлі (та сама логіка, що в scripts/city_building.gd)
from PIL import ImageDraw

INK = (34, 30, 40)
SNOW_ROOF = (238, 242, 248)
SNOW_ROOF_SH = (214, 222, 236)


def inside(pts, x, y):
    c = False
    n = len(pts)
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
        if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0 + 1e-9) + x0:
            c = not c
    return c


def shade(c, k):
    return tuple(int(max(0, min(255, v * k))) for v in c)


def building_parts(b):
    """Повертає список (полігон, колір) і (лінія, колір, товщина) — у тому ж порядку, що малює гра."""
    p = b["p"]; pts = [(p[i], p[i + 1]) for i in range(0, len(p), 2)]
    H = b["h"]; wall = tuple(b["w"]); roof = tuple(b["r"]); kind = b["k"]
    polys, lines = [], []
    # стіни, що дивляться на камеру (на південь)
    walls = []
    for i in range(len(pts)):
        a, c = pts[i], pts[(i + 1) % len(pts)]
        ex, ey = c[0] - a[0], c[1] - a[1]
        ln = (ex * ex + ey * ey) ** 0.5 or 1
        nx, ny = ey / ln, -ex / ln
        mx, my = (a[0] + c[0]) / 2, (a[1] + c[1]) / 2
        if inside(pts, mx + nx * 1.5, my + ny * 1.5):
            nx, ny = -nx, -ny
        if ny > 0.05:
            walls.append((a, c, nx, ny, ln))
    walls.sort(key=lambda w: min(w[0][1], w[1][1]))
    for a, c, nx, ny, ln in walls:
        k = 0.78 + 0.22 * ny - 0.06 * nx
        polys.append(([a, c, (c[0], c[1] - H), (a[0], a[1] - H)], shade(wall, k)))
        # цоколь
        polys.append(([a, c, (c[0], c[1] - 4), (a[0], a[1] - 4)], shade(wall, k * 0.72)))
        # вікна по поверхах
        floors = max(1, int(H // 30))
        fh = H / floors
        nwin = int(ln // 22)
        if kind == "shed":
            nwin = 0
        for f in range(floors):
            for j in range(nwin):
                u = (j + 0.5) / nwin
                x = a[0] + (c[0] - a[0]) * u; y = a[1] + (c[1] - a[1]) * u
                y0 = y - f * fh - fh * 0.42
                lit = (170, 204, 228)
                polys.append(([(x - 4, y0 - 8), (x + 4, y0 - 8), (x + 4, y0 + 3), (x - 4, y0 + 3)], (82, 70, 62)))
                polys.append(([(x - 3, y0 - 7), (x + 3, y0 - 7), (x + 3, y0 + 2), (x - 3, y0 + 2)], lit))
                polys.append(([(x - 3, y0 - 7), (x - 1, y0 - 7), (x - 1, y0 + 2), (x - 3, y0 + 2)], (214, 232, 244)))
                polys.append(([(x - 5, y0 + 3), (x + 5, y0 + 3), (x + 5, y0 + 4), (x - 5, y0 + 4)], SNOW_ROOF))
    # двері — посередині найдовшої видимої стіни
    if walls and kind in ("house", "public", "school", "church", "apartments"):
        a, c, nx, ny, ln = max(walls, key=lambda w: w[4])
        if ln > 26:
            x = (a[0] + c[0]) / 2 + 9; y = (a[1] + c[1]) / 2 + (c[1] - a[1]) * 9 / ln
            polys.append(([(x - 5, y - 17), (x + 5, y - 17), (x + 5, y), (x - 5, y)], (96, 62, 40)))
            polys.append(([(x - 4, y - 16), (x + 4, y - 16), (x + 4, y), (x - 4, y)], (128, 86, 56)))
    # дах: засніжений, з кольоровим краєм (звис) і гребенем
    rp = [(x, y - H) for x, y in pts]
    polys.append((rp, roof))
    cx = sum(x for x, _ in rp) / len(rp); cy = sum(y for _, y in rp) / len(rp)
    inset = [(x + (cx - x) * 0.12 if abs(cx - x) > 6 else x, y + (cy - y) * 0.12 if abs(cy - y) > 6 else y) for x, y in rp]
    polys.append((inset, SNOW_ROOF))
    rg = b.get("rg")
    rise = {"house": 10, "public": 12, "school": 12, "church": 16, "shed": 4}.get(kind, 0)
    if rg:
        r0 = (rg[0], rg[1] - H - rise); r1 = (rg[2], rg[3] - H - rise)
        # схили: від кожного кута до найближчого кінця гребеня (вальмовий дах)
        for x, y in rp:
            e = r0 if (x - r0[0]) ** 2 + (y - r0[1]) ** 2 < (x - r1[0]) ** 2 + (y - r1[1]) ** 2 else r1
            lines.append(([(x, y), e], shade(roof, 1.0), 1))
        # північний схил трохи в тіні
        lines.append(([r0, r1], shade(roof, 0.8), 2))
        if kind == "house":
            chx, chy = (r0[0] + r1[0]) / 2 + 6, (r0[1] + r1[1]) / 2 + 2
            polys.append(([(chx - 3, chy - 12), (chx + 3, chy - 12), (chx + 3, chy), (chx - 3, chy)], (150, 84, 70)))
            polys.append(([(chx - 4, chy - 14), (chx + 4, chy - 14), (chx + 4, chy - 11), (chx - 4, chy - 11)], SNOW_ROOF))
    else:
        polys.append(([(x + (cx - x) * 0.3, y + (cy - y) * 0.3) for x, y in rp], SNOW_ROOF_SH))  # плаский дах: парапет
    if kind == "church" and rg:
        dx, dy = (rg[0] + rg[2]) / 2, (rg[1] + rg[3]) / 2 - H - rise
        polys.append(([(dx - 7, dy), (dx + 7, dy), (dx + 7, dy - 16), (dx - 7, dy - 16)], shade(wall, 0.95)))
        polys.append(([(dx - 9, dy - 16), (dx, dy - 30), (dx + 9, dy - 16)], (212, 172, 64)))
        lines.append(([(dx, dy - 30), (dx, dy - 40)], (212, 172, 64), 2))
        lines.append(([(dx - 4, dy - 36), (dx + 4, dy - 36)], (212, 172, 64), 2))
    lines.append((rp + [rp[0]], INK, 1))
    for a, c, nx, ny, ln in walls:
        lines.append(([a, c], INK, 1))
        lines.append(([a, (a[0], a[1] - H)], INK, 1))
        lines.append(([c, (c[0], c[1] - H)], INK, 1))
    return polys, lines


def city(x0, y0, w, h, out):
    img = Image.fromarray(ground(x0, y0, w, h))
    d = ImageDraw.Draw(img)
    data = json.load(open(os.path.join(A, "city.json"), encoding="utf-8"))
    trees_img = [Image.open(os.path.join(HERE, "..", "assets", n)).convert("RGBA") for n in ("tree_pine.png", "tree_oak.png", "tree_oak2.png")]
    feet = [105, 97, 97]
    items = []
    for b in data["buildings"]:
        ys = b["p"][1::2]; xs = b["p"][0::2]
        if max(xs) < x0 - 50 or min(xs) > x0 + w + 50 or max(ys) < y0 - 50 or min(ys) - b["h"] - 60 > y0 + h:
            continue
        items.append((max(ys), "b", b))
    for t in data["trees"]:
        if x0 - 60 < t[0] < x0 + w + 60 and y0 - 20 < t[1] < y0 + h + 120:
            items.append((t[1], "t", t))
    items.sort(key=lambda it: it[0])
    for _, kind, o in items:
        if kind == "b":
            polys, lines = building_parts(o)
            for pts, col in polys:
                d.polygon([(x - x0, y - y0) for x, y in pts], fill=col)
            for pts, col, wd in lines:
                d.line([(x - x0, y - y0) for x, y in pts], fill=col, width=wd)
        else:
            im = trees_img[o[2]]
            img.paste(im, (int(o[0] - im.width / 2 - x0), int(o[1] - feet[o[2]] - y0)), im)
    img.save(out)


if __name__ == "__main__" and len(sys.argv) > 6 and sys.argv[6] == "full":
    city(int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5])
