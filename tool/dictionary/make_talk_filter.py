"""The words Family talk and Who said it? won't send (assets/words/talk_filter.txt):
the same bad words the game's word list leaves out, and the phrases on the list."""
from make_words import ROOT, SRC, bad_words

bad = bad_words()
for name in ['bad_words.txt', 'hand_bad_words.txt']:
    for line in (SRC / name).read_text(encoding='utf-8').splitlines():
        p = ' '.join(line.strip().lower().split())
        # Phrases of plain words (those with a digit or a sign are the same words again).
        if ' ' in p and all(w.isalpha() and w.isascii() for w in p.split()):
            bad.add(p)
# (Everyday things to say, though not words of the game.)
TALK_FINE = {'cumin', 'shrimping', 'snowballing', 'skeet', 'undressing'}
bad -= TALK_FINE
fine = TALK_FINE | set((SRC / 'not_bad_words.txt').read_text(encoding='utf-8').split())
out = sorted(bad) + ['-' + w for w in sorted(fine)]
(ROOT / 'assets/words/talk_filter.txt').write_text('\n'.join(out) + '\n', encoding='utf-8', newline='\n')
print(len(bad), 'bad,', len(fine), 'fine')
