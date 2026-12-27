"""Puts the leafy trees of the town (assets/globe/life.webp) in the four tree
cells of the planet's sheet, the peaks, rocks, ruin and clouds after them, and the harbor,
so all of it matches, and saves it as assets/globe/sprites.webp. Run it after
make_sprites.py or make_town_life.py, with make_town_life.py --land and
make_clouds.py run first."""
import os, re
from PIL import Image, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
rects = {n: [float(q) for q in v.split(',')] for n, v in
         re.findall(r"'(\w+)': \(([^)]+)\)", open(ROOT + '/lib/letterra/life_sheet.dart', encoding='utf8').read())}
life = Image.open(ROOT + '/assets/globe/life.webp').convert('RGBA')
sheet = Image.open(ROOT + '/build/land/sprites.png').convert('RGBA')  # make_sprites.py's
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


def soft(one):
    """What reaches the edge of its cell (a shadow) fades out before it."""
    for px in range(340, 384):
        strip = one.crop((px, 0, px + 1, 384))
        strip.putalpha(strip.getchannel('A').point(lambda a: a * (383 - px) // 44))
        one.paste(strip, (px, 0))
    return one


# Each stands where the old one did: its left and right edge, and its foot.
for cell, name, left, right, foot in [
        (4, 'puff', 62, 320, 342), (5, 'puffWide', 36, 346, 342), (6, 'cloud', 30, 352, 372), (7, 'boulder', 130, 286, 338),
        (8, 'peakA', 18, 352, 376), (9, 'peakB', 8, 364, 380), (10, 'peakC', 62, 334, 378), (11, 'ruin', 87, 297, 360)]:
    im = Image.open(f'{ROOT}/build/land/{name}.png')
    x0, _, x1, y1 = im.getchannel('A').point(lambda a: 255 if a > 170 else 0).getbbox()
    k = (right - left) / (x1 - x0)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    one = Image.new('RGBA', (384, 384))
    one.paste(im, (round(left - x0 * k), round(foot - y1 * k)))
    if cell > 6:
        one = ImageEnhance.Brightness(soft(one)).enhance(1.1)
    sheet.paste(one, (cell % 8 * 384, cell // 8 * 384))
# The harbor, each by its height: where its middle and its foot go.
for cell, name, mid, top, foot in [
        (12, 'lantern', 192, 8, 362), (13, 'port', 192, 200, 378), (14, 'boatGold', 208, 160, 346), (15, 'flagGold', 0, 135, 319),
        (27, 'boatCoral', 208, 160, 346), (28, 'boatGreen', 208, 160, 346), (29, 'flagCoral', 0, 135, 319), (30, 'flagGreen', 0, 135, 319),
        (36, 'flagBlank', 0, 135, 319)]:
    im = Image.open(f'{ROOT}/build/land/{name}.png')
    x0, y0, x1, y1 = im.getchannel('A').point(lambda a: 255 if a > 170 else 0).getbbox()
    k = (foot - top) / (y1 - y0)
    # (A flag stands on its pole, which is the middle of its picture.)
    at = 192 - im.width * k / 2 if mid == 0 else mid - (x0 + x1) / 2 * k
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    one = Image.new('RGBA', (384, 384))
    one.paste(im, (round(at), round(foot - y1 * k)))
    sheet.paste(ImageEnhance.Brightness(soft(one)).enhance(1.08), (cell % 8 * 384, cell // 8 * 384))
sheet.save(ROOT + '/assets/globe/sprites.webp', quality=90, method=6)
print(os.path.getsize(ROOT + '/assets/globe/sprites.webp') // 1024, 'KB')
