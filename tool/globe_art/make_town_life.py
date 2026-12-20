"""Renders the town up close (town_life_part.js, town_buildings_part.js): houses, trees and the parts of
its people, and packs them into assets/globe/life.webp, with where each one is
in lib/letterra/life_sheet.dart. Needs Edge, Pillow and the internet (three.js).

    python tool/globe_art/make_town_life.py
    python tool/globe_art/make_town_life.py --heads   (only the heads; the rest is kept)
"""
import http.server, io, json, os, re, subprocess, sys, tempfile, threading
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
FONT = '/assets/fonts/LilitaOne-Regular.ttf'
UNIT = 220
HEADS = '--heads' in sys.argv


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
show = read('town_preview_part.js')
models = ['const TAU=Math.PI*2,palms=[],blossoms=[],flowers=[],GA=[0,0];']
models += [block(show, f'function {n}(') for n in
           ['cottage', 'beachHut', 'palm', 'parasol', 'chair', 'flower', 'cherry', 'leafy', 'lampP', 'shellG', 'bend']]
models += [re.search(r'^const reset=.*$', show, re.M)[0], re.search(r'^const stride=.*$', show, re.M)[0]]
garden = block(show, '{const g=new T.Group(),w=3.5,d=2.7;put(g,...GA);').replace('put(g,...GA);', '')
models.append('function gardenG()' + garden[:-1] + ';return g}')
well = block(show, '{const g=new T.Group();add(g,cyl(.46,.5,.5,26)').replace('put(g,-1.85,.35,0,.95)', '')
models.append('function wellG()' + well[:-1] + ';return g}')
page = sprites[:sprites.index('const cam=new T.Perspective')] + town + '\n'.join(models) + '\n' + read('town_buildings_part.js') + f'\nconst HEADS={str(HEADS).lower()};\n' + read('town_life_part.js')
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
done.wait(100 if HEADS else 900)
edge.terminate()
if not info:
    sys.exit('nothing came back')

parts, heads, hands = [], {}, {}
for i in info:
    im, name = pics[i['name']], i['name']
    if 'head' in i:
        heads[name], hands[name] = i['head'], i['hand']
    box = im.getchannel('A').point(lambda a: 255 if a > 3 else 0).getbbox()
    if box:  # (a style with nothing on this layer has no picture)
        parts.append((name, im.crop(box), i['ax'] - box[0], i['ay'] - box[1]))
if HEADS:  # everything else as it is on the sheet now
    old, dart = Image.open(ROOT + '/assets/globe/life.webp').convert('RGBA'), read('../../lib/letterra/life_sheet.dart')
    sheet_part, joints = dart.split('kLifeJoints')
    for n, v in re.findall(r"'(\w+)': \(([^)]+)\)", sheet_part):
        x, y, w, h, ax, ay = map(float, v.split(','))
        if not n.startswith('h_'):
            parts.append((n, old.crop((int(x), int(y), int(x + w), int(y + h))), ax, ay))
    for n, v in re.findall(r"'(\w+)': \(([^)]+)\)", joints):
        a, b, c, d = map(float, v.split(','))
        heads[f'p_{n}_all'], hands[f'p_{n}_all'] = (a, b), (c, d)
parts.sort(key=lambda p: (-p[1].height, p[0]))
W, x, y, shelf, place = 4096, 0, 0, 0, {}
for name, im, ax, ay in parts:
    if x + im.width + 2 > W:
        x, y, shelf = 0, y + shelf + 2, 0
    place[name] = (x, y, im, ax, ay)
    x += im.width + 2
    shelf = max(shelf, im.height)
sheet = Image.new('RGBA', (W, y + shelf))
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
