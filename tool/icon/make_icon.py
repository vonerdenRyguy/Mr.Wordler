"""Draws Mr. Wordler's launcher icon: a tilted yellow W tile on the game's
green. Run: python tool/icon/make_icon.py  (needs Pillow). Writes the five
Android mipmap icons and the iPhone app icons."""
from PIL import Image, ImageDraw, ImageFont

INK = (59, 42, 30)
SUN = (246, 196, 67)
GRASS = (47, 122, 34)
GRASS_LIGHT = (138, 205, 82)
SIZE = 1024  # drawn big, scaled down


def draw():
    img = Image.new('RGB', (SIZE, SIZE), GRASS)
    d = ImageDraw.Draw(img)
    # soft hills
    d.ellipse((-300, 640, 760, 1500), fill=GRASS_LIGHT)
    d.ellipse((380, 760, 1400, 1500), fill=(155, 214, 100))
    # the tile, drawn on its own layer so it can tilt
    t = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    td = ImageDraw.Draw(t)
    box = (232, 200, 792, 800)
    td.rounded_rectangle((box[0], box[1] + 30, box[2], box[3] + 30), 90, fill=INK)  # lip
    td.rounded_rectangle(box, 90, fill=SUN, outline=INK, width=26)
    font = ImageFont.truetype('assets/fonts/LilitaOne-Regular.ttf', 470)
    td.text(((box[0] + box[2]) / 2, (box[1] + box[3]) / 2 + 12), 'W', font=font, fill=INK, anchor='mm')
    t = t.rotate(7, resample=Image.BICUBIC, center=(SIZE / 2, SIZE / 2))
    img.paste(t, (0, 0), t)
    return img


big = draw()
for folder, px in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    big.resize((px, px), Image.LANCZOS).save(f'android/app/src/main/res/mipmap-{folder}/ic_launcher.png')
big.resize((512, 512), Image.LANCZOS).save('tool/icon/icon_512.png')
# iPhone: every size the AppIcon set lists (file names from its Contents.json).
for name, px in [('20x20@1x', 20), ('20x20@2x', 40), ('20x20@3x', 60), ('29x29@1x', 29), ('29x29@2x', 58),
                 ('29x29@3x', 87), ('40x40@1x', 40), ('40x40@2x', 80), ('40x40@3x', 120), ('60x60@2x', 120),
                 ('60x60@3x', 180), ('76x76@1x', 76), ('76x76@2x', 152), ('83.5x83.5@2x', 167), ('1024x1024@1x', 1024)]:
    big.resize((px, px), Image.LANCZOS).save(f'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-{name}.png')
print('ok')
