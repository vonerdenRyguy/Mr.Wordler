"""Renders The Climb's pictures into assets/climb/ (python tool/climb_art/make_climb.py).

Uses the 3D helpers of tool/globe_art/sprites.html and headless Edge, like the
other art tools. Writes mountain.png, fire.png,
cloud.png and boat.png, and lib/screens/climb_spots.dart (where each
region's people stand, as fractions of the mountain picture).
"""
import json, os, re, subprocess, tempfile, time
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/assets/climb'
EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'

src = open(ROOT + '/tool/globe_art/sprites.html', encoding='utf8').read()
head = src[:src.index('\n', src.index('\nconst hs=') + 1) + 1]
body = open(HERE + '/climb.js', encoding='utf8').read()


def edge(mode, w, h, extra):
    page = HERE + f'/{mode}.tmp.html'
    open(page, 'w', encoding='utf8').write(re.sub(r'W=\d+,H=\d+;', f'W={w},H={h};', head, count=1) + body + '</script></body></html>')
    subprocess.run([EDGE, '--headless=new', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist',
                          '--allow-file-access-from-files', '--hide-scrollbars', '--default-background-color=00000000',
                          '--force-device-scale-factor=1', f'--window-size={w},{h + 150}', '--virtual-time-budget=90000',
                          '--user-data-dir=' + tempfile.gettempdir() + f'/mrw-edge-climb-{mode}', *extra,
                          'file:///' + page + '?c=' + mode], capture_output=True)
    return page


def shot(mode, w, h, below=0):
    path = HERE + f'/{mode}.tmp.png'
    if os.path.exists(path):
        os.remove(path)
    page = edge(mode, w, h, ['--screenshot=' + path])
    for _ in range(120):
        if os.path.exists(path) and os.path.getsize(path):
            break
        time.sleep(1)
    time.sleep(2)
    os.remove(page)
    im = Image.open(path).convert('RGBA').crop((0, 0, w, h + below))
    im.load()
    os.remove(path)
    return im


os.makedirs(OUT, exist_ok=True)
S = 1500
full = shot('mountain', S, S, below=4)
row = [full.getpixel((x, S + 2)) for x in range(S)]
spots = json.loads(''.join(chr(p[0]) for p in row if abs(p[1] - 7) < 3 and abs(p[2] - 201) < 3))
im = full.crop((0, 0, S, S))
# soften the sea's edge into the sky
import numpy as np
(rx, cy), (cx, by), (lx, _), (_, ty) = [(x * S, y * S) for x, y in spots['sea']]
cx, cy, ax, ay = (rx + lx) / 2, (by + ty) / 2, (rx - lx) / 2, (by - ty) / 2
yy, xx = np.mgrid[0:S, 0:S]
d = np.sqrt(((xx - cx) / ax) ** 2 + ((yy - cy) / (ay + 8)) ** 2)
a = np.array(im)
fade = np.clip((1.0 - d) / 0.07, 0, 1)
sea = (a[..., 2].astype(int) > a[..., 0].astype(int) + 40) & (yy > cy - 0.6 * ay)
a[..., 3] = np.where(sea & (d > 0.85), (a[..., 3] * fade).astype(np.uint8), a[..., 3])
im = Image.fromarray(a)
box = im.getbbox()
im = im.crop(box)
# spots as fractions of the cropped picture
fix = {k: [[round((x * S - box[0]) / im.width, 4), round((y * S - box[1]) / im.height, 4)] for x, y in v] for k, v in spots.items()}
im.resize((im.width * 2 // 3, im.height * 2 // 3), Image.LANCZOS).save(OUT + '/mountain.png', optimize=True)
big = im.size
dart = ['// Written by tool/climb_art/make_climb.py with assets/climb/mountain.png: do not edit.',
        "import 'dart:ui' show Offset;", '',
        '/// mountain.png\'s width over its height.', f'const kClimbAspect = {big[0] / big[1]:.4f};', '',
        '/// Where people stand on each layer (front right to front left), the sea\'s edge',
        '/// (right, front, left, back) and the Lantern\'s light, as fractions of the picture.',
        'const kClimbSpots = <String, List<Offset>>{']
for k, v in fix.items():
    dart.append(f"  '{k}': [" + ', '.join(f'Offset({x}, {y})' for x, y in v) + '],')
dart.append('};')
open(ROOT + '/lib/screens/climb_spots.dart', 'w', encoding='utf8', newline='\n').write('\n'.join(dart) + '\n')

im = shot('props', 1600, 400)
for i, name in enumerate(['pawn', 'fire', 'cloud', 'boat']):
    if name == 'pawn':
        continue  # people are drawn from assets/people now
    c = im.crop((i * 400, 0, i * 400 + 400, 400))
    c = c.crop(c.getbbox())
    c.thumbnail((240, 240), Image.LANCZOS)
    c.save(OUT + f'/{name}.png', optimize=True)
print('done', box)
