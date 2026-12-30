import '../game/board_letters.dart';
import '../villagers/families.dart' show isKid, parentsOf;
import '../game/word_runs.dart';
import '../letterra/planet.dart';

// Villager homes (Ryan and Max's idea, December 2026): a filled block of
// letters, at least 2 by 2, grows a home for the villagers; a bigger block, a
// grander home. The story: the Hush scattered the villagers' homes, and
// letters that stand close together remember how to be one.
//
// Like buildings, homes are worked out fresh from the letters on the board and
// never saved, so moving a village (or looking at someone else's) needs
// nothing extra. The only thing saved is how many of each have been paid for
// ([homesReached], [newHomeCoins]).

/// The kinds of home, smallest first.
enum HomeKind {
  cottage('Cottage', '2 by 2', room: 2, coins: 10, wishBonus: 1),
  longhouse('Longhouse', '2 by 3', room: 3, coins: 15, wishBonus: 2),
  manor('Manor', '3 by 3', room: 5, coins: 30, wishBonus: 3),
  greatHall('Great Hall', '3 by 4', room: 7, coins: 50, wishBonus: 4),
  palace('Word Palace', '4 by 4', room: 10, coins: 100, wishBonus: 5);

  const HomeKind(this.title, this.size,
      {required this.room, required this.coins, required this.wishBonus});

  final String title;

  /// The smallest block that makes it.
  final String size;

  /// How many villagers can live in it.
  final int room;

  /// Paid when your village first has one more home this good.
  final int coins;

  /// Extra coins when a wish of someone living here comes true.
  final int wishBonus;

  HomeKind? get next => index + 1 < values.length ? values[index + 1] : null;

  /// The home a [rows] by [cols] block makes (null: too thin).
  static HomeKind? forBlock(int rows, int cols) {
    final short = rows < cols ? rows : cols, long = rows < cols ? cols : rows;
    if (short < 2) return null;
    if (short >= 4) return palace;
    if (short == 3) return long >= 4 ? greatHall : manor;
    return long >= 3 ? longhouse : cottage;
  }
}

/// One home: the filled block of letters with its top-left square at [cell].
class BlockHome {
  const BlockHome({required this.cell, required this.rows, required this.cols, this.boardWidth = kPlanetBoard});

  final int cell;
  final int rows;
  final int cols;
  final int boardWidth;

  HomeKind get kind => HomeKind.forBlock(rows, cols)!;

  int get row => cell ~/ boardWidth;
  int get col => cell % boardWidth;

  bool contains(int i) {
    final r = i ~/ boardWidth - row, c = i % boardWidth - col;
    return r >= 0 && r < rows && c >= 0 && c < cols;
  }

  List<int> get cells => [
        for (var r = 0; r < rows; r++)
          for (var c = 0; c < cols; c++) cell + r * boardWidth + c,
      ];

  /// How the home stands for a harbor shown turned by [turn] quarters
  /// (spec-41): how many squares wide and deep it looks.
  int wide(int turn) => turn.isOdd ? rows : cols;
  int deep(int turn) => turn.isOdd ? cols : rows;

  /// The middle of its doorstep, as a fractional (row, col): the line between
  /// the front row of letters and the rows the home stands on.
  ({double row, double col}) doorstep(int turn) => switch (turn % 4) {
        0 => (row: row + rows - 1.0, col: col + cols / 2),
        1 => (row: row + rows / 2, col: col + cols - 1.0),
        2 => (row: row + 1.0, col: col + cols / 2),
        _ => (row: row + rows / 2, col: col + 1.0),
      };

  /// The front letter before the door: where villagers go in and out.
  int door(int turn) => switch (turn % 4) {
        0 => (row + rows - 1) * boardWidth + col + cols ~/ 2,
        1 => (row + rows ~/ 2) * boardWidth + col + cols - 1,
        2 => row * boardWidth + col + cols ~/ 2,
        _ => (row + rows ~/ 2) * boardWidth + col,
      };

  /// The letters the home stands on (all but the front row).
  Iterable<int> under(int turn) => cells.where((i) {
        final r = i ~/ boardWidth - row, c = i % boardWidth - col;
        return switch (turn % 4) {
          0 => r < rows - 1,
          1 => c < cols - 1,
          2 => r > 0,
          _ => c > 0,
        };
      });

  /// The region it stands in (its own style of house).
  Band get band {
    final b = bandAt(row + rows ~/ 2, col + cols ~/ 2);
    return b == Band.deep ? Band.sunnyShore : b;
  }

  @override
  bool operator ==(Object other) =>
      other is BlockHome && other.cell == cell && other.rows == rows && other.cols == cols;

  @override
  int get hashCode => Object.hash(cell, rows, cols);

  @override
  String toString() => 'BlockHome($row,$col $rows x $cols)';
}

/// Every home on a board whose counted letters stand on [filled]: the grandest
/// block first, then the next from what is left, so no letter holds up two.
/// The same letters always give the same homes, in the same order. A house
/// comes first (Ryan, 2026-12-21): a building word spelled inside a block is
/// part of the house, and builds only when it is spelled somewhere else.
List<BlockHome> blockHomesOn(Set<int> filled, {int boardWidth = kPlanetBoard}) {
  final left = {...filled};
  final out = <BlockHome>[];
  while (true) {
    BlockHome? best;
    for (final cell in left.toList()..sort()) {
      final col = cell % boardWidth;
      var wide = boardWidth - col;
      for (var rows = 1; wide >= 2; rows++) {
        final start = cell + (rows - 1) * boardWidth;
        var w = 0;
        while (w < wide && left.contains(start + w)) {
          w++;
        }
        wide = w;
        if (wide < 2) break;
        if (rows < 2) continue;
        final home = BlockHome(cell: cell, rows: rows, cols: wide, boardWidth: boardWidth);
        if (best == null ||
            home.kind.index > best.kind.index ||
            home.kind == best.kind && home.rows * home.cols > best.rows * best.cols) {
          best = home;
        }
      }
    }
    if (best == null) return out;
    out.add(best);
    left.removeAll(best.cells);
  }
}

/// Every letter that holds up a home.
Set<int> homeCellsOf(Iterable<BlockHome> homes) => {for (final h in homes) ...h.cells};

/// The letters holding up homes on a saved board, leaving out [loose] ones.
Set<int> houseCellsOnBoard(List<String?> cells, Set<int>? loose) => homeCellsOf(blockHomesOn({
      for (final i in cells.letterCells)
        if (!(loose?.contains(i) ?? false)) i,
    }));

/// For each kind, how many homes are at least that good.
List<int> homesAtLeast(List<BlockHome> homes) => [
      for (final k in HomeKind.values) homes.where((h) => h.kind.index >= k.index).length,
    ];

/// The most homes of each kind (or better) this village has ever had at once.
List<int> homesReached(List<int> before, List<BlockHome> homes) {
  final now = homesAtLeast(homes);
  return [
    for (var i = 0; i < now.length; i++) i < before.length && before[i] > now[i] ? before[i] : now[i],
  ];
}

/// Coins for [homes] beyond what [before] already paid for. Growing a cottage
/// into a manor pays for the steps between; taking a block apart and building
/// it again pays nothing.
int newHomeCoins(List<int> before, List<BlockHome> homes) {
  final now = homesAtLeast(homes);
  var coins = 0;
  for (final k in HomeKind.values) {
    final had = k.index < before.length ? before[k.index] : 0;
    if (now[k.index] > had) coins += (now[k.index] - had) * k.coins;
  }
  return coins;
}

/// Who lives where. Whoever [chosen] a house (one of its squares) lives there
/// while it stands, with their children for as long as there is room. The family
/// [waiting] for a bigger house gets the first new one. The others pick in the
/// order they moved in, whoever lives together ([partners]) as one: the nearest
/// empty home, and only when none is left one with room. Then the children: an empty home near their parents for a
/// playhouse, or a bed at their parents'. Someone without a home isn't in the
/// map.
Map<String, BlockHome> whoLivesWhere(List<BlockHome> homes, Iterable<({String id, int cell})> villagers,
    {Map<String, String> partners = const {}, Map<String, int> chosen = const {},
    ({List<String> people, HomeKind kind, List<int> had})? waiting}) {
  final room = {for (final h in homes) h: h.kind.room};
  final out = <String, BlockHome>{};
  BlockHome? nearest(double row, double col, bool Function(BlockHome) ok) {
    BlockHome? best;
    var bestD = double.infinity;
    for (final h in homes) {
      if (!ok(h)) continue;
      final dr = h.row - row, dc = h.col - col, d = dr * dr + dc * dc;
      if (d < bestD) {
        bestD = d;
        best = h;
      }
    }
    return best;
  }

  bool empty(BlockHome h) => room[h] == h.kind.room;
  void moveIn(String id, BlockHome h) {
    out[id] = h;
    room[h] = room[h]! - 1;
  }

  final all = villagers.toList(), here = {for (final v in all) v.id};
  void toChosen(bool Function(String id) who) {
    for (final v in all) {
      final square = chosen[v.id];
      if (square == null || isKid(v.id) || out.containsKey(v.id) || !who(v.id)) continue;
      final home = homes.where((h) => h.contains(square) && room[h]! > 0).firstOrNull;
      if (home != null) moveIn(v.id, home);
    }
    for (final v in all) {
      if (out.containsKey(v.id) || !who(v.id)) continue;
      if (parentsOf(v.id) case (final a, _) when chosen.containsKey(a)) {
        if (out[a] case final home? when room[home]! > 0) moveIn(v.id, home);
      }
    }
  }

  if (waiting != null) {
    final family = waiting.people.where(here.contains).toList();
    toChosen((id) => !family.contains(id));
    final ready = homes
        .where((h) => h.kind.index >= waiting.kind.index && !waiting.had.contains(h.cell) && room[h]! >= waiting.kind.room)
        .firstOrNull;
    if (ready != null) {
      for (final id in family) {
        moveIn(id, ready);
      }
    }
  }
  toChosen((_) => true);
  for (final v in all) {
    if (out.containsKey(v.id) || isKid(v.id)) continue;
    final other = switch (partners[v.id]) { final p? when here.contains(p) && !out.containsKey(p) => p, _ => null };
    final need = other == null ? 1 : 2;
    if (homes.isEmpty) return out;
    final row = (v.cell ~/ homes.first.boardWidth).toDouble(), col = (v.cell % homes.first.boardWidth).toDouble();
    final home = nearest(row, col, empty) ?? nearest(row, col, (h) => room[h]! >= need);
    if (home == null) continue;
    moveIn(v.id, home);
    if (other != null) moveIn(other, home);
  }
  for (final v in all) {
    if (out.containsKey(v.id)) continue;
    if (parentsOf(v.id) case (final a, final b)) {
      final parents = out[a] ?? out[b];
      if (parents == null) continue;
      final own = nearest(parents.row.toDouble(), parents.col.toDouble(), empty);
      moveIn(v.id, own ?? parents); // (always a bed at their parents')
    }
  }
  return out;
}

/// The homes nobody lives in yet.
List<BlockHome> emptyHomes(List<BlockHome> homes, Map<String, BlockHome> livesIn) {
  final taken = {for (final h in livesIn.values) h.cell};
  return [for (final h in homes) if (!taken.contains(h.cell)) h];
}

/// A home's own name, from the longest word that runs through its block:
/// "Stone Cottage".
String homeName(BlockHome home, Iterable<WordRun> runs) {
  String? word;
  for (final r in runs) {
    if (r.word.length < 3 || r.positions.where(home.contains).length < 2) continue;
    if (word == null || r.word.length > word.length || r.word.length == word.length && r.word.compareTo(word) < 0) {
      word = r.word;
    }
  }
  if (word == null) return home.kind.title;
  return '${word[0].toUpperCase()}${word.substring(1).toLowerCase()} ${home.kind.title}';
}

/// What would make this home grow: "A 2 by 3 block grows a Longhouse."
String? nextHomeLine(HomeKind kind) {
  final next = kind.next;
  return next == null ? null : 'A ${next.size} block of letters grows a ${next.title}.';
}

/// The letters of [home]'s block as you read them on a harbor turned [turn].
List<String> rowsOfHome(BlockHome home, String? Function(int cell) letterAt, int turn) {
  final bw = home.boardWidth;
  final down = switch (turn % 4) { 0 => bw, 1 => 1, 2 => -bw, _ => -1 };
  final right = switch (turn % 4) { 0 => 1, 1 => -bw, 2 => -1, _ => bw };
  final start = switch (turn % 4) {
    0 => home.cell,
    1 => home.cell + (home.rows - 1) * bw,
    2 => home.cell + (home.rows - 1) * bw + home.cols - 1,
    _ => home.cell + home.cols - 1,
  };
  return [
    for (var r = 0; r < home.deep(turn); r++)
      [for (var c = 0; c < home.wide(turn); c++) letterAt(start + r * down + c * right) ?? ' '].join(),
  ];
}
