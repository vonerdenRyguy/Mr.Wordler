"""spec-30: builds Picture Post's pictures and clue list.

Run from the repo root:
  python tool/fair/pick_pictures.py <path to a local clone of microsoft/fluentui-emoji>

Reads tool/fair/post_words.txt (the hand-written clue list), checks every word
against assets/words/words.txt and meanings.json, copies only the pictures a
word actually uses (256 px PNGs, the "3D" style) to assets/fair/pictures/,
and writes assets/fair/pictures.json and assets/fair/post_words.json.
The pictures are Microsoft Fluent Emoji (MIT); LICENSE.txt is copied beside them.

Hand meanings for words meanings.json lacks: tool/fair/post_meanings.txt. A line of post_words.txt:
  HARBOR: sailboat anchor ship          good pictures (2-4)
  CAT = cat : yarn fish mouse           '= cat' is the thing's own picture
                                        (for a word a Sprout can get: 3-5 letters)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
OUT = ROOT / 'assets' / 'fair'

# id: (Fluent folder, plain name read aloud by a screen reader)
PICTURES = {
    # animals
    'ant': ('Ant', 'ant'), 'bat': ('Bat', 'bat'), 'bee': ('Honeybee', 'bee'), 'bird': ('Bird', 'bird'),
    'butterfly': ('Butterfly', 'butterfly'), 'cat': ('Cat', 'cat'), 'chicken': ('Chicken', 'chicken'),
    'cow': ('Cow', 'cow'), 'crab': ('Crab', 'crab'), 'crocodile': ('Crocodile', 'crocodile'),
    'deer': ('Deer', 'deer'), 'dog': ('Dog', 'dog'), 'dolphin': ('Dolphin', 'dolphin'), 'dove': ('Dove', 'dove'),
    'duck': ('Duck', 'duck'), 'eagle': ('Eagle', 'eagle'), 'elephant': ('Elephant', 'elephant'),
    'fish': ('Fish', 'fish'), 'flamingo': ('Flamingo', 'flamingo'), 'fox': ('Fox', 'fox'), 'frog': ('Frog', 'frog'),
    'giraffe': ('Giraffe', 'giraffe'), 'goat': ('Goat', 'goat'), 'hedgehog': ('Hedgehog', 'hedgehog'),
    'horse': ('Horse', 'horse'), 'kangaroo': ('Kangaroo', 'kangaroo'), 'koala': ('Koala', 'koala'),
    'lion': ('Lion', 'lion'), 'lizard': ('Lizard', 'lizard'), 'mouse': ('Mouse', 'mouse'),
    'octopus': ('Octopus', 'octopus'), 'owl': ('Owl', 'owl'), 'panda': ('Panda', 'panda'),
    'parrot': ('Parrot', 'parrot'), 'peacock': ('Peacock', 'peacock'), 'penguin': ('Penguin', 'penguin'),
    'pig': ('Pig', 'pig'), 'rabbit': ('Rabbit', 'rabbit'), 'seal': ('Seal', 'seal'), 'shark': ('Shark', 'shark'),
    'sheep': ('Ewe', 'sheep'), 'snail': ('Snail', 'snail'), 'snake': ('Snake', 'snake'), 'spider': ('Spider', 'spider'),
    'swan': ('Swan', 'swan'), 'tiger': ('Tiger', 'tiger'), 'turtle': ('Turtle', 'turtle'), 'whale': ('Whale', 'whale'),
    'wolf': ('Wolf', 'wolf'), 'zebra': ('Zebra', 'zebra'), 'worm': ('Worm', 'worm'), 'camel': ('Camel', 'camel'),
    'squid': ('Squid', 'squid'), 'jellyfish': ('Jellyfish', 'jellyfish'), 'lobster': ('Lobster', 'lobster'),
    'shrimp': ('Shrimp', 'shrimp'), 'paw-prints': ('Paw prints', 'paw prints'), 'hamster': ('Hamster', 'hamster'),
    'turkey': ('Turkey', 'turkey'), 'beetle': ('Beetle', 'beetle'), 'ladybug': ('Lady beetle', 'ladybug'),
    # nature
    'tree': ('Deciduous tree', 'tree'), 'pine': ('Evergreen tree', 'pine tree'), 'palm': ('Palm tree', 'palm tree'),
    'cactus': ('Cactus', 'cactus'), 'tulip': ('Tulip', 'tulip'), 'rose': ('Rose', 'rose'),
    'sunflower': ('Sunflower', 'sunflower'), 'leaf': ('Fallen leaf', 'leaf'), 'mushroom': ('Mushroom', 'mushroom'),
    'mountain': ('Mountain', 'mountain'), 'snowy-mountain': ('Snow-capped mountain', 'snowy mountain'),
    'volcano': ('Volcano', 'volcano'), 'rainbow': ('Rainbow', 'rainbow'), 'cloud': ('Cloud', 'cloud'),
    'sun': ('Sun', 'sun'), 'star': ('Star', 'star'), 'snowflake': ('Snowflake', 'snowflake'),
    'fire': ('Fire', 'fire'), 'droplet': ('Droplet', 'droplet'), 'wave': ('Water wave', 'wave'),
    'island': ('Desert island', 'island'), 'beach': ('Beach with umbrella', 'beach'), 'seedling': ('Seedling', 'seedling'),
    'shell': ('Spiral shell', 'shell'), 'rock': ('Rock', 'rock'), 'feather': ('Feather', 'feather'),
    'nest': ('Nest with eggs', 'nest'), 'egg': ('Egg', 'egg'), 'tornado': ('Tornado', 'tornado'),
    # food
    'apple': ('Red apple', 'apple'), 'banana': ('Banana', 'banana'), 'grapes': ('Grapes', 'grapes'),
    'lemon': ('Lemon', 'lemon'), 'strawberry': ('Strawberry', 'strawberry'), 'watermelon': ('Watermelon', 'watermelon'),
    'cherries': ('Cherries', 'cherries'), 'carrot': ('Carrot', 'carrot'), 'tomato': ('Tomato', 'tomato'),
    'potato': ('Potato', 'potato'), 'bread': ('Bread', 'bread'), 'cheese': ('Cheese wedge', 'cheese'),
    'pizza': ('Pizza', 'pizza'), 'hamburger': ('Hamburger', 'hamburger'), 'cake': ('Birthday cake', 'cake'),
    'cupcake': ('Cupcake', 'cupcake'), 'ice-cream': ('Ice cream', 'ice cream'), 'doughnut': ('Doughnut', 'doughnut'),
    'popcorn': ('Popcorn', 'popcorn'), 'pie': ('Pie', 'pie'), 'honey': ('Honey pot', 'honey'),
    'teapot': ('Teapot', 'teapot'), 'milk': ('Glass of milk', 'glass of milk'), 'pineapple': ('Pineapple', 'pineapple'),
    'peach': ('Peach', 'peach'), 'broccoli': ('Broccoli', 'broccoli'), 'pancakes': ('Pancakes', 'pancakes'),
    'candy': ('Candy', 'candy'), 'lollipop': ('Lollipop', 'lollipop'), 'spoon': ('Spoon', 'spoon'),
    'fork-knife': ('Fork and knife', 'fork and knife'),
    # things
    'bell': ('Bell', 'bell'), 'book': ('Open book', 'book'), 'books': ('Books', 'books'), 'backpack': ('Backpack', 'backpack'),
    'balloon': ('Balloon', 'balloon'), 'basket': ('Basket', 'basket'), 'bed': ('Bed', 'bed'),
    'bicycle': ('Bicycle', 'bicycle'), 'bucket': ('Bucket', 'bucket'), 'camera': ('Camera', 'camera'),
    'candle': ('Candle', 'candle'), 'chair': ('Chair', 'chair'), 'coin': ('Coin', 'coin'), 'compass': ('Compass', 'compass'),
    'crown': ('Crown', 'crown'), 'door': ('Door', 'door'), 'drum': ('Drum', 'drum'),
    'flashlight': ('Flashlight', 'flashlight'), 'gift': ('Wrapped gift', 'gift'), 'glasses': ('Glasses', 'glasses'),
    'globe': ('Globe showing americas', 'globe'), 'guitar': ('Guitar', 'guitar'), 'hammer': ('Hammer', 'hammer'),
    'hat': ('Top hat', 'hat'), 'house': ('House', 'house'), 'key': ('Key', 'key'), 'kite': ('Kite', 'kite'),
    'ladder': ('Ladder', 'ladder'), 'light-bulb': ('Light bulb', 'light bulb'), 'magnet': ('Magnet', 'magnet'),
    'map': ('World map', 'map'), 'microscope': ('Microscope', 'microscope'), 'mirror': ('Mirror', 'mirror'),
    'newspaper': ('Newspaper', 'newspaper'), 'paintbrush': ('Paintbrush', 'paintbrush'), 'pencil': ('Pencil', 'pencil'),
    'ring': ('Ring', 'ring'), 'saw': ('Carpentry saw', 'saw'), 'scissors': ('Scissors', 'scissors'),
    'shoe': ('Running shoe', 'shoe'), 'socks': ('Socks', 'socks'), 'telescope': ('Telescope', 'telescope'),
    'tent': ('Tent', 'tent'), 'toolbox': ('Toolbox', 'toolbox'), 'trophy': ('Trophy', 'trophy'),
    'trumpet': ('Trumpet', 'trumpet'), 'umbrella': ('Umbrella', 'umbrella'), 'violin': ('Violin', 'violin'),
    'wheel': ('Wheel', 'wheel'), 'window': ('Window', 'window'), 'wrench': ('Wrench', 'wrench'), 'yarn': ('Yarn', 'yarn'),
    'anchor': ('Anchor', 'anchor'), 'crayon': ('Crayon', 'crayon'), 'jar': ('Jar', 'jar'), 'scarf': ('Scarf', 'scarf'),
    'gem': ('Gem stone', 'gem'), 'brick': ('Brick', 'brick'), 'broom': ('Broom', 'broom'),
    'calendar': ('Calendar', 'calendar'), 'envelope': ('Envelope', 'envelope'), 'laptop': ('Laptop', 'laptop'),
    'television': ('Television', 'television'), 'phone': ('Mobile phone', 'phone'), 'piano': ('Musical keyboard', 'piano'),
    'ticket': ('Ticket', 'ticket'), 'puzzle': ('Puzzle piece', 'puzzle piece'), 'dice': ('Game die', 'dice'),
    'soccer-ball': ('Soccer ball', 'soccer ball'), 'baseball': ('Baseball', 'baseball'),
    'basketball': ('Basketball', 'basketball'),
    # places and getting about
    'airplane': ('Airplane', 'airplane'), 'ambulance': ('Ambulance', 'ambulance'), 'bus': ('Bus', 'bus'),
    'car': ('Automobile', 'car'), 'fire-engine': ('Fire engine', 'fire engine'), 'helicopter': ('Helicopter', 'helicopter'),
    'rocket': ('Rocket', 'rocket'), 'sailboat': ('Sailboat', 'sailboat'), 'ship': ('Passenger ship', 'ship'),
    'canoe': ('Canoe', 'canoe'), 'motorboat': ('Motor boat', 'motorboat'), 'train': ('Train', 'train'),
    'tractor': ('Tractor', 'tractor'), 'truck': ('Pickup truck', 'truck'), 'taxi': ('Taxi', 'taxi'),
    'castle': ('Castle', 'castle'), 'church': ('Church', 'church'), 'school': ('School', 'school'),
    'hospital': ('Hospital', 'hospital'), 'bank': ('Bank', 'bank'), 'ferris-wheel': ('Ferris wheel', 'ferris wheel'),
    'circus-tent': ('Circus tent', 'circus tent'), 'fountain': ('Fountain', 'fountain'),
    'bridge': ('Bridge at night', 'bridge'), 'camping': ('Camping', 'camping'), 'stadium': ('Stadium', 'stadium'),
    'hut': ('Hut', 'hut'), 'railway-track': ('Railway track', 'railway track'), 'fuel': ('Fuel pump', 'fuel pump'),
    'road': ('Motorway', 'road'),
}


def parse(path):
    entries = []
    for n, raw in enumerate(path.read_text(encoding='utf-8').splitlines(), 1):
        line = raw.split('#')[0].strip()
        if not line:
            continue
        head, _, good = line.partition(':')
        word, _, own = head.partition('=')
        entries.append({
            'word': word.strip().upper(),
            'own': own.strip() or None,
            'good': good.split(),
            'line': n,
        })
    return entries


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    clone = Path(sys.argv[1])
    words = set(w.strip().lower() for w in (ROOT / 'assets' / 'words' / 'words.txt').read_text().splitlines() if w.strip())
    meanings = json.loads((ROOT / 'assets' / 'words' / 'meanings.json').read_text(encoding='utf-8'))
    hand = {}
    for raw in (HERE / 'post_meanings.txt').read_text(encoding='utf-8').splitlines():
        line = raw.strip()
        if line and not line.startswith('#'):
            k, _, v = line.partition(':')
            hand[k.strip().upper()] = v.strip()
    kept, dropped = [], []
    for e in parse(HERE / 'post_words.txt'):
        why = None
        w = e['word']
        if not (3 <= len(w) <= 7):
            why = 'length'
        elif w.lower() not in words:
            why = 'not in words.txt'
        elif w not in hand and w.lower() not in meanings:
            why = 'no meaning'
        elif not (2 <= len(e['good']) <= 4):
            why = 'needs 2-4 good pictures'
        elif any(p not in PICTURES for p in e['good'] + ([e['own']] if e['own'] else [])):
            why = 'unknown picture ' + ','.join(p for p in e['good'] + ([e['own']] if e['own'] else []) if p not in PICTURES)
        elif e['own'] and not (3 <= len(w) <= 5):
            why = 'own picture only for 3-5 letter words'
        elif e['own'] in e['good'] or len(set(e['good'])) != len(e['good']):
            why = 'repeated picture'
        if why:
            dropped.append((e['line'], w, why))
        else:
            kept.append(e)
    if dropped:
        print('DROPPED:')
        for d in dropped:
            print('  line %d %s: %s' % d)
    seen = set()
    for e in kept:
        if e['word'] in seen:
            sys.exit('duplicate word ' + e['word'])
        seen.add(e['word'])
    used = sorted({p for e in kept for p in e['good'] + ([e['own']] if e['own'] else [])})
    pdir = OUT / 'pictures'
    pdir.mkdir(parents=True, exist_ok=True)
    for old in pdir.glob('*.png'):
        old.unlink()
    pictures = []
    for pid in used:
        folder, name = PICTURES[pid]
        src = next((clone / 'assets' / folder / '3D').glob('*.png'))
        shutil.copyfile(src, pdir / (pid + '.png'))
        pictures.append({'id': pid, 'name': name, 'source': 'Microsoft Fluent Emoji 3D: ' + folder})
    shutil.copyfile(clone / 'LICENSE', pdir / 'LICENSE.txt')
    (OUT / 'pictures.json').write_text(json.dumps(pictures, indent=1) + '\n', encoding='utf-8')
    (OUT / 'post_words.json').write_text(
        json.dumps([{'word': e['word'], 'meaning': hand.get(e['word']) or meanings[e['word'].lower()],
                     'good': e['good'], **({'own': e['own']} if e['own'] else {})} for e in kept],
                   indent=0) + '\n', encoding='utf-8')
    print('%d words, %d pictures (of %d known); %d dropped' % (len(kept), len(used), len(PICTURES), len(dropped)))


if __name__ == '__main__':
    main()
