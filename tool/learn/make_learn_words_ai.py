"""spec-39: grows assets/words/learn_words.json with Claude Haiku 5.5.

Run from the repo root with YOUR OWN Anthropic API key set in YOUR terminal
(never pasted into a chat):

    pip install anthropic
    $env:ANTHROPIC_API_KEY = "..."          (PowerShell)
    python tool/learn/make_learn_words_ai.py            # every candidate still missing
    python tool/learn/make_learn_words_ai.py 10         # just 10 to look at first

Reads tool/learn/candidates.txt (word|level|theme). Keeps every word already in
learn_words.json (the hand-written ones are never touched), checks each new
entry, and writes the good ones. Skim the new entries before they ship: they
are machine-written. Add more candidate lines any time and run it again.
"""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'assets' / 'words' / 'learn_words.json'
CAND = Path(__file__).resolve().parent / 'candidates.txt'
WORDS = set((ROOT / 'assets' / 'words' / 'words.txt').read_text(encoding='utf-8').split())
MODEL = 'claude-haiku-5-5'

PROMPT = """Write one 'word to learn' card for a family word game (kids from 6 up, and grown-ups).
Word: {word} (difficulty {level} of 4, theme: {theme}).
Reply with ONLY a JSON object with these keys:
pos (noun/verb/adjective/adverb), meaning (one plain, kid-safe phrase that completes 'It means ...', lowercase start, no final period),
wrong (list of 2 believable but clearly wrong meanings in the same style and length),
hook (a short memory trick, one sentence), origin (one true, interesting sentence about where the word comes from; if unsure say it is from an older word and keep it vague, never invent),
cousin (one related real word, lowercase),
fits (a natural sentence using ____ in place of the word, so only {word} fits),
decoys (list of 2 sentences with ____ where {word} clearly does NOT make sense),
starter (the start of a sentence a child could finish using the word, ending without punctuation, like 'I whisper when'),
endings (list of 3 short endings for that starter, each ending with a period).
Everything must be safe, kind and simple. No brand names, no violence."""

def check(word, e):
    """None when the card is good, else the reason it is not."""
    if not isinstance(e.get('pos'), str): return 'pos'
    if not isinstance(e.get('meaning'), str): return 'meaning'
    if not (isinstance(e.get('wrong'), list) and len(e['wrong']) == 2): return 'wrong must be 2 items'
    if not (isinstance(e.get('decoys'), list) and len(e['decoys']) == 2): return 'decoys must be 2 items'
    if not (isinstance(e.get('endings'), list) and len(e['endings']) == 3): return 'endings must be 3 items'
    if '____' not in e.get('fits', ''): return 'fits has no ____'
    if not all('____' in d for d in e['decoys']): return 'a decoy has no ____'
    if e['meaning'] in e['wrong']: return 'a wrong meaning equals the right one'
    if word in ' '.join(e['wrong']).lower(): return 'a wrong meaning contains the word'
    if '____' in e.get('starter', ''): return 'starter has a blank'
    for k in ('hook', 'origin', 'cousin', 'starter'):
        if not (isinstance(e.get(k), str) and e[k]): return 'missing ' + k
    return None

def main():
    import anthropic
    limit = int(sys.argv[1]) if len(sys.argv) > 1 else 10**9
    have = json.loads(OUT.read_text(encoding='utf-8'))
    done = {w['word'] for w in have}
    todo = []
    for line in CAND.read_text(encoding='utf-8').splitlines():
        if not line.strip() or line.startswith('#'):
            continue
        w, lvl, theme = line.split('|')
        if w in done:
            continue
        if w not in WORDS:
            print('not in words.txt, skipped:', w)
            continue
        todo.append((w, int(lvl), theme))
    client = anthropic.Anthropic()
    added = 0
    for w, lvl, theme in todo[:limit]:
        try:
            msg = client.messages.create(model=MODEL, max_tokens=4000,
                messages=[{'role': 'user', 'content': PROMPT.format(word=w, level=lvl, theme=theme)}])
            text = ''.join(b.text for b in msg.content if getattr(b, 'type', '') == 'text')
            e = json.loads(text[text.index('{'):text.rindex('}') + 1])
        except Exception as ex:  # one bad word never stops the run
            print('failed:', w, ex)
            continue
        why = check(w, e)
        if why:
            print('rejected:', w, '-', why)
            continue
        e.update({'word': w, 'level': lvl, 'theme': theme})
        have.append({k: e[k] for k in ('word', 'pos', 'level', 'theme', 'meaning', 'wrong', 'hook', 'origin',
                                       'cousin', 'fits', 'decoys', 'starter', 'endings')})
        added += 1
        OUT.write_text(json.dumps(have, indent=1, ensure_ascii=False), encoding='utf-8')
    print('added', added, 'total', len(have))

if __name__ == '__main__':
    main()
