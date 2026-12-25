import 'package:flutter/material.dart';

import '../letterra/planet.dart' show Band, bandAt, kPlanetBoard;

// A word that, spelled in its own region (spec-22 E), becomes a building on
// the planet. Curated, so the set is small, named and easy to reason about.
class MagicWordDef {
  final String word; // uppercase
  final String displayName;
  final IconData icon;
  final Color color;
  final String description;
  final bool hasAbility;

  /// spec-22 E: the region it can be built in.
  final Band band;

  /// spec-22 E: the Journal's riddle for it, before it's built.
  final String clue;

  const MagicWordDef({
    required this.word,
    required this.displayName,
    required this.icon,
    required this.color,
    required this.description,
    required this.hasAbility,
    required this.band,
    required this.clue,
  });
}

/// The regions that have buildings, from the shore upward (the Journal's
/// order). The Cloud Cap's open with its clouds (spec-19).
const List<Band> kBuildingBands = [
  Band.sunnyShore,
  Band.meadow,
  Band.whisperWoods,
  Band.ribbonRiver,
  Band.ruinHills,
  Band.echoMountains,
  Band.cloudCap,
];

MagicWordDef _w(String word, String name, IconData icon, int color, Band band, String clue, String description,
        {bool ability = false}) =>
    MagicWordDef(
      word: word,
      displayName: name,
      icon: icon,
      color: Color(color),
      description: description,
      hasAbility: ability,
      band: band,
      clue: clue,
    );

/// Every building word, grouped by region, short one first in each.
final List<MagicWordDef> kMagicWords = [
  // Sunny Shore
  _w('HUT', 'Hut', Icons.cabin, 0xFFD7B98E, Band.sunnyShore, 'A tiny shelter on the sand', 'A word job each day: fix the beach signs. Which words are spelled right?', ability: true),
  _w('DOCK', 'Dock', Icons.anchor, 0xFF8D6E63, Band.sunnyShore, 'Where boats tie up',
      'A word job each day: tie up the boats whose words rhyme.', ability: true),
  _w('BOAT', 'Boat', Icons.sailing, 0xFF4FA3D1, Band.sunnyShore, 'It floats and carries you across the water',
      'A word job each day: load the boat with words that start with the same sound.', ability: true),
  _w('SHELL', 'Shell', Icons.waves, 0xFFF4A9A0, Band.sunnyShore, "A sea creature's hard little home",
      'A word job each day: find words that sound the same, like SEA and SEE.', ability: true),
  // Meadow
  _w('WELL', 'Well', Icons.water_drop, 0xFF4FC3F7, Band.meadow, 'Lower a bucket to get water',
      'Grants an extra letter draw.', ability: true),
  _w('FARM', 'Farm', Icons.grass, 0xFFDCE775, Band.meadow, 'Where crops grow and animals live',
      'One more free Swap, back every hour.', ability: true),
  _w('BARN', 'Barn', Icons.warehouse, 0xFFE57373, Band.meadow, 'A big red home for cows and hay',
      'A word job each day: sort the words. Which ones are animals, fruit, tools...?', ability: true),
  _w('HOUSE', 'House', Icons.house, 0xFFFFB74D, Band.meadow, 'A home with a door, windows and a roof',
      'A word job each day: one and many, like MOUSE and MICE.', ability: true),
  _w('GARDEN', 'Garden', Icons.local_florist, 0xFFF06292, Band.meadow, 'Where flowers and vegetables grow',
      'A word job each day: help a villager grow new words.', ability: true),
  // Whisper Woods
  _w('DEN', 'Den', Icons.pets, 0xFFA1887F, Band.whisperWoods, 'A cozy hiding place for a fox or bear',
      'Something sleepy lives here.'),
  _w('CABIN', 'Cabin', Icons.cabin, 0xFF8D6E63, Band.whisperWoods, 'A little wooden house among the trees',
      'Warm and snug in the woods.'),
  _w('SWING', 'Swing', Icons.park, 0xFF81C784, Band.whisperWoods, 'Hang it from a branch and go back and forth',
      'Whee!'),
  _w('LODGE', 'Lodge', Icons.holiday_village, 0xFF795548, Band.whisperWoods,
      'A big wooden house where travelers rest',
      'A word job each day: find words that mean the same, like BIG and HUGE.', ability: true),
  // Ribbon River
  _w('DAM', 'Dam', Icons.water, 0xFF90A4AE, Band.ribbonRiver, 'Beavers build it to hold back water',
      'The beavers are proud of it.'),
  _w('MILL', 'Mill', Icons.settings, 0xFFA1887F, Band.ribbonRiver, 'A water wheel turns it to grind grain',
      'A word job each day: join two words into one.', ability: true),
  _w('CANOE', 'Canoe', Icons.kayaking, 0xFFE0A15A, Band.ribbonRiver, 'A long narrow boat you paddle',
      'Paddle down the river.'),
  _w('BRIDGE', 'Bridge', Icons.architecture, 0xFFBCAAA4, Band.ribbonRiver, 'It lets you walk over the water',
      "Jump straight to landmarks and shrines you've found.", ability: true),
  // Ruin Hills
  _w('FORT', 'Fort', Icons.shield, 0xFFB0A090, Band.ruinHills, 'A strong place with walls to keep you safe',
      'Safe and strong.'),
  _w('TOWER', 'Tower', Icons.fort, 0xFF9575CD, Band.ruinHills, 'Very tall and thin, with a view from the top',
      'A word job each day: find the opposites, like UP and DOWN.', ability: true),
  _w('CASTLE', 'Castle', Icons.castle, 0xFFB39DDB, Band.ruinHills, 'Kings and queens live here',
      'Fit for a king or queen.'),
  _w('STATUE', 'Statue', Icons.emoji_people, 0xFFBDBDBD, Band.ruinHills,
      'A stone person who stands very, very still', 'It never moves.'),
  // Echo Mountains
  _w('CAVE', 'Cave', Icons.landscape, 0xFF8D8D8D, Band.echoMountains, 'A dark hole in the side of a mountain',
      'A word job each day: shout into the cave. Which words make a word backwards?', ability: true),
  _w('MINE', 'Mine', Icons.diamond, 0xFF6D8BA0, Band.echoMountains, 'Dig deep in it to find gems',
      'Something sparkles inside.'),
  _w('IGLOO', 'Igloo', Icons.ac_unit, 0xFFB3E5FC, Band.echoMountains, 'A round house made of snow blocks',
      'Cold outside, cozy inside.'),
  _w('TUNNEL', 'Tunnel', Icons.subway, 0xFF7E7E7E, Band.echoMountains, 'A long path that goes through a mountain',
      'A shortcut through the rock.'),
  // Cloud Cap (spec-19)
  _w('BELL', 'Bell', Icons.notifications, 0xFFF2C94C, Band.cloudCap, 'It rings out over the whole planet',
      'Ding dong!'),
  _w('KITE', 'Kite', Icons.kitesurfing, 0xFFEF8A7A, Band.cloudCap, 'It flies when the wind is up',
      'Hold on to the string!'),
  _w('BALLOON', 'Balloon', Icons.celebration, 0xFFE67EB3, Band.cloudCap, 'It floats you up, up and away',
      'Up among the clouds.'),
  _w('WINDMILL', 'Windmill', Icons.wind_power, 0xFF9FC5E8, Band.cloudCap, 'Its sails turn in the high wind',
      'Round and round it goes.'),
];

MagicWordDef? magicWordFor(String word) {
  final upper = word.toUpperCase();
  for (final m in kMagicWords) {
    if (m.word == upper) return m;
  }
  return null;
}

/// spec-22 E: the region a word on the board belongs to -- the one most of its
/// letters stand on; on a tie, the one nearer the shore.
Band regionOfRun(List<int> positions, {int width = kPlanetBoard}) {
  final counts = <Band, int>{};
  for (final p in positions) {
    final b = bandAt(p ~/ width, p % width);
    counts[b] = (counts[b] ?? 0) + 1;
  }
  Band? best;
  for (final e in counts.entries) {
    if (best == null ||
        e.value > counts[best]! ||
        (e.value == counts[best]! && e.key.index > best.index && e.key != Band.deep)) {
      best = e.key;
    }
  }
  return best ?? Band.deep;
}

/// The building this run makes where it stands, or null: a building word
/// only builds in its own region.
MagicWordDef? buildingAt(String word, List<int> positions, {int width = kPlanetBoard}) {
  final def = magicWordFor(word);
  if (def == null) return null;
  return regionOfRun(positions, width: width) == def.band ? def : null;
}

/// "by the River", "in the Woods": where a region's buildings go.
String whereToBuild(Band band) => switch (band) {
      Band.sunnyShore => 'on the Shore',
      Band.meadow => 'in the Meadow',
      Band.whisperWoods => 'in the Woods',
      Band.ribbonRiver => 'by the River',
      Band.ruinHills => 'in the Hills',
      Band.echoMountains => 'in the Mountains',
      Band.cloudCap => 'in the Cloud Cap',
      _ => 'on the ${band.displayName}',
    };

/// "a River building", "a Woods building".
String regionBuildingName(Band band) => switch (band) {
      Band.sunnyShore => 'a Shore building',
      Band.meadow => 'a Meadow building',
      Band.whisperWoods => 'a Woods building',
      Band.ribbonRiver => 'a River building',
      Band.ruinHills => 'a Hills building',
      Band.echoMountains => 'a Mountains building',
      _ => 'a ${band.displayName} building',
    };

/// The building words of [band], short one first.
List<MagicWordDef> buildingsOf(Band band) => [for (final m in kMagicWords) if (m.band == band) m];
