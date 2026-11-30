"""Іконки гри (для вкладки браузера і для «На початковий екран» на телефоні).
Запуск: python3 tools/gen_icons.py  — після gen_winter.py / hero_actions.py"""
import os
from PIL import Image

A = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
bg = Image.open(os.path.join(A, "title_bg.png")).convert("RGBA")
hero = Image.open(os.path.join(A, "player.png")).convert("RGBA").crop((48 * 19, 0, 48 * 20, 64))  # з псом на плечах
base = Image.new("RGBA", (64, 64))
base.alpha_composite(bg.crop((280, 140, 344, 204)).resize((64, 64), Image.NEAREST))
base.alpha_composite(hero.crop((0, 2, 48, 64)).resize((50, 62), Image.NEAREST), (7, 2))
for size in (144, 180, 512):
    base.resize((size, size), Image.NEAREST).save(os.path.join(A, "icons", f"icon_{size}.png"))
base.resize((128, 128), Image.NEAREST).save(os.path.join(A, "icons", "icon.png"))
print("ok")
