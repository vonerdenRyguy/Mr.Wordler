import 'dart:math' as math;

/// What villagers say about town (2026-12-21, canvas row VS "chatter").
///
/// Every villager is born with a way of talking ([Trait]) and a favourite
/// place ([hobbyOf]), both picked from their id so they never change. When you
/// look at your town, now and then one of them says one short line about what
/// they are doing right then: the building they are at, the time of day, their
/// wish, a friend. Only one line shows at a time and none twice in a visit
/// (see `TownLife`), so it never gets chatty. Written by us as templates; the
/// app never makes text up.

/// How a villager talks.
enum Trait { cheerful, shy, curious, dreamy, cheeky, brave }

int _hash(String id) => id.codeUnits.fold(7, (a, b) => (a * 31 + b) & 0x3fffffff);

Trait traitOf(String id) => Trait.values[_hash(id) % Trait.values.length];

/// The building a villager loves best, by its town picture.
const kHobbies = ['dock', 'mill', 'tower', 'garden', 'shell', 'mine', 'well', 'swing', 'farm', 'bridge'];

String hobbyOf(String id) => kHobbies[(_hash(id) ~/ 7) % kHobbies.length];

/// What a hobby is called, for "I love ...".
const _hobbyName = {
  'dock': 'fishing off the dock',
  'mill': 'baking bread',
  'tower': 'looking at the stars',
  'garden': 'growing flowers',
  'shell': 'listening to the sea shell',
  'mine': 'digging for gems',
  'well': 'wishing at the well',
  'swing': 'swinging high',
  'farm': 'growing carrots',
  'bridge': 'fishing from the bridge',
};

/// What is true right now for one villager, for picking a line.
class TalkFacts {
  const TalkFacts({
    required this.name,
    required this.id,
    this.place,
    this.hour = 12,
    this.wish,
    this.best = false,
    this.visitor = false,
    this.friend,
    this.hearts = 0,
    this.day,
  });

  final String name, id;

  /// The town picture of where they are ('shell', 'well'...) or the shop thing
  /// ('campfire'), null on a road.
  final String? place;
  final int hour;

  /// Their wish, as it reads after "wishes for" ("a word about cats").
  final String? wish;
  final bool best, visitor;

  /// Another villager's name, to talk about.
  final String? friend;
  final int hearts;

  /// Today, for the days that are special.
  final DateTime? day;
}

// What they say at each place. {f} is a friend's name.
const _atPlace = <String, List<String>>{
  'shell': [
    'Shh... I can hear the sea!',
    'This shell hums a song.',
    'Every shell has a secret.',
    'Hello? Is this the sea? It hung up.',
    'I told it a secret. It told the sea.'
  ],
  'well': [
    'I made a wish. Not telling!',
    'The water is so cold!',
    'Hello down there!',
    'I dropped a coin. I would like it back.',
    'I wished for soup. Any soup.'
  ],
  'farm': [
    'Look at this carrot!',
    'Grow, little carrots, grow.',
    'Farm work makes me hungry.',
    'That carrot looks like my uncle.',
    'I said boo to a goose. It said boo back.'
  ],
  'barn': [
    'Good morning, hens!',
    'An egg! Still warm.',
    'The cows say moo. I say hi.',
    'The hen gave me a look. I said sorry.',
    'Who left hay in my hat?'
  ],
  'mill': [
    'Fresh bread soon!',
    'The sails go round and round.',
    'Flour on my nose again.',
    'One loaf for you. Nine for me.',
    'I sneezed. Now the cat is white.'
  ],
  'windmill': ['Wheee, look at it spin!', 'The wind is busy today.', 'It is waving! I wave back every day.'],
  'tower': [
    'I can see the whole island!',
    'Is that the Lantern up there?',
    'Hello down there!',
    'So many steps. I counted to lost.',
    'I can see my house. I left the light on.'
  ],
  'fort': [
    'Nobody gets past this fort!',
    'On guard! Just kidding.',
    'What is the password? I forgot it too.',
    'I am guarding this sandwich.'
  ],
  'castle': [
    'A real castle! Fancy.',
    'I would like a crown, please.',
    'Bow, please. Lower. Perfect.',
    'The echo in here is very polite.'
  ],
  'bridge': [
    'A fish! A tiny one.',
    'The river never stops talking.',
    'Nibble, nibble...',
    'No trolls today. I checked twice.',
    'I caught a boot! It is my size!'
  ],
  'dock': [
    'The boats are back!',
    'Smells like salt and adventure.',
    'One day I will sail away. Maybe.',
    'A crab stole my sandwich. Fair and square.',
    'I waved at a whale. I think it was a rock.'
  ],
  'boat': [
    'Ahoy! I am the captain.',
    'All aboard! Mind the sail.',
    'Where shall we sail today?',
    'Left is port. Or is it right?',
    'I packed snacks. Only snacks.'
  ],
  'canoe': [
    'Splash, splash! Soon.',
    'This canoe is as smooth as soap.',
    'Two paddles. One for {f}.',
    'I only paddle in circles. Lovely circles.'
  ],
  'dam': [
    'Hello, beaver! Nice dam.',
    'Busy beaver, busy day.',
    'The beaver says I stack sticks wrong.',
    'I brought a stick. He was very moved.'
  ],
  'statue': [
    'Hold still... I am a statue too.',
    'Who is that? So handsome.',
    'Nice nose. Very pointy.',
    'It blinked! No? It nearly blinked.'
  ],
  'den': ['Something is snoring in there.', 'Hello, little fox!', 'The fox shares. But only the cold bit.'],
  'cave': [
    'Echo! Echo! Echo!',
    'It is dark in there. And fun.',
    'The bats are asleep. Whisper with me.',
    'My echo has better jokes than me.'
  ],
  'mine': [
    'A gem! It sparkles!',
    'Dig, dig, dig!',
    'I found a rock! Another rock! A rock!',
    'Is this a gem or a very shy potato?'
  ],
  'igloo': [
    'Brrr! Cozy, though.',
    'Snowball, anyone?',
    'I put a hat on it. Now it is cozier.',
    'Who turned on the cold?'
  ],
  'tunnel': [
    'Through the hill and out again!',
    'Tunnels are quick.',
    'I went in happy. I came out happy AND dusty.',
    'Choo choo! Sorry. I had to.'
  ],
  'cabin': [
    'A warm fire is the best.',
    'Cocoa time!',
    'It smells like pancakes and pine trees.',
    'The chair rocks. So do I.'
  ],
  'house': [
    'Home sweet home.',
    'Knock knock!',
    'I wiped my feet. Both of them.',
    'Who ate the last biscuit? Me. It was me.'
  ],
  'lodge': [
    'Toast by the fire. Yum.',
    'Tell me a story, someone!',
    'I got the comfy chair. I live here now.',
    'The fire says crackle. I agree.'
  ],
  'swing': [
    'Higher! Higher!',
    'I can touch the clouds!',
    'My shoe went over the hedge. Worth it.',
    'Wheee! Again! Again!'
  ],
  'bell': [
    'Ding dong! Hello, everyone!',
    'Did you hear that?',
    'Lunch! No? Then why did I ring it?',
    'Ding! I love this job.'
  ],
  'kite': [
    'Up, up, little kite!',
    'The wind loves my kite.',
    'It pulled me for a walk today.',
    'My kite met a cloud. They are friends.'
  ],
  'balloon': [
    'What a view!',
    'Bye, ground! See you soon.',
    'You all look like ants. Nice ants.',
    'I waved at a bird. It was shocked.'
  ],
  'garden': [
    'These smell so sweet.',
    'A flower for {f}.',
    'Bees say thank you.',
    'I named that one Doris. Hello, Doris.',
    'I sang to the roses. They blushed.'
  ],
  'hut': [
    'Holiday time!',
    'Sun, sand and snacks.',
    'There is sand in my everything.',
    'I am on holiday from my holiday.'
  ],
};

// What they say at the things from Mr. W's Shop (decorations.dart).
const _atDecor = <String, List<String>>{
  'flowers': ['Mmm! This one smells like jam.', 'I count the petals. I always lose count.', 'Hello, bee. After you.'],
  'mailbox': [
    'A letter for me! From me!',
    'I wrote to {f}. {f} lives next door.',
    'No post today. I will check again now.'
  ],
  'lamp': ['Now the moths have a place to meet.', 'I like it here when it gets dark.', 'It hums a little. Me too.'],
  'snowman': ['He is a good listener. Bit cold.', 'Nice carrot! I mean nose.', 'I gave him my scarf. Brrr.'],
  'bench': ['This is my favourite sitting spot.', 'Room for one more. Hint, hint.', 'Ahh. My feet say thank you.'],
  'picnic': ['Sandwiches! I made too many. Good.', 'That ant is on the guest list.', 'Who sat on the cake? Oh. Me.'],
  'topiary': ['Good bunny. Stay. Very good.', 'I gave it a carrot. It is still thinking.'],
  'seesaw': ['Up! Down! Up! My tummy is behind.', 'I need a friend for the other end.'],
  'pond': ['Quack! I am learning to speak duck.', 'That duck is the boss. You can tell.'],
  'fountain': ['Splish! I only came for a drink.', 'It has been running all day. So fit!'],
  'bandstand': ['One, two, three, wiggle!', 'This song needs more triangle.', 'Dance with me, {f}!'],
  'carousel': ['My horse is called Speedy. He is not.', 'Round and round! I passed myself!'],
  'gnome': ['He never blinks. I respect that.', 'I told him good morning. He is shy.', 'Did he just move? He moved!'],
  'pinwheel': ['Spin, spin, spin! I am dizzy already.', 'I blew on it. That was all me!'],
  'beehive': ['Bzzz means please. I think.', 'The bees let me watch. From here.', 'Honey for tea! If I ask nicely.'],
  'campfire': [
    'My marshmallow is on fire. Perfect.',
    'Tell a spooky one! Not too spooky.',
    'Warm toes. Best kind of toes.'
  ],
  'lemonade': [
    'One lemonade, please! With a tiny umbrella.',
    'So sour! My face went inside out!',
    'I will take nine. I am very thirsty.'
  ],
  'slide': ['Again! Again! Again!', 'The ladder is slow. The slide is FAST.', 'Look out below! It is me!'],
  'rainbow': ['I found the end. It is right here!', 'My favourite is the stripy bit.', 'I made a wish on every color.'],
  'treehouse': ['The password is please.', 'I can hear the leaves giggle.', 'I want to live up there. With snacks.'],
};

/// The shop things they have something to say about.
Iterable<String> get kDecorTalk => _atDecor.keys;

// How each trait opens up, in any place.
const _byTrait = <Trait, List<String>>{
  Trait.cheerful: [
    'What a lovely day!',
    'I love it here!',
    'Hello, hello!',
    'Everything is better with friends.',
    'Today is my favourite day. So was yesterday.',
    'I hugged a tree. It hugged back a bit.',
    'Smile! There. That is better.',
    'I hum when I walk. Hum hum hum.'
  ],
  Trait.shy: [
    'Oh! Hi...',
    'I like quiet days.',
    '...hello.',
    'Is it okay if I just watch?',
    'You can sit here. If you like.',
    'I practised saying hello. Hello.',
    'I like you. Do not tell anyone.',
    'I made a face at a cloud. Just a small one.'
  ],
  Trait.curious: [
    'What is over that hill?',
    'I wonder what that word means.',
    'Who built all this?',
    'Did you know trees talk? Probably.',
    'How many letters are in a hill?',
    'What do fish say when they stub a toe?',
    'If I dig here, will I find the other side?',
    'Who told the sun to get up?'
  ],
  Trait.dreamy: [
    'Clouds look like letters today.',
    'I dreamed of the Lantern.',
    'La la la...',
    'One day I will reach the top.',
    'I followed a butterfly. Where am I?',
    'That cloud is a duck. Now it is soup.',
    'I lost an hour. It was a nice one.',
    'Listen. The grass is telling a story.'
  ],
  Trait.cheeky: [
    'Bet you cannot spell ZEBRA!',
    'Hehe. Nothing.',
    'Race you to the well!',
    'I am the best villager. Ask anyone.',
    'I did not eat it. What? Nothing.',
    'I taught a crab to wink.',
    'I hid your hat. You were not wearing one.',
    'If anyone asks, it was {f}.'
  ],
  Trait.brave: [
    'Onward! Uphill!',
    'I am not scared of the fog.',
    'Mountains? Easy.',
    'Let us explore!',
    'I ate a whole lemon. On purpose.',
    'I shook hands with a crab. Ow. Brave ow.',
    'One day I will wrestle a cloud.',
    'I sleep with the light off. Mostly.'
  ],
};

const _morning = [
  'Good morning!',
  'Yawn... morning already?',
  'The sun is up! Let us go!',
  'I put my shoes on the wrong feet. Again.',
  'Breakfast first. Then second breakfast.'
];
const _evening = [
  'What a sunset!',
  'Almost bedtime.',
  'The sky is turning pink.',
  'My shadow is taller than me!',
  'What is for dinner? And after dinner?'
];
const _night = [
  'So many stars...',
  'Zzz... oh! Still awake.',
  'Good night, everyone.',
  'Shh. The hills are asleep.',
  'One more story. Then bed. Maybe two.'
];

/// Days that are not like the others, by month and day.
const _days = <(int, int), List<String>>{
  (1, 1): ['Happy New Year!', 'A new year! It still has that new smell.'],
  (2, 14): ['I made a card for everyone. Even the crab.', 'You are lovely. There. I said it.'],
  (4, 1): ['Your shoelace is untied! Hehe.', 'The Lantern is made of cheese. Really!'],
  (10, 31): ['Boo! Did I scare you? A bit?', 'I am a ghost today. A friendly one.'],
  (12, 24): ['I can not sleep! Is it tomorrow yet?', 'I hung up a sock. It is a big sock.'],
  (12, 25): ['Merry Christmas!', 'I got socks! I LOVE socks!'],
  (12, 31): ['The last day of the year! Quick, a cake!', 'See you next year! Hehe.'],
};

/// The lines [f] could say right now, best first: their own place, then what
/// is true for them, then their way of talking.
List<String> talkLines(TalkFacts f) {
  final out = <String>[];
  final place = f.place;
  if (place != null && place == hobbyOf(f.id)) {
    out.add('I love ${_hobbyName[place]}!');
  }
  if (place != null) out.addAll(_atPlace[place] ?? _atDecor[place] ?? const []);
  if (f.day case final day?) out.addAll(_days[(day.month, day.day)] ?? const []);
  if (f.hour < 9 && f.hour >= 5) out.addAll(_morning);
  if (f.hour >= 18 && f.hour < 21) out.addAll(_evening);
  if (f.hour >= 21 || f.hour < 5) out.addAll(_night);
  if (f.wish case final wish?) {
    out.addAll([
      'I wish someone would spell $wish.',
      'If only I had $wish...',
    ]);
  }
  if (f.best) {
    out.addAll([
      'You are my best friend!',
      'Thank you for everything.',
      'I saved you the comfy seat.',
      'I tell everyone about you. Everyone.'
    ]);
  }
  if (f.hearts >= 3 && !f.best) out.addAll(['You are a good friend.', 'I hoped you would come today!']);
  if (f.visitor) {
    out.addAll([
      'Hello, neighbour!',
      'Nice town you have!',
      'Just visiting!',
      'We have the same sea! Different fish.',
      'Your grass is very green. Well done.'
    ]);
  }
  if (f.friend case final friend?) {
    out.addAll([
      'Have you seen $friend?',
      '$friend and I are going fishing later.',
      '$friend tells the best jokes.',
      '$friend owes me one biscuit.',
      'I am hiding from $friend. Shh.',
      '$friend taught me to whistle. Pffft.'
    ]);
  }
  out.addAll(_byTrait[traitOf(f.id)]!);
  return [
    for (final l in out)
      if (f.friend != null || !l.contains('{f}')) l.replaceAll('{f}', f.friend ?? ''),
  ];
}

/// One line for [f], not one of [said]; null if they have said them all.
/// Their own place and what's true for them come first more often.
String? pickLine(TalkFacts f, Set<String> said, math.Random rnd) {
  final lines = talkLines(f).where((l) => !said.contains(l)).toList();
  if (lines.isEmpty) return null;
  // Lean to the front of the list: those fit the moment best.
  final i = (rnd.nextDouble() * rnd.nextDouble() * lines.length).floor();
  return lines[i];
}
