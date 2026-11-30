"""spec-23: writes assets/words/meanings.json, one plain meaning per word.

Run from the repo root, with your own Anthropic API key set in YOUR terminal
(never pasted into a chat):

    pip install anthropic wordfreq
    $env:ANTHROPIC_API_KEY = "..."            (PowerShell)

    python tool/dictionary/make_meanings.py sample      # 100 words, to look at first
    python tool/dictionary/make_meanings.py submit      # every word still missing
    python tool/dictionary/make_meanings.py collect     # when the batch is done
    python tool/dictionary/make_meanings.py status

`submit` sends one Message Batch (half price, usually done within an hour).
`collect` checks every meaning, keeps the good ones in meanings.json and
lists the rest; running `submit` again asks only for the words still missing,
so it can stop and pick up where it left off. Claude Haiku 5.5 writes them.
"""
import json
import random
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
WORDS = ROOT / 'assets' / 'words' / 'words.txt'
OUT = ROOT / 'assets' / 'words' / 'meanings.json'
STATE = HERE / 'meanings_state.json'
SAMPLE = HERE / 'meanings_sample.txt'

MODEL = 'claude-haiku-5-5'
PER_REQUEST = 150
MAX_CHARS = 110

SYSTEM = """You write the word meanings for a gentle word game played by families, \
including children as young as 6. For each word you are given, write ONE short \
meaning that a 7-year-old can understand.

Rules:
- One sentence, at most 15 words. No word lists, no examples, no quotes.
- Give the most common everyday meaning first (ROCK: "A hard piece of stone.").
- Never use the word itself, or a form of it, in its meaning.
- A plural or a verb form points to its base word: CATS: "More than one cat." \
RAN: "Moved fast on your feet; the past of run." RUNNING: "Moving fast on your \
feet." TALLER: "More tall than something else."
- If two meanings are both everyday, give both in the one sentence when they \
fit (TRAINERS: "Sports shoes, or people who teach a sport or skill.").
- Kind and safe for children: for a word with a rude or grown-up sense, give \
only a gentle sense, and leave out illnesses, death and the body when a \
gentle sense exists (AIDS: "Helps someone."). Never mention violence in \
detail, drugs, or anything sexual.
- Use American spelling in the meaning (color, honor, traveling), even when \
the word itself is spelled the British way.
- Start with a capital letter and end with a full stop.
Return every word you are given, spelled exactly as given."""

SCHEMA = {
    'type': 'object',
    'properties': {
        'meanings': {
            'type': 'array',
            'items': {
                'type': 'object',
                'properties': {'word': {'type': 'string'}, 'meaning': {'type': 'string'}},
                'required': ['word', 'meaning'],
                'additionalProperties': False,
            },
        }
    },
    'required': ['meanings'],
    'additionalProperties': False,
}


def all_words():
    return [w for w in WORDS.read_text(encoding='utf-8').split() if w]


def hand_written():
    """Words the app already has a hand-written meaning for (they win)."""
    out = set()
    for name in ['word_of_the_day.json', 'bridge_words.json']:
        for e in json.loads((ROOT / 'assets' / 'words' / name).read_text(encoding='utf-8')):
            out.add(e['word'].lower())
    easy = (ROOT / 'lib' / 'daily' / 'daily_easy_words.dart').read_text(encoding='utf-8')
    out |= {m.lower() for m in re.findall(r"EasyWord\('([A-Z]+)'", easy)}
    return out


def bad_words():
    src = HERE / 'sources'
    bad = set()
    for name in ['bad_words.txt', 'hand_bad_words.txt']:
        bad |= {l.strip().lower() for l in (src / name).read_text(encoding='utf-8').splitlines() if l.strip()}
    bad -= set((src / 'not_bad_words.txt').read_text(encoding='utf-8').split())
    return bad


def load_meanings():
    return json.loads(OUT.read_text(encoding='utf-8')) if OUT.exists() else {}


def save_meanings(m):
    OUT.write_text(json.dumps(dict(sorted(m.items())), ensure_ascii=False, indent=0) + '\n', encoding='utf-8')


def problem(word, meaning, bad):
    """Why [meaning] can't be kept for [word], or None."""
    m = (meaning or '').strip()
    if not m:
        return 'empty'
    if len(m) > MAX_CHARS:
        return 'too long'
    if '\n' in m:
        return 'more than one line'
    if not (m[0].isupper() and m.endswith('.')):
        return 'not a sentence'
    tokens = re.findall(r"[a-z]+", m.lower())
    if word in tokens:
        return 'uses the word'
    if any(t in bad for t in tokens):
        return 'rude word'
    return None


def request_for(words):
    return {
        'model': MODEL,
        'max_tokens': 16000,
        'output_config': {'effort': 'low', 'format': {'type': 'json_schema', 'schema': SCHEMA}},
        'system': SYSTEM,
        'messages': [{'role': 'user', 'content': 'Words:\n' + '\n'.join(w.upper() for w in words)}],
    }


def parse(message, asked):
    """{word: meaning} from one reply, only for words that were asked."""
    if message.stop_reason not in ('end_turn', 'stop_sequence'):
        return {}
    text = next((b.text for b in message.content if b.type == 'text'), '')
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return {}
    asked = set(asked)
    out = {}
    for e in data.get('meanings', []):
        w = str(e.get('word', '')).strip().lower()
        if w in asked:
            out[w] = str(e.get('meaning', '')).strip()
    return out


def keep(found, meanings, bad):
    kept, rejected = 0, []
    for w, m in found.items():
        why = problem(w, m, bad)
        if why:
            rejected.append((w, why, m))
        else:
            meanings[w] = m
            kept += 1
    return kept, rejected


def missing(meanings):
    skip = hand_written()
    return [w for w in all_words() if w not in meanings and w not in skip]


def cmd_sample(n=100):
    import anthropic
    client = anthropic.Anthropic()
    rnd = random.Random(23)
    words = sorted(rnd.sample(all_words(), n))
    bad = bad_words()
    found = {}
    for i in range(0, len(words), 50):
        chunk = words[i:i + 50]
        found |= parse(client.messages.create(**request_for(chunk)), chunk)
    lines = []
    for w in words:
        m = found.get(w)
        why = problem(w, m, bad) if m else 'no meaning returned'
        lines.append(f"{w.upper():<16} {m or ''}" + (f'   <-- {why}' if why else ''))
    SAMPLE.write_text('\n'.join(lines) + '\n', encoding='utf-8')
    print('\n'.join(lines))
    print(f'\nWritten to {SAMPLE.relative_to(ROOT)}')


def cmd_submit():
    import anthropic
    from anthropic.types.message_create_params import MessageCreateParamsNonStreaming
    from anthropic.types.messages.batch_create_params import Request
    state = json.loads(STATE.read_text()) if STATE.exists() else {}
    if state.get('batch') and not state.get('collected'):
        print(f"Batch {state['batch']} was sent and isn't collected yet: run `collect` first.")
        return 1
    todo = missing(load_meanings())
    if not todo:
        print('Every word has a meaning.')
        return 0
    chunks = [todo[i:i + PER_REQUEST] for i in range(0, len(todo), PER_REQUEST)]
    client = anthropic.Anthropic()
    batch = client.messages.batches.create(requests=[
        Request(custom_id=f'c{i}', params=MessageCreateParamsNonStreaming(**request_for(c)))
        for i, c in enumerate(chunks)
    ])
    STATE.write_text(json.dumps({'batch': batch.id, 'chunks': chunks, 'collected': False}))
    print(f'Sent {len(todo)} words in {len(chunks)} requests: batch {batch.id}.')
    print('Run `collect` in about an hour (it waits if the batch is not done).')
    return 0


def cmd_collect():
    import anthropic
    state = json.loads(STATE.read_text()) if STATE.exists() else {}
    if not state.get('batch') or state.get('collected'):
        print('Nothing to collect: run `submit` first.')
        return 1
    client = anthropic.Anthropic()
    while True:
        b = client.messages.batches.retrieve(state['batch'])
        if b.processing_status == 'ended':
            break
        c = b.request_counts
        print(f'Still working: {c.processing} requests left, {c.succeeded} done. Checking again in a minute.')
        time.sleep(60)
    meanings = load_meanings()
    bad = bad_words()
    kept, rejected, failed = 0, [], 0
    for r in client.messages.batches.results(state['batch']):
        asked = state['chunks'][int(r.custom_id[1:])]
        if r.result.type != 'succeeded':
            failed += 1
            continue
        k, rej = keep(parse(r.result.message, asked), meanings, bad)
        kept += k
        rejected += rej
    save_meanings(meanings)
    state['collected'] = True
    STATE.write_text(json.dumps(state))
    (HERE / 'meanings_rejected.txt').write_text(
        '\n'.join(f'{w.upper():<16} {why:<20} {m}' for w, why, m in sorted(rejected)) + '\n', encoding='utf-8')
    left = len(missing(meanings))
    print(f'Kept {kept} meanings ({len(meanings)} in all); {len(rejected)} failed the checks; '
          f'{failed} requests failed. Words still without a meaning: {left}.')
    if left:
        print('Run `submit` again to ask for just those (a second try usually fixes most).')
    return 0


def cmd_status():
    meanings = load_meanings()
    total = len(all_words())
    print(f'{len(meanings)} meanings of {total} words; {len(missing(meanings))} still missing '
          f'({len(hand_written())} have hand-written ones).')
    if STATE.exists():
        s = json.loads(STATE.read_text())
        print(f"Last batch {s.get('batch')}: {'collected' if s.get('collected') else 'not collected yet'}.")


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'status'
    fn = {'sample': cmd_sample, 'submit': cmd_submit, 'collect': cmd_collect, 'status': cmd_status}.get(cmd)
    if fn is None:
        print(__doc__)
        sys.exit(1)
    sys.exit(fn() or 0)
