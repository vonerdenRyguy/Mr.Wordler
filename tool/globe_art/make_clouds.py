"""Clouds and puffs of the Hush as soft vapour: a block of air, thick and thin,
lit by a low sun from the upper left. Writes build/land/{puff,puffWide,cloud}.png
for leafy_sprites.py.
Run it after make_town_life.py --land, which draws lumpier ones: python tool/globe_art/make_clouds.py"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'build', 'land')
os.makedirs(OUT, exist_ok=True)
W, H, D = 288, 180, 96  # the block of air, 1 unit = 96


def noise(p, seed):
    t = np.random.default_rng(seed).random((64, 64, 64), 'float32')
    i = np.floor(p).astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    g = lambda a, b, c: t[(i[0] + a) % 64, (i[1] + b) % 64, (i[2] + c) % 64]
    r = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                r = r + g(a, b, c) * (f[0] if a else 1 - f[0]) * (f[1] if b else 1 - f[1]) * (f[2] if c else 1 - f[2])
    return r


def cloud(name, wide, high, seed, lumps):
    z, y, x = np.mgrid[0:D, 0:H, 0:W].astype('float32')
    x, y, z = (x - W / 2) / 96, (H - 26 - y) / 96, (z - D / 2) / 96
    rng = np.random.default_rng(seed)
    body = np.full(x.shape, -9., 'float32')
    for i in range(lumps):
        u = (i + .5) / lumps * 2 - 1 + rng.normal(0, .03)
        hump = max(0, 1 - u * u)
        r = (.17 + .1 * rng.random()) * (.72 + .6 * hump)
        cx, cy, cz = u * wide / 2, .16 + rng.random()**.8 * hump * high, (rng.random() - .5) * .34 * hump
        body = np.maximum(body, 1 - np.sqrt((x - cx)**2 + ((y - cy) * 1.05)**2 + (z - cz)**2) / r)
    p = np.stack([x, y, z]) + 7
    rough = sum(np.abs(noise(p * 5.2 * 2**i, seed + i) * 2 - 1) * .5**(i + 1) for i in range(4))
    d = np.clip((body + .30 - rough * .95) * 3.6, 0, 1) * np.clip((y + .16) * 5, 0, 1)
    d *= .16
    # How much sun gets to each spot: walk towards it, a slice at a time.
    sun = np.zeros_like(d)
    for k in range(1, 26):
        sun += np.roll(d, (int(k * -.9), int(k * 1.7), int(k * 1.6)), (0, 1, 2)) * 1.9
    sky = np.cumsum(d, 1) * .9  # and from straight above
    lit = np.exp(-sun * .55)[..., None] * np.array([1.0, .93, .84]) * .62
    lit = lit + np.exp(-sky * .22)[..., None] * np.array([.88, .88, 1.0]) * .30 + np.array([.66, .63, .80]) * .29
    left, rgb = np.ones((H, W)), np.zeros((H, W, 3))
    for k in range(D - 1, -1, -1):
        a = 1 - np.exp(-d[k])
        rgb += (left * a)[..., None] * lit[k]
        left *= 1 - a
    a = 1 - left
    rgb /= np.maximum(a, 1e-4)[..., None]
    rgb = 1 - (1 - rgb) * np.array([.50, .52, .36])  # a bright evening, no storm
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a * 1.04, 0, 1)]) * 255
    im = Image.fromarray(im.astype('uint8')).resize((W * 2, H * 2), Image.LANCZOS)
    im.save(f'{OUT}/{name}.png')


cloud('puff', 1.4, .52, 3, 18)
cloud('puffWide', 1.95, .5, 8, 26)
cloud('cloud', 2.05, .56, 14, 28)
