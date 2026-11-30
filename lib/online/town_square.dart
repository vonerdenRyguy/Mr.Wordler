import 'dart:math';

import '../daily/daily_seed.dart' show dailyDateKey;

// The old Town Square (spec-13), retired by spec-19: no more bricks. A
// building that was still going up is finished for free, and everything the
// family built stands around the Great Lantern.
//
// Still saved on the server as families/{fid}/square/state; the one change
// left is retiring it, in a transaction.

/// A building the family could put up in the Town Square.
class SquareBuilding {
  const SquareBuilding(this.id, this.name, this.color);

  final String id;
  final String name;

  /// Its main color (drawn in code for now; real art later).
  final int color;
}

const kSquareBuildings = [
  SquareBuilding('fountain', 'Fountain', 0xFF4A90C8),
  SquareBuilding('bandstand', 'Bandstand', 0xFFC8553D),
  SquareBuilding('library', 'Library', 0xFF7A5C3E),
  SquareBuilding('garden', 'Garden', 0xFF4C9A52),
  SquareBuilding('clocktower', 'Clock tower', 0xFF8C7A9B),
  SquareBuilding('bakery', 'Bakery', 0xFFD9A441),
];

SquareBuilding? squareBuilding(String? id) => kSquareBuildings.where((b) => b.id == id).firstOrNull;

/// Coins each when a building is finished.
const kSquareCoins = 15;

class BuiltThing {
  const BuiltThing(this.id, this.on);

  final String id;

  /// The UTC day it was finished.
  final String on;
}

class TownSquare {
  const TownSquare({
    this.building,
    this.bricks = 0,
    this.spent = 0,
    this.goal = 30,
    this.built = const [],
    this.finishedOn,
    this.retired = false,
  });

  /// What was being built when the square was retired; null otherwise.
  final String? building;

  /// Every brick the family ever added, and those used by finished buildings.
  final int bricks;
  final int spent;

  final int goal;
  final List<BuiltThing> built;

  /// The day the last building was finished.
  final String? finishedOn;

  /// Nothing more happens here (spec-19).
  final bool retired;

  /// Bricks toward the building that was going up.
  int get progress => max(0, bricks - spent);

  Map<String, Object?> toData() => {
        'building': building,
        'bricks': bricks,
        'spent': spent,
        'goal': goal,
        'built': [
          for (final b in built) {'id': b.id, 'on': b.on}
        ],
        'finishedOn': finishedOn,
        if (retired) 'retired': true,
      };

  static TownSquare fromData(Map<String, Object?>? d) {
    if (d == null) return const TownSquare();
    int n(Object? v, int fallback) => v is num ? v.toInt() : fallback;
    return TownSquare(
      building: d['building'] as String?,
      bricks: n(d['bricks'], 0),
      spent: n(d['spent'], 0),
      goal: n(d['goal'], 30),
      built: [
        for (final b in (d['built'] as List? ?? const []))
          if (b is Map && b['id'] is String) BuiltThing(b['id'] as String, b['on'] as String? ?? ''),
      ],
      finishedOn: d['finishedOn'] as String?,
      retired: d['retired'] == true,
    );
  }
}

/// The square as it is retired: a building still going up is finished for free.
/// Unchanged if that has happened already.
TownSquare retireSquare(TownSquare s, DateTime now) {
  if (s.retired) return s;
  final building = s.building;
  final day = dailyDateKey(now);
  return TownSquare(
    bricks: s.bricks,
    spent: building == null ? s.spent : s.spent + s.goal,
    goal: s.goal,
    built: building == null ? s.built : [...s.built, BuiltThing(building, day)],
    finishedOn: building == null ? s.finishedOn : day,
    retired: true,
  );
}
