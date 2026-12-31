import 'dart:math' as math;
import 'dart:ui';

// How your character looks (2026-12-26): a skin, hair, a face, clothes, a hat
// and glasses, picked in the maker (screens/person_maker.dart) and drawn from
// the parts of tool/people_art. Saved and shared as one short line of text.

/// A colour from its shadow to its light: parts are drawn in grey, and every
/// grey becomes a colour between the two.
typedef Shade = ({Color dark, Color light, String name});

const kSkinShades = <Shade>[
  (dark: Color(0xFFD9907A), light: Color(0xFFFFE3D0), name: 'Skin 1'),
  (dark: Color(0xFFC97A5C), light: Color(0xFFFCD2B0), name: 'Skin 2'),
  (dark: Color(0xFFB0643F), light: Color(0xFFEFB98A), name: 'Skin 3'),
  (dark: Color(0xFF8A4A2C), light: Color(0xFFCF925F), name: 'Skin 4'),
  (dark: Color(0xFF6A3420), light: Color(0xFFA86C43), name: 'Skin 5'),
  (dark: Color(0xFF40201A), light: Color(0xFF7A4A33), name: 'Skin 6'),
];

const kHairShades = <Shade>[
  (dark: Color(0xFF120D14), light: Color(0xFF4A4048), name: 'Black'),
  (dark: Color(0xFF2A1512), light: Color(0xFF6E4634), name: 'Dark brown'),
  (dark: Color(0xFF4A2415), light: Color(0xFFA56A3E), name: 'Brown'),
  (dark: Color(0xFF7A2F14), light: Color(0xFFD6713A), name: 'Red'),
  (dark: Color(0xFFA86A22), light: Color(0xFFFFD98A), name: 'Blond'),
  (dark: Color(0xFF6D6878), light: Color(0xFFD9D6DC), name: 'Grey'),
  (dark: Color(0xFFA7A0B4), light: Color(0xFFFFFFFF), name: 'White'),
  (dark: Color(0xFFB03A6C), light: Color(0xFFFF9CC0), name: 'Pink'),
  (dark: Color(0xFF23508F), light: Color(0xFF6FB8F0), name: 'Blue'),
  (dark: Color(0xFF51328C), light: Color(0xFFB08AF0), name: 'Purple'),
];

const kClothShades = <Shade>[
  (dark: Color(0xFFB52A35), light: Color(0xFFFF7A6B), name: 'Red'),
  (dark: Color(0xFFC96A10), light: Color(0xFFFFB84D), name: 'Orange'),
  (dark: Color(0xFFCF9512), light: Color(0xFFFFE06A), name: 'Yellow'),
  (dark: Color(0xFF2F7A3C), light: Color(0xFF8BD66A), name: 'Green'),
  (dark: Color(0xFF157A80), light: Color(0xFF62D6CC), name: 'Teal'),
  (dark: Color(0xFF23559F), light: Color(0xFF74B8F5), name: 'Blue'),
  (dark: Color(0xFF5A3A9C), light: Color(0xFFB796F2), name: 'Purple'),
  (dark: Color(0xFFB83C78), light: Color(0xFFFF9EC6), name: 'Pink'),
  (dark: Color(0xFF4A4450), light: Color(0xFFA9A3B3), name: 'Grey'),
  (dark: Color(0xFFA99A86), light: Color(0xFFFFFAF0), name: 'White'),
];

const kEyeShades = <Shade>[
  (dark: Color(0xFF2A130C), light: Color(0xFF8A5230), name: 'Brown eyes'),
  (dark: Color(0xFF4A2C08), light: Color(0xFFC98A3A), name: 'Hazel eyes'),
  (dark: Color(0xFF1C4A22), light: Color(0xFF6FC06A), name: 'Green eyes'),
  (dark: Color(0xFF123F7A), light: Color(0xFF62B6F2), name: 'Blue eyes'),
  (dark: Color(0xFF3A4452), light: Color(0xFFA9BCCB), name: 'Grey eyes'),
  (dark: Color(0xFF3C2270), light: Color(0xFFA984EE), name: 'Violet eyes'),
];

/// Every choice, by the name its pictures have, with what it is called.
const kShortHair = {
  'short': 'Short', 'buzz': 'Buzz cut', 'fade': 'Fade', 'parted': 'Side parting', 'quiff': 'Quiff', 'spiky': 'Spiky', //
  'mohawk': 'Mohawk', 'curly': 'Curly', 'afro': 'Afro', 'pixie': 'Pixie cut', 'sides': 'At the sides', 'bald': 'No hair',
};
const kLongHair = {
  'long': 'Long', 'wavy': 'Wavy', 'curlylong': 'Long curls', 'bob': 'Bob', 'bangs': 'Long with bangs', //
  'curls': 'Big curls', 'locs': 'Locs', 'halfup': 'Half up',
};
const kUpHair = {
  'ponytail': 'Ponytail', 'sidebraid': 'Side braid', 'braids': 'Braids', 'pigtails': 'Pigtails', 'puffs': 'Puffs', //
  'buns': 'Two buns', 'bun': 'Bun', 'updo': 'Hair up',
};
const kHairStyles = {...kShortHair, ...kLongHair, ...kUpHair};
const kFaces = {
  'smile': 'Smile', 'grin': 'Big grin', 'happy': 'Laughing', 'kind': 'Kind', 'gap': 'Gap in the teeth', 'cheeky': 'Cheeky', //
  'wink': 'Wink', 'wow': 'Wow', 'calm': 'Calm', 'shy': 'Shy', 'freckles': 'Freckles', 'lips': 'Lipstick', 'lashes': 'Lashes',
};
const kBeards = {'none': 'No beard', 'moustache': 'Moustache', 'goatee': 'Goatee', 'beard': 'Beard'};
const kClothes = {
  'tile': 'Letter shirt', 'hoodie': 'Hoodie', 'stripes': 'Stripes', 'overalls': 'Overalls', 'dress': 'Dress', //
  'skirt': 'Skirt', 'shirt': 'Shirt', 'cardigan': 'Cardigan', 'sport': 'Sports top', 'jacket': 'Explorer jacket',
  'raincoat': 'Raincoat', 'captain': 'Captain',
};
const kHats = {
  'none': 'No hat', 'cap': 'Letter cap', 'beanie': 'Woolly hat', 'straw': 'Straw hat', 'explorer': 'Explorer hat', //
  'wizard': 'Wizard hat', 'crown': 'Crown', 'party': 'Party hat', 'flowers': 'Flowers', 'bow': 'Bow',
  'headphones': 'Headphones', 'scarf': 'Headscarf',
};
const kGlasses = {'none': 'No glasses', 'round': 'Round', 'square': 'Square', 'sun': 'Sunglasses', 'star': 'Stars'};

/// What Mr. W's Shop sells (shop_items.dart), by the same kind of names.
const kShopClothes = {
  'pajamas': 'Pajamas', 'bee': 'Bee costume', 'ballet': 'Ballet dress', 'dino': 'Dinosaur suit', 'hero': 'Superhero', //
  'knight': "Knight's armor", 'space': 'Space suit', 'royal': 'Royal robe', 'penguin': 'Penguin suit', 'wizard': 'Wizard robe',
};
const kShopHats = {
  'cat': 'Cat ears', 'bunny': 'Bunny ears', 'chef': "Chef's hat", 'frog': 'Frog hat', 'mushroom': 'Mushroom hat', //
  'pirate': 'Pirate hat', 'unicorn': 'Unicorn horn', 'space': 'Space helmet', 'duck': 'Duck hat', //
  'propeller': 'Propeller cap', 'viking': 'Viking helmet',
};
const kShopGlasses = {'heart': 'Hearts', 'swim': 'Swim goggles'};

/// Hats that sit in the hair: all of it shows.
const kOpenHats = {'none', 'crown', 'party', 'flowers', 'bow', 'headphones', 'bunny', 'cat', 'unicorn', 'space'};

/// Boys and men, or girls and women. It draws a girl's eyelashes and puts what
/// is picked most first; every hair, face and outfit is there for everyone.
enum PersonKind {
  boy('b', 'Boys & men'),
  girl('g', 'Girls & women');

  const PersonKind(this.code, this.label);
  final String code, label;

  /// Ready-made people of this kind: a place to start from.
  List<PersonLook> get people => [for (final c in _ready[this]!) PersonLook.parse(c)!];
}

const _ready = {
  PersonKind.boy: [
    '1,short,2,smile,none,tile,5,none,0,none,b,0',
    '4,fade,0,grin,none,hoodie,3,none,0,none,b,0',
    '0,quiff,3,cheeky,none,sport,0,none,0,none,b,2',
    '2,parted,1,smile,none,stripes,4,none,0,round,b,0',
    '3,curly,1,gap,none,overalls,5,none,0,none,b,1',
    '5,locs,0,kind,none,shirt,2,none,0,none,b,0',
    '1,spiky,4,happy,none,raincoat,2,none,0,none,b,3',
    '4,afro,0,happy,none,stripes,1,none,0,none,b,0',
    '3,short,0,kind,beard,jacket,3,none,0,none,b,0',
    '1,buzz,2,smile,goatee,cardigan,5,none,0,none,b,3',
    '0,sides,5,happy,moustache,cardigan,4,none,0,round,b,4',
    '5,bald,6,kind,beard,shirt,9,none,0,square,b,0',
  ],
  PersonKind.girl: [
    '1,long,2,smile,none,dress,7,none,0,none,g,0',
    '4,puffs,0,grin,none,overalls,2,none,0,none,g,0',
    '0,pigtails,4,gap,none,stripes,0,bow,0,none,g,3',
    '2,bangs,0,shy,none,skirt,6,none,0,none,g,0',
    '3,curlylong,1,happy,none,tile,4,none,0,none,g,1',
    '5,braids,0,cheeky,none,hoodie,1,none,0,none,g,0',
    '0,ponytail,3,freckles,none,sport,3,none,0,none,g,2',
    '2,bob,1,kind,none,raincoat,2,none,0,round,g,0',
    '4,curls,1,lips,none,cardigan,7,none,0,none,g,0',
    '3,long,0,smile,none,shirt,5,scarf,4,none,g,0',
    '1,bun,5,happy,none,cardigan,6,none,0,round,g,3',
    '5,pixie,6,kind,none,dress,4,none,0,square,g,0',
  ],
};

class PersonLook {
  const PersonLook({
    this.skin = 1,
    this.hair = 'short',
    this.hairColor = 2,
    this.face = 'smile',
    this.beard = 'none',
    this.clothes = 'tile',
    this.clothesColor = 5,
    this.hat = 'none',
    this.hatColor = 0,
    this.glasses = 'none',
    this.kind = PersonKind.boy,
    this.eyes = 0,
  });

  final int skin, hairColor, clothesColor, hatColor, eyes;
  final PersonKind kind;
  final String hair, face, beard, clothes, hat, glasses;

  PersonLook copyWith({
    int? skin,
    String? hair,
    int? hairColor,
    String? face,
    String? beard,
    String? clothes,
    int? clothesColor,
    String? hat,
    int? hatColor,
    String? glasses,
    PersonKind? kind,
    int? eyes,
  }) =>
      PersonLook(
        skin: skin ?? this.skin,
        hair: hair ?? this.hair,
        hairColor: hairColor ?? this.hairColor,
        face: face ?? this.face,
        beard: beard ?? this.beard,
        clothes: clothes ?? this.clothes,
        clothesColor: clothesColor ?? this.clothesColor,
        hat: hat ?? this.hat,
        hatColor: hatColor ?? this.hatColor,
        glasses: glasses ?? this.glasses,
        kind: kind ?? this.kind,
        eyes: eyes ?? this.eyes,
      );

  /// One short line: `1,short,2,smile,none,tile,5,none,0,none,b,0`. An older
  /// game reads the first ten and leaves the rest.
  String get code => '$skin,$hair,$hairColor,$face,$beard,$clothes,$clothesColor,$hat,$hatColor,$glasses,${kind.code},$eyes';

  /// Reads [code]; null when it isn't one. A part this version of the game
  /// doesn't have yet becomes the plain one.
  static PersonLook? parse(String? code) {
    final f = code?.split(',') ?? const [];
    if (f.length < 10) return null;
    int n(int i, List<Shade> of) => (int.tryParse(f[i]) ?? 0).clamp(0, of.length - 1);
    String s(int i, Map<String, String> of) => of.containsKey(f[i]) ? f[i] : of.keys.first;
    return PersonLook(
      skin: n(0, kSkinShades),
      hair: s(1, kHairStyles),
      hairColor: n(2, kHairShades),
      face: s(3, kFaces),
      beard: s(4, kBeards),
      clothes: s(5, const {...kClothes, ...kShopClothes}),
      clothesColor: n(6, kClothShades),
      hat: s(7, const {...kHats, ...kShopHats}),
      hatColor: n(8, kClothShades),
      glasses: s(9, const {...kGlasses, ...kShopGlasses}),
      // (Looks from before 2026-12-27 have neither.)
      kind: f.length > 10 && f[10] == 'g' ? PersonKind.girl : PersonKind.boy,
      eyes: f.length > 11 ? n(11, kEyeShades) : 0,
    );
  }

  /// Someone who hasn't made their character yet: a plain starter with their
  /// letter on cap and shirt, the same for the same name on every phone. It
  /// never guesses someone's skin or hair from their name.
  factory PersonLook.of(String name, int colorIndex) {
    const cloth = [2, 5, 0, 3, 6, 9];
    const faces = ['smile', 'grin', 'freckles', 'happy'];
    final h = name.trim().toLowerCase().codeUnits.fold(11, (a, b) => (a * 33 + b) & 0x3fffffff);
    return PersonLook(
      skin: 2,
      face: faces[h % faces.length],
      clothesColor: cloth[colorIndex % cloth.length],
      hat: 'cap',
      hatColor: h ~/ 7 % 8,
    );
  }

  /// Anything goes, but mostly things that look good together.
  factory PersonLook.surprise(math.Random random, {PersonKind? kind}) {
    final girl = (kind ??= random.nextBool() ? PersonKind.girl : PersonKind.boy) == PersonKind.girl;
    T one<T>(Iterable<T> of) => of.elementAt(random.nextInt(of.length));
    final wild = random.nextInt(5) == 0;
    final clothes = random.nextInt(kClothShades.length);
    return PersonLook(
      skin: random.nextInt(kSkinShades.length),
      hair: one(random.nextInt(4) == 0 ? kHairStyles.keys : (girl ? {...kLongHair, ...kUpHair} : kShortHair).keys),
      hairColor: random.nextInt(wild ? kHairShades.length : 7),
      face: one(kFaces.keys),
      beard: !girl && random.nextInt(4) == 0 ? one(kBeards.keys) : 'none',
      clothes: one(kClothes.keys.where((c) => girl || (c != 'dress' && c != 'skirt'))),
      clothesColor: clothes,
      hat: random.nextInt(5) < 2 ? 'none' : one(kHats.keys),
      hatColor: random.nextBool() ? clothes : random.nextInt(kClothShades.length),
      glasses: random.nextInt(3) == 0 ? one(kGlasses.keys) : 'none',
      kind: kind,
      eyes: random.nextInt(wild ? kEyeShades.length : 5),
    );
  }

  @override
  bool operator ==(Object other) => other is PersonLook && other.code == code;

  @override
  int get hashCode => code.hashCode;
}
