"""Takes unsuitable words out of the game's word files, in place.

Run from the repo root:  python tool/dictionary/clean_game_words.py

- Rude words (bad_words + hand_bad_words) leave words.txt and meanings.json:
  they are not words in this game at all.
- sources/not_for_kids.txt: still real words, but the game never offers them:
  they leave Duck Pond, Big Balloon and Helter Skelter, which feed hints and
  Mr. W's words. Run it after any of the make_*.py tools.
test/kid_words_test.dart fails if one slips back in.
"""
import json
from pathlib import Path

import make_words as mw

ROOT = Path(__file__).resolve().parents[2]
W = ROOT / 'assets' / 'words'


def not_for_kids():
    text = (mw.SRC / 'not_for_kids.txt').read_text(encoding='utf-8')
    return {l.strip().upper() for l in text.splitlines() if l.strip() and not l.startswith('#')}


def main():
    bad = mw.bad_words()
    fine = set((mw.SRC / 'not_bad_words.txt').read_text(encoding='utf-8').split())
    rude = lambda w: mw.is_rude(w.lower(), bad, fine)
    hide = not_for_kids()
    out = lambda w: rude(w) or w.upper() in hide

    words = (W / 'words.txt').read_text(encoding='utf-8').split()
    gone = [w for w in words if rude(w)]
    (W / 'words.txt').write_text('\n'.join(w for w in words if not rude(w)) + '\n', encoding='utf-8', newline='\n')
    print('words.txt lost', len(gone), gone)

    # Tug of Words and Word Bridge pick from words.txt, so the app checks this.
    (W / 'not_for_kids.txt').write_text('\n'.join(sorted(w.lower() for w in hide)) + '\n', encoding='utf-8', newline='\n')

    path = W / 'meanings.json'
    text = path.read_text(encoding='utf-8')
    m = json.loads(text)
    dump(path, {k: v for k, v in m.items() if not rude(k)}, text)

    def clean(x):
        nonlocal n
        if isinstance(x, list) and all(isinstance(w, str) for w in x):
            keep = [w for w in x if not out(w)]
            n += len(x) - len(keep)
            return keep
        if isinstance(x, list):
            return [clean(v) for v in x]
        if isinstance(x, dict):
            return {k: clean(v) for k, v in x.items()}
        return x

    for name in ['duck_ponds', 'balloon_words', 'skelter_words']:
        n = 0
        path = W / f'{name}.json'
        text = path.read_text(encoding='utf-8')
        j = clean(json.loads(text))
        dump(path, j, text)
        print(name, 'lost', n, *(['fewest left in a pond:', min(len(p['everyday']) for p in j)] if name == 'duck_ponds' else []))


def dump(path, data, old):
    """Keeps the file's own layout (one line, one entry a line, or indented)."""
    before = json.loads(old)
    for kw in [dict(), dict(separators=(',', ':')), dict(indent=0), dict(indent=1), dict(indent=2)]:
        for ascii_ in (False, True):
            if json.dumps(before, ensure_ascii=ascii_, **kw).strip() == old.strip():
                path.write_text(json.dumps(data, ensure_ascii=ascii_, **kw) + ('\n' if old.endswith('\n') else ''), encoding='utf-8', newline='\n')
                return
    print(path.name, 'layout not recognised, written compact')
    path.write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8', newline='\n')


if __name__ == '__main__':
    main()
