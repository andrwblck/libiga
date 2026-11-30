"""Вирізає героя з референс-картинки (6 поз на шаховому фоні) у assets/player_base.png.
Потім tools/hero_actions.py домальовує банку, кидок і збирає assets/player.png.

Запуск:  python3 tools/cut_reference.py шлях/до/референсу.jpg
Потрібно: pip install pillow numpy scipy

Аркуш: 6 кадрів 48x48 в один рядок:
  0 стоїть, 1-2 ходьба (обличчям праворуч), 3-5 пози «біцепс» (атака).
"""
import os, sys
from PIL import Image
import numpy as np
from scipy import ndimage

FRAME = 48
# поза -> (приблизне положення на референсі в сотнях пікселів (x, y), висота в кадрі)
POSES = [
    ("idle",   (6, 5), 47),
    ("walk_a", (6, 3), 45),
    ("walk_b", (9, 3), 45),
    ("flex_a", (6, 0), 43),
    ("flex_b", (9, 0), 45),
    ("flex_c", (9, 5), 47),
]

def main(src):
    a = np.asarray(Image.open(src).convert("RGB")).astype(int)
    # фон — сірі клітинки, з'єднані з краєм картинки
    sat = a.max(2) - a.min(2)
    lum = a.mean(2)
    lab, _ = ndimage.label((sat < 16) & (lum > 128))
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    fg = ndimage.binary_opening(~np.isin(lab, list(edge)), iterations=2)
    figs, _ = ndimage.label(fg)
    objs = {}
    for i, sl in enumerate(ndimage.find_objects(figs)):
        if (sl[0].stop - sl[0].start) * (sl[1].stop - sl[1].start) > 5000:
            objs[(sl[1].start / 100, sl[0].start / 100)] = (i + 1, sl)

    sheet = Image.new("RGBA", (FRAME * len(POSES), FRAME), (0, 0, 0, 0))
    for n, (name, pos, height) in enumerate(POSES):
        key = min(objs, key=lambda k: abs(k[0] - pos[0]) + abs(k[1] - pos[1]))
        idx, sl = objs[key]
        crop = np.dstack([a[sl], (figs[sl] == idx) * 255]).astype(float)
        crop[..., :3] *= crop[..., 3:4] / 255  # premultiplied alpha, щоб не було сірої облямівки
        h = height
        w = max(1, round(crop.shape[1] * h / crop.shape[0]))
        small = np.asarray(Image.fromarray(crop.astype(np.uint8), "RGBA").resize((w, h), Image.BOX)).astype(float)
        al = small[..., 3:4]
        rgb = np.where(al > 0, small[..., :3] * 255 / np.maximum(al, 1), 0)
        frame = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), (al[..., 0] > 110) * 255]).astype(np.uint8), "RGBA")
        # по центру по горизонталі, ноги — внизу кадру
        sheet.alpha_composite(frame, (n * FRAME + (FRAME - w) // 2, FRAME - 1 - h))
        print(f"{name}: {w}x{h}")
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "player_base.png")
    sheet.save(out)
    print("saved", out, "- тепер запусти tools/hero_actions.py")

if __name__ == "__main__":
    main(sys.argv[1])
