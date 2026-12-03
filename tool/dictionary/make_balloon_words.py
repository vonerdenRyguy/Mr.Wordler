"""spec-29: builds assets/words/balloon_words.json (Big Balloon's everyday words).

Run from the repo root:  python tool/dictionary/make_balloon_words.py

The JSON maps each length 3..8 to the words of words.txt that have a meaning in
meanings.json and a wordfreq Zipf of 3.0 or more, minus the hand-read drop
list shared with Helter Skelter (tool/dictionary/skelter_drop.txt: names,
anything a parent wouldn't want on a family screen, odd forms), plus a few rarer words for any start letter
that would have fewer than 20. These are what
a balloon deal fills a hand from and what Hint and Mr. W offer. A player may
add any word of words.txt; no wordfreq is needed at run time.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORDS = ROOT / 'assets' / 'words' / 'words.txt'
MEANINGS = ROOT / 'assets' / 'words' / 'meanings.json'
DROP = Path(__file__).resolve().parent / 'skelter_drop.txt'
OUT = ROOT / 'assets' / 'words' / 'balloon_words.json'


def main():
    from wordfreq import zipf_frequency
    words = [w.strip().lower() for w in WORDS.read_text().splitlines() if w.strip()]
    meanings = json.loads(MEANINGS.read_text(encoding='utf-8'))
    dropped = set()
    for line in DROP.read_text().splitlines():
        dropped.update(line.split('#')[0].strip().lower().split())
    result = {}
    for n in range(3, 9):
        ev = sorted(w for w in words
                    if len(w) == n and w in meanings and w not in dropped and zipf_frequency(w, 'en') >= 3.0)
        result[str(n)] = [w.upper() for w in ev]
    # A hard start letter (X has only two words) must still be playable: add the
    # best-known words with a meaning, whatever their frequency, up to 20.
    flat = {w for v in result.values() for w in v}
    for c in 'abcdefghijklmnopqrstuvwxyz':
        have = [w for w in flat if w[0] == c.upper()]
        if len(have) >= 20:
            continue
        more = sorted((w for w in words
                       if w[0] == c and 3 <= len(w) <= 8 and w in meanings and w not in dropped
                       and w.upper() not in flat),
                      key=lambda w: -zipf_frequency(w, 'en'))
        for w in more[:20 - len(have)]:
            result[str(len(w))].append(w.upper())
            flat.add(w.upper())
    for v in result.values():
        v.sort()
    OUT.write_text(json.dumps(result, separators=(',', ':')), encoding='utf-8')
    for n, r in result.items():
        print(f'{n} letters: {len(r)}')


if __name__ == '__main__':
    main()
