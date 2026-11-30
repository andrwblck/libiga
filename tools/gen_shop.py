"""Іконки товарів онлайн-магазину (24x24) і посилка. Запуск: python3 tools/gen_shop.py"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_world import C, canvas, save, rect, px, sphere, ellipse, polygon, line, outline, shadow, ramp_pick

OLIVE = [C(52, 58, 34), C(74, 82, 46), C(98, 108, 62), C(128, 138, 84)]


def armor(c, o):
    polygon(c, [(o + 5, 4), (o + 9, 2), (o + 15, 2), (o + 19, 4), (o + 20, 21), (o + 4, 21)], OLIVE[2])
    rect(c, o + 6, 8, 12, 9, OLIVE[1])                 # плита
    for y in (10, 13, 16):
        rect(c, o + 7, y, 10, 1, OLIVE[0])              # стропи MOLLE
    rect(c, o + 9, 2, 6, 3, C(30, 30, 30))              # горловина
    rect(c, o + 6, 4, 2, 4, OLIVE[3])
    rect(c, o + 10, 18, 4, 2, C(150, 40, 40))           # підсумок з турнікетом


def mavic(c, o):
    for (x, y) in [(o + 4, 5), (o + 20, 5), (o + 4, 19), (o + 20, 19)]:
        line(c, o + 12, 12, x, y, C(70, 72, 80))
        ellipse(c, x, y, 3.5, 1.5, C(170, 176, 186))    # пропелери
    ellipse(c, o + 12, 12, 5, 4, C(120, 124, 134))
    ellipse(c, o + 11, 11, 3, 2, C(170, 176, 186))
    rect(c, o + 11, 15, 3, 3, C(30, 32, 38)); px(c, o + 12, 16, C(90, 140, 220))  # камера


def boots(c, o):
    for dx in (0, 9):
        polygon(c, [(o + 3 + dx, 3), (o + 9 + dx, 3), (o + 9 + dx, 16), (o + 13 + dx, 18), (o + 13 + dx, 21), (o + 3 + dx, 21)], C(110, 84, 52))
        rect(c, o + 3 + dx, 20, 10, 2, C(40, 34, 30))
        for y in range(6, 15, 3):
            px(c, o + 6 + dx, y, C(60, 46, 30)); px(c, o + 7 + dx, y, C(60, 46, 30))


def tyre(c, o):
    # боковина світліша за чорне тло меню, протектор і відблиск — щоб шину було видно на темних кнопках
    ellipse(c, o + 12, 12, 10, 10, C(62, 62, 68))
    ellipse(c, o + 12, 12, 7, 7, C(86, 86, 94))         # внутрішній борт
    ellipse(c, o + 12, 12, 5, 5, C(0, 0, 0, 0))
    for k in range(16):
        a = k * math.pi / 8
        px(c, int(o + 12 + math.cos(a) * 9), int(12 + math.sin(a) * 9), C(128, 128, 136))
    for k in range(5):                                   # відблиск зліва-зверху
        a = math.pi * (1.05 + k * 0.1)
        px(c, int(round(o + 12 + math.cos(a) * 8)), int(round(12 + math.sin(a) * 8)), C(168, 168, 176))
    for y in range(24):
        for x in range(o, o + 24):
            if (x - o - 12) ** 2 + (y - 12) ** 2 <= 20:
                c[y, x] = (0, 0, 0, 0)


def wheel(c, o):
    ellipse(c, o + 12, 12, 10, 10, C(62, 62, 68))
    for k in range(16):
        a = k * math.pi / 8
        px(c, int(o + 12 + math.cos(a) * 9), int(12 + math.sin(a) * 9), C(128, 128, 136))
    for k in range(5):
        a = math.pi * (1.05 + k * 0.1)
        px(c, int(round(o + 12 + math.cos(a) * 8)), int(round(12 + math.sin(a) * 8)), C(168, 168, 176))
    ellipse(c, o + 12, 12, 6, 6, C(170, 174, 184))
    ellipse(c, o + 11, 11, 4.5, 4.5, C(210, 214, 222))
    for k in range(6):
        a = k * math.pi / 3
        line(c, o + 12, 12, o + 12 + math.cos(a) * 5, 12 + math.sin(a) * 5, C(120, 124, 134))
    ellipse(c, o + 12, 12, 1.5, 1.5, C(60, 62, 70))


def main():
    sheet = canvas(24 * 5, 24)
    for i, f in enumerate([armor, mavic, boots, tyre, wheel]):
        part = canvas(24, 24)
        f(part, 0)
        outline(part)
        sheet[:, i * 24:(i + 1) * 24] = part
    save(sheet, "shop_items.png")
    b = canvas(24, 22)  # посилка: коробка зі скотчем і наліпкою
    polygon(b, [(2, 7), (12, 3), (22, 7), (12, 11)], C(206, 160, 104))
    polygon(b, [(2, 7), (12, 11), (12, 21), (2, 17)], C(170, 124, 78))
    polygon(b, [(12, 11), (22, 7), (22, 17), (12, 21)], C(146, 104, 64))
    line(b, 7, 5, 17, 9, C(230, 210, 160)); line(b, 7, 9, 7, 19, C(230, 210, 160))
    rect(b, 14, 12, 6, 4, C(240, 240, 236)); rect(b, 15, 13, 4, 1, C(200, 40, 50))
    outline(b)
    shadow(b, 12, 20, 10, 2)
    save(b, "parcel.png")
    print("ok")


if __name__ == "__main__":
    main()
