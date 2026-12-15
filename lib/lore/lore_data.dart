// spec-36: the story of Letterra, in short lines. Edit the words here.
//
// Regions are numbered by reach (see `reachOfBand`): 0 Shore, 1 Meadow,
// 2 Woods, 3 River, 4 Hills, 5 Mountains, 6 Cloud Cap, 7 Peak.

/// A Keeper's welcome, shown on the arrival card for a region.
class Keeper {
  final String region;
  final String name;
  final String line;
  const Keeper(this.region, this.name, this.line);
}

const kKeepers = <Keeper>[
  Keeper('Sunny Shore', 'Old Pebble', 'Every road begins with a short word. Welcome!'),
  Keeper('Meadow', 'Bess the Cowherd', 'The cows have been waiting for someone to name the barn.'),
  Keeper('Whisper Woods', 'Hollow Oak', 'The trees remember every word spoken under them.'),
  Keeper('Ribbon River', 'Ferrywoman Wren', 'Long words are bridges. Spell one and cross.'),
  Keeper('Ruin Hills', 'Mossback', 'The old ruins fell silent when the words left.'),
  Keeper('Echo Mountains', 'Echo', 'Your voice comes back to you here. Make it a good word.'),
  Keeper('Cloud Cap', 'Nimbus', 'Above the weather, the Lantern keeps watch.'),
  Keeper('North Peak', 'The Lantern', 'You carried the light all this way. Now light the panes.'),
];

/// The story in one breath, for the Lore Book's first page.
const kStoryIntro =
    'Letterra\'s Great Lantern burned on words. When the words scattered, it went dark '
    'and the Hush fell over the land. Mr. W is looking for people who can spell the '
    'light back, one region at a time.';

/// Why a block of letters becomes a house (the homes page and the Lore Book).
const kHomesLore =
    'When the Hush came, the villagers\' homes came apart, letter by letter. But letters '
    'remember. Set them close, side by side and row on row, and they lean together into walls again.';

/// Chapter number (1-based) and total for a region's arrival card.
int chapterOf(int reach) => reach + 1;
const kChapterCount = 8;

/// Coins and XP for reading a riddle stone.
const kLoreCoins = 10;
const kLoreXp = 20;

/// A riddle stone. Spell [answer] over its square to read [page].
class LoreTablet {
  final String id; // t0..t13
  final int reach; // region
  final String riddle;
  final String answer; // UPPER CASE
  final String page;
  const LoreTablet(this.id, this.reach, this.riddle, this.answer, this.page);
}

const kLoreTablets = <LoreTablet>[
  LoreTablet('t0', 0, 'I walk sideways and I have two big claws.', 'CRAB',
      'The first words were whispered to the crabs, who still tell them to the tide.'),
  LoreTablet('t1', 0, 'Hold me to your ear and you can hear the sea.', 'SHELL',
      'Mr. W keeps a shell that still hums the Lantern\'s song.'),
  LoreTablet('t2', 1, 'I say moo and I give you milk.', 'COW',
      'Bess says the cows were the first to notice the Hush: they stopped mooing at dawn.'),
  LoreTablet('t3', 1, 'I have petals, and the bees come to visit me.', 'FLOWER',
      'Flowers open for kind words. That is why the meadow is the loudest place in Letterra.'),
  LoreTablet('t4', 2, 'I have a trunk, but I am not an elephant.', 'TREE',
      'Every ring inside a tree is a word it heard. The old oaks know thousands.'),
  LoreTablet('t5', 2, 'A squirrel\'s snack that grows into an oak.', 'ACORN',
      'The first acorn was planted by the Lantern\'s keeper, one word at a time.'),
  LoreTablet('t6', 3, 'Smooth and small, I sit at the bottom of the water.', 'PEBBLE',
      'Skip a pebble and the ripples spell your name. Wren swears it is true.'),
  LoreTablet('t7', 3, 'I swim and play, I have whiskers, and I love to float on my back.', 'OTTER',
      'Otters were the Lantern\'s messengers, carrying words from shore to shore.'),
  LoreTablet('t8', 4, 'Old broken stones piled up where a wall once stood.', 'RUBBLE',
      'The ruins were a library. Each stone held one word, and the words are still in there.'),
  LoreTablet('t9', 4, 'I watch the sheep so they do not wander off.', 'SHEPHERD',
      'The shepherds were the first to see the Lantern go dark from the hilltops.'),
  LoreTablet('t10', 5, 'A great slide of snow tumbling down the mountain.', 'AVALANCHE',
      'The mountains shouted when the Hush fell. The avalanche is still echoing.'),
  LoreTablet('t11', 5, 'Someone who loves going to far places to see what is there.', 'EXPLORER',
      'Mr. W\'s master was an explorer too. She left a map of words and never came back for it.'),
  LoreTablet('t12', 6, 'I am fluffy and I float, and I never fall.', 'CLOUD',
      'Clouds are where unspoken words go to wait.'),
  LoreTablet('t13', 6, 'I paint the sky after the rain.', 'RAINBOW',
      'A rainbow is the Lantern\'s light, split into the colours of every word ever said.'),
];

LoreTablet? loreTabletById(String id) {
  for (final t in kLoreTablets) {
    if (t.id == id) return t;
  }
  return null;
}

List<LoreTablet> loreTabletsOf(int reach) => [for (final t in kLoreTablets) if (t.reach == reach) t];

/// Short notes from Mr. W, shown on Play once, when a milestone is first met.
class Postcard {
  final String id;
  final String text;
  const Postcard(this.id, this.text);
}

const kPostcards = <Postcard>[
  Postcard('first-region', 'You are further than I hoped on day one. The Hush is already thinner. - Mr. W'),
  Postcard('first-lore', 'A riddle stone! The old keepers hid those. There are more out there. - Mr. W'),
  Postcard('first-friend', 'A villager moved in? The Lantern would be proud. - Mr. W'),
  Postcard('first-complete', 'You built every building of a region. I have not seen that in years. - Mr. W'),
  Postcard('halfway', 'Halfway up Letterra. Wrap up warm, the Mountains are windy. - Mr. W'),
];
