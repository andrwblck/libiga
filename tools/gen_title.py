"""Фон головного меню (480x270) зі спрайтів гри. Запуск: python3 tools/gen_title.py"""
import os, random
from PIL import Image, ImageFilter

A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
load = lambda n: Image.open(os.path.join(A, n + ".png")).convert("RGBA")
W, H = 480, 270
rnd = random.Random(5)
g = load("ground")
img = Image.new("RGBA", (W, H))
for ty in range(0, H, 32):
    for tx in range(0, W, 32):
        k = rnd.choice([0, 1, 2, 3, 0, 1, 4])
        img.paste(g.crop((32 * k, 0, 32 * k + 32, 32)), (tx, ty))
for tx in range(0, W, 32):  # стежка внизу
    k = rnd.choice([6, 7])
    img.paste(g.crop((32 * k, 0, 32 * k + 32, 32)), (tx, 236))
pond = load("pond")
img.alpha_composite(pond, (-215, 140))


def put(name, x, foot, crop=None, flip=False):
    im = load(name)
    if crop:
        im = im.crop(crop)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    img.alpha_composite(im, (int(x - im.width / 2), int(foot - im.height)))


for x, f, n in [(20, 112, "tree_pine"), (64, 100, "tree_oak"), (440, 110, "tree_oak2"), (470, 160, "tree_pine")]:
    put(n, x, f)
put("house", 300, 150)
put("car", 410, 205)
put("terrace_furniture", 200, 190)
put("bush", 130, 170)
put("xmas_tree", 150, 200)
put("snowman", 335, 236)
put("player", 250, 236, (48 * 19, 0, 48 * 20, 64))  # герой з псом на плечах
# легке затемнення зліва під заголовок
shade = Image.new("RGBA", (W, H), (0, 0, 0, 0))
for x in range(W):
    a = int(max(0, 150 - x * 0.55))
    for y in range(H):
        shade.putpixel((x, y), (16, 12, 24, a))
img.alpha_composite(shade)
img.save(os.path.join(A, "title_bg.png"))
print("ok")
