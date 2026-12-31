"""Renders the town up close (town_life_part.js, town_buildings_part.js): houses, trees and the parts of
its people, and packs them into assets/globe/life.webp, with where each one is
in lib/letterra/life_sheet.dart. Needs Edge, Pillow and the internet (three.js).

    python tool/globe_art/make_town_life.py
    python tool/globe_art/make_town_life.py --heads   (only the heads; the rest is kept)
    python tool/globe_art/make_town_life.py --try house,cherry (only a look, in build/shots/try.png)
    python tool/globe_art/make_town_life.py --shrines (only the shrines; the rest is kept)
    python tool/globe_art/make_town_life.py --finds   (only what waits to be found; the rest is kept)
    python tool/globe_art/make_town_life.py --land    (peaks, rocks, clouds and the harbor, for leafy_sprites.py)
    python tool/globe_art/make_town_life.py --decor   (what the shop sells for the village: assets/globe/decor.webp)
    python tool/globe_art/make_town_life.py --decor --try d_gnome,d_campfire_0  (only a look at some of it)
    python tool/globe_art/make_town_life.py --close   (people and small things for the movies and cards: assets/globe/close.webp)
    python tool/globe_art/make_town_life.py --raft    (the carnival raft, into assets/fair: raft, tower and tug)
"""
import http.server, io, json, os, re, subprocess, sys, tempfile, threading, time

from PIL import Image, ImageChops, ImageEnhance, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
FONT = '/assets/fonts/LilitaOne-Regular.ttf'
UNIT = 178
HEADS = '--heads' in sys.argv
SHRINES = '--shrines' in sys.argv
LAND = '--land' in sys.argv
FINDS = '--finds' in sys.argv
RAFT = '--raft' in sys.argv
DECOR = '--decor' in sys.argv
CLOSE = '--close' in sys.argv
TRY = sys.argv[sys.argv.index('--try') + 1].split(',') if '--try' in sys.argv else []


def read(name):
    return open(f'{HERE}/{name}', encoding='utf8').read()


def block(src, start):
    """The text from [start] to the brace that closes its body."""
    i = src.index(start)
    j = src.index('){', i) + 1 if start.startswith('function') else i
    depth = 0
    for k in range(j, len(src)):
        depth += {'{': 1, '}': -1}.get(src[k], 0)
        if depth == 0:
            return src[i:k + 1]


sprites = read('sprites.html')
town = read('town_part.js')
town = town[:town.index("// A letter's own plate")].replace('PX=__PX__,ITEMS=__ITEMS__', 'PX=1')
town = town.replace('function bush(', 'function bushBalls(')  # harbor_part.js has a leafy one
show = read('town_preview_part.js')
models = ['const TAU=Math.PI*2,palms=[],blossoms=[],flowers=[],GA=[0,0];']
models += [block(show, f'function {n}(') for n in
           ['cottage', 'beachHut', 'palm', 'parasol', 'chair', 'flower', 'cherry', 'leafy', 'lampP', 'shellG', 'bend']]
models += [re.search(r'^const reset=.*$', show, re.M)[0], re.search(r'^const stride=.*$', show, re.M)[0]]
garden = block(show, '{const g=new T.Group(),w=3.5,d=2.7;put(g,...GA);').replace('put(g,...GA);', '')
models.append('function gardenG()' + garden[:-1] + ';return g}')
well = block(show, '{const g=new T.Group();add(g,cyl(.46,.5,.5,26)').replace('put(g,-1.85,.35,0,.95)', '')
models.append('function wellG()' + well[:-1] + ';return g}')
page = sprites[:sprites.index('const cam=new T.Perspective')] + town + block(sprites, 'function ruin(') + '\n' + '\n'.join(models) + '\n' + read('town_buildings_part.js') + '\n' + read('harbor_part.js') + '\n' + read('shrines_part.js') + '\n' + read('finds_part.js') + '\n' + read('raft_part.js') + '\n' + f'\nconst CLOSE={str(CLOSE).lower()},DECO={str(DECOR).lower()},RAFT={str(RAFT).lower()},HEADS={str(HEADS or CLOSE).lower()},SHRINES={str(SHRINES).lower()},LANDS={str(LAND).lower()},FINDS={str(FINDS).lower()},TRY={json.dumps(TRY)};\n' + read('town_life_part.js').replace('/*DECOR*/', read('decor_part.js')).replace('__UNIT__', str(UNIT))
if CLOSE:  # (the picture bubbles again, three times as big; and nothing with corners)
    life = read('town_life_part.js')
    icons = life[life.index(' const icon=async'):life.index(' // Flames, a bat')].replace('height=160', 'height=480').replace('160/256', '480/256').replace('ax:80,ay:150}', 'ax:240,ay:450,unit:534}')
    page = page.replace('/*CLOSE*/', read('close_part.js') + 'async function closeIcons(){if(TRY.length)return;\n' + icons + '}\n')
    page = page.replace('new T.CapsuleGeometry(', 'capG(').replace('new T.SphereGeometry(', 'sphG(').replace('new T.IcosahedronGeometry(r,d)', 'new T.IcosahedronGeometry(r,Math.max(d,12))')
    page = page.replace("import * as T from 'three';", "import * as T from 'three';\nconst capG=(r,l,a=8,b=16)=>new T.CapsuleGeometry(r,l,Math.max(a,16),Math.max(b,44)),sphG=(r,a=24,b=16,...o)=>new T.SphereGeometry(r,Math.max(a,56),Math.max(b,40),...o);")
page = (page + '\n</script></body></html>').replace('../../assets/', '/assets/')
pics, info, done = {}, [], threading.Event()


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        p = self.path.split('?')[0]
        self.send_response(200 if p in ('/', FONT) else 404)
        self.send_header('Content-Type', 'text/html; charset=utf-8' if p == '/' else 'font/ttf')
        self.end_headers()
        if p == '/':
            self.wfile.write(page.encode())
        elif p == FONT:
            self.wfile.write(open(ROOT + FONT, 'rb').read())

    def do_POST(self):
        body = self.rfile.read(int(self.headers['Content-Length']))
        self.send_response(200)
        self.end_headers()
        kind, _, name = self.path[1:].partition('/')
        if kind == 'pic':
            pics[name] = Image.open(io.BytesIO(body)).convert('RGBA')
        elif kind == 'done':
            info.extend(json.loads(body))
            done.set()
        else:
            print(body.decode()[:1500], flush=True)


srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
threading.Thread(target=srv.serve_forever, daemon=True).start()
edge = subprocess.Popen(['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '--headless=new', '--use-angle=d3d11',
                         '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader', '--hide-scrollbars', '--window-size=800,800',
                         '--disable-background-timer-throttling', '--user-data-dir=' + tempfile.mkdtemp(),
                         f'http://127.0.0.1:{srv.server_port}/'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
done.wait(900 if CLOSE and not TRY else 300 if DECOR else 100 if HEADS or SHRINES or FINDS or RAFT or TRY else 900)
edge.terminate()
for _ in range(100):  # (the last picture may still be on its way in)
    if all(i['name'] in pics for i in info):
        break
    time.sleep(.1)
if not info:
    sys.exit('nothing came back')
if RAFT:
    for name, im in pics.items():
        im = im.crop(im.getchannel('A').point(lambda a: 255 if a > 12 else 0).getbbox())
        print(name, im.size)
        im.save(f'{ROOT}/assets/fair/{name}.webp', quality=90, method=6)
    sys.exit()
if CLOSE and not TRY:  # rows, tallest first
    parts = []
    for i in info:
        im = pics[i['name']]
        box = im.getchannel('A').point(lambda a: 255 if a > 12 else 0).getbbox()
        if box:
            parts.append((i['name'], im.crop(box), i['ax'] - box[0], i['ay'] - box[1], i['unit']))
    x = y = tall = 0
    place = {}
    for name, im, ax, ay, unit in sorted(parts, key=lambda p: (-p[1].height, p[0])):
        if x + im.width + 2 > 4096:
            x, y, tall = 0, y + tall + 2, 0
        place[name], x, tall = (x, y, im, ax, ay, unit), x + im.width + 2, max(tall, im.height)
    assert y + tall <= 4096, y + tall
    sheet = Image.new('RGBA', (4096, y + tall))
    for x, y, im, *_ in place.values():
        sheet.paste(im, (x, y))
    sheet.save(ROOT + '/assets/globe/close.webp', quality=88, method=6)
    with open(ROOT + '/lib/letterra/close_sheet.dart', 'w', encoding='utf8', newline='\n') as f:
        f.write('// Made by tool/globe_art/make_town_life.py --close; do not edit.\n\n'
                '/// People and small things for the movies and cards, on assets/globe/close.webp:\n'
                '/// as kLifeSheet has them, then the pixels a unit is in that picture.\n'
                'const kCloseSheet = <String, (double, double, double, double, double, double, double)>{\n')
        for n in sorted(place):
            x, y, im, ax, ay, unit = place[n]
            f.write(f"  '{n}': ({x}, {y}, {im.width}, {im.height}, {ax:.1f}, {ay:.1f}, {unit}),\n")
        f.write('};\n')
    print(sheet.size, len(parts), 'pictures', os.path.getsize(ROOT + '/assets/globe/close.webp') // 1024, 'KB')
    sys.exit()
if DECOR and not TRY:  # rows, tallest first, on a sheet of their own
    parts, still = [], {}
    for i in info:
        name, im = i['name'], pics[i['name']]
        if name.startswith('d_p_'):
            name = name[2:]
        else:
            fade = Image.new('L', (im.width, 1), 255)  # (so a long shadow ends softly)
            for n in range(110):
                fade.putpixel((im.width - 1 - n, 0), int(255 * n / 110))
            # (Nor does the faint haze round a shadow show as a box.)
            soft = im.getchannel('A').point(lambda a: max(0, a - 14) * 255 // 241)
            im.putalpha(ImageChops.multiply(soft, fade.resize(im.size)))
        # A moving one is its first picture, and over it only what has changed.
        base, _, frame = name.rpartition('_')
        if name.startswith('d_') and frame.isdigit():
            if frame == '0':
                same = [pics[k] for k in pics if re.fullmatch(base + r'_\d+', k)]
                moved = Image.new('L', im.size, 0)
                for other in same[1:]:
                    for band in ImageChops.difference(im.convert('RGB'), other.convert('RGB')).split():
                        moved = ImageChops.lighter(moved, band)
                solid = im.getchannel('A').point(lambda a: 255 if a > 235 else 0)  # (not the shadow)
                still[base] = ImageChops.multiply(moved.point(lambda a: 255 if a > 5 else 0), solid).filter(ImageFilter.MaxFilter(5))
                name = base
            else:
                im.putalpha(ImageChops.multiply(im.getchannel('A'), still[base]))
        box = im.getchannel('A').point(lambda a: 255 if a > 12 else 0).getbbox()
        if box:
            parts.append((name, im.crop(box), i['ax'] - box[0], i['ay'] - box[1]))
    x = y = tall = 0
    place = {}
    for name, im, ax, ay in sorted(parts, key=lambda p: (-p[1].height, p[0])):
        if x + im.width + 2 > 2048:
            x, y, tall = 0, y + tall + 2, 0
        place[name], x, tall = (x, y, im, ax, ay), x + im.width + 2, max(tall, im.height)
    sheet = Image.new('RGBA', (2048, y + tall))
    for x, y, im, _, _ in place.values():
        sheet.paste(im, (x, y))
    sheet.save(ROOT + '/assets/globe/decor.webp', quality=88, method=6)
    with open(ROOT + '/lib/letterra/decor_sheet.dart', 'w', encoding='utf8', newline='\n') as f:
        f.write('// Made by tool/globe_art/make_town_life.py --decor; do not edit.\n\n'
                '/// What the shop sells for the village, on assets/globe/decor.webp: left, top,\n'
                '/// width, height, then the point that stands on the ground, from its top left\n'
                '/// corner. Pixels a unit are kLifeUnit; what moves on it is _1, _2... over it\n'
                'const kDecorSheet = <String, (double, double, double, double, double, double)>{\n')
        for n in sorted(place):
            x, y, im, ax, ay = place[n]
            f.write(f"  '{n}': ({x}, {y}, {im.width}, {im.height}, {ax:.1f}, {ay:.1f}),\n")
        f.write('};\n\n/// More poses, as kLifeJoints has them.\n'
                'const kMoreJoints = <String, (double, double, double, double)>{\n')
        for i in info:
            if 'head' in i:
                (a, b), (c, d) = i['head'], i['hand']
                f.write(f"  '{i['name'][4:-4]}': ({a}, {b}, {c}, {d}),\n")
        f.write('};\n')
    print(sheet.size, os.path.getsize(ROOT + '/assets/globe/decor.webp') // 1024, 'KB')
    sys.exit()
if LAND:
    os.makedirs(ROOT + '/build/land', exist_ok=True)
    for name, im in pics.items():
        im.save(f'{ROOT}/build/land/{name[5:]}.png')
    print(len(pics), 'pictures')
    sys.exit()
if TRY:
    os.makedirs(ROOT + '/build/shots', exist_ok=True)
    wide, high = max(i.width for i in pics.values()), max(i.height for i in pics.values())
    look = Image.new('RGBA', (wide * 4, high * ((len(TRY) + 3) // 4)), '#8dbb4c')
    for n, name in enumerate(TRY):
        if name in pics:
            look.alpha_composite(pics[name], (n % 4 * wide, n // 4 * high))
    look.convert('RGB').save(ROOT + '/build/shots/try.png')
    sys.exit()

if 'tile_grass' in pics:  # the meadow: a patch that repeats, and what grows on it
    ImageEnhance.Brightness(pics['tile_grass'].convert('RGB').resize((1024, 1024), Image.LANCZOS)).enhance(1.16).save(ROOT + '/assets/globe/grass.webp', quality=86, method=6)
    bits = Image.new('RGBA', (6 * 128, 128))
    for n in range(6):
        one = pics[f'bit_{n}'].resize((128, 128), Image.LANCZOS)
        fade = Image.new('L', (128, 1), 255)  # (so its shadow ends before the edge)
        for x in range(92, 128):
            fade.putpixel((x, 0), int(255 * (127 - x) / 36))
        one.putalpha(ImageChops.multiply(one.getchannel('A'), fade.resize((128, 128))))
        bits.paste(one, (n * 128, 0))
    bits.save(ROOT + '/assets/globe/bits.webp', quality=92, method=6)
    info = [i for i in info if not i['name'].startswith(('tile_', 'bit_'))]
parts, heads, hands = [], {}, {}
for i in info:
    im, name = pics[i['name']], i['name']
    if 'head' in i:
        heads[name], hands[name] = i['head'], i['hand']
    box = im.getchannel('A').point(lambda a: 255 if a > 12 else 0).getbbox()
    if box:  # (a style with nothing on this layer has no picture)
        parts.append((name, im.crop(box), i['ax'] - box[0], i['ay'] - box[1]))
KEPT_OUT = 'h_' if HEADS else ('shrine_', 'float_') if SHRINES else ('ruin_', 'find_', 'stuck_')
if HEADS or SHRINES or FINDS:  # everything else as it is on the sheet now
    old, dart = Image.open(ROOT + '/assets/globe/life.webp').convert('RGBA'), read('../../lib/letterra/life_sheet.dart')
    sheet_part, joints = dart.split('kLifeJoints')
    for n, v in re.findall(r"'(\w+)': \(([^)]+)\)", sheet_part):
        x, y, w, h, ax, ay = map(float, v.split(','))
        if not n.startswith(KEPT_OUT):
            parts.append((n, old.crop((int(x), int(y), int(x + w), int(y + h))), ax, ay))
    for n, v in re.findall(r"'(\w+)': \(([^)]+)\)", joints):
        a, b, c, d = map(float, v.split(','))
        heads[f'p_{n}_all'], hands[f'p_{n}_all'] = (a, b), (c, d)
parts.sort(key=lambda p: (-p[1].height, p[0]))
# Big ones first, each in the free corner highest up the sheet that it fits, so
# it all stays within 4096, the most every phone can draw.
# (Another order is tried when the first leaves no room.)
W = 4096


def pack(order):
  place, free = {}, [(0, 0, 4096, 4096)]
  for name, im, ax, ay in sorted(parts, key=order):
    w, h = im.width + 2, im.height + 2
    fits = [(min(fw - w, fh - h), y, x) for x, y, fw, fh in free if fw >= w and fh >= h]
    if not fits:
        return None
    _, y, x = min(fits)
    place[name] = (x, y, im, ax, ay)
    cut = []
    for fx, fy, fw, fh in free:
        if x >= fx + fw or x + w <= fx or y >= fy + fh or y + h <= fy:
            cut.append((fx, fy, fw, fh))
            continue
        cut += [(fx, fy, x - fx, fh), (x + w, fy, fx + fw - x - w, fh), (fx, fy, fw, y - fy), (fx, y + h, fw, fy + fh - y - h)]
    cut = list({r for r in cut if r[2] > 20 and r[3] > 20})
    free = [a for a in cut if not any(a != b and b[0] <= a[0] and b[1] <= a[1] and b[0] + b[2] >= a[0] + a[2] and b[1] + b[3] >= a[1] + a[3] for b in cut)]
  return place


place = next(filter(None, map(pack, [
    lambda p: (-max(p[1].size), -min(p[1].size), p[0]), lambda p: (-p[1].height, -p[1].width, p[0]),
    lambda p: (-p[1].width * p[1].height, p[0]), lambda p: (-p[1].width - p[1].height, p[0]), lambda p: (-p[1].width, -p[1].height, p[0])])), None)
assert place, 'no room left on the sheet'
sheet = Image.new('RGBA', (W, max(y + im.height for _, y, im, _, _ in place.values())))
for x, y, im, _, _ in place.values():
    sheet.paste(im, (x, y))
sheet.save(ROOT + '/assets/globe/life.webp', quality=90, method=6)
with open(ROOT + '/lib/letterra/life_sheet.dart', 'w', encoding='utf8', newline='\n') as f:
    f.write('// Made by tool/globe_art/make_town_life.py; do not edit.\n\n'
            '/// Pixels a unit is on assets/globe/life.webp (a villager is about 0.9 tall).\n'
            f'const double kLifeUnit = {UNIT};\n\n'
            '/// Each picture: left, top, width, height on the sheet, then the point that\n'
            '/// stands on the ground (for a head, the neck), from its top left corner.\n'
            'const kLifeSheet = <String, (double, double, double, double, double, double)>{\n')
    for n in sorted(place):
        x, y, im, ax, ay = place[n]
        f.write(f"  '{n}': ({x}, {y}, {im.width}, {im.height}, {ax:.1f}, {ay:.1f}),\n")
    f.write('};\n\n/// Where the neck and the right hand are in each pose: units right of and above\n/// the feet.\n'
            'const kLifeJoints = <String, (double, double, double, double)>{\n')
    for n in sorted(heads):
        (a, b), (c, d) = heads[n], hands[n]
        f.write(f"  '{n[2:-4]}': ({a}, {b}, {c}, {d}),\n")
    f.write('};\n')
print(sheet.size, len(parts), 'pictures', os.path.getsize(ROOT + '/assets/globe/life.webp') // 1024, 'KB')
