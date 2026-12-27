import '../dictionary/word_list.dart';
import '../game/word_runs.dart';

// The Daily's Check button: is everything on the board a real word, and does it
// all join up? (The village asks more; see settle in game/word_runs.dart.)

/// Reads the word list ahead of time, so the first Check doesn't wait for it.
Future<void> initSpellCheck() => loadWordList();

class WordCheckResult {
  /// The real words, or, when some aren't real, only those.
  final List<String> words;
  final bool areValid;

  /// Every letter is part of one joined group of words.
  final bool areConnected;

  const WordCheckResult({
    required this.words,
    required this.areValid,
    required this.areConnected,
  });
}

class WordValidator {
  /// [isValid] defaults to the dictionary; tests can pass a fake.
  WordValidator([this._isValid]);

  final Future<bool> Function(String word)? _isValid;

  Future<bool> isValidWord(String word) => _isValid?.call(word) ?? isWord(word);

  /// Checks every word on [board], which holds only the board's squares (no
  /// rack), row by row.
  Future<WordCheckResult> findValidWords(List<String?> board, int boardWidth, int boardHeight) async {
    assert(board.length == boardWidth * boardHeight);
    final real = <String>[], notReal = <String>[];
    final realCells = <Set<int>>[];
    for (final line in letterLines(board, boardWidth)) {
      final word = line.cells.map((i) => board[i]!).join();
      if (await isValidWord(word)) {
        real.add(word);
        realCells.add(line.cells.toSet());
      } else {
        notReal.add(word);
      }
    }
    return WordCheckResult(
      words: notReal.isEmpty ? real : notReal,
      areValid: notReal.isEmpty,
      areConnected: _allLettersJoined(board, realCells),
    );
  }

  // True when the board is empty, or when every letter belongs to a word and
  // the words form a single group (words join by sharing a letter).
  static bool _allLettersJoined(List<String?> board, List<Set<int>> words) {
    final letters = board.where((letter) => letter != null).length;
    if (letters == 0) return true;
    if (words.isEmpty) return false;
    // Grow one group from the first word until nothing more joins it.
    final group = <int>{...words.first};
    var changed = true;
    while (changed) {
      changed = false;
      for (final w in words) {
        if (w.any(group.contains) && !group.containsAll(w)) {
          group.addAll(w);
          changed = true;
        }
      }
    }
    return group.length == letters;
  }
}
