"""Draws the people of the chapter movies (keepers.js) into assets/story/ and
writes lib/story/story_sheet.dart. Needs Edge, Pillow and the internet (three.js).

    python tool/story_art/make_keepers.py
    python tool/story_art/make_keepers.py --only oak,cow   (only these are drawn again)
    ... --quick   (rough, to look at)
"""
import http.server, io, json, os, re, subprocess, sys, tempfile, threading

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
RAW, OUT = ROOT + '/build/story', ROOT + '/assets/story'
PX = 210
ONLY = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else []
SAMPLES = 24 if '--quick' in sys.argv else 128

src = open(ROOT + '/tool/people_art/people.js', encoding='utf8').read()


def between(a, b):
    i = src.index(a)
    return src[i:src.index(b, i)]


tools = src[:src.index('// ── The head')]
tools = re.sub(r'const PX=.*?;', f'const PX={PX},VW=5.2,VH=5.4,FOOT=.3,YAW=-.24,EL=.13,ONLY=[],SAMPLES={SAMPLES};', tools, count=1)
# What lies on a face, for any shape rather than a villager's head.
faces = 'let CX=0,HY=0,ZS=2.6,hd=()=>1;\n' + between('function face(', '// A flat shape')
faces = faces.replace('y+=HY;let z=1.6', 'x+=CX;y+=HY;let z=ZS').replace('i<60', 'i<160').replace('z-=d*.8', 'z-=d*.6')
faces += between('const decal=', "const INK='") + between("const INK='", 'const EX=')
camera = between('// ── Drawing', 'const want=').replace('left:-2.6,right:2.6,top:2.8,bottom:-2.8', 'left:-3.6,right:3.6,top:3.6,bottom:-3.6')
end = '''
const spot=(x,y,z)=>{const v=V(x,y,z);root.updateMatrixWorld(true);v.applyMatrix4(root.matrixWorld).project(cam);return[+((v.x+1)/2*W).toFixed(1),+((1-v.y)/2*H).toFixed(1)]};
const info={};try{for(const[n,f]of Object.entries(WHO)){if(WANT.length&&!WANT.includes(n))continue;const{pivot,light,body,...rest}=f();info[n]={foot:spot(0,0,0),pivot:pivot&&spot(...pivot),light:light&&spot(...light)};await shot(n+'.body',body,'plain');for(const[k,m]of Object.entries(rest))await shot(n+'.'+k,m,'plain',k=='arm'?[]:body);await log(n)}
await fetch('/done',{method:'POST',body:JSON.stringify(info)})}catch(e){await log(e&&e.stack||e);await fetch('/done',{method:'POST',body:'{}'})}'''
js = tools + faces + open(HERE + '/keepers.js', encoding='utf8').read() + camera + f'const WANT={json.dumps(ONLY)};' + end
page = ('<!doctype html><meta charset="utf-8"><body><script type="importmap">{"imports":{"three":'
        '"https://cdn.jsdelivr.net/npm/three@0.160.0/build/three.module.js"}}</script><script type="module">' + js + '</script>')
pics, info, done = {}, {}, threading.Event()


class Take(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(200)
        font = self.path == '/font'
        self.send_header('Content-Type', 'font/ttf' if font else 'text/html')
        self.end_headers()
        self.wfile.write(open(ROOT + '/assets/fonts/LilitaOne-Regular.ttf', 'rb').read() if font else page.encode())

    def do_POST(self):
        data = self.rfile.read(int(self.headers['Content-Length']))
        self.send_response(200)
        self.end_headers()
        if self.path.startswith('/pic/'):
            pics[self.path[5:]] = Image.open(io.BytesIO(data)).convert('RGBA')
        elif self.path == '/log':
            print(data.decode(), flush=True)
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
os.makedirs(OUT, exist_ok=True)
for n, im in pics.items():
    im.save(f'{RAW}/{n}.png')
for n, v in info.items():
    json.dump(v, open(f'{RAW}/{n}.json', 'w'))

# One picture each, its layers side by side, and where each goes.
lines, size = [], 0
for f in sorted(os.listdir(RAW)):
    if not f.endswith('.json'):
        continue
    n, v = f[:-5], json.load(open(f'{RAW}/{f}'))
    layers = []
    for g in sorted(os.listdir(RAW)):
        if g.startswith(n + '.') and g.endswith('.png'):
            im = Image.open(f'{RAW}/{g}').convert('RGBA')
            box = im.getchannel('A').point(lambda a: 255 if a > 6 else 0).getbbox()
            if box:
                layers.append((g[len(n) + 1:-4], im.crop(box), box))
    sheet = Image.new('RGBA', (sum(im.width + 2 for _, im, _ in layers), max(im.height for _, im, _ in layers)))
    x, rows = 0, []
    fx, fy = v['foot']
    for k, im, box in layers:
        sheet.paste(im, (x, 0))
        rows.append(f"'{k}': (Rect.fromLTWH({x}, 0, {im.width}, {im.height}), Offset({box[0] - fx:.1f}, {box[1] - fy:.1f}))")
        x += im.width + 2
    sheet.save(f'{OUT}/{n}.webp', quality=88, method=6)
    size += os.path.getsize(f'{OUT}/{n}.webp')
    p = v.get('pivot') or v.get('light')
    at = f'Offset({p[0] - fx:.1f}, {p[1] - fy:.1f})' if p else 'null'
    lines.append(f"  '{n}': (at: {at}, layers: {{{', '.join(rows)}}}),")
open(ROOT + '/lib/story/story_sheet.dart', 'w', encoding='utf8', newline='\n').write(
    "import 'dart:ui';\n\n// Written by tool/story_art/make_keepers.py: do not edit.\n\n"
    f"/// Pixels to one unit; a person made of a letter tile is about 3 units tall.\nconst kStoryUnit = {PX}.0;\n\n"
    "/// Everyone in assets/story/: their layers in the picture, and where each goes\n/// from the point they stand on. [at] is a shoulder, or where a light shines.\n"
    "const kStorySheet = <String, ({Offset? at, Map<String, (Rect, Offset)> layers})>{\n" + '\n'.join(lines) + '\n};\n')
print(len(lines), 'in all', size // 1024, 'KB')
