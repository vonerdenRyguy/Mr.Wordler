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
/// The same letters always give the same homes, in the same order.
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

/// Who lives where: villagers pick in the order they moved in, each the
/// nearest home with room. Someone without a home isn't in the map.
Map<String, BlockHome> whoLivesWhere(List<BlockHome> homes, Iterable<({String id, int cell})> villagers) {
  final room = {for (final h in homes) h: h.kind.room};
  final out = <String, BlockHome>{};
  for (final v in villagers) {
    BlockHome? best;
    var bestD = 1 << 30;
    for (final h in homes) {
      if (room[h]! <= 0) continue;
      final dr = h.row - v.cell ~/ h.boardWidth, dc = h.col - v.cell % h.boardWidth;
      final d = dr * dr + dc * dc;
      if (d < bestD) {
        bestD = d;
        best = h;
      }
    }
    if (best == null) break;
    out[v.id] = best;
    room[best] = room[best]! - 1;
  }
  return out;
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

/// [walk] without the letters a house stands on (villagers go round, or in by
/// the door), nor the upper letters of a building word running down. If that
/// leaves nowhere at all, [walk] as it was.
Set<int> offHomes(Set<int> walk, List<BlockHome> homes, int turn, {Iterable<List<int>> buildings = const []}) {
  final out = {...walk};
  final down = switch (turn % 4) { 0 => kPlanetBoard, 1 => 1, 2 => -kPlanetBoard, _ => -1 };
  for (final cells in buildings) {
    out.removeAll(cells.where((c) => cells.contains(c + down)));
  }
  for (final h in homes) {
    out
      ..removeAll(h.under(turn))
      ..addAll(h.cells.where((c) => !h.under(turn).contains(c)));
  }
  return out.isEmpty ? walk : out;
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
