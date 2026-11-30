"""Подарунки для шафи (assets/gifts/*.png) — піксельні колекційні речі.
Запуск: python3 tools/gen_gifts.py   (потрібен pillow)

woody_pop.png — вінілова фігурка дятла в коробці з віконцем, повернута боком
(видно лицьову сторону, бічну стінку і верх). Розмір 36x48, у шафі малюється 1:1."""
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "gifts")

INK = (38, 30, 36, 255)
WHITE = (242, 240, 234, 255)
WHITE_SH = (214, 210, 204, 255)
WOOD = (236, 208, 160, 255)
WOOD_D = (214, 180, 128, 255)
RED = (218, 40, 34, 255)
RED_L = (246, 86, 70, 255)
RED_D = (150, 22, 22, 255)
YEL = (250, 202, 44, 255)
YEL_D = (212, 150, 20, 255)
BLUE = (44, 92, 196, 255)
BLUE_D = (28, 60, 140, 255)
BLACK = (14, 12, 16, 255)
GREY = (70, 70, 78, 255)
GREY_D = (52, 52, 60, 255)
GREEN = (170, 222, 150, 255)
GREEN_D = (96, 160, 90, 255)


def rect(im, x0, y0, x1, y1, col):
    """Прямокутник включно з x1, y1."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if 0 <= x < im.width and 0 <= y < im.height:
                im.putpixel((x, y), col)


def px(im, x, y, col):
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), col)


def ellipse(im, cx, cy, rx, ry, col):
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                px(im, x, y, col)


def wood(im, x0, y0, x1, y1):
    """Фон «під дерево», як на коробці."""
    rect(im, x0, y0, x1, y1, WOOD)
    for x in range(x0, x1 + 1):
        if (x - x0) % 3 == 2:
            for y in range(y0, y1 + 1):
                if (y + x) % 5 != 0:
                    px(im, x, y, WOOD_D)


def woodpecker(im, cx, top):
    """Фігурка: величезна червона голова з чубом, круглі чорні очі, широкий жовтий дзьоб,
    синє тільце з білою грудкою, руки в білих рукавичках розведені."""
    # чуб — високий, загнутий назад
    for (dx, dy) in [(2, -1), (3, -1), (1, 0), (2, 0), (3, 0), (0, 1), (1, 1), (2, 1), (0, 2), (1, 2), (2, 2), (-1, 3), (0, 3), (1, 3)]:
        px(im, cx + dx, top + dy, RED)
    px(im, cx + 3, top - 1, RED_L)
    # голова
    ellipse(im, cx + 0.5, top + 8, 6.6, 5.6, RED)
    for (x, y) in [(-4, 5), (-3, 4), (-2, 4), (-4, 6)]:
        px(im, cx + x, top + y, RED_L)                      # відблиск вінілу
    for x in range(-5, 7):
        px(im, cx + x, top + 12, RED_D)
    # очі
    for ex in (-3, 3):
        ellipse(im, cx + ex + 0.5, top + 8.5, 1.9, 2.5, BLACK)   # великі круглі очі
        px(im, cx + ex - 1, top + 7, (120, 120, 140, 255))        # м'який відблиск
    # дзьоб
    rect(im, cx - 6, top + 11, cx + 7, top + 13, YEL)
    rect(im, cx - 5, top + 14, cx + 6, top + 14, YEL_D)
    px(im, cx - 7, top + 12, YEL); px(im, cx + 8, top + 12, YEL)
    px(im, cx, top + 13, (200, 60, 50, 255)); px(im, cx + 1, top + 13, (200, 60, 50, 255))  # усмішка
    # тільце
    rect(im, cx - 3, top + 15, cx + 4, top + 21, BLUE)
    rect(im, cx - 1, top + 15, cx + 2, top + 20, WHITE)
    rect(im, cx + 4, top + 16, cx + 4, top + 21, BLUE_D)
    # руки в рукавичках
    rect(im, cx - 7, top + 16, cx - 4, top + 17, WHITE)
    rect(im, cx + 5, top + 16, cx + 8, top + 17, WHITE)
    px(im, cx - 8, top + 15, WHITE); px(im, cx + 9, top + 15, WHITE)
    # ніжки
    rect(im, cx - 3, top + 22, cx - 1, top + 22, BLUE_D)
    rect(im, cx + 2, top + 22, cx + 4, top + 22, BLUE_D)


def side_panel():
    """Бічна стінка (плоска, 9x44): дерево, вирізка великої голови, наліпка «POP», внизу — білий."""
    s = Image.new("RGBA", (9, 44), WOOD)
    wood(s, 0, 0, 8, 43)
    rect(s, 1, 2, 5, 6, WHITE)                               # бульбашка з логотипом
    rect(s, 2, 3, 4, 4, YEL)
    px(s, 3, 5, RED)
    ellipse(s, 5, 20, 5.5, 8.5, RED)                         # голова на всю стінку
    px(s, 1, 15, RED_L); px(s, 2, 14, RED_L)
    ellipse(s, 4, 19, 1.3, 1.8, BLACK)
    rect(s, 0, 25, 8, 27, YEL)
    rect(s, 1, 28, 8, 28, YEL_D)
    rect(s, 3, 31, 8, 35, BLUE)
    rect(s, 5, 31, 7, 34, WHITE)
    rect(s, 0, 37, 8, 43, WHITE)
    rect(s, 1, 39, 7, 39, RED)                               # підпис боком
    rect(s, 1, 41, 6, 41, (170, 170, 170, 255))
    return s


def woody_pop():
    im = Image.new("RGBA", (36, 48), (0, 0, 0, 0))
    # лицьова сторона: x 10..35, y 4..47
    rect(im, 10, 4, 35, 47, WHITE)
    wood(im, 11, 5, 34, 13)
    rect(im, 11, 5, 17, 11, WHITE)                           # бульбашка «POP!»
    rect(im, 12, 6, 16, 9, YEL)
    rect(im, 13, 7, 15, 8, RED)
    rect(im, 12, 10, 16, 10, RED)
    rect(im, 19, 8, 29, 9, RED)                              # назва серії
    px(im, 21, 8, YEL); px(im, 25, 8, YEL)
    rect(im, 31, 6, 34, 10, WHITE)                           # номер
    for (x, y) in [(31, 7), (32, 7), (33, 7), (32, 8), (31, 9), (32, 9), (33, 9)]:
        px(im, x, y, RED)
    # віконце з фігуркою
    rect(im, 12, 14, 33, 37, GREY)
    rect(im, 12, 14, 13, 37, GREY_D)
    rect(im, 12, 14, 33, 14, GREY_D)
    woodpecker(im, 23, 14)
    for y in range(15, 36, 4):                               # відблиск на пластику
        px(im, 32, y, (150, 150, 160, 255))
    px(im, 31, 16, (190, 190, 200, 255))
    # низ: назва персонажа і зелена плашка
    rect(im, 13, 39, 32, 40, RED)
    rect(im, 12, 41, 34, 44, GREEN)
    for x in range(13, 33, 3):
        px(im, x, 42, GREEN_D); px(im, x + 1, 43, GREEN_D)
    rect(im, 11, 46, 34, 46, WHITE_SH)
    # бічна стінка, зсунута назад-ліворуч (зріз 3 px по висоті на 9 px ширини)
    side = side_panel()
    for c in range(9):
        shift = round((9 - c) / 3)
        for y in range(44):
            r, g, b, a = side.getpixel((c, y))
            px(im, 1 + c, 4 + y - shift, (int(r * 0.9), int(g * 0.9), int(b * 0.9), a))
    # верх коробки — паралелограм від передньої грані назад-ліворуч
    for y in range(1, 4):
        k = 4 - y                                            # на скільки рядків далі від лиця
        for x in range(10 - k * 3, 36 - k * 3):
            px(im, x, y, (250, 248, 244, 255))
    # контур
    mask = [[im.getpixel((x, y))[3] > 0 for x in range(36)] for y in range(48)]
    out = im.copy()
    for y in range(48):
        for x in range(36):
            if not mask[y][x]:
                continue
            edge = any(not (0 <= x + dx < 36 and 0 <= y + dy < 48 and mask[y + dy][x + dx])
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if edge:
                out.putpixel((x, y), INK)
    for y in range(4, 47):                                   # ребро між боком і лицем
        out.putpixel((10, y), WHITE_SH)
    for x in range(11, 35):                                  # ребро верху
        out.putpixel((x, 4), WHITE_SH)
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    woody_pop().save(os.path.join(OUT, "woody_pop.png"))
    print("ok")
