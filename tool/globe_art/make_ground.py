"""Makes the ground close up that isn't grass (that is make_town_life.py's
meadow): assets/globe/sand.webp (also snow), rock.webp and water.webp. Each is
a pale patch that repeats; the game gives it its colour. Lit from the left, as
the houses are.
Run: python tool/globe_art/make_ground.py"""
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'globe')
rng = np.random.default_rng(12)
y, x = np.mgrid[0:N, 0:N] / N
TAU = 2 * np.pi


def noise(k, seed):
    """Smooth noise with [k] bumps across, that repeats."""
    t = np.random.default_rng(seed).random((k, k))
    fx, fy = x * k, y * k
    xi, yi = fx.astype(int), fy.astype(int)
    u, v = fx - xi, fy - yi
    u, v = u * u * u * (u * (u * 6 - 15) + 10), v * v * v * (v * (v * 6 - 15) + 10)
    a = lambda i, j: t[(yi + j) % k, (xi + i) % k]
    return (a(0, 0) * (1 - u) + a(1, 0) * u) * (1 - v) + (a(0, 1) * (1 - u) + a(1, 1) * u) * v


def fbm(k, seed, n=5):
    return sum(noise(k * 2**i, seed + i) * .5**(i + 1) for i in range(n)) / (1 - .5**n)


def cells(n, seed):
    """How far each spot is from the nearest of [n] stones, and the next, and which it is."""
    p = np.random.default_rng(seed).random((n, 2))
    best, nxt, who = np.full((N, N), 9.), np.full((N, N), 9.), np.zeros((N, N), int)
    wx, wy = x + .02 * (noise(9, seed) - .5), y + .02 * (noise(9, seed + 1) - .5)
    for i, (px, py) in enumerate(p):
        dx, dy = np.abs(wx - px), np.abs(wy - py)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        near = d < best
        nxt = np.where(near, best, np.minimum(nxt, d))
        who, best = np.where(near, i, who), np.where(near, d, best)
    return best, nxt, who


def lit(h, strength):
    """Light from the upper left on a height."""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.sqrt(gx * gx + gy * gy + 1)
    return (.62 * gx + .38 * gy + .69) / n / .69


def save(name, light, tint, mean):
    light = light * mean / light.mean()
    rgb = light[..., None] * np.array([1., 1., 1.]) + (light - mean)[..., None] * np.array(tint)
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype('uint8')).save(f'{OUT}/{name}.webp', quality=80, method=6)
    print(name, os.path.getsize(f'{OUT}/{name}.webp') // 1024, 'KB')


# Sand: soft wind ripples, grains, a few tiny stones.
warp = fbm(3, 5) * 1.5
ripple = np.sin(TAU * (y * 15 + x * 2 + warp * 1.7))
ripple = ripple * (.35 + .9 * fbm(4, 40, 3))
grain = rng.normal(0, 1, (N, N))
grain = grain + .6 * (np.roll(grain, 1, 0) + np.roll(grain, 1, 1))
stones = np.clip(1 - cells(70, 9)[0] / .0075, 0, 1)**.5 * 2.2
save('sand', lit(ripple * 1.1 + fbm(5, 60) * 5 + grain * .13 + stones, .32), [.12, 0, -.2], .87)

# Rock: slabs with cracks between, rough on top, gravel in the cracks.
a, b, who = cells(46, 21)
gap = np.clip((b - a) / .022, 0, 1)
slab = gap**.6 * 4 + np.random.default_rng(3).random(46)[who] * 1.2
small = np.clip((lambda q: q[1] - q[0])(cells(700, 77)) / .009, 0, 1)**.7
h = slab * 1.0 + fbm(7, 90, 6) * 7 + small * .8 * (1 - .75 * gap)
save('rock', lit(h, .3) * (.72 + .28 * gap) * (.85 + .3 * fbm(6, 120)), [.05, 0, -.1], .8)

# Water: threads of light, thicker and thinner, on nothing at all.
def threads(n, seed):
    p, q, _ = cells(n, seed)
    return np.clip(1 - (q - p) / .02, 0, 1)**2.2
glow = np.clip(threads(60, 31) * (.35 + noise(5, 8)) + .5 * threads(150, 33) * noise(6, 11), 0, 1)
im = np.zeros((N, N, 4), 'uint8')
im[..., :3] = 255
im[..., 3] = glow * 255
Image.fromarray(im).save(f'{OUT}/water.webp', quality=70, alpha_quality=60, method=6, exact=True)
print('water', os.path.getsize(f'{OUT}/water.webp') // 1024, 'KB')
