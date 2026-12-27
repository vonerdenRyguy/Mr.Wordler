import 'grid_game_state.dart';
import 'tile_location.dart';

/// Where someone is in spelling a word Mr. W walks them through.
/// [at]: the letter they are on; [missing]: how many are still to come;
/// [spot]: what to tap next (null: the word is done); [placing]: the right
/// letter is held, so [spot] is its square.
typedef SpellAlong = ({int at, int missing, TileLocation? spot, bool placing});

/// The next tap for spelling [word] across the board from square [start], or
/// null when they are on their own way (that's fine) or a letter isn't there.
SpellAlong? spellAlong(GridGameState s, String word, int start, TileLocation? held) {
  for (var i = 0; i < s.boardCells.length; i++) {
    if (s.boardCells[i] == null) continue;
    final at = i - start;
    if (at < 0 || at >= word.length || s.boardCells[i] != word[at]) return null;
  }
  // The first letter still missing, whichever order they went in.
  final missing = [
    for (var i = 0; i < word.length; i++)
      if (s.boardCells[start + i] == null) i
  ];
  if (missing.isEmpty) return (at: word.length - 1, missing: 0, spot: null, placing: false);
  final rest = [...s.rackCells];
  for (final i in missing) {
    final at = rest.indexOf(word[i]);
    if (at < 0) return null;
    rest[at] = null;
  }
  final n = missing.first, placing = held != null && s.letterAt(held) == word[n];
  return (
    at: n,
    missing: missing.length,
    spot: placing ? TileLocation(TileZone.board, start + n) : TileLocation(TileZone.rack, s.rackCells.indexOf(word[n])),
    placing: placing,
  );
}
