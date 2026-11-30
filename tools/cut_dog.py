"""Вирізає пса з референс-картинки (4 ряди поз на шаховому фоні) у assets/dog.png.
Запуск: python3 tools/cut_dog.py шлях/до/картинки.jpg   (pillow, numpy, scipy)

Кадри (40x34, дивляться праворуч): 0-2 стоїть, 3-6 біжить, 7-8 сидить, 9-11 гавкає/стрибає.
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

FW, FH = 40, 34
HEIGHT = 24  # висота стоячого пса в пікселях гри (герой — 48)


def main(src):
    a = np.asarray(Image.open(src).convert("RGB")).astype(int)
    sat = a.max(2) - a.min(2)
    lum = a.mean(2)
    lab, _ = ndimage.label((sat < 14) & (lum > 110) & (lum < 225))
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    fg = ~np.isin(lab, list(edge))
    fg = ndimage.binary_opening(fg, iterations=2)
    fg = ndimage.binary_fill_holes(fg)
    figs, _ = ndimage.label(fg)
    objs = []
    for i, sl in enumerate(ndimage.find_objects(figs)):
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if h > 60 and w > 60:
            objs.append((sl[0].start, sl[1].start, i + 1, sl))
    # ряди: групуємо за y, у ряду — зліва направо
    objs.sort()
    rows = []
    for o in objs:
        if rows and abs(o[0] - rows[-1][0][0]) < 80:
            rows[-1].append(o)
        else:
            rows.append([o])
    ordered = [o for r in rows for o in sorted(r, key=lambda o: o[1])]
    print("знайдено кадрів:", len(ordered), "по рядах:", [len(r) for r in rows])
    first = ordered[0][3]
    scale = HEIGHT / (first[0].stop - first[0].start)
    sheet = Image.new("RGBA", (FW * len(ordered), FH), (0, 0, 0, 0))
    for n, (_, _, idx, sl) in enumerate(ordered):
        crop = np.dstack([a[sl], (figs[sl] == idx) * 255]).astype(float)
        crop[..., :3] *= crop[..., 3:4] / 255
        h = max(1, round(crop.shape[0] * scale))
        w = max(1, round(crop.shape[1] * scale))
        small = np.asarray(Image.fromarray(crop.astype(np.uint8), "RGBA").resize((w, h), Image.BOX)).astype(float)
        al = small[..., 3:4]
        rgb = np.where(al > 0, small[..., :3] * 255 / np.maximum(al, 1), 0)
        fr = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), (al[..., 0] > 110) * 255]).astype(np.uint8), "RGBA")
        sheet.alpha_composite(fr, (n * FW + (FW - w) // 2, FH - 1 - h))
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "dog.png")
    sheet.save(out)
    print("saved", out, sheet.size)


if __name__ == "__main__":
    main(sys.argv[1])
