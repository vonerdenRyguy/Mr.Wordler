import '../game/word_runs.dart' show readingOf;
import '../letterra/planet.dart';
import 'block_homes.dart';

// Where a bigger house would fit (spec-45): when villagers ask for one, Build
// marks a spot next to letters you have, and only one where real words can fill
// it. Any other spot counts as well.

/// Letters to try, the easy ones first (no J, Q, X or Z).
const _letters = 'EAOISTRNLDHUCMPYGBWFKV';

/// A block for a home of at least [kind] near square [near]: the one that needs
/// the fewest new letters and can be filled in several ways. [open] says whether
/// a letter may be put on a square, [words] are the real words (lowercase), and
/// [turn] is how the board is read; [avoid] are squares the block may not cover. Null when nothing close by works.
BlockHome? housePlot({
  required List<String?> board,
  required Set<String> words,
  required HomeKind kind,
  required int near,
  required bool Function(int cell) open,
  Set<int> avoid = const {},
  int turn = 0,
}) {
  final (rows, cols) = switch (kind) {
    HomeKind.cottage => (2, 2),
    HomeKind.longhouse => (2, 3),
    HomeKind.manor => (3, 3),
    HomeKind.greatHall => (3, 4),
    HomeKind.palace => (4, 4),
  };
  final row = near ~/ kPlanetBoard, col = near % kPlanetBoard;
  final spots = <({BlockHome block, List<int> empty, int far})>[];
  for (final (h, w) in {(rows, cols), (cols, rows)}) {
    for (var r = row - 9; r <= row + 9; r++) {
      for (var c = col - 9; c <= col + 9; c++) {
        if (r < 1 || c < 1 || r + h >= kPlanetBoard || c + w >= kPlanetBoard) continue;
        final block = BlockHome(cell: r * kPlanetBoard + c, rows: h, cols: w);
        if (avoid.isNotEmpty && block.cells.any(avoid.contains)) continue;
        final empty = [for (final i in block.cells) if (board[i] == null) i];
        // Something to build on, and little enough to do.
        if (empty.isEmpty || empty.length == h * w || empty.length > 5 || !empty.every(open)) continue;
        spots.add((block: block, empty: empty, far: (r - row).abs() + (c - col).abs()));
      }
    }
  }
  spots.sort((a, b) => a.empty.length != b.empty.length ? a.empty.length - b.empty.length : a.far - b.far);

  final reading = _Reading(board, words, turn);
  BlockHome? best;
  var most = 0, work = 160000;
  for (final s in spots.take(60)) {
    final (ways, tried) = reading.waysToFill(s.empty, 12, work.clamp(0, 9000));
    work -= tried;
    if (ways > most) {
      most = ways;
      best = s.block;
    }
    if (ways >= 12 || work <= 0) break;
  }
  return best;
}

class _Reading {
  _Reading(this.board, this.words, int turn)
      : _back = {for (final row in const [true, false]) row: readingOf(row, turn).reversed};
  final List<String?> board;
  final Set<String> words;
  final Map<bool, bool> _back;
  final _put = <int, String>{};
  final _open = <int>{};

  /// How many ways there are to fill [empty] with real words only, up to
  /// [enough], and how many letters were tried (at most about [limit]).
  (int, int) waysToFill(List<int> empty, int enough, int limit) {
    _put.clear();
    _open
      ..clear()
      ..addAll(empty);
    var ways = 0, tried = 0;
    void fill(int n) {
      if (n == empty.length) {
        ways++;
        return;
      }
      final at = empty[n];
      _open.remove(at);
      for (var i = 0; i < _letters.length && ways < enough && tried < limit; i++) {
        tried++;
        _put[at] = _letters[(i + n * 5) % _letters.length];
        if (_real(at, true) && _real(at, false)) fill(n + 1);
      }
      _put.remove(at);
      _open.add(at);
    }

    fill(0);
    return (ways, tried);
  }

  // Whether the line through [at] is a word, or not finished yet.
  bool _real(int at, bool isRow) {
    final step = isRow ? 1 : kPlanetBoard;
    var first = at;
    while (_letter(first - step) != null || _open.contains(first - step)) {
      first -= step;
    }
    final line = StringBuffer(), letters = <String>[];
    for (var i = first;; i += step) {
      if (_open.contains(i)) return true;
      final l = _letter(i);
      if (l == null) break;
      letters.add(l);
    }
    if (letters.length < 2) return true;
    line.writeAll(_back[isRow]! ? letters.reversed : letters);
    return words.contains(line.toString().toLowerCase());
  }

  String? _letter(int i) => i < 0 || i >= board.length ? null : _put[i] ?? board[i];
}
