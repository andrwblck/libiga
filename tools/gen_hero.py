"""Спрайт героя за референсом: 16x24, 4 напрямки (вниз, вгору, вліво, вправо) x 2 кадри ходьби.
Запуск: python3 tools/gen_hero.py  ->  assets/player.png"""
from PIL import Image
import os

PAL = {
    ".": (0, 0, 0, 0),
    "o": (24, 20, 28, 255),      # контур
    "h": (74, 50, 36, 255),      # волосся
    "H": (110, 78, 56, 255),     # відблиск волосся
    "s": (232, 178, 150, 255),   # шкіра
    "S": (204, 140, 118, 255),   # тінь шкіри
    "e": (40, 36, 48, 255),      # очі
    "m": (176, 96, 92, 255),     # усмішка
    "k": (30, 30, 36, 255),      # футболка
    "K": (52, 52, 62, 255),      # складки футболки
    "w": (230, 230, 230, 255),   # логотип
    "c": (200, 206, 214, 255),   # ланцюжок
    "t": (96, 110, 130, 255),    # тату на руках
    "j": (44, 58, 80, 255),      # джинси
    "J": (32, 42, 60, 255),      # тінь джинсів
    "b": (20, 20, 24, 255),      # кросівки
    "W": (220, 226, 236, 255),   # підошва
}

def mirror(halves):
    return [h + h[::-1] for h in halves]

FRONT = mirror([
    "........",
    "....oooo",
    "...ohhhh",
    "..ohhhHh",
    "..ohhhhh",
    "..ohhhhh",
    "..ohssss",
    "..ossess",
    "..oSssss",
    "...osssm",
    "....osss",
    "...okckk",
    ".ookkkck",
    "oKKokkkc",
    "ottokKkk",
    "ottokkkw",
    "ossokkkk",
    ".oooojjj",
    "...ojjjo",
    "...ojjjo",
    "...ojJjo",
    "...ojjjo",
    "...obbbo",
    "...oWWWo",
])

BACK = mirror([
    "........",
    "....oooo",
    "...ohhhh",
    "..ohhhhh",
    "..ohhHhh",
    "..ohhhhh",
    "..ohhhhh",
    "..ohhhhh",
    "..oShhhh",
    "...ohhhh",
    "....osss",
    "...okkkk",
    ".ookkkkk",
    "oKKokkkk",
    "ottokKkk",
    "ottokkkk",
    "ossokkkk",
    ".oooojjj",
    "...ojjjo",
    "...ojjjo",
    "...ojJjo",
    "...ojjjo",
    "...obbbo",
    "...oWWWo",
])

RIGHT = [
    "................",
    ".....ooooooo....",
    "....ohhhhhhho...",
    "...ohhhhhHhhho..",
    "...ohhhhhhhhho..",
    "...ohhhhhhhhhho.",
    "...ohhhsssssso..",
    "...ohhsssssesso.",
    "...ohSsssssssso.",
    "....osssssssmo..",
    ".....osssssoo...",
    "....okkkkckko...",
    "...okkkkkkckko..",
    "...okkkkkkkkko..",
    "...okkottokkko..",
    "...okkottokkko..",
    "...okkossokkko..",
    "...oojjjjjjjoo..",
    "....ojjjojjjo...",
    "....ojjjojjjo...",
    "....ojjJojjjo...",
    "....ojjjojjjo...",
    "....obbbobbbbo..",
    "....oWWWoWWWWo..",
]
RIGHT_WALK_LEGS = [
    "...ojjjoojjjo...",
    "..ojjjo..ojjjo..",
    "..ojjJo..ojjjo..",
    ".ojjjo....ojjjo.",
    ".obbbbo...obbbbo",
    ".oWWWWo...oWWWWo",
]

def walk_front(rows):
    """Кадр кроку: ліва нога піднята на 1 піксель, тулуб опущено на 1."""
    r = [row for row in rows]
    body = r[:18]
    legs = r[18:]
    body = ["." * 16] + body[:-1] if False else body
    left = [l[:8] for l in legs]
    right = [l[8:] for l in legs]
    left = left[1:] + ["........"]
    return body + [a + b for a, b in zip(left, right)]

def flip(rows):
    return [r[::-1] for r in rows]

def draw(img, rows, ox, oy):
    assert len(rows) == 24, len(rows)
    for y, row in enumerate(rows):
        assert len(row) == 16, (y, row, len(row))
        for x, ch in enumerate(row):
            if ch != ".":
                img.putpixel((ox + x, oy + y), PAL[ch])

right_walk = RIGHT[:18] + RIGHT_WALK_LEGS
frames = [
    (FRONT, walk_front(FRONT)),
    (BACK, walk_front(BACK)),
    (flip(RIGHT), flip(right_walk)),
    (RIGHT, right_walk),
]
img = Image.new("RGBA", (32, 96), (0, 0, 0, 0))
for row, (a, b) in enumerate(frames):
    draw(img, a, 0, row * 24)
    draw(img, b, 16, row * 24)
out = os.path.join(os.path.dirname(__file__), "..", "assets", "player.png")
img.save(out)
print("ok")
