"""spec-26: builds assets/words/bottle_words.json (answers for Bottle Words).

Run from the repo root:
  python tool/dictionary/make_bottle_words.py --candidates   # list candidates
  python tool/dictionary/make_bottle_words.py                # build the JSON

Candidates: 4- and 5-letter words in words.txt with a meaning in
meanings.json, everyday (wordfreq Zipf >= 4.0), not a plural / past tense /
-ing / -er form of another word on the list. The hand-picked list is
tool/dictionary/bottle_keep.txt (one word per line, '#4' / '#5' headers);
re-running never changes the words. Each list is shuffled once, seed 26.
"""
import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORDS = ROOT / 'assets' / 'words' / 'words.txt'
MEANINGS = ROOT / 'assets' / 'words' / 'meanings.json'
KEEP = Path(__file__).resolve().parent / 'bottle_keep.txt'
OUT = ROOT / 'assets' / 'words' / 'bottle_words.json'
CAND = Path(__file__).resolve().parent / 'bottle_candidates.txt'


def load():
    words = set(w.strip().lower() for w in WORDS.read_text().splitlines() if w.strip())
    meanings = json.loads(MEANINGS.read_text(encoding='utf-8'))
    return words, meanings


def inflected(w, words):
    if w.endswith('s') and w[:-1] in words and not w.endswith('ss'):
        return True
    if w.endswith('es') and w[:-2] in words:
        return True
    if w.endswith('ed') and (w[:-2] in words or w[:-1] in words):
        return True
    if w.endswith('ing') and (w[:-3] in words or w[:-3] + 'e' in words):
        return True
    if w.endswith('ies') and w[:-3] + 'y' in words:
        return True
    if w.endswith('er') and (w[:-2] in words or w[:-1] in words):
        return True
    if w.endswith('est') and (w[:-3] in words or w[:-2] in words):
        return True
    if w.endswith('ly') and w[:-2] in words:
        return True
    return False


def candidates():
    from wordfreq import zipf_frequency
    words, meanings = load()
    out = {4: [], 5: []}
    for w in sorted(words):
        n = len(w)
        if n not in out or w not in meanings:
            continue
        if zipf_frequency(w, 'en') < 4.0 or inflected(w, words):
            continue
        out[n].append(w)
    return out


def main():
    if '--candidates' in sys.argv:
        c = candidates()
        lines = []
        for n in (4, 5):
            lines.append(f'#{n}')
            lines += c[n]
        CAND.write_text('\n'.join(lines) + '\n')
        print({n: len(v) for n, v in c.items()})
        return
    words, meanings = load()
    lists = {}
    cur = None
    for line in KEEP.read_text().splitlines():
        line = line.strip()
        if not line:
            continue
        if line.startswith('#'):
            cur = int(line[1:])
            lists[cur] = []
        else:
            lists[cur].append(line.lower())
    out = {}
    for n, ws in lists.items():
        ws = sorted(set(ws))
        for w in ws:
            assert len(w) == n and w in words and w in meanings, w
        random.Random(26).shuffle(ws)
        out[str(n)] = [{'word': w.upper(), 'meaning': meanings[w]} for w in ws]
    OUT.write_text(json.dumps(out, indent=0, ensure_ascii=False) + '\n', encoding='utf-8')
    print({k: len(v) for k, v in out.items()})


main()
