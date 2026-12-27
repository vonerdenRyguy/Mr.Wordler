import 'board_letters.dart';

// A straight line of 2+ letters on the board, across or down.
class WordRun {
  final String word;
  final List<int> positions; // board indices, in reading order
  final bool across;
  const WordRun(this.word, this.positions, this.across);

  @override
  bool operator ==(Object other) =>
      other is WordRun && other.word == word && other.across == across && _sameList(other.positions, positions);

  @override
  int get hashCode => Object.hash(word, across, Object.hashAll(positions));

  @override
  String toString() => 'WordRun($word, ${across ? 'across' : 'down'}, $positions)';

  static bool _sameList(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// spec-41: how a run along a row ([isRow]) or a column reads for a harbor
/// whose "up" is [turn] quarter turns from harbor 0's. Returns whether the
/// positions are reversed and whether the run counts as "across".
/// Turn 0 is the old rule: rows read left to right (across), columns top to
/// bottom (down).
({bool reversed, bool across}) readingOf(bool isRow, int turn) {
  final t = turn % 4;
  return isRow
      ? (reversed: t >= 2, across: t.isEven)
      : (reversed: t == 1 || t == 2, across: t.isOdd);
}

/// Builds the [WordRun] for the cells [line] (grid order) read in [turn].
WordRun runInTurn(List<String?> board, List<int> line, bool isRow, int turn) {
  final r = readingOf(isRow, turn);
  final ordered = r.reversed ? line.reversed.toList() : line;
  return WordRun(ordered.map((i) => board[i]!).join(), ordered, r.across);
}

/// Every straight line of 2+ touching letters on a [board] [width] squares
/// wide: the rows from the top, then the columns from the left. The one place
/// that looks for words. It goes from letter to letter, never over the empty
/// squares between them (the village has 250,000 squares and few letters).
List<({List<int> cells, bool isRow})> letterLines(List<String?> board, int width) {
  final letters = board.letterCells;
  bool filled(int i) => i >= 0 && i < board.length && board[i] != null;

  // The line that starts at [first], or null if [first] is not a line's start.
  ({List<int> cells, bool isRow})? lineFrom(int first, {required bool isRow}) {
    final step = isRow ? 1 : width;
    bool atEdge(int i) => isRow && i % width == 0; // a new row starts here
    if (!atEdge(first) && filled(first - step)) return null;
    final cells = [first];
    for (var i = first + step; filled(i) && !atEdge(i); i += step) {
      cells.add(i);
    }
    return cells.length < 2 ? null : (cells: cells, isRow: isRow);
  }

  final byColumn = [...letters]..sort((a, b) {
      final columns = (a % width).compareTo(b % width);
      return columns != 0 ? columns : a.compareTo(b);
    });
  return [
    for (final i in letters)
      if (lineFrom(i, isRow: true) case final line?) line,
    for (final i in byColumn)
      if (lineFrom(i, isRow: false) case final line?) line,
  ];
}

/// Whether [run] lies along a row of the grid when read in [turn].
bool runIsRow(WordRun run, int turn) => run.across == (turn % 2 == 0);

/// The across run and the down run that pass through [index], each kept
/// only if it is 2+ letters long. A run stops at an empty cell or the
/// board edge, and never wraps to the next row. In a [turn] the same lines
/// are read from the other end and "across" is a column (spec-41).
List<WordRun> runsThrough(List<String?> board, int width, int height, int index, {int turn = 0}) {
  if (index < 0 || index >= board.length || board[index] == null) return const [];
  final row = index ~/ width;
  final col = index % width;
  final runs = <WordRun>[];

  // Across: walk left to the start of the run, then right to its end.
  var startCol = col;
  while (startCol > 0 && board[row * width + startCol - 1] != null) {
    startCol--;
  }
  final across = <int>[];
  for (int c = startCol; c < width && board[row * width + c] != null; c++) {
    across.add(row * width + c);
  }
  if (across.length >= 2) {
    runs.add(runInTurn(board, across, true, turn));
  }

  // Down: same, by rows.
  var startRow = row;
  while (startRow > 0 && board[(startRow - 1) * width + col] != null) {
    startRow--;
  }
  final down = <int>[];
  for (int r = startRow; r < height && board[r * width + col] != null; r++) {
    down.add(r * width + col);
  }
  if (down.length >= 2) {
    runs.add(runInTurn(board, down, false, turn));
  }
  if (turn % 4 != 0) {
    // Across first, as at turn 0.
    runs.sort((a, b) => (a.across ? 0 : 1).compareTo(b.across ? 0 : 1));
  }

  return runs;
}

/// A word of yours as it last counted, remembered so that nothing a family
/// member does can break it (spec-19).
class HeldRun {
  const HeldRun(this.run, {this.borrowed = const {}, this.mine = true});

  final WordRun run;

  /// The squares where it spells through a family member's letter. The word
  /// keeps that letter even if they move theirs.
  final Set<int> borrowed;

  /// Whether you laid its last letter: only then does it count for your
  /// buildings, coins, XP and Journal.
  final bool mine;

  Map<String, dynamic> toJson() => {
        'w': run.word,
        'p': run.positions,
        'a': run.across,
        if (borrowed.isNotEmpty) 'b': borrowed.toList(),
        if (!mine) 'm': false,
      };

  factory HeldRun.fromJson(Map<dynamic, dynamic> json) => HeldRun(
        WordRun(json['w'] as String, (json['p'] as List).cast<int>(), json['a'] as bool? ?? true),
        borrowed: (json['b'] as List?)?.cast<int>().toSet() ?? const {},
        mine: json['m'] as bool? ?? true,
      );
}

/// The [held] words whose own letters are all still in place. A word drops out
/// as soon as you pick up or change one of your letters in it.
List<HeldRun> pruneHeld(List<HeldRun> held, List<String?> cells) => [
      for (final h in held)
        if (_heldStillThere(h, cells)) h,
    ];

bool _heldStillThere(HeldRun h, List<String?> cells) {
  var own = 0;
  for (var i = 0; i < h.run.positions.length; i++) {
    final p = h.run.positions[i];
    if (p >= cells.length) return false;
    final letter = cells[p];
    if (h.borrowed.contains(p)) {
      // Their square: fine while you have nothing different standing there.
      if (letter != null && letter != h.run.word[i]) return false;
      continue;
    }
    if (letter != h.run.word[i]) return false;
    own++;
  }
  return own > 0;
}

/// Borrowed letters their owner has since taken away: they still show, faintly,
/// where your word uses them.
Map<int, String> ghostLetters(List<HeldRun> held, List<String?> cells, Map<int, String> family) => {
      for (final h in held)
        for (var i = 0; i < h.run.positions.length; i++)
          if (h.borrowed.contains(h.run.positions[i]) &&
              cells[h.run.positions[i]] == null &&
              !family.containsKey(h.run.positions[i]))
            h.run.positions[i]: h.run.word[i],
    };

/// The result of [settle]: which runs count, which don't, and which
/// letters are loose.
class BoardWords {
  /// Valid runs whose every letter is settled, plus kept runs (see
  /// [settle]). Only these count.
  final List<WordRun> settledRuns;

  /// Runs of 2+ letters that are not words.
  final List<WordRun> badRuns;

  /// Board indices of letters that are not settled: in a misspelled run,
  /// in a valid run that crosses one, or standing alone.
  final Set<int> looseCells;

  /// Every real word run on the board, settled or not.
  final List<WordRun> validRuns;

  /// Loose letters that are part of no real word at all (a lone letter, or
  /// the Q of CAT / AQ). Only these are ever sent back to the rack: a
  /// loose letter that is also part of a real word is shared and stays.
  final Set<int> strayCells;

  /// spec-19: for each run that uses family letters, the squares it borrows.
  final Map<WordRun, Set<int>> borrowed;

  /// Real words that don't touch the rest of the village (see [joinedOnly]).
  /// They are not settled: their letters are loose until joined.
  final List<WordRun> unjoinedRuns;

  const BoardWords(
    this.settledRuns,
    this.badRuns,
    this.looseCells, [
    this.validRuns = const [],
    this.strayCells = const {},
    this.borrowed = const {},
    this.unjoinedRuns = const [],
  ]);
}

/// Every word must join the rest of the village: of the groups of touching
/// letters (yours and [fixed] family letters together), the one holding most
/// of your letters is the village (a tie goes to the group nearest [home]: the
/// gold star, or the harbor), and a settled word in any other group is
/// unsure until it joins it. [exempt] words count wherever they stand (a
/// building that stood before this rule, or a word a family member's change
/// cut off: nothing they do can break your word).
BoardWords joinedOnly(
  BoardWords words,
  List<String?> cells,
  int w, {
  Map<int, String> fixed = const {},
  Iterable<WordRun> exempt = const [],
  int? home,
}) {
  if (words.settledRuns.isEmpty) return words;
  int far(int i) {
    if (home == null) return 0;
    final dr = i ~/ w - home ~/ w, dc = i % w - home % w;
    return dr * dr + dc * dc;
  }
  final near = <int>[];
  bool filled(int i) => i >= 0 && i < cells.length && (cells[i] != null || fixed.containsKey(i));
  final group = <int, int>{};
  final mineIn = <int>[];
  for (final start in cells.letterCells) {
    if (group.containsKey(start)) continue;
    final id = mineIn.length;
    var mine = 0;
    var closest = far(start);
    final stack = [start];
    group[start] = id;
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      if (cells[i] != null) {
        mine++;
        if (far(i) < closest) closest = far(i);
      }
      final col = i % w;
      for (final j in [if (col > 0) i - 1, if (col < w - 1) i + 1, i - w, i + w]) {
        if (filled(j) && !group.containsKey(j)) {
          group[j] = id;
          stack.add(j);
        }
      }
    }
    mineIn.add(mine);
    near.add(closest);
  }
  if (mineIn.length < 2) return words;
  var village = 0;
  for (var id = 1; id < mineIn.length; id++) {
    if (mineIn[id] > mineIn[village] || (mineIn[id] == mineIn[village] && near[id] < near[village])) village = id;
  }
  final free = exempt.toSet();
  final apart = [
    for (final r in words.settledRuns)
      if (!free.contains(r) && group[r.positions.firstWhere((p) => cells[p] != null, orElse: () => r.positions.first)] != village) r,
  ];
  if (apart.isEmpty) return words;
  final out = apart.toSet();
  return BoardWords(
    [for (final r in words.settledRuns) if (!out.contains(r)) r],
    words.badRuns,
    {
      ...words.looseCells,
      for (final r in apart)
        for (final p in r.positions)
          if (cells[p] != null) p,
    },
    words.validRuns,
    words.strayCells,
    {for (final e in words.borrowed.entries) if (!out.contains(e.key)) e.key: e.value},
    apart,
  );
}

/// Splits the board into settled and loose letters. A letter is settled
/// when every run through it (across and down, 2+ letters) is a real word
/// and it belongs to at least one such run. Everything else is loose.
///
/// A run in [kept] (a word that stood on an old village before this rule
/// existed) still counts as settled while its letters are unchanged, even
/// if one of them sits in a bad crossing, so a building already standing
/// never disappears. It earns nothing new: its rewards were paid before.
///
/// spec-19: [fixed] are family members' letters on squares you haven't filled.
/// Your words may spell through them. They are never loose, runs of theirs
/// alone are theirs to judge, and only runs with at least one of your letters
/// are returned. [held] are your words as they last counted: if what a family
/// member does would break one (a letter of theirs moved, lengthened it or met
/// it as a non-word) it counts as before, and none of your letters goes loose.
Future<BoardWords> settle(
  List<String?> cells,
  int w,
  int h,
  Future<bool> Function(String word) isValid, {
  List<WordRun> kept = const [],
  Map<int, String> fixed = const {},
  List<HeldRun> held = const [],
  int turn = 0,
}) async {
  assert(cells.length == w * h);
  final valid = <WordRun>[];
  final bad = <WordRun>[];
  final keptSet = kept.toSet();
  final holding = held.isEmpty ? const <HeldRun>[] : pruneHeld(held, cells);
  final family = {...ghostLetters(holding, cells, fixed), ...fixed};
  final board = family.isEmpty ? cells : List<String?>.of(cells);
  if (family.isNotEmpty) {
    family.forEach((i, letter) => board[i] ??= letter);
  }
  bool own(int i) => cells[i] != null;
  final heldCells = {
    for (final held in holding)
      for (final p in held.run.positions)
        if (own(p)) p,
  };

  for (final line in letterLines(board, w)) {
    final positions = line.cells;
    if (family.isNotEmpty && !positions.any(own)) continue; // a word of theirs alone
    final run = runInTurn(board, positions, line.isRow, turn);
    // A kept word counts even if the word list no longer has it (spec-23).
    if (keptSet.contains(run) || await isValid(run.word)) {
      valid.add(run);
    } else if (!(positions.any((i) => !own(i)) && positions.where(own).every(heldCells.contains))) {
      // Otherwise it is a clash a family member's letters made out of
      // words that already counted: it counts for nobody (spec-19).
      bad.add(run);
    }
  }

  // Your words that a family member's letters have broken apart or made longer
  // still count, as long as it wasn't one of your letters that did it.
  final survivors = <WordRun>{};
  final found = valid.toSet();
  for (final held in holding) {
    final r = held.run;
    if (found.contains(r)) continue;
    final isRow = runIsRow(r, turn);
    final step = isRow ? 1 : w;
    final lo = r.positions.first < r.positions.last ? r.positions.first : r.positions.last;
    final hi = r.positions.first < r.positions.last ? r.positions.last : r.positions.first;
    final before = lo - step, after = hi + step;
    final startsLine = isRow ? lo % w == 0 : lo < w;
    final endsLine = isRow ? hi % w == w - 1 : hi >= w * (h - 1);
    if ((!startsLine && own(before)) || (!endsLine && own(after))) continue;
    final theirDoing = r.positions.any((p) => !own(p)) ||
        (!startsLine && family.containsKey(before)) ||
        (!endsLine && family.containsKey(after));
    if (!theirDoing) continue;
    survivors.add(r);
    valid.add(r);
  }

  final tainted = <int>{for (final r in bad) ...r.positions};
  final inValid = <int>{for (final r in valid) ...r.positions};
  final loose = <int>{
    for (final i in cells.letterCells)
      if (tainted.contains(i) || !inValid.contains(i)) i,
  };
  final stray = <int>{for (final i in loose) if (!inValid.contains(i)) i};
  final settled = [
    for (final r in valid)
      if (!r.positions.any(loose.contains) || kept.contains(r) || survivors.contains(r)) r,
  ];
  final borrowed = <WordRun, Set<int>>{
    if (family.isNotEmpty || survivors.isNotEmpty)
      for (final r in settled)
        if (r.positions.any((p) => !own(p))) r: {for (final p in r.positions) if (!own(p)) p},
  };
  return BoardWords(settled, bad, loose, valid, stray, borrowed);
}

/// The [kept] runs whose letters are all still on the board exactly as they
/// were. Picking up or moving any letter of a kept run drops it, so from then
/// on it follows the normal settled rule.
List<WordRun> pruneKept(List<WordRun> kept, List<String?> cells) => [
      for (final r in kept)
        if (_stillThere(r, cells)) r,
    ];

bool _stillThere(WordRun r, List<String?> cells) {
  for (int i = 0; i < r.positions.length; i++) {
    final p = r.positions[i];
    if (p >= cells.length || cells[p] != r.word[i]) return false;
  }
  return true;
}

/// Moves the letters at [cells] from [board] to the player: into empty
/// base rack slots (index < [rackSize]) first, then into the letter bag.
/// None is ever lost: the player's own letters come back even to a full bag,
/// which then empties itself (see moveTile).
/// Pure: returns new lists and leaves the inputs alone.
({List<String?> board, List<String?> rack, List<String> bag, int count}) returnLoose(
  List<String?> board,
  List<String?> rack,
  List<String> bag,
  Set<int> cells, {
  required int rackSize,
}) {
  final newBoard = List<String?>.from(board);
  final newRack = List<String?>.from(rack);
  final newBag = List<String>.from(bag);
  var count = 0;
  for (final i in cells.toList()..sort()) {
    final letter = newBoard[i];
    if (letter == null) continue;
    newBoard[i] = null;
    var empty = -1;
    for (int j = 0; j < rackSize && j < newRack.length; j++) {
      if (newRack[j] == null) {
        empty = j;
        break;
      }
    }
    if (empty == -1) {
      newBag.add(letter);
    } else {
      newRack[empty] = letter;
    }
    count++;
  }
  return (board: newBoard, rack: newRack, bag: newBag, count: count);
}
