"""Renders sprites.html to build/land/sprites.png (8 x 8 cells of 384 px);
leafy_sprites.py finishes it as assets/globe/sprites.webp.
Needs Edge, Pillow and the internet (three.js)."""
import os, subprocess, tempfile, time
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/')
ROOT = os.path.dirname(os.path.dirname(HERE))
shot = tempfile.mkdtemp() + '/sprites.png'
subprocess.run(['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '--headless=new', '--use-angle=swiftshader',
                '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--allow-file-access-from-files', '--hide-scrollbars',
                '--default-background-color=00000000', '--force-device-scale-factor=1', '--window-size=3072,3222',
                '--virtual-time-budget=60000', '--user-data-dir=' + tempfile.mkdtemp(), '--screenshot=' + shot,
                f'file:///{HERE}/sprites.html'.replace(' ', '%20')], capture_output=True)
for _ in range(120):  # Edge finishes in the background
    if os.path.exists(shot) and os.path.getsize(shot):
        break
    time.sleep(1)
time.sleep(1)
im = Image.open(shot).convert('RGBA').crop((0, 0, 3072, 3072))
assert im.getbbox(), 'nothing drawn'
os.makedirs(ROOT + '/build/land', exist_ok=True)
im.save(ROOT + '/build/land/sprites.png')
print(im.size)
