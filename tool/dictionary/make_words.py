"""spec-23: builds assets/words/words.txt, the game's list of real words.

Run from the repo root:  python tool/dictionary/make_words.py
Needs:  pip install wordfreq   (word frequencies; data CC BY-SA 4.0)

Sources (with their licences) are in tool/dictionary/sources/:
  scowl/     SCOWL 2020.12.07 final lists, sizes 10-50 (english, american,
             british), by Kevin Atkinson -- see scowl/Copyright.
  bad_words.txt  LDNOOBW English list (CC BY 4.0), plus hand_bad_words.txt,
             minus not_bad_words.txt (everyday words it also catches).

The list = SCOWL size 50, letters a-z only (no names, abbreviations,
apostrophes or capitals), minus words almost nobody uses (wordfreq), minus
rude words, two-letter words only from a short everyday list -- plus every
word the game itself names (buildings, Daily, word of the day, bridges,
villager topics, family words), which must always count.
"""
import json
import re
import sys
from pathlib import Path

from wordfreq import zipf_frequency

ROOT = Path(__file__).resolve().parents[2]
SRC = Path(__file__).resolve().parent / 'sources'
OUT = ROOT / 'assets' / 'words' / 'words.txt'

SIZES = [10, 20, 35, 40, 50]
KINDS = ['english', 'american', 'british']

# Below this wordfreq "Zipf" value a SCOWL word is dropped (Zipf 1 = once per
# 100 million words). Printed below so it can be tuned. wordfreq gives 0 to
# words it has never seen and nothing between 0 and 1, so 1.0 drops only
# those (DIBBLED, GOLDBRICKED); everything from 1.0 up is a real word
# (SOURDOUGHS, INKWELLS), so a higher cut would refuse real words.
MIN_ZIPF = 1.0

TWO_LETTER = set('am an as at be by do go he hi if in is it me my no of oh ok on or ox so to up us we'.split())


def scowl_words():
    words = set()
    for size in SIZES:
        for kind in KINDS:
            f = SRC / 'scowl' / f'{kind}-words.{size}'
            if not f.exists():
                continue
            for line in f.read_text(encoding='latin-1').splitlines():
                w = line.strip()
                if re.fullmatch(r'[a-z]+', w):
                    words.add(w)
    return words


def bad_words():
    bad = set()
    for name in ['bad_words.txt', 'hand_bad_words.txt']:
        for line in (SRC / name).read_text(encoding='utf-8').splitlines():
            w = line.strip().lower()
            if re.fullmatch(r'[a-z]+', w):
                bad.add(w)
    # Everyday words the bad list also catches (SUCK, SNATCH, ESCORT...).
    bad -= set((SRC / 'not_bad_words.txt').read_text(encoding='utf-8').split())
    return bad


def game_words():
    """Every word the game names itself; these must always count."""
    words = set()
    lib = ROOT / 'lib'
    quoted = re.compile(r"'([A-Z]{2,})'")
    for rel in ['daily/daily_themes.dart', 'villagers/topic_words.dart', 'village/magic_word.dart',
                'online/family_online_models.dart']:
        text = (lib / rel).read_text(encoding='utf-8')
        if rel.endswith('magic_word.dart'):
            words |= {m.lower() for m in re.findall(r"_w\('([A-Z]+)'", text)}
        elif rel.endswith('family_online_models.dart'):
            pass  # family codes (BEAR 4821) are names for a family, not words to spell
        else:
            words |= {m.lower() for m in quoted.findall(text)}
    easy = (lib / 'daily' / 'daily_easy_words.dart').read_text(encoding='utf-8')
    words |= {m.lower() for m in re.findall(r"EasyWord\('([A-Z]+)'", easy)}
    for name in ['word_of_the_day.json', 'bridge_words.json']:
        for e in json.loads((ROOT / 'assets' / 'words' / name).read_text(encoding='utf-8')):
            words.add(e['word'].lower())
    return words


# Endings that turn a rude word into another rude word (FAGS, WHORES, SEXIER).
RUDE_ENDINGS = ['s', 'es', 'ed', 'd', 'ing', 'er', 'ers', 'y', 'gy', 'ged', 'ging', 'gers', 'ger',
                'ier', 'iest', 'ies', 'ty', 'ting', 'ted', 'ter', 'ters']


def is_rude(w, bad, not_bad):
    if w in bad:
        return True
    if w in not_bad:
        return False
    return any(w.endswith(e) and w[:-len(e)] in bad for e in RUDE_ENDINGS)


def main():
    scowl = scowl_words()
    bad = bad_words()
    not_bad = set((SRC / 'not_bad_words.txt').read_text(encoding='utf-8').split())
    must = game_words()
    old_path = ROOT / 'lib_assests' / 'words.txt'
    old = set(old_path.read_text(encoding='utf-8').split()) if old_path.exists() else set()

    keep = set()
    rare, rude, two = [], [], []
    for w in scowl:
        if is_rude(w, bad, not_bad):
            rude.append(w)
        elif len(w) == 1:
            continue
        elif len(w) == 2 and w not in TWO_LETTER:
            two.append(w)
        elif zipf_frequency(w, 'en') < MIN_ZIPF:
            rare.append(w)
        else:
            keep.add(w)
    rude_must = sorted(w for w in must if is_rude(w, bad, not_bad))
    if rude_must:
        print('Game words on the bad list (kept, check them):', rude_must)
    added = sorted(must - keep)
    keep |= must

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text('\n'.join(sorted(keep)) + '\n', encoding='utf-8', newline='\n')

    print(f'SCOWL size 50 words (a-z only): {len(scowl)}')
    print(f'  dropped as rare (Zipf < {MIN_ZIPF}): {len(rare)}')
    print(f'  dropped as rude: {len(rude)}')
    print(f'  dropped two-letter: {len(two)} {sorted(two)}')
    print(f'Game words added back: {len(added)} {added}')
    print(f'Written: {OUT.relative_to(ROOT)} with {len(keep)} words')
    if old:
        import random
        rnd = random.Random(23)
        gone = sorted(old - keep)
        new = sorted(keep - old)
        print(f'Old list: {len(old)}; no longer words: {len(gone)}; new words: {len(new)}')
        print('50 random words that are gone:', ' '.join(sorted(rnd.sample(gone, min(50, len(gone))))))
        print('50 random rare words dropped:', ' '.join(sorted(rnd.sample(sorted(rare), min(50, len(rare))))))
        print('New words not in the old list:', ' '.join(new[:60]))


if __name__ == '__main__':
    sys.exit(main())
