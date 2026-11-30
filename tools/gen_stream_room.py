"""Стрім-кімната «з кусків» за референсом користувача (tools/stream_room_ref.jpg — скриншот з телефона).
Ріже картинку на шари, щоб стрімер був персонажем:
  stream_bg.png    — кімната без стрімера і пса (місце під ними зафарбоване), без позначок фломастером
  stream_torso.png — тулуб стрімера (дихає)
  stream_head.png  — голова з навушниками (киває, мотає головою)
Пса в грі малюємо нашим анімованим спрайтом (assets/dog.png).
Запуск: python3 tools/gen_stream_room.py   (pillow, numpy, opencv-python-headless)"""
import os
import numpy as np
import cv2
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
A = os.path.join(HERE, "..", "assets")
SRC = os.path.join(HERE, "stream_room_ref.jpg")
W, H = 480, 268

# де на скриншоті сама картинка (решта — чорний інтерфейс телефона)
CROP = (0, 957, 1186, 1620)
HEAD = dict(center=(244, 142), axes=(41, 38))                       # еліпс голови з навушниками
TORSO = np.array([(194, 172), (294, 172), (302, 186), (306, 212), (182, 212), (186, 186)])
DOG = np.array([(306, 182), (358, 182), (362, 232), (304, 232)])


def main():
    img = Image.open(SRC).convert("RGB").crop(CROP).resize((W, H), Image.LANCZOS)
    rgb = np.asarray(img).copy()
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)

    head_mask = np.zeros((H, W), np.uint8)
    cv2.ellipse(head_mask, HEAD["center"], HEAD["axes"], 0, 0, 360, 255, -1)
    torso_mask = np.zeros((H, W), np.uint8)
    cv2.fillPoly(torso_mask, [TORSO], 255)
    dog_mask = np.zeros((H, W), np.uint8)
    cv2.fillPoly(dog_mask, [DOG], 255)

    # позначки фломастером: яскраво-зелені і яскраво-червоні мазки
    r, g, b = [rgb[..., i].astype(int) for i in range(3)]
    green = (g > 140) & (r < 150) & (b < 100) & (g - r > 40)
    red = (r > 160) & (g < 60) & (b < 60)
    red[:, 150:] = False  # червоні пакети в кімнаті не чіпаємо
    marks = ((green | red) * 255).astype(np.uint8)
    marks = cv2.dilate(marks, np.ones((5, 5), np.uint8))

    hole = cv2.dilate(head_mask | torso_mask, np.ones((5, 5), np.uint8)) | cv2.dilate(dog_mask, np.ones((3, 3), np.uint8)) | marks
    bg = cv2.inpaint(bgr, hole, 6, cv2.INPAINT_TELEA)
    bg = cv2.cvtColor(bg, cv2.COLOR_BGR2RGB)
    Image.fromarray(bg).save(os.path.join(A, "stream_bg.png"))

    # з вирізок прибираємо коричневе крісло (воно лишається у фоні)
    lum = (r + g + b) / 3
    chair = (r > 95) & (r < 175) & (r - b > 25) & (r - g > 25) & (lum > 70) & (lum < 140)
    def strip_chair(mask):
        # прибираємо лише ті «коричневі» ділянки, що торкаються краю вирізки (справжнє крісло зовні),
        # а очі, тату й тіні всередині героя лишаємо
        inside = (mask > 0)
        border = inside & ~cv2.erode(mask, np.ones((3, 3), np.uint8)).astype(bool)
        n, lab = cv2.connectedComponents((chair & inside).astype(np.uint8), connectivity=4)
        out = mask.copy()
        for k in range(1, n):
            comp = lab == k
            if (comp & border).any():
                out[comp] = 0
        return cv2.morphologyEx(out, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))

    head_mask = strip_chair(head_mask)
    torso_mask = strip_chair(torso_mask)

    def piece(mask, name):
        ys, xs = np.nonzero(mask)
        x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        out = np.dstack([rgb[y0:y1, x0:x1], mask[y0:y1, x0:x1]])
        Image.fromarray(out, "RGBA").save(os.path.join(A, name))
        print(f"{name}: x={x0} y={y0} w={x1 - x0} h={y1 - y0}")

    piece(torso_mask, "stream_torso.png")
    piece(head_mask, "stream_head.png")
    print("ok")


if __name__ == "__main__":
    main()
