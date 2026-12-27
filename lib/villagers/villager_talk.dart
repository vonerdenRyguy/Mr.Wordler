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
  });

  final String name, id;

  /// The town picture of where they are ('shell', 'well'...), null on a road.
  final String? place;
  final int hour;

  /// Their wish, as it reads after "wishes for" ("a word about cats").
  final String? wish;
  final bool best, visitor;

  /// Another villager's name, to talk about.
  final String? friend;
  final int hearts;
}

// What they say at each place. {f} is a friend's name.
const _atPlace = <String, List<String>>{
  'shell': ['Shh... I can hear the sea!', 'This shell hums a song.', 'Every shell has a secret.'],
  'well': ['I made a wish. Not telling!', 'The water is so cold!', 'Hello down there!'],
  'farm': ['Look at this carrot!', 'Grow, little carrots, grow.', 'Farm work makes me hungry.'],
  'barn': ['Good morning, hens!', 'An egg! Still warm.', 'The cows say moo. I say hi.'],
  'mill': ['Fresh bread soon!', 'The sails go round and round.', 'Flour on my nose again.'],
  'windmill': ['Wheee, look at it spin!', 'The wind is busy today.'],
  'tower': ['I can see the whole island!', 'Is that the Lantern up there?', 'Hello down there!'],
  'fort': ['Nobody gets past this fort!', 'On guard! Just kidding.'],
  'castle': ['A real castle! Fancy.', 'I would like a crown, please.'],
  'bridge': ['A fish! A tiny one.', 'The river never stops talking.', 'Nibble, nibble...'],
  'dock': ['The boats are back!', 'Smells like salt and adventure.', 'One day I will sail away. Maybe.'],
  'boat': ['Ahoy! I am the captain.', 'All aboard! Mind the sail.', 'Where shall we sail today?'],
  'canoe': ['Splash, splash! Soon.', 'This canoe is as smooth as soap.', 'Two paddles. One for {f}.'],
  'dam': ['Hello, beaver! Nice dam.', 'Busy beaver, busy day.'],
  'statue': ['Hold still... I am a statue too.', 'Who is that? So handsome.'],
  'den': ['Something is snoring in there.', 'Hello, little fox!'],
  'cave': ['Echo! Echo! Echo!', 'It is dark in there. And fun.'],
  'mine': ['A gem! It sparkles!', 'Dig, dig, dig!'],
  'igloo': ['Brrr! Cozy, though.', 'Snowball, anyone?'],
  'tunnel': ['Through the hill and out again!', 'Tunnels are quick.'],
  'cabin': ['A warm fire is the best.', 'Cocoa time!'],
  'house': ['Home sweet home.', 'Knock knock!'],
  'lodge': ['Toast by the fire. Yum.', 'Tell me a story, someone!'],
  'swing': ['Higher! Higher!', 'I can touch the clouds!'],
  'bell': ['Ding dong! Hello, everyone!', 'Did you hear that?'],
  'kite': ['Up, up, little kite!', 'The wind loves my kite.'],
  'balloon': ['What a view!', 'Bye, ground! See you soon.'],
  'garden': ['These smell so sweet.', 'A flower for {f}.', 'Bees say thank you.'],
  'hut': ['Holiday time!', 'Sun, sand and snacks.'],
};

// How each trait opens up, in any place.
const _byTrait = <Trait, List<String>>{
  Trait.cheerful: ['What a lovely day!', 'I love it here!', 'Hello, hello!', 'Everything is better with friends.'],
  Trait.shy: ['Oh! Hi...', 'I like quiet days.', '...hello.', 'Is it okay if I just watch?'],
  Trait.curious: ['What is over that hill?', 'I wonder what that word means.', 'Who built all this?', 'Did you know trees talk? Probably.'],
  Trait.dreamy: ['Clouds look like letters today.', 'I dreamed of the Lantern.', 'La la la...', 'One day I will reach the top.'],
  Trait.cheeky: ['Bet you cannot spell ZEBRA!', 'Hehe. Nothing.', 'Race you to the well!', 'I am the best villager. Ask anyone.'],
  Trait.brave: ['Onward! Uphill!', 'I am not scared of the fog.', 'Mountains? Easy.', 'Let us explore!'],
};

const _morning = ['Good morning!', 'Yawn... morning already?', 'The sun is up! Let us go!'];
const _evening = ['What a sunset!', 'Almost bedtime.', 'The sky is turning pink.'];
const _night = ['So many stars...', 'Zzz... oh! Still awake.', 'Good night, everyone.'];

/// The lines [f] could say right now, best first: their own place, then what
/// is true for them, then their way of talking.
List<String> talkLines(TalkFacts f) {
  final out = <String>[];
  final place = f.place;
  if (place != null && place == hobbyOf(f.id)) {
    out.add('I love ${_hobbyName[place]}!');
  }
  if (place != null) out.addAll(_atPlace[place] ?? const []);
  if (f.hour < 9 && f.hour >= 5) out.addAll(_morning);
  if (f.hour >= 18 && f.hour < 21) out.addAll(_evening);
  if (f.hour >= 21 || f.hour < 5) out.addAll(_night);
  if (f.wish case final wish?) {
    out.addAll([
      'I wish someone would spell $wish.',
      'If only I had $wish...',
    ]);
  }
  if (f.best) out.addAll(['You are my best friend!', 'Thank you for everything.']);
  if (f.hearts >= 3 && !f.best) out.add('You are a good friend.');
  if (f.visitor) out.addAll(['Hello, neighbour!', 'Nice town you have!', 'Just visiting!']);
  if (f.friend case final friend?) {
    out.addAll(['Have you seen $friend?', '$friend and I are going fishing later.', '$friend tells the best jokes.']);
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
