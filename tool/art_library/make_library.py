"""Renders spare art in the game's toy look into art_library/ (not in the app).

python tool/art_library/make_library.py
Uses the 3D helpers of tool/globe_art/sprites.html and headless Edge, like
tool/climb_art/make_climb.py. Writes one trimmed PNG per prop and sheet.png,
all of them labelled.
"""
import os, re, subprocess, tempfile, time
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/art_library'
EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
CELL, COLS = 384, 6

src = open(ROOT + '/tool/globe_art/sprites.html', encoding='utf8').read()
head = src[:src.index('\n', src.index('\nconst hs=') + 1) + 1]
body = open(HERE + '/library.js', encoding='utf8').read()
n = len(re.findall(r"^\['[a-z_]+',", body, re.M))
rows = (n + COLS - 1) // COLS
W, H = CELL * COLS, CELL * rows

page = HERE + '/library.tmp.html'
png = HERE + '/library.tmp.png'
open(page, 'w', encoding='utf8').write(re.sub(r'W=\d+,H=\d+;', f'W={W},H={H};', head, count=1) + body + '</script></body></html>')
if os.path.exists(png):
    os.remove(png)
subprocess.run([EDGE, '--headless=new', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist',
                '--allow-file-access-from-files', '--hide-scrollbars', '--default-background-color=00000000',
                '--force-device-scale-factor=1', f'--window-size={W},{H + 150}', '--virtual-time-budget=90000',
                '--user-data-dir=' + tempfile.gettempdir() + '/mrw-edge-library', '--screenshot=' + png, 'file:///' + page],
               capture_output=True)
for _ in range(180):
    if os.path.exists(png) and os.path.getsize(png):
        break
    time.sleep(1)
time.sleep(2)
os.remove(page)
full = Image.open(png).convert('RGBA')
full.load()
os.remove(png)
names = ''.join(chr(p[0]) for p in (full.getpixel((x, H + 2)) for x in range(W)) if abs(p[1] - 7) < 3 and abs(p[2] - 201) < 3).split(',')
os.makedirs(OUT, exist_ok=True)
font = ImageFont.truetype(ROOT + '/assets/fonts/LilitaOne-Regular.ttf', 28)
sheet = Image.new('RGBA', (COLS * 300, rows * 330), '#fbf3e4')
d = ImageDraw.Draw(sheet)
for i, name in enumerate(names):
    c = full.crop(((i % COLS) * CELL, (i // COLS) * CELL, (i % COLS + 1) * CELL, (i // COLS + 1) * CELL))
    box = c.getbbox()
    if box is None:
        print('EMPTY', name)
        continue
    if c.getpixel((2, 2))[:3] == (255, 0, 0):
        print('FAILED', name)
    c = c.crop(box)
    c.save(f'{OUT}/{name}.png', optimize=True)
    t = c.copy()
    t.thumbnail((260, 260))
    x, y = (i % COLS) * 300, (i // COLS) * 330
    sheet.alpha_composite(t, (x + (300 - t.width) // 2, y + 10 + (260 - t.height) // 2))
    label = name.replace('_', ' ')
    d.text((x + 150, y + 300), label, font=font, fill='#3b2a1e', anchor='mm')
sheet.convert('RGB').save(OUT + '/sheet.png', optimize=True)
print(len(names), 'props')
