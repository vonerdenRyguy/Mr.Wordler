"""Renders the buildings and cottage parts on the planet (town_part.js) and
packs them into assets/globe/town.webp, with where each one is in
lib/letterra/town_sheet.dart. Needs Edge, Pillow and the internet (three.js).

    python tool/globe_art/make_town.py            everything
    python tool/globe_art/make_town.py WELL FARM  only a look: build/art/town_look.png
"""
import json, os, re, subprocess, sys, tempfile, time
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.dirname(os.path.dirname(HERE))
EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
PX, PAGE, HF = 88, 2600, .62
WORDS = re.findall(r"^  _w\('([A-Z]+)'", open(ROOT + '/lib/village/magic_word.dart', encoding='utf8').read(), re.M)
STYLES = ['shore', 'meadow', 'woods', 'river', 'hills', 'mountains', 'clouds']
PARTS = {'wide': (-2.25, -.35, 4.5, 4.6), 'wideDoor': (-2.25, -.35, 4.5, 4.6), 'gable': (-1.7, -.35, 3.4, 4.9),
         'gableDoor': (-1.7, -.35, 3.4, 4.9), 'chimney': (-.4, -.35, .8, 1.8), 'dormer': (-.6, -.35, 1.2, 1.7),
         'hall': (-1.1, -.35, 2.2, 2.5), 'turret': (-.75, -.35, 1.6, 3.6)}
only = sys.argv[1:]
items = []
for w in WORDS:
    if only and w not in only:
        continue
    for across in (True, False):
        wide, high = (len(w), 1) if across else (1, len(w))
        items.append(dict(word=w, across=across, name=w + ('_a' if across else '_d'), l=-wide / 2 - .95, b=-.6,
                          w=round((wide + 2.5) * PX), h=round((high + 4.3) * PX)))
for s in STYLES:
    if only and s not in only:
        continue
    for p, (l, b, w, h) in PARTS.items():
        items.append(dict(part=p, style=s, name=f'{s}_{p}', l=l, b=b, w=round(w * PX), h=round(h * PX)))
items.sort(key=lambda i: -i['h'])
pages, x, y, shelf = [[]], 0, 0, 0
for i in items:
    if x + i['w'] > PAGE:
        x, y, shelf = 0, y + shelf, 0
    if y + i['h'] > PAGE:
        pages.append([])
        x = y = shelf = 0
    i['x'], i['y'] = x, y
    pages[-1].append(i)
    x += i['w']
    shelf = max(shelf, i['h'])

os.makedirs(ROOT + '/build/art', exist_ok=True)
src = open(HERE + '/sprites.html', encoding='utf8').read()
head = src[:src.index('\n', src.index('\nconst hs=') + 1) + 1].replace('W=3072,H=2688', f'W={PAGE},H={PAGE}')
part = open(HERE + '/town_part.js', encoding='utf8').read()
out = {}
for n, page in enumerate(pages):
    tmp = f'{HERE}/town.tmp.html'
    open(tmp, 'w', encoding='utf8').write(head + part.replace('__PX__', str(PX)).replace('__ITEMS__', json.dumps(page)))
    shot = f'{ROOT}/build/art/town_page{n}.png'
    if os.path.exists(shot):
        os.remove(shot)
    subprocess.run([EDGE, '--headless=new', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
                    '--ignore-gpu-blocklist', '--allow-file-access-from-files', '--hide-scrollbars',
                    '--default-background-color=00000000', '--force-device-scale-factor=1',
                    f'--window-size={PAGE},{PAGE + 150}', '--virtual-time-budget=400000',
                    '--user-data-dir=' + tempfile.gettempdir() + '/mrw-edge-town', '--screenshot=' + shot,
                    'file:///' + tmp.replace(' ', '%20')], capture_output=True)
    for _ in range(400):  # Edge may finish in the background
        if os.path.exists(shot) and os.path.getsize(shot):
            break
        time.sleep(1)
    time.sleep(1)
    im = Image.open(shot).convert('RGBA')
    for i in page:
        out[i['name']] = (i, im.crop((i['x'], i['y'], i['x'] + i['w'], i['y'] + i['h'])))
    print('page', n + 1, 'of', len(pages), flush=True)
os.remove(tmp)

if only:
    W = 1900
    x = y = shelf = 0
    sheet = Image.new('RGBA', (W, 8000), '#93d95c')
    for i, im in out.values():
        if x + im.width > W:
            x, y, shelf = 0, y + shelf, 0
        sheet.alpha_composite(im, (x, y))
        x += im.width
        shelf = max(shelf, im.height)
    sheet.crop((0, 0, W, y + shelf)).convert('RGB').save(ROOT + '/build/art/town_look.png')
    sys.exit()

# Trim and pack. (ox, oy): the picture's top left corner, in squares from the
# middle of the foot of its front wall.
parts = []
for name, (i, im) in out.items():
    top = 0
    if name.endswith('Door'):  # only the strip with the doors
        top = i['h'] - round((HF - .07 - i['b']) * PX)
        im = im.crop((0, top, im.width, im.height))
    box = im.getchannel('A').point(lambda a: 255 if a > 3 else 0).getbbox()
    if not box:
        sys.exit('nothing drawn for ' + name)
    parts.append((name, im.crop(box), i['l'] + box[0] / PX, i['b'] + (i['h'] - top - box[1]) / PX))
parts.sort(key=lambda p: -p[1].height)
W = 4096
x = y = shelf = 0
place = {}
for name, im, ox, oy in parts:
    if x + im.width + 2 > W:
        x, y, shelf = 0, y + shelf + 2, 0
    place[name] = (x, y, im, ox, oy)
    x += im.width + 2
    shelf = max(shelf, im.height)
sheet = Image.new('RGBA', (W, y + shelf))
for x, y, im, _, _ in place.values():
    sheet.paste(im, (x, y))
sheet.save(ROOT + '/assets/globe/town.webp', quality=90, method=6)
with open(ROOT + '/lib/letterra/town_sheet.dart', 'w', encoding='utf8', newline='\n') as f:
    f.write('// Made by tool/globe_art/make_town.py; do not edit.\n\n'
            '/// Pixels a square is on assets/globe/town.webp.\n'
            f'const double kTownPx = {PX};\n\n'
            '/// Each picture: left, top, width, height on the sheet (pixels), then its top\n'
            '/// left corner in squares from the middle of the foot of its front wall (up is\n'
            '/// plus).\n'
            'const kTownSheet = <String, (double, double, double, double, double, double)>{\n')
    for n in sorted(place):
        x, y, im, ox, oy = place[n]
        f.write(f"  '{n}': ({x}, {y}, {im.width}, {im.height}, {ox:.3f}, {oy:.3f}),\n")
    f.write('};\n')
print(sheet.size, os.path.getsize(ROOT + '/assets/globe/town.webp') // 1024, 'KB')
