"""Renders the Me tab's floating islands into assets/islands/
(python tool/me_climb_art/make_islands.py).

Uses the 3D helpers of tool/globe_art/sprites.html and headless Edge, like the
other art tools. Writes one bare island per region, every building by itself
(cropped; lib/screens/island_spots.dart says where it goes on its island), the
player's gold piece, a cloud and the letter steps.
"""
import json, os, re, subprocess, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from PIL import Image, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/assets/islands'
EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
U = 180
W, H = round(4.4 * U), round(4.9 * U)
WORDS = {
    'shore': ['HUT', 'DOCK', 'BOAT', 'SHELL'],
    'meadow': ['BARN', 'HOUSE', 'FARM', 'WELL', 'GARDEN'],
    'woods': ['LODGE', 'CABIN', 'SWING', 'DEN'],
    'river': ['MILL', 'CANOE', 'BRIDGE', 'DAM'],
    'hills': ['CASTLE', 'TOWER', 'FORT', 'STATUE'],
    'mtn': ['MINE', 'CAVE', 'IGLOO', 'TUNNEL'],
    'cloud': ['WINDMILL', 'BALLOON', 'BELL', 'KITE'],
    'peak': [],
}  # each from the back to the front: that is the order they are drawn in
LETTERS = 'MEADOWSRIVHLCUPK'
src = open(ROOT + '/tool/globe_art/sprites.html', encoding='utf8').read()
head = src[:src.index('\n', src.index('\nconst hs=') + 1) + 1]
body = open(HERE + '/islands.js', encoding='utf8').read()


def shot(name, w, h, job):
    page, path = f'{ROOT}/tool/globe_art/{name}.tmp.html', f'{HERE}/{name}.tmp.png'
    if os.path.exists(path):
        os.remove(path)
    code = body.replace('__U__', str(U)).replace('__JOB__', json.dumps(job))
    open(page, 'w', encoding='utf8').write(
        re.sub(r'W=\d+,H=\d+;', f'W={w},H={h};', head, count=1) + '{' + code + '}</script></body></html>')
    run = subprocess.run([EDGE, '--enable-logging=stderr', '--headless=new', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist',
                    '--allow-file-access-from-files', '--hide-scrollbars', '--default-background-color=00000000',
                    '--force-device-scale-factor=1', f'--window-size={w},{h + 150}', '--virtual-time-budget=200000',
                    '--user-data-dir=' + tempfile.gettempdir() + f'/mrw-edge-isl-{name}', '--screenshot=' + path,
                    'file:///' + page.replace(' ', '%20')], capture_output=True, text=True, errors='ignore')
    for line in run.stderr.splitlines():
        if 'CONSOLE' in line and 'rror' in line:
            print(name, line[-260:])
    for _ in range(200):
        if os.path.exists(path) and os.path.getsize(path):
            break
        time.sleep(1)
    time.sleep(1)
    im = Image.open(path).convert('RGBA')
    im.load()
    os.remove(page)
    os.remove(path)
    return im


def warm(im):
    a = im.getchannel('A')
    rgb = ImageEnhance.Color(ImageEnhance.Brightness(im.convert('RGB')).enhance(1.07)).enhance(1.2)
    rgb.putalpha(a)
    return rgb


os.makedirs(OUT, exist_ok=True)
names = list(WORDS)
jobs = [('i%d' % k, names[k * 2:k * 2 + 2]) for k in range(4)]


def render(job):
    n = sum(1 + len(WORDS[i]) for i in job[1])
    rows = -(-n // 4)
    return shot(job[0], W * 4, H * rows, dict(islands=job[1], words=WORDS, cols=4, w=W, h=H))


spots = {}
with ThreadPoolExecutor(3) as pool:
    for (_, islands), sheet in zip(jobs, pool.map(render, jobs)):
        k = 0
        for isl in islands:
            for word in [None, *WORDS[isl]]:
                x, y = (k % 4) * W, (k // 4) * H
                k += 1
                c = warm(sheet.crop((x, y, x + W, y + H)))
                if word is None:
                    c.paste((0, 0, 0, 0), (0, int(H * .955), W, H))  # stones cut off at the edge
                    c.save(f'{OUT}/{isl}.webp', quality=88)
                    continue
                box = c.getchannel('A').point(lambda v: 255 if v > 10 else 0).getbbox()
                if box is None:
                    sheet.save(f'{ROOT}/build/art/islands_bad.png')
                    raise SystemExit(f'{word} came out empty')
                l, t, r, b = box
                l, t, r, b = max(0, l - 1), max(0, t - 1), min(W, r + 1), min(H, b + 1)
                c.crop((l, t, r, b)).save(f'{OUT}/{word.lower()}.webp', quality=88)
                spots.setdefault(isl, []).append((word, l / W, t / H, (r - l) / W, (b - t) / H))
props = shot('props', round(8.8 * U), round(4.1 * U), dict(props=1, letters=list(LETTERS)))
u = lambda *v: tuple(round(q * U) for q in v)
warm(props.crop(u(0, 0, 1.6, 1.6))).save(OUT + '/you.webp', quality=90)
warm(props.crop(u(1.6, 0, 4.0, 1.6))).save(OUT + '/puff.webp', quality=88)
for i, ch in enumerate(LETTERS):
    x, y = (i % 8) * 1.1, 1.6 + 1.25 * (i // 8)
    warm(props.crop(u(x, y, x + 1.1, y + 1.25))).resize((110, 125), Image.LANCZOS).save(f'{OUT}/step_{ch.lower()}.webp', quality=90)
dart = ['// Written by tool/me_climb_art/make_islands.py: do not edit.', '',
        '/// How tall an island picture is for its width.', f'const kIslandAspect = {H / W:.5f};', '',
        "/// Each island's buildings from back to front: the word, then left, top,",
        '/// width and height as parts of the island picture.',
        'const kIslandBuildings = <String, List<(String, double, double, double, double)>>{']
for isl in names:
    dart.append(f"  '{isl}': [")
    dart += [f"    ('{w}', {a:.4f}, {b:.4f}, {c:.4f}, {d:.4f})," for w, a, b, c, d in spots.get(isl, [])]
    dart.append('  ],')
dart.append('};')
open(ROOT + '/lib/screens/island_spots.dart', 'w', encoding='utf8', newline='\n').write('\n'.join(dart) + '\n')
# A look: every island bare, then with everything.
look = Image.new('RGBA', (W * 4, H * 4), (150, 200, 235, 255))
for i, isl in enumerate(names):
    base = Image.open(f'{OUT}/{isl}.webp').convert('RGBA')
    x, y = (i % 4) * W, (i // 4) * H * 2
    look.alpha_composite(base, (x, y))
    look.alpha_composite(base, (x, y + H))
    for w, a, b, _, _ in spots.get(isl, []):
        look.alpha_composite(Image.open(f'{OUT}/{w.lower()}.webp').convert('RGBA'), (x + round(a * W), y + H + round(b * H)))
os.makedirs(ROOT + '/build/art', exist_ok=True)
look.convert('RGB').resize((W * 2, H * 2)).save(ROOT + '/build/art/islands_look.png')
print('done', sum(os.path.getsize(f'{OUT}/{f}') for f in os.listdir(OUT)) // 1024, 'KB')
