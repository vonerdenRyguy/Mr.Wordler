"""spec-28: builds assets/words/skelter_words.json (Helter Skelter's words).

Run from the repo root:
  python tool/dictionary/make_skelter_words.py --ends   # list the end-word candidates
  python tool/dictionary/make_skelter_words.py          # build the JSON

For each length (3 and 4) the JSON holds
  everyday: words of words.txt with a meaning in meanings.json and wordfreq
            Zipf 3.5 or more (what Hint offers and what par is counted on)
  ends:     the very common ones (Zipf 4.0 or more) that were read by hand:
            top and bottom words, with nothing dropped in
            tool/dictionary/skelter_drop.txt (names, anything a parent
            wouldn't want on a family screen, odd forms)
The app builds its graph from these plus the whole word list (a step may be
any word of the length), so no wordfreq is needed at run time.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORDS = ROOT / 'assets' / 'words' / 'words.txt'
MEANINGS = ROOT / 'assets' / 'words' / 'meanings.json'
DROP = Path(__file__).resolve().parent / 'skelter_drop.txt'
OUT = ROOT / 'assets' / 'words' / 'skelter_words.json'


def load():
    from wordfreq import zipf_frequency
    words = [w.strip().lower() for w in WORDS.read_text().splitlines() if w.strip()]
    meanings = json.loads(MEANINGS.read_text(encoding='utf-8'))
    dropped = set()
    if DROP.exists():
        for line in DROP.read_text().splitlines():
            line = line.split('#')[0].strip().lower()
            dropped.update(line.split())
    out = {}
    for n in (3, 4):
        ev = sorted(w for w in words if len(w) == n and w in meanings and zipf_frequency(w, 'en') >= 3.5)
        ends = [w for w in ev if zipf_frequency(w, 'en') >= 4.0 and w not in dropped]
        out[n] = (ev, ends)
    return out


def main():
    data = load()
    if '--ends' in sys.argv:
        for n, (ev, ends) in data.items():
            print(f'\n# {n} letters: {len(ev)} everyday, {len(ends)} end words')
            print(' '.join(ends))
        return
    dropped_ev = set()
    if DROP.exists():
        for line in DROP.read_text().splitlines():
            dropped_ev.update(line.split('#')[0].strip().lower().split())
    result = {}
    for n, (ev, ends) in data.items():
        # A dropped word is not offered anywhere: not as an end, not as a hint.
        result[str(n)] = {
            'everyday': [w.upper() for w in ev if w not in dropped_ev],
            'ends': [w.upper() for w in ends],
        }
    OUT.write_text(json.dumps(result, separators=(',', ':')), encoding='utf-8')
    for n, r in result.items():
        print(f'{n} letters: {len(r["everyday"])} everyday, {len(r["ends"])} ends')


if __name__ == '__main__':
    main()
