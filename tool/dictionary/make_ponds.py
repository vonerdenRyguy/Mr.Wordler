"""spec-27: builds assets/words/duck_ponds.json (the Duck Pond's 400 ponds).

Run from the repo root:  python tool/dictionary/make_ponds.py

Each pond is 8 letters dealt from the village's letter mix (2-4 vowels, no
J, Q, X or Z), re-dealt until it spells 15 or more everyday words (wordfreq
Zipf 3 or more), at least 8 of them 3-4 letters, and one of 7-8 letters.
The JSON keeps each pond's letters and its `everyday` list, so the app
needs no wordfreq. Seed 27, so re-running gives the same ponds.
"""
import json
import random
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORDS = ROOT / 'assets' / 'words' / 'words.txt'
OUT = ROOT / 'assets' / 'words' / 'duck_ponds.json'

COUNT = 400
VOWELS = set('AEIOU')
# The village's letter mix (Scrabble-like), without J, Q, X, Z.
MIX = {
    'A': 9, 'B': 2, 'C': 2, 'D': 4, 'E': 12, 'F': 2, 'G': 3, 'H': 2, 'I': 9,
    'K': 1, 'L': 4, 'M': 2, 'N': 6, 'O': 8, 'P': 2, 'R': 6, 'S': 4, 'T': 6,
    'U': 4, 'V': 2, 'W': 2, 'Y': 2,
}


def spellable(word, counts):
    need = Counter(word)
    return all(counts.get(c, 0) >= n for c, n in need.items())


def main():
    from wordfreq import zipf_frequency
    words = [w.strip().upper() for w in WORDS.read_text().splitlines() if w.strip()]
    words = [w for w in words if 3 <= len(w) <= 8]
    everyday = [w for w in words if zipf_frequency(w.lower(), 'en') >= 3.0]
    rng = random.Random(27)
    bag = [c for c, n in MIX.items() for _ in range(n)]
    ponds, seen, tries = [], set(), 0
    while len(ponds) < COUNT:
        tries += 1
        letters = [rng.choice(bag) for _ in range(8)]
        if not 2 <= sum(c in VOWELS for c in letters) <= 4:
            continue
        key = ''.join(sorted(letters))
        if key in seen:
            continue
        counts = Counter(letters)
        ok = [w for w in everyday if spellable(w, counts)]
        if len(ok) < 15:
            continue
        if sum(1 for w in ok if len(w) <= 4) < 8:
            continue
        if not any(len(w) >= 7 for w in ok):
            continue
        seen.add(key)
        rng.shuffle(letters)
        ponds.append({'letters': ''.join(letters), 'everyday': sorted(ok)})
    OUT.write_text(json.dumps(ponds, separators=(',', ':')), encoding='utf-8')
    avg = sum(len(p['everyday']) for p in ponds) / len(ponds)
    print(f'{len(ponds)} ponds in {tries} deals, {avg:.0f} everyday words each')


if __name__ == '__main__':
    main()
