"""Draws Mr. Wordler's launcher icon: a tilted yellow W tile on the game's
green. Run: python tool/icon/make_icon.py  (needs Pillow). Writes the five
Android mipmap icons and the iPhone app icons."""
from PIL import Image, ImageDraw, ImageFont

INK = (59, 42, 30)
SUN = (246, 196, 67)
GRASS = (47, 122, 34)
GRASS_LIGHT = (138, 205, 82)
SIZE = 1024  # drawn big, scaled down


def hills(zoom=1.0):
    img = Image.new('RGB', (SIZE, SIZE), GRASS)
    d = ImageDraw.Draw(img)
    z = lambda *box: tuple(SIZE / 2 + (v - SIZE / 2) * zoom for v in box)
    d.ellipse(z(-300, 640, 760, 1500), fill=GRASS_LIGHT)
    d.ellipse(z(380, 760, 1400, 1500), fill=(155, 214, 100))
    return img


def tile():
    # drawn on its own layer so it can tilt
    t = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    td = ImageDraw.Draw(t)
    box = (232, 200, 792, 800)
    td.rounded_rectangle((box[0], box[1] + 30, box[2], box[3] + 30), 90, fill=INK)  # lip
    td.rounded_rectangle(box, 90, fill=SUN, outline=INK, width=26)
    font = ImageFont.truetype('assets/fonts/LilitaOne-Regular.ttf', 470)
    td.text(((box[0] + box[2]) / 2, (box[1] + box[3]) / 2 + 12), 'W', font=font, fill=INK, anchor='mm')
    return t.rotate(7, resample=Image.BICUBIC, center=(SIZE / 2, SIZE / 2))


def draw():
    img, t = hills(), tile()
    img.paste(t, (0, 0), t)
    return img


def tile_on(px, wide):
    """The tile alone, [wide] px across, in the middle of a clear [px] square."""
    k = wide / 560
    t = tile().resize((round(SIZE * k),) * 2, Image.LANCZOS)
    out = Image.new('RGBA', (px, px), (0, 0, 0, 0))
    out.paste(t, ((px - t.width) // 2, (px - t.height) // 2), t)
    return out


big = draw()
for folder, px in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    big.resize((px, px), Image.LANCZOS).save(f'android/app/src/main/res/mipmap-{folder}/ic_launcher.png')
big.resize((512, 512), Image.LANCZOS).save('tool/icon/icon_512.png')
# iPhone: every size the AppIcon set lists (file names from its Contents.json).
for name, px in [('20x20@1x', 20), ('20x20@2x', 40), ('20x20@3x', 60), ('29x29@1x', 29), ('29x29@2x', 58),
                 ('29x29@3x', 87), ('40x40@1x', 40), ('40x40@2x', 80), ('40x40@3x', 120), ('60x60@2x', 120),
                 ('60x60@3x', 180), ('76x76@1x', 76), ('76x76@2x', 152), ('83.5x83.5@2x', 167), ('1024x1024@1x', 1024)]:
    big.resize((px, px), Image.LANCZOS).save(f'ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-{name}.png')
# Android 8+: the phone cuts the icon to its own shape, so the hills and the
# tile are separate pictures (432 px = 108 dp; the middle 66 dp always shows).
RES = 'android/app/src/main/res'
hills(2 / 3).resize((432, 432), Image.LANCZOS).save(f'{RES}/mipmap-xxxhdpi/ic_launcher_background.png')
tile_on(432, 178).save(f'{RES}/mipmap-xxxhdpi/ic_launcher_foreground.png')
# Android 13's one-colour icons: a solid tile with the W cut out.
mono = Image.new('L', (SIZE, SIZE), 0)
md = ImageDraw.Draw(mono)
md.rounded_rectangle((232, 200, 792, 800), 90, fill=255)
md.text((512, 512), 'W', font=ImageFont.truetype('assets/fonts/LilitaOne-Regular.ttf', 470), fill=0, anchor='mm')
mono = mono.rotate(7, resample=Image.BICUBIC).resize((round(SIZE * 178 / 560),) * 2, Image.LANCZOS)
m = Image.new('RGBA', (432, 432), (0, 0, 0, 0))
white = Image.new('RGBA', mono.size, (255, 255, 255, 255))
m.paste(white, ((432 - mono.width) // 2, (432 - mono.height) // 2), mono)
m.save(f'{RES}/mipmap-xxxhdpi/ic_launcher_monochrome.png')
# The start-up screen: 288 dp with a 100 dp tile, as LoadingScreen draws it.
tile_on(864, 300).save(f'{RES}/drawable-xxhdpi/splash_tile.png')
print('ok')
