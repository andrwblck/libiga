"""Подарунки для шафи (assets/gifts/*.png) — піксельні колекційні речі.
Запуск: python3 tools/gen_gifts.py   (потрібен pillow)

woody_pop.png — вінілова фігурка дятла в коробці з віконцем, повернута боком
(видно лицьову сторону, бічну стінку і верх). Розмір 36x48, у шафі малюється 1:1.
raptor.png — білий пікап зі смугами на підставці (ароматизатор).
knit_pillow.png — в'язана подушка з помаранчевим купальником."""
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


def outlined(im):
    """Темний контур по краю силуету (як у всіх спрайтах гри)."""
    W, H = im.size
    mask = [[im.getpixel((x, y))[3] > 0 for x in range(W)] for y in range(H)]
    out = im.copy()
    for y in range(H):
        for x in range(W):
            if not mask[y][x] and any(0 <= x + a < W and 0 <= y + b < H and mask[y + b][x + a]
                                      for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    return out


def raptor():
    """Білий пікап-раптор з двома темно-синіми смугами на підставці (ароматизатор у машину):
    бачимо бік і перед (3/4), смуги йдуть по даху й капоту і спускаються на бампер."""
    W, H = 50, 36
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    WH, SH, SH2 = (238, 240, 244, 255), (200, 204, 214, 255), (160, 164, 178, 255)
    NAVY, GL, GLL = (34, 38, 104, 255), (26, 26, 36, 255), (72, 82, 116, 255)
    TY, RIM = (22, 22, 24, 255), (176, 178, 186, 255)
    # підставка з кліпсою
    rect(im, 9, 32, 42, 35, (30, 30, 34, 255))
    rect(im, 10, 31, 41, 31, (66, 66, 72, 255))
    rect(im, 23, 27, 27, 30, (196, 198, 206, 255))
    for y in (28, 30):
        rect(im, 23, y, 27, y, (120, 122, 130, 255))
    # колеса (за кузовом)
    for cx, cy, r in ((9, 24, 4.6), (28, 25, 4.8), (44, 25, 4.0)):
        ellipse(im, cx, cy, r, r, TY)
        ellipse(im, cx, cy, r * 0.45, r * 0.45, RIM)
    # кузов: бік (кузов + кабіна)
    rect(im, 2, 13, 20, 22, WH)                 # борт кузова
    rect(im, 2, 11, 20, 12, SH2)                # край кузова, видно дно
    rect(im, 3, 12, 19, 12, (96, 98, 108, 255))
    rect(im, 20, 6, 32, 22, WH)                 # кабіна
    rect(im, 22, 8, 31, 13, GL)                 # бокове вікно
    rect(im, 26, 8, 26, 13, WH)                 # стійка між вікнами
    px(im, 23, 9, GLL); px(im, 24, 9, GLL); px(im, 28, 9, GLL)
    rect(im, 21, 4, 33, 5, WH)                  # дах
    rect(im, 21, 4, 33, 4, NAVY); rect(im, 21, 5, 33, 5, SH)
    for y in range(6, 11):                      # лобове скло, похиле до капота
        rect(im, 33, y, 33 + (y - 6) + 1, y, GL)
    px(im, 34, 8, GLL); px(im, 35, 9, GLL)
    for x in (9, 28):                           # чорні арки над колесами
        rect(im, x - 5, 19, x + 5, 19, (40, 40, 46, 255))
    rect(im, 33, 11, 44, 13, WH)                # капот
    rect(im, 33, 11, 44, 11, NAVY); rect(im, 33, 13, 44, 13, NAVY)
    # перед: решітка, фари, смуги вниз на бампер
    rect(im, 39, 14, 48, 22, WH)
    rect(im, 40, 16, 47, 19, GL)
    rect(im, 41, 17, 46, 17, (232, 122, 40, 255))  # оранжевий напис на решітці
    rect(im, 39, 14, 40, 15, (252, 244, 206, 255)); rect(im, 47, 14, 48, 15, (252, 244, 206, 255))
    for x in (42, 45):
        rect(im, x, 14, x, 15, NAVY); rect(im, x, 20, x, 22, NAVY)
    rect(im, 39, 14, 39, 22, SH)                # ребро між боком і передом
    # тіні й нижня окантовка
    rect(im, 2, 21, 38, 22, SH)
    rect(im, 2, 18, 38, 18, SH)                 # лінія дверей / борту
    rect(im, 20, 14, 20, 21, SH)
    rect(im, 39, 22, 48, 22, (40, 40, 46, 255)) # бампер
    for cx, cy, r in ((9, 24, 4.6), (28, 25, 4.8)):   # передні половинки коліс поверх кузова
        for y in range(int(cy), int(cy + r) + 1):
            for x in range(int(cx - r), int(cx + r) + 1):
                if ((x - cx) ** 2 + (y - cy) ** 2) <= r * r:
                    px(im, x, y, TY if ((x - cx) ** 2 + (y - cy) ** 2) > (r * 0.45) ** 2 else RIM)
    return outlined(im)


def knit_pillow():
    """В'язана сіра подушка з помаранчевою облямівкою; спереду дві в'язані «опуклості»
    в помаранчевому в'язаному купальнику із зав'язками."""
    W, H = 44, 32
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    GR, GR_D, GR_L, GR_DD = (180, 174, 164, 255), (152, 146, 138, 255), (206, 200, 190, 255), (118, 112, 106, 255)
    OR, OR_D, OR_L = (242, 116, 36, 255), (200, 82, 22, 255), (255, 160, 90, 255)
    # подушка з помаранчевою облямівкою
    rect(im, 1, 4, 42, 30, OR)
    rect(im, 2, 5, 41, 29, GR)
    for y in range(6, 29, 2):                               # тиха в'язка: рядки петель
        for x in range(3 + (y // 2) % 2, 41, 3):
            px(im, x, y, GR_D)
    rect(im, 2, 27, 41, 29, GR_D)
    # дві опуклості з об'ємом: світло зліва-зверху, тінь знизу
    for cx in (14, 29):
        for y in range(9, 26):
            for x in range(cx - 9, cx + 10):
                d = ((x - cx) / 9.0) ** 2 + ((y - 17.0) / 8.0) ** 2
                if d <= 1.0:
                    lx, ly = (x - cx + 4) / 9.0, (y - 17.0 + 4) / 8.0
                    col = GR_L if lx * lx + ly * ly < 0.3 else GR
                    if d > 0.6 and (y > 16 or x > cx + 5):
                        col = GR_DD
                    px(im, x, y, col)
    # чашечки — два окремі трикутники вершиною догори
    for cx, tilt in ((14, 1), (29, -1)):
        top, bot = 11, 19
        for y in range(top, bot + 1):
            half = (y - top) * 0.55
            xc = cx + tilt * (bot - y) // 4
            for x in range(int(round(xc - half)), int(round(xc + half)) + 1):
                px(im, x, y, OR_D if (x + 2 * y) % 5 == 0 else OR)
            px(im, int(round(xc + half)), y, OR_D)
        rect(im, cx - 4 + tilt, bot, cx + 4 + tilt, bot, OR_D)
        px(im, cx + tilt * 2 - 1, top + 3, OR_L); px(im, cx + tilt * 2 - 2, top + 5, OR_L)
    rect(im, 19, 18, 24, 18, OR_D)                          # перемичка між чашечками
    # зав'язки: від верхівок чашечок до середини верхнього краю
    for i in range(7):
        px(im, 15 + i, 11 - i if 11 - i > 3 else 4, OR_D)
        px(im, 28 - i, 11 - i if 11 - i > 3 else 4, OR_D)
    rect(im, 20, 1, 23, 3, OR)                              # петля, за яку тримають
    rect(im, 21, 2, 22, 2, (0, 0, 0, 0))
    # бічні шнурки від нижніх кутів чашечок до країв
    for i, x in enumerate(range(3, 10)):
        px(im, x, 21 - i // 3, OR_D)
    for i, x in enumerate(range(40, 33, -1)):
        px(im, x, 21 - i // 3, OR_D)
    return outlined(im)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    woody_pop().save(os.path.join(OUT, "woody_pop.png"))
    raptor().save(os.path.join(OUT, "raptor.png"))
    knit_pillow().save(os.path.join(OUT, "knit_pillow.png"))
    print("ok")
