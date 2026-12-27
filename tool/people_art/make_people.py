"""Draws your character's parts (people.js) into assets/people/ and writes
lib/people/people_sheet.dart. Needs Edge, Pillow, numpy and the internet (three.js).

    python tool/people_art/make_people.py
    python tool/people_art/make_people.py --only hair_bob,hat_cap   (only these; the rest is kept)
"""
import hashlib, http.server, io, json, os, subprocess, sys, tempfile, threading

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW = ROOT + '/build/people'
PX = 168
ONLY = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else []
QUICK = '--quick' in sys.argv

js = open(HERE + '/people.js', encoding='utf8').read()
js = js.replace('__PX__', str(PX)).replace('__ONLY__', json.dumps(ONLY)).replace('__SAMPLES__', '40' if QUICK else '160')
page = ('<!doctype html><meta charset="utf-8"><body><script type="importmap">{"imports":{"three":'
        '"https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js"}}</script><script type="module">' + js + '</script>')
pics, info, done = {}, {}, threading.Event()


class Take(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        self.send_header('Content-Type', 'text/html')
        self.end_headers()
        self.wfile.write(page.encode())

    def do_POST(self):
        data = self.rfile.read(int(self.headers['Content-Length']))
        self.send_response(200)
        self.end_headers()
        if self.path.startswith('/pic/'):
            pics[self.path[5:]] = Image.open(io.BytesIO(data)).convert('RGBA')
        elif self.path == '/log':
            print(data.decode())
        else:
            info.update(json.loads(data))
            done.set()

    def log_message(self, *_):
        pass


srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Take)
threading.Thread(target=srv.serve_forever, daemon=True).start()
edge = subprocess.Popen(['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '--headless=new', '--use-angle=d3d11',
                         '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader', '--hide-scrollbars', '--window-size=900,900',
                         '--disable-background-timer-throttling', '--user-data-dir=' + tempfile.mkdtemp(),
                         f'http://127.0.0.1:{srv.server_port}/'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
done.wait(1500)
edge.terminate()
if not info:
    sys.exit('nothing came back')
os.makedirs(RAW, exist_ok=True)
for n, im in pics.items():
    im.save(f'{RAW}/{n}.png')
json.dump({k: info[k] for k in ('w', 'h', 'at')}, open(RAW + '/at.json', 'w'))
print(len(pics), 'pictures')
if QUICK:
    sys.exit()

# Cut out, each only once, and where each goes on the whole picture.
OUT = ROOT + '/assets/people'
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    os.remove(f'{OUT}/{f}')
seen, table, size = {}, {}, 0
for f in sorted(os.listdir(RAW)):
    if not f.endswith('.png'):
        continue
    im, n = Image.open(f'{RAW}/{f}').convert('RGBA'), f[:-4]
    al = im.getchannel('A')
    box = al.point(lambda a: 255 if a > 6 else 0).getbbox()
    # (A few stray pixels are not a picture.)
    if not box or sum(al.histogram()[40:]) < 12:
        continue
    cut = im.crop(box)
    if n == 'head' or n.split('_')[-1] in ('tint', 'skin', 'hair', 'back', 'u', 'iris') or n.startswith(('beard_', 'hair_')) and not n.endswith(('_p', '_backp')):
        g = cut.convert('L')
        cut = Image.merge('RGBA', (g, g, g, cut.getchannel('A')))
    key = hashlib.md5(cut.tobytes() + str(box).encode()).hexdigest()
    if key not in seen:
        cut.save(f'{OUT}/{n}.webp', quality=90, alpha_quality=95, method=6)
        size += os.path.getsize(f'{OUT}/{n}.webp')
        seen[key] = n
    table[n] = (seen[key], box[0], box[1], cut.width, cut.height)
at = info['at']
rows = ''.join(f"  '{n}': ('{f}', {x}, {y}, {w}, {h}),\n" for n, (f, x, y, w, h) in sorted(table.items()))
open(ROOT + '/lib/people/people_sheet.dart', 'w', encoding='utf8', newline='\n').write(
    '// Written by tool/people_art/make_people.py.\n\n'
    "import 'dart:ui';\n\n"
    f"/// The whole picture every part belongs to.\nconst kPersonSize = Size({info['w']}, {info['h']});\n\n"
    '/// Spots on it, as fractions.\n'
    + ''.join(f'const kPerson{k[0].upper() + k[1:]} = Offset({v[0]}, {v[1]});\n' for k, v in at.items())
    + '\n/// Each part: its file, where it goes on the whole picture, and its size.\n'
    'const kPersonParts = <String, (String, int, int, int, int)>{\n' + rows + '};\n')
print(len(seen), 'files', size // 1024, 'KB')
