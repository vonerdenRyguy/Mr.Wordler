import '../explore/island_map.dart';
import '../game/word_runs.dart';
import '../settings/word_level.dart';

// ── Minimum word lengths by ring and level ────────────────────────────────────

/// Minimum word length required to clear fog in [ring] at [level].
///
/// A word that touches several rings must satisfy every ring's minimum; the
/// river has an additional crossing requirement checked by [isCrossing].
int minLength(Ring ring, WordLevel level) => switch (ring) {
      Ring.meadow => 3,
      Ring.forest => level == WordLevel.sprout ? 3 : 4,
      Ring.river => switch (level) {
          WordLevel.sprout => 4,
          WordLevel.explorer => 4,
          WordLevel.wordsmith => 5,
        },
      Ring.hills => switch (level) {
          WordLevel.sprout => 4,
          WordLevel.explorer => 5,
          WordLevel.wordsmith => 6,
        },
      Ring.mountains => switch (level) {
          WordLevel.sprout => 4,
          WordLevel.explorer => 5,
          WordLevel.wordsmith => 7,
        },
      Ring.coast => 999, // can't clear coast
    };

// ── Fog clearing ─────────────────────────────────────────────────────────────

/// How many cells to clear around each letter, by level. Wide enough that an
/// eight-letter word fits outward from the last letter of a village (Ryan,
/// 2026-12-15: it was hard to spell long words near the edge).
int clearRadius(WordLevel level) => level == WordLevel.sprout ? 7 : 6;

/// Whether placing [run] should clear fog.
///
/// A word clears fog when:
///   1. It is long enough for every non-coast, non-water ring it touches.
///   2. If it has any water cells, it is a valid [isCrossing] AND long enough
///      for the river ring minimum.
///
/// [ringAt] maps a board cell index to its [Ring].
/// [isWater] returns true for river cells.
bool wordClearsFog(
  WordRun run, {
  required Ring Function(int) ringAt,
  required bool Function(int) isWater,
  required WordLevel level,
}) {
  final len = run.word.length;
  var hasWater = false;

  for (final pos in run.positions) {
    final ring = ringAt(pos);
    if (ring == Ring.coast) return false; // can't clear coast; shouldn't happen
    if (isWater(pos)) {
      hasWater = true;
      continue; // river handled separately
    }
    if (len < minLength(ring, level)) return false;
  }

  if (hasWater) {
    if (!isCrossing(run, isWater: isWater)) return false;
    if (len < minLength(Ring.river, level)) return false;
  }

  return true;
}

// ── River crossing ────────────────────────────────────────────────────────────

/// Whether [run] is a valid river crossing — it contains at least 3 water
/// cells (the full width of the river along any cardinal axis).
///
/// River cells in a straight horizontal or vertical line are always exactly
/// 3 (Chebyshev distances 29, 30, 31 from home). A word that covers all 3
/// is a crossing; one that stops short is not.
bool isCrossing(WordRun run, {required bool Function(int) isWater}) {
  final waterCount = run.positions.where(isWater).length;
  return waterCount >= 3;
}

// ── XP calculation ────────────────────────────────────────────────────────────

/// Rare letters that each contribute +2 XP.
const _rareLetters = {'J', 'K', 'Q', 'V', 'X', 'Z'};

/// Extra XP for a long word: 5 letters +4, 6 +8, 7 +14, 8 or more +20.
int lengthBonus(int length) => switch (length) {
      <= 4 => 0,
      5 => 4,
      6 => 8,
      7 => 14,
      _ => 20,
    };

/// XP earned for placing [run]: only a word never spelled before pays, on any
/// squares (Ryan, 2026-12-31: the same word again must not count twice).
///
/// Rules (spec-15):
///   • 0 if [run.word] was spelled before (in [everWords]).
///   • +5 for the new word.
///   • 3 XP per letter on a never-used square.
///   • +2 for each J, K, Q, V, X, Z in the word (regardless of new/old square).
///   • The total is doubled when any run cell overlaps a golden square OR
///     [hasGoldenLetter] is true.
///
/// [everUsed] — board cell indices that have ever held a letter.
/// [everWords] — words the player has ever placed.
/// [goldenCells] — board cell indices that are golden squares.
/// [hasGoldenLetter] — the placed word used a golden letter tile.
int xpFor({
  required WordRun run,
  required Set<int> everUsed,
  required Set<String> everWords,
  required Set<int> goldenCells,
  required bool hasGoldenLetter,
}) {
  if (everWords.contains(run.word)) return 0;

  // The new word itself, and its letters on squares not used before.
  var xp = 5 + run.positions.where((p) => !everUsed.contains(p)).length * 3;

  // Rare-letter bonus.
  for (final letter in run.word.split('')) {
    if (_rareLetters.contains(letter)) xp += 2;
  }

  // Long-word bonus: a longer word takes more tiles and more thought, so it
  // pays more than the same cells spelled with short words.
  xp += lengthBonus(run.word.length);

  // Golden multiplier (any golden square in the run, or a golden tile used).
  final onGolden = run.positions.any((p) => goldenCells.contains(p));
  if (onGolden || hasGoldenLetter) xp *= 2;

  return xp;
}

// ── Notes for the UI ──────────────────────────────────────────────────────────

/// A human-readable note explaining why [run] did not clear fog.
/// Returns null when fog does clear (no note needed).
String? fogNote(
  WordRun run, {
  required Ring Function(int) ringAt,
  required bool Function(int) isWater,
  required WordLevel level,
}) {
  final len = run.word.length;
  var hasWater = false;
  Ring? strictestRing;

  for (final pos in run.positions) {
    final ring = ringAt(pos);
    if (isWater(pos)) {
      hasWater = true;
      continue;
    }
    final needed = minLength(ring, level);
    if (len < needed) {
      // Record the strictest (highest minimum) ring.
      if (strictestRing == null ||
          minLength(ring, level) > minLength(strictestRing, level)) {
        strictestRing = ring;
      }
    }
  }

  if (hasWater && !isCrossing(run, isWater: isWater)) {
    return 'Cross the whole river with ${minLength(Ring.river, level)} or more letters to clear the fog.';
  }

  if (strictestRing != null) {
    return 'Words of ${minLength(strictestRing, level)} or more letters clear the fog here.';
  }

  if (hasWater && len < minLength(Ring.river, level)) {
    return 'Cross the whole river with ${minLength(Ring.river, level)} or more letters to clear the fog.';
  }

  return null; // fog clears — no note
}
