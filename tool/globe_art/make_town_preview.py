"""Renders the moving preview of the town up close (town_preview_part.js).
python make_town_preview.py 3.5,8,14   -> stills in build/shots/tp-<time>.jpg
python make_town_preview.py            -> build/shots/town-preview.mp4
Needs Edge and the internet (three.js)."""
import http.server, os, subprocess, sys, tempfile, threading

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = ROOT + '/build/shots/'
FONT = '/assets/fonts/LilitaOne-Regular.ttf'
page = open(HERE + '/sprites.html', encoding='utf8').read()
town = open(HERE + '/town_part.js', encoding='utf8').read()
town = town[:town.index("// A letter's own plate")].replace('PX=__PX__,ITEMS=__ITEMS__', 'PX=1')
page = page[:page.index('const cam=new T.Perspective')] + town + open(HERE + '/town_preview_part.js', encoding='utf8').read()
page = (page + '\n</script></body></html>').replace('../../assets/', '/assets/')
done = threading.Event()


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
        if kind == 'frame':
            open(OUT + 'tp-' + os.path.basename(name) + '.jpg', 'wb').write(body)
        elif kind == 'video':
            ext = 'mp4' if name == 'mp4' else 'webm'
            open(OUT + 'town-preview.' + ext, 'wb').write(body)
            print('video', ext, len(body) // 1024, 'KB', flush=True)
        else:
            print(body.decode()[:1500], flush=True)
            if kind == 'done':
                done.set()


srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
threading.Thread(target=srv.serve_forever, daemon=True).start()
q = 'at=' + sys.argv[1] if len(sys.argv) > 1 else ''
edge = subprocess.Popen(['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '--headless=new', '--use-angle=d3d11',
                         '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader', '--hide-scrollbars', '--window-size=800,1400',
                         '--disable-background-timer-throttling', '--user-data-dir=' + tempfile.mkdtemp(),
                         f'http://127.0.0.1:{srv.server_port}/?{q}'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
print('finished' if done.wait(float(os.environ.get('WAIT', 540))) else 'TIMED OUT')
edge.terminate()
