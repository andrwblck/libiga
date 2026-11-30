"""Подарунки для шафи (assets/gifts/*.png) — піксельні колекційні речі.
Запуск: python3 tools/gen_gifts.py   (потрібні pillow; для книг — numpy і opencv-python-headless)

knit_pillow.png — в'язана подушка з помаранчевим купальником.
raptor.png — білий пікап зі смугами на підставці (ароматизатор); gun_man.png — фігурка в костюмі з пістолетом.
leb1ga_pop.png — фанко-фігурка Leb1ga на підставці зі скринею і ключем.
dog_books.png — фігурка нашого пса на стосі книжок з клешнею краба в зубах.
book_*.png — книги: обкладинка вирізається з фото (tools/gift_refs/*.jpg, кути задані в BOOKS),
вирівнюється, зменшується до 38x48 і переводиться в обмежену палітру; назви — піксельним шрифтом; зліва корінець.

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


def dog_on_books():
    """Фігурка нашого чау-чау (кадр «сидить» зі спрайту пса в грі) на стосі з трьох книжок,
    у зубах — червона клешня краба."""
    dog_sheet = Image.open(os.path.join(os.path.dirname(OUT), "dog.png")).convert("RGBA")
    d = dog_sheet.crop((7 * 40, 0, 8 * 40, 34))
    d = d.crop(d.getbbox())
    W, H = 40, d.height + 15
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # стос книжок: синя, червона, синя — корінцями до нас, з краєм сторінок
    books = [((60, 104, 196), 3, 34), ((206, 52, 40), 5, 31), ((70, 118, 212), 4, 32)]  # знизу вгору
    y = H - 1
    for col, x0, w in books:
        top = y - 4
        rect(im, x0, top + 1, x0 + w - 1, y, (*col, 255))
        rect(im, x0, top, x0 + w - 1, top, (236, 228, 206, 255))           # сторінки зверху
        rect(im, x0, y, x0 + w - 1, y, tuple(int(c * 0.6) for c in col) + (255,))
        rect(im, x0 + 4, top + 2, x0 + 11, top + 2, (240, 220, 140, 255))  # назва на корінці
        rect(im, x0 + w - 3, top + 1, x0 + w - 1, y - 1, tuple(min(255, int(c * 1.25)) for c in col) + (255,))
        y = top - 1
    # пес сидить на верхній книжці
    dx = 4
    im.alpha_composite(d, (dx, y + 2 - d.height))
    # клешня в зубах: шукаємо морду — найправіший піксель у верхній половині пса
    best = None
    for yy in range(d.height // 3, d.height * 2 // 3):
        for xx in range(d.width - 1, -1, -1):
            if d.getpixel((xx, yy))[3] > 0:
                if best is None or xx > best[0]:
                    best = (xx, yy)
                break
    mx, my = dx + best[0] - 1, y + 2 - d.height + best[1] + 2
    CL, CL_D, CL_L = (214, 40, 30, 255), (150, 20, 18, 255), (246, 96, 70, 255)
    rect(im, mx - 2, my, mx + 4, my + 2, CL)                               # основа клешні
    rect(im, mx - 2, my + 2, mx + 4, my + 2, CL_D)
    rect(im, mx + 5, my - 2, mx + 7, my - 1, CL)                           # верхній «палець»
    px(im, mx + 8, my - 1, CL)
    rect(im, mx + 5, my + 2, mx + 7, my + 3, CL)                           # нижній «палець»
    px(im, mx + 8, my + 3, CL_D)
    px(im, mx + 5, my, CL); px(im, mx + 5, my + 1, CL)
    px(im, mx, my, CL_L); px(im, mx + 1, my, CL_L); px(im, mx + 6, my - 2, CL_L)
    # контур тільки навколо клешні і книжок (пес уже з контуром)
    mask = [[im.getpixel((x, y2))[3] > 0 for x in range(W)] for y2 in range(H)]
    out = im.copy()
    for y2 in range(H):
        for x in range(W):
            if not mask[y2][x]:
                if any(0 <= x + a < W and 0 <= y2 + b < H and mask[y2 + b][x + a]
                       and im.getpixel((x + a, y2 + b))[:3] in (CL[:3], CL_D[:3], CL_L[:3])
                       for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out.putpixel((x, y2), INK)
    for (col, x0, w), yy in zip(books, (H - 1, H - 6, H - 11)):            # контур книжок
        for x in range(x0 - 1, x0 + w + 1):
            if out.getpixel((x, yy + 1 if yy + 1 < H else yy))[3] == 0:
                pass
        rect(out, x0 - 1, yy - 4, x0 - 1, yy, INK)
        rect(out, x0 + w, yy - 4, x0 + w, yy, INK)
    rect(out, books[0][1], H - 1, books[0][1] + books[0][2] - 1, H - 1, INK)
    return out


def leb1ga_figure():
    """Фанко-фігурка стрімера на чорній підставці з табличкою: коричневий капелюх, кучері,
    великі блакитні очі, жилетка з ременем, оливкові шорти, тату, тапки-рибки,
    золотий ключ у руці і відкрита скриня поруч."""
    W, H = 44, 54
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    SKIN, SKIN_D = (238, 194, 162, 255), (206, 152, 122, 255)
    HAT, HAT_D, HAT_L = (104, 64, 34, 255), (70, 42, 22, 255), (140, 92, 52, 255)
    HAIR, HAIR_L = (46, 32, 26, 255), (78, 56, 44, 255)
    GOLD, GOLD_D = (222, 186, 64, 255), (160, 124, 34, 255)
    # підставка
    rect(im, 3, 46, 40, 47, (54, 54, 60, 255))
    rect(im, 2, 48, 41, 53, (24, 24, 28, 255))
    rect(im, 14, 49, 29, 52, GOLD_D)
    rect(im, 15, 50, 28, 51, (40, 32, 20, 255))                 # табличка «Leb1ga»
    for x in (16, 18, 19, 21, 23, 25, 26):
        px(im, x, 50, GOLD); px(im, x, 51, GOLD) if x % 2 else None
    # скриня зліва, відкрита
    rect(im, 2, 37, 12, 45, (112, 70, 36, 255))
    rect(im, 2, 31, 12, 34, (90, 56, 28, 255))                  # відкинута кришка
    rect(im, 3, 35, 11, 36, (30, 20, 14, 255))                  # темне нутро
    for x in (4, 7, 10):
        rect(im, x, 31, x, 45, GOLD)
    rect(im, 2, 41, 12, 41, GOLD_D)
    # тапки-рибки
    for x0 in (15, 26):
        rect(im, x0, 43, x0 + 7, 45, (96, 180, 52, 255))
        rect(im, x0 + 1, 42, x0 + 5, 42, (210, 206, 58, 255))
        px(im, x0 + 7, 42, (210, 206, 58, 255)); px(im, x0 + 8, 43, (210, 206, 58, 255))  # хвіст
        px(im, x0 + 1, 43, (20, 20, 20, 255))                    # око рибки
    # ноги і шорти
    rect(im, 17, 38, 20, 41, SKIN); rect(im, 27, 38, 30, 41, SKIN)
    px(im, 18, 39, (70, 60, 70, 255)); px(im, 28, 40, (70, 60, 70, 255))      # тату
    rect(im, 16, 31, 31, 37, (112, 122, 62, 255))
    rect(im, 23, 34, 24, 37, (84, 92, 44, 255))
    rect(im, 16, 37, 21, 37, (90, 98, 50, 255)); rect(im, 26, 37, 31, 37, (90, 98, 50, 255))
    # тулуб: світла футболка, коричнева жилетка, ремінь навскіс, пояс
    rect(im, 16, 22, 31, 30, (214, 186, 136, 255))
    rect(im, 16, 22, 19, 30, (96, 60, 30, 255)); rect(im, 28, 22, 31, 30, (96, 60, 30, 255))
    for i in range(8):
        px(im, 19 + i, 22 + i, (60, 36, 20, 255))
    rect(im, 16, 30, 31, 30, (70, 44, 24, 255)); px(im, 23, 30, GOLD); px(im, 24, 30, GOLD)
    # золотий ключ (тримає вгору біля голови)
    rect(im, 11, 12, 12, 34, GOLD)
    rect(im, 11, 12, 11, 34, GOLD_D)
    ellipse(im, 11.5, 9, 2.6, 2.6, GOLD)
    px(im, 11, 9, (0, 0, 0, 0)); px(im, 12, 9, (0, 0, 0, 0))     # дірка в голівці
    px(im, 10, 11, GOLD_D)
    rect(im, 13, 33, 14, 33, GOLD); rect(im, 13, 35, 14, 35, GOLD); rect(im, 11, 35, 12, 35, GOLD)
    # руки з тату
    rect(im, 13, 22, 15, 30, SKIN); rect(im, 32, 22, 34, 30, SKIN)
    rect(im, 13, 22, 15, 23, (214, 186, 136, 255)); rect(im, 32, 22, 34, 23, (214, 186, 136, 255))
    for (x, y) in [(14, 25), (13, 27), (15, 28), (33, 25), (32, 27), (34, 28)]:
        px(im, x, y, (70, 60, 76, 255))
    rect(im, 10, 29, 14, 32, SKIN_D)                             # кулак з ключем
    rect(im, 11, 29, 13, 29, SKIN)
    rect(im, 32, 31, 34, 32, SKIN)
    # велика голова
    ellipse(im, 25, 14, 9.5, 8, SKIN)
    rect(im, 18, 20, 32, 21, SKIN_D)
    # кучері — густа шапка, що виглядає з-під капелюха
    for y in range(7, 12):
        for x in range(15, 36):
            if ((x - 25) / 10.5) ** 2 + ((y - 12) / 5.5) ** 2 <= 1.0:
                px(im, x, y, HAIR)
    for x in range(16, 35):                                       # нерівний край чубчика
        if x % 3 != 0:
            px(im, x, 12, HAIR)
    for y in range(12, 17):
        px(im, 15, y, HAIR); px(im, 16, y, HAIR) if y < 15 else None
        px(im, 34, y, HAIR); px(im, 35, y, HAIR) if y < 15 else None
    for (x, y) in [(18, 9), (21, 10), (24, 9), (27, 10), (30, 9), (33, 10), (19, 11), (25, 11), (31, 11)]:
        px(im, x, y, HAIR_L)                                      # завитки
    # очі — великі, блакитні, з бліками
    for ex in (19, 27):
        rect(im, ex, 13, ex + 4, 17, (250, 250, 252, 255))
        rect(im, ex + 1, 13, ex + 4, 17, (60, 134, 228, 255))
        rect(im, ex + 2, 14, ex + 3, 16, (24, 40, 90, 255))
        px(im, ex + 1, 14, (230, 240, 255, 255)); px(im, ex + 2, 14, (230, 240, 255, 255))
        rect(im, ex, 13, ex + 4, 13, (40, 30, 30, 255))          # верхня повіка
    px(im, 25, 18, SKIN_D)                                       # ніс
    rect(im, 24, 20, 26, 20, (180, 100, 90, 255))                # рот
    # капелюх
    rect(im, 9, 6, 41, 7, HAT)
    rect(im, 10, 5, 40, 5, HAT_L)
    rect(im, 8, 7, 10, 7, HAT); rect(im, 40, 7, 42, 7, HAT)
    rect(im, 16, 0, 34, 4, HAT)
    rect(im, 17, 0, 33, 0, HAT_L)
    rect(im, 24, 0, 26, 1, HAT_D)                                # заглибина на тулії
    rect(im, 16, 4, 34, 4, HAT_D)                                # стрічка
    # контур
    mask = [[im.getpixel((x, y))[3] > 0 for x in range(W)] for y in range(H)]
    out = im.copy()
    for y in range(H):
        for x in range(W):
            if not mask[y][x] and any(0 <= x + a < W and 0 <= y + b < H and mask[y + b][x + a]
                                      for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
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


def gun_man():
    """3D-фігурка: чоловік у чорному костюмі й водолазці, з усмішкою, в одній руці горнятко,
    у другій — піднятий пістолет."""
    W, H = 30, 58
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    SKIN, SKIN_D = (226, 186, 166, 255), (186, 144, 126, 255)
    SUIT, SUIT_L, SUIT_D = (54, 56, 62, 255), (80, 82, 90, 255), (34, 36, 40, 255)
    # голова
    ellipse(im, 14, 7.5, 4.6, 5.6, SKIN)
    rect(im, 10, 2, 18, 4, (40, 32, 30, 255)); rect(im, 9, 4, 10, 6, (40, 32, 30, 255))
    rect(im, 18, 4, 19, 5, (40, 32, 30, 255)); px(im, 12, 2, (70, 58, 52, 255))
    px(im, 12, 7, (40, 30, 30, 255)); px(im, 16, 7, (40, 30, 30, 255))
    rect(im, 13, 10, 15, 10, (160, 96, 86, 255)); px(im, 12, 9, (160, 96, 86, 255)); px(im, 16, 9, (160, 96, 86, 255))  # усмішка
    px(im, 11, 8, (236, 170, 160, 255)); px(im, 17, 8, (236, 170, 160, 255))
    rect(im, 10, 11, 18, 12, SKIN_D)
    # водолазка і піджак
    rect(im, 12, 13, 16, 15, (24, 24, 28, 255))
    rect(im, 8, 15, 20, 33, SUIT)
    rect(im, 12, 15, 16, 26, (24, 24, 28, 255))           # водолазка у вирізі
    for i in range(6):
        px(im, 11 + i // 3, 16 + i, SUIT_L); px(im, 17 - i // 3, 16 + i, SUIT_L)  # лацкани
    px(im, 14, 27, SUIT_L); px(im, 14, 30, SUIT_L)        # ґудзики
    rect(im, 8, 33, 20, 33, SUIT_D)
    # рука з горнятком (ліворуч, зігнута)
    rect(im, 5, 16, 8, 26, SUIT); rect(im, 5, 16, 5, 26, SUIT_D)
    rect(im, 3, 25, 8, 27, SUIT)
    rect(im, 1, 26, 4, 28, SKIN)
    rect(im, 0, 23, 4, 25, (150, 196, 226, 255)); rect(im, 0, 23, 4, 23, (210, 232, 246, 255))  # горнятко
    # рука з пістолетом (праворуч, піднята)
    rect(im, 20, 16, 23, 22, SUIT)
    rect(im, 22, 10, 25, 17, SUIT); rect(im, 25, 10, 25, 17, SUIT_D)
    rect(im, 22, 7, 25, 9, SKIN)
    rect(im, 23, 0, 25, 7, (22, 22, 26, 255))              # ствол угору
    rect(im, 25, 4, 27, 7, (22, 22, 26, 255))              # руків'я
    px(im, 24, 1, (90, 90, 100, 255))
    # штани й черевики
    rect(im, 9, 34, 19, 52, SUIT_D)
    rect(im, 14, 40, 14, 52, (18, 18, 22, 255))
    rect(im, 10, 34, 10, 52, SUIT)
    rect(im, 7, 53, 13, 55, (100, 58, 40, 255)); rect(im, 15, 53, 21, 55, (100, 58, 40, 255))
    rect(im, 7, 53, 9, 53, (140, 90, 64, 255)); rect(im, 15, 53, 17, 53, (140, 90, 64, 255))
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

REFS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "gift_refs")
CW, CH = 38, 48          # обкладинка в пікселях гри

# піксельний шрифт 5 рядків заввишки (тільки потрібні літери; «#» — піксель)
GLYPHS = {
    "Р": ["##.", "#.#", "##.", "#..", "#.."], "И": ["#..#", "#..#", "#.##", "##.#", "#..#"],
    "Б": ["###", "#..", "##.", "#.#", "##."], "А": [".#.", "#.#", "###", "#.#", "#.#"],
    "М": ["#...#", "##.##", "#.#.#", "#...#", "#...#"], "Л": [".##", "#.#", "#.#", "#.#", "#.#"],
    "Е": ["###", "#..", "##.", "#..", "###"], "Г": ["###", "#..", "#..", "#..", "#.."],
    "І": ["#", "#", "#", "#", "#"], "О": [".#.", "#.#", "#.#", "#.#", ".#."],
    "Н": ["#.#", "#.#", "###", "#.#", "#.#"], "В": ["##.", "#.#", "##.", "#.#", "##."],
    "-": ["..", "..", "##", "..", ".."], "Д": [".###.", ".#.#.", ".#.#.", "#####", "#...#"],
    "З": ["##.", "..#", ".#.", "..#", "##."], "Я": [".##", "#.#", ".##", "#.#", "#.#"],
    "Ш": ["#.#.#", "#.#.#", "#.#.#", "#.#.#", "#####"], " ": [".", ".", ".", ".", "."],
}


def text_width(t, scale=1):
    return (sum(len(GLYPHS[ch][0]) for ch in t) + len(t) - 1) * scale


def draw_text(im, t, y, col, scale=1, x=None, shadow=(16, 12, 20, 255)):
    """Назва по центру обкладинки (або з x), з темною тінню, щоб читалась на будь-якому фоні."""
    x = 1 + (im.width - 2 - text_width(t, scale)) // 2 if x is None else x   # стовпчик 0 — під ребром корінця
    for pass_col, off in ((shadow, 1), (col, 0)):
        cx = x
        for ch in t:
            g = GLYPHS[ch]
            for gy, row in enumerate(g):
                for gx, v in enumerate(row):
                    if v == "#":
                        for sy in range(scale):
                            for sx in range(scale):
                                px(im, cx + gx * scale + sx + off, y + gy * scale + sy + off, pass_col)
            cx += (len(g[0]) + 1) * scale


def thin_line(im, y, w, col):
    x0 = (im.width - w) // 2
    for x in range(x0, x0 + w):
        if x % 4 != 3:                                      # «дрібний текст» — штрихи з пробілами
            px(im, x, y, col)


def title_fish(c):
    draw_text(c, "РИБА", 4, (236, 236, 244, 255), scale=2)
    thin_line(c, 16, 24, (200, 204, 224, 255))


def title_legion(c):
    draw_text(c, "МИ ЛЕГІОН", 3, (244, 244, 250, 255))
    thin_line(c, 10, 16, (210, 214, 236, 255))
    thin_line(c, CH - 4, 20, (200, 204, 220, 255))


def title_wof(c):
    rect(c, 1, 27, CW - 2, CH - 2, (240, 238, 234, 255))   # біла нижня частина обкладинки
    draw_text(c, "ГАВ-ДЗЯВ", 29, (224, 52, 30, 255), shadow=(250, 200, 190, 255))
    thin_line(c, 36, 24, (150, 150, 156, 255))
    for (x, y) in [(4, 40), (12, 42), (22, 41), (29, 43)]:  # лапки
        rect(c, x, y, x + 1, y + 1, (40, 34, 36, 255))


def title_misha(c):
    rect(c, 1, 27, CW - 2, 37, (92, 52, 176, 255))          # фіолетова плашка
    rect(c, 1, 27, CW - 2, 27, (128, 92, 214, 255))
    draw_text(c, "МІШАЛЕНД", 29, (246, 244, 252, 255), shadow=(52, 24, 110, 255))
    thin_line(c, 35, 20, (200, 186, 240, 255))


# кути обкладинки на фото (ліво-верх, право-верх, право-низ, ліво-низ), колір корінця, назва
BOOKS = {
    "book_fish":   ([(861, 193), (1503, 186), (1585, 1153), (1004, 1229)], (40, 34, 86), title_fish),
    "book_legion": ([(1068, 150), (1599, 193), (1671, 988), (1126, 1103)], (36, 52, 120), title_legion),
    "book_wof":    ([(1133, 7), (1721, 122), (1628, 802), (1057, 788)], (236, 232, 226), title_wof),
    "book_misha":  ([(1154, 136), (1828, 143), (1843, 1111), (1162, 1133)], (88, 82, 90), title_misha),
}


def cover(name, pts, title):
    import cv2, numpy as np
    im = cv2.imread(os.path.join(REFS, name + ".jpg"))
    big_w, big_h = CW * 10, int(CH * 10 / 0.93)
    M = cv2.getPerspectiveTransform(np.float32(pts), np.float32([(0, 0), (big_w, 0), (big_w, big_h), (0, big_h)]))
    w = cv2.warpPerspective(im, M, (big_w, big_h))[: CH * 10]          # знизу пальці — відрізаємо
    w = cv2.bilateralFilter(w, 9, 60, 9)                                 # згладжуємо шум відео
    w = cv2.cvtColor(w, cv2.COLOR_BGR2RGB)
    small = cv2.resize(w, (CW, CH), interpolation=cv2.INTER_AREA).astype(np.float32)
    lo, hi = np.percentile(small, 2), np.percentile(small, 98)           # автоконтраст
    small = np.clip((small - lo) * 255.0 / max(hi - lo, 1.0), 0, 255).astype(np.uint8)
    hsv = cv2.cvtColor(small, cv2.COLOR_RGB2HSV).astype(np.float32)
    hsv[..., 1] = np.clip(hsv[..., 1] * 1.3, 0, 255)
    small = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB)
    pim = Image.fromarray(small).quantize(colors=14, method=Image.Quantize.MEDIANCUT,
                                          dither=Image.Dither.NONE).convert("RGBA")
    title(pim)
    return pim


def book(name, pts, spine_col, title):
    """Книга стоїть, повернута трохи боком: обкладинка, ліворуч корінець, зверху край сторінок."""
    W, H = CW + 5, CH + 3
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    im.paste(cover(name, pts, title), (4, 2))
    sc = spine_col
    for c in range(4):                                       # корінець, що йде назад-ліворуч
        shift = 2 - c // 2
        k = 0.72 + c * 0.08
        for y in range(CH):
            px(im, c, 3 + y - shift, (int(sc[0] * k), int(sc[1] * k), int(sc[2] * k), 255))
    for y in (8, 9, 10, CH - 6):                              # смужки назви на корінці
        px(im, 1, y, (230, 220, 200, 255)); px(im, 2, y, (230, 220, 200, 255))
    mask = [[im.getpixel((x, y))[3] > 0 for x in range(W)] for y in range(H)]
    out = im.copy()
    for y in range(H):
        for x in range(W):
            if mask[y][x] and any(not (0 <= x + dx < W and 0 <= y + dy < H and mask[y + dy][x + dx])
                                  for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.putpixel((x, y), INK)
    for y in range(2, CH + 2):                                # ребро між корінцем і обкладинкою
        out.putpixel((4, y), (20, 16, 22, 255))
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    woody_pop().save(os.path.join(OUT, "woody_pop.png"))
    dog_on_books().save(os.path.join(OUT, "dog_books.png"))
    leb1ga_figure().save(os.path.join(OUT, "leb1ga_pop.png"))
    raptor().save(os.path.join(OUT, "raptor.png"))
    gun_man().save(os.path.join(OUT, "gun_man.png"))
    knit_pillow().save(os.path.join(OUT, "knit_pillow.png"))
    for name, (pts, col, title) in BOOKS.items():
        book(name, pts, col, title).save(os.path.join(OUT, name + ".png"))
    print("ok")
