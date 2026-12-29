"""Puts parts together the way the app does, to look at them (build/shots/people.png).

    python tool/people_art/preview.py skin,hair,hairColour,face,beard,clothes,clothesColour,hat,hatColour,glasses[,g or b[,eyeColour[,wave]]] ...
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RAW = ROOT + '/build/people/'
AT = json.load(open(RAW + 'at.json'))
G0, G1 = .30, .90
SKIN = [('#d9907a', '#ffe3d0'), ('#c97a5c', '#fcd2b0'), ('#b0643f', '#efb98a'), ('#8a4a2c', '#cf925f'), ('#6a3420', '#a86c43'), ('#40201a', '#7a4a33')]
HAIR = [('#120d14', '#4a4048'), ('#2a1512', '#6e4634'), ('#4a2415', '#a56a3e'), ('#7a2f14', '#d6713a'), ('#a86a22', '#ffd98a'), ('#6d6878', '#d9d6dc'), ('#a7a0b4', '#ffffff'), ('#b03a6c', '#ff9cc0'), ('#23508f', '#6fb8f0'), ('#51328c', '#b08af0')]
EYES = [('#2a130c', '#8a5230'), ('#4a2c08', '#c98a3a'), ('#1c4a22', '#6fc06a'), ('#123f7a', '#62b6f2'), ('#3a4452', '#a9bccb'), ('#3c2270', '#a984ee')]
CLOTH = [('#b52a35', '#ff7a6b'), ('#c96a10', '#ffb84d'), ('#cf9512', '#ffe06a'), ('#2f7a3c', '#8bd66a'), ('#157a80', '#62d6cc'), ('#23559f', '#74b8f5'), ('#5a3a9c', '#b796f2'), ('#b83c78', '#ff9ec6'), ('#4a4450', '#a9a3b3'), ('#a99a86', '#fffaf0')]


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def layer(out, name, tint=None):
    p = RAW + name + '.png'
    if not os.path.exists(p):
        return
    a = np.asarray(Image.open(p)).astype(float) / 255
    c, al = a[..., :3], a[..., 3:]
    if tint:
        g = (c[..., :1] - G0) / (G1 - G0)
        c = np.clip(rgb(tint[0]) + (rgb(tint[1]) - rgb(tint[0])) * g, 0, 1)
    out[..., :3] = c * al + out[..., :3] * (1 - al)


def person(spec, bg='#bfe3f0', letter='R'):
    f = spec.split(',')
    skin, hair, hc, face, beard, cl, cc, hat, tc, gl = f[:10]
    kind, eye, wave = f[10] if len(f) > 10 else 'b', EYES[int(f[11]) if len(f) > 11 else 0], len(f) > 12
    skin, hc, cc, tc = SKIN[int(skin)], HAIR[int(hc)], CLOTH[int(cc)], CLOTH[int(tc)]
    out = np.zeros((AT['h'], AT['w'], 3)) + rgb(bg)
    u = '_u' if hat not in ('none', 'crown', 'party', 'flowers', 'bow', 'headphones', 'bunny', 'cat', 'unicorn', 'space') else ''
    show = hair != 'bald' and hat != 'scarf'
    if show:
        layer(out, f'hair_{hair}{u}_back', hc); layer(out, f'hair_{hair}{u}_backp')
    for part in ['', '_l'] + ([] if wave else ['_r']):
        for t, c in [('plain', None), ('skin', skin), ('tint', cc)]:
            layer(out, f'clothes_{cl}{part}_{t}', c)
    if cl == 'tile':
        im = Image.fromarray((out * 255).astype('uint8')); d = ImageDraw.Draw(im); (x, y) = AT['at']['tile']
        d.text((x * AT['w'], y * AT['h']), letter, fill='#3b2a1e', anchor='mm', font=ImageFont.truetype(ROOT + '/assets/fonts/LilitaOne-Regular.ttf', int(AT['w'] * .078)))
        out = np.asarray(im).astype(float) / 255
    layer(out, 'head', skin)
    layer(out, f'face_{face}_plain'); layer(out, f'face_{face}_iris', eye); layer(out, f'face_{face}_hair', hc)
    if kind == 'g': layer(out, f'face_{face}_lash')
    if beard != 'none': layer(out, 'beard_' + beard, hc)
    if gl != 'none': layer(out, 'glasses_' + gl)
    if show:
        layer(out, f'hair_{hair}{u}', hc); layer(out, f'hair_{hair}{u}_p')
    if hat != 'none':
        for t, c in [('plain', None), ('tint', tc)]: layer(out, f'hat_{hat}_{t}', c)
    if wave:
        for t, c in [('plain', None), ('skin', skin), ('tint', cc)]: layer(out, f'clothes_{cl}_w_{t}', c)
    return Image.fromarray((np.clip(out, 0, 1) * 255).astype('uint8'))


if __name__ == '__main__':
    k = .62
    ims = [person(s) for s in sys.argv[1:]]
    w, h = int(AT['w'] * k), int(AT['h'] * k)
    n = min(5, len(ims))
    big = Image.new('RGB', (w * n, h * ((len(ims) + n - 1) // n)), '#bfe3f0')
    for i, im in enumerate(ims):
        big.paste(im.resize((w, h), Image.LANCZOS), (i % n * w, i // n * h))
    big.save(ROOT + '/build/shots/people.png')
