"""Генерує плейсхолдер-піксель-арт (16x16) для гри. Запуск: python3 tools/gen_sprites.py
Потім можна замінити PNG у assets/ на свої малюнки того ж розміру."""
from PIL import Image
import os, random

OUT = os.path.join(os.path.dirname(__file__), "..", "assets")
T = 16
SCALE = 2  # світ малюється в 16px і збільшується вдвічі, під героя 48px

def big(img):
    return img.resize((img.width * SCALE, img.height * SCALE), Image.NEAREST)

def px(img, ox, oy, x, y, c):
    if 0 <= x < T and 0 <= y < T:
        img.putpixel((ox + x, oy + y), c)

def rect(img, ox, oy, x, y, w, h, c):
    for i in range(w):
        for j in range(h):
            px(img, ox, oy, x + i, y + j, c)

OUTLINE = (34, 32, 52, 255)
SKIN = (238, 195, 154, 255)
HAIR = (102, 57, 49, 255)
SHIRT = (91, 110, 225, 255)
PANTS = (63, 63, 116, 255)
BOOT = (69, 40, 60, 255)

def humanoid(img, ox, oy, facing, frame, shirt=SHIRT, hair=HAIR):
    bob = 1 if frame == 1 else 0
    # тіні/ноги
    if facing in ("down", "up"):
        l = 1 if frame == 1 else 0
        rect(img, ox, oy, 5, 12, 2, 3 - l, PANTS); rect(img, ox, oy, 9, 12, 2, 3 - (1 - l) * 0 - (0 if frame else 0), PANTS)
        rect(img, ox, oy, 5, 15 - l, 2, 1, BOOT); rect(img, ox, oy, 9, 15, 2, 1, BOOT)
    else:
        a = 1 if frame == 1 else 0
        rect(img, ox, oy, 6 - a, 12, 2, 3, PANTS); rect(img, ox, oy, 8 + a, 12, 2, 3, PANTS)
        rect(img, ox, oy, 6 - a, 15, 2, 1, BOOT); rect(img, ox, oy, 8 + a, 15, 2, 1, BOOT)
    # тулуб
    rect(img, ox, oy, 4, 8 + bob, 8, 4, shirt)
    rect(img, ox, oy, 3, 8 + bob, 1, 4, OUTLINE); rect(img, ox, oy, 12, 8 + bob, 1, 4, OUTLINE)
    # голова
    rect(img, ox, oy, 4, 1 + bob, 8, 7, OUTLINE)
    rect(img, ox, oy, 5, 2 + bob, 6, 5, SKIN)
    rect(img, ox, oy, 5, 2 + bob, 6, 2, hair)
    if facing == "down":
        px(img, ox, oy, 6, 5 + bob, OUTLINE); px(img, ox, oy, 9, 5 + bob, OUTLINE)
    elif facing == "up":
        rect(img, ox, oy, 5, 2 + bob, 6, 5, hair)
    elif facing == "left":
        rect(img, ox, oy, 8, 2 + bob, 3, 4, hair); px(img, ox, oy, 6, 5 + bob, OUTLINE)
    elif facing == "right":
        rect(img, ox, oy, 5, 2 + bob, 3, 4, hair); px(img, ox, oy, 9, 5 + bob, OUTLINE)

def sheet(name, shirt, hair):
    img = Image.new("RGBA", (T * 2, T * 4), (0, 0, 0, 0))
    for row, f in enumerate(["down", "up", "left", "right"]):
        for fr in range(2):
            humanoid(img, fr * T, row * T, f, fr, shirt, hair)
    big(img).save(os.path.join(OUT, name))

def slime():
    img = Image.new("RGBA", (T * 2, T), (0, 0, 0, 0))
    G, D, L = (106, 190, 48, 255), (55, 148, 110, 255), (153, 229, 80, 255)
    for fr in range(2):
        ox = fr * T
        top = 6 if fr == 0 else 8
        w = 12 if fr == 0 else 14
        x0 = (T - w) // 2
        rect(img, ox, 0, x0, top, w, 15 - top, OUTLINE)
        rect(img, ox, 0, x0 + 1, top + 1, w - 2, 13 - top, G)
        rect(img, ox, 0, x0 + 1, 13, w - 2, 1, D)
        rect(img, ox, 0, x0 + 2, top + 1, 2, 1, L)
        px(img, ox, 0, 6, top + 4, OUTLINE); px(img, ox, 0, 9, top + 4, OUTLINE)
    big(img).save(os.path.join(OUT, "slime.png"))

def tiles():
    # 0 трава, 1 трава з квітами, 2 стежка, 3 вода, 4 дерево, 5 кам'яна стіна, 6 монета (не тайл)
    random.seed(7)
    img = Image.new("RGBA", (T * 6, T), (0, 0, 0, 255))
    def noise(ox, base, alt, n):
        rect(img, ox, 0, 0, 0, T, T, base)
        for _ in range(n):
            px(img, ox, 0, random.randrange(T), random.randrange(T), alt)
    noise(0, (75, 105, 47, 255), (89, 125, 55, 255), 30)
    noise(T, (75, 105, 47, 255), (89, 125, 55, 255), 30)
    for (x, y, c) in [(3, 4, (251, 242, 54, 255)), (11, 9, (217, 87, 99, 255)), (6, 12, (255, 255, 255, 255))]:
        px(img, T, 0, x, y, c)
    noise(T * 2, (194, 155, 104, 255), (170, 130, 85, 255), 40)
    noise(T * 3, (48, 96, 130, 255), (91, 110, 225, 255), 0)
    rect(img, T * 3, 0, 2, 4, 4, 1, (99, 155, 255, 255)); rect(img, T * 3, 0, 9, 11, 4, 1, (99, 155, 255, 255))
    noise(T * 4, (75, 105, 47, 255), (89, 125, 55, 255), 20)
    rect(img, T * 4, 0, 6, 11, 4, 5, (102, 57, 49, 255))
    rect(img, T * 4, 0, 2, 1, 12, 11, OUTLINE)
    rect(img, T * 4, 0, 3, 2, 10, 9, (55, 148, 110, 255))
    rect(img, T * 4, 0, 4, 3, 4, 3, (106, 190, 48, 255))
    rect(img, T * 5, 0, 0, 0, T, T, (89, 86, 82, 255))
    for y in (0, 8):
        rect(img, T * 5, 0, 0, y, T, 1, (50, 48, 52, 255))
    for (x, y) in [(0, 1), (8, 1), (4, 9), (12, 9)]:
        rect(img, T * 5, 0, x, y, 1, 7, (50, 48, 52, 255))
    big(img).save(os.path.join(OUT, "tiles.png"))

def coin():
    img = Image.new("RGBA", (8, 8), (0, 0, 0, 0))
    for y in range(8):
        for x in range(8):
            if (x - 3.5) ** 2 + (y - 3.5) ** 2 <= 12:
                img.putpixel((x, y), (251, 242, 54, 255))
    for (x, y) in [(2, 2), (3, 2), (2, 3)]:
        img.putpixel((x, y), (255, 255, 255, 255))
    big(img).save(os.path.join(OUT, "coin.png"))

def sword():
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for i in range(10):
        img.putpixel((3 + i, 12 - i), (203, 219, 252, 255))
    for i in range(3):
        img.putpixel((2 + i, 11 + i - 1), (143, 86, 59, 255))
    big(img).save(os.path.join(OUT, "slash.png"))

def heart():
    img = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    shape = ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
    for k, col in enumerate([(217, 87, 99, 255), (60, 50, 70, 255)]):
        for y, row in enumerate(shape):
            for x, ch in enumerate(row):
                if ch == "1":
                    img.putpixel((k * 8 + x, y + 1), col)
    img.save(os.path.join(OUT, "heart.png"))

os.makedirs(OUT, exist_ok=True)
sheet("npc.png", (172, 50, 50, 255), (203, 219, 252, 255))
slime(); tiles(); coin(); sword(); heart()
print("ok")
