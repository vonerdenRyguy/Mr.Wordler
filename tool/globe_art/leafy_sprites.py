"""Puts the leafy trees of the town (assets/globe/life.webp) in the four tree
cells of assets/globe/sprites.png, so the woods match it. Run it after
make_sprites.py or make_town_life.py."""
import os, re
from PIL import Image, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
rects = {n: [float(q) for q in v.split(',')] for n, v in
         re.findall(r"'(\w+)': \(([^)]+)\)", open(ROOT + '/lib/letterra/life_sheet.dart', encoding='utf8').read())}
life = Image.open(ROOT + '/assets/globe/life.webp').convert('RGBA')
sheet = Image.open(ROOT + '/assets/globe/sprites.png').convert('RGBA')
for cell, (name, scale) in enumerate([('leafy2', .8), ('leafy1', .72), ('pine1', .86), ('pine2', .8)]):
    x, y, w, h, ax, ay = rects[name]
    im = life.crop((int(x), int(y), int(x + w), int(y + h))).resize((round(w * scale), round(h * scale)), Image.LANCZOS)
    one = Image.new('RGBA', (384, 384))
    one.paste(im, (round(192 - ax * scale), round(384 * .82 - ay * scale)))
    for px in range(330, 384):  # its shadow ends before the edge of the cell
        strip = one.crop((px, 0, px + 1, 384))
        strip.putalpha(strip.getchannel('A').point(lambda a: a * (383 - px) // 54))
        one.paste(strip, (px, 0))
    sheet.paste(ImageEnhance.Brightness(one).enhance(1.15), (cell * 384, 0))
sheet.save(ROOT + '/assets/globe/sprites.png', optimize=True)
