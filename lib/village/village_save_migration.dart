import 'dart:math' as math;

import '../explore/fog.dart';
import '../game/word_runs.dart' show HeldRun, WordRun;
import '../letterra/planet.dart';
import '../letterra/slide.dart';
import '../villagers/village_book.dart';
import 'magic_word.dart' show magicWordFor;
import 'village_save.dart';

/// Every whole across or down run on [cells] that spells a building word,
/// wherever it stands (spec-22 E's kept buildings).
List<WordRun> buildingWordRuns(List<String?> cells, int width, int height) =>
    wholeRuns(cells, width, height, (w) => magicWordFor(w) != null);

/// Every whole across or down run of 2+ letters on [cells] whose word passes
/// [keep] (no dictionary needed).
List<WordRun> wholeRuns(List<String?> cells, int width, int height, bool Function(String word) keep) {
  final out = <WordRun>[];
  if (cells.length != width * height) return out;
  void line(int count, int Function(int i) at, bool across) {
    var run = <int>[];
    void flush() {
      if (run.length > 1) {
        final word = run.map((i) => cells[i]!).join();
        if (keep(word)) out.add(WordRun(word, run, across));
      }
      run = <int>[];
    }

    for (var i = 0; i < count; i++) {
      final idx = at(i);
      if (cells[idx] != null) {
        run.add(idx);
      } else {
        flush();
      }
    }
    flush();
  }

  for (var r = 0; r < height; r++) {
    line(width, (c) => r * width + c, true);
  }
  for (var c = 0; c < width; c++) {
    line(height, (r) => r * width + c, false);
  }
  return out;
}

/// Brings an older save up to the current format.
///
/// Version 1 → 2: the rack shrinks to [rackSize]. The first [rackSize]
/// letters (in slot order, skipping empties) stay in the rack; the rest
/// go back to the pool and leave dealtLetters. Board, pool order of
/// existing letters, landmarks, discovered words and lastCashedOutScore
/// are untouched.
///
/// Version 2 → 3 (spec-15): fog and explore state are initialised.
///   - [boardWidth] / [boardHeight]: board dimensions (default 500×500).
///   - [homeIndex]: board cell index of the village home spot (default
///     board centre). Used to compute which cells get pre-cleared.
///   - Fog is cleared in a Chebyshev-3 ring around every existing board
///     letter (the standard radius; not level-dependent on migration).
///   - [everUsed] is seeded from every currently occupied board cell.
///   - [foundSpecials], [shrines], [levelTreats] start empty; the
///     explore controller rewards specials already under old letters on
///     the first scan after migration.
///
/// Version 3 → 4 (spec-16): an empty villager book.
///
/// Version 4 → 5 (spec-17): only the version changes here. The village
/// screen does the one-time tidy of loose letters (it has the dictionary)
/// and records it as `tidiedLoose`.
///
/// Version 8 → 9 (spec-23): words standing on the board that the village
/// has spelled before become kept words, so a smaller word list never takes
/// one away.
///
/// Version 6 → 7 (spec-22 D): the planet grew, so a village that was already
/// on Letterra slides straight out with its harbor ([moveOutward]). A village
/// moved onto Letterra by this same call lands on the new harbor already.
VillageSaveData migrateVillageSave(
  VillageSaveData data, {
  required int rackSize,
  int boardWidth = 500,
  int boardHeight = 500,
  int? homeIndex,
  int? planetSlot,
}) {
  final cameIn = data.saveVersion;

  // ── v1 → v2 ─────────────────────────────────────────────────────────────
  if (data.saveVersion < 2) {
    final letters = data.rackCells.whereType<String>().toList();
    final kept = letters.take(rackSize).toList();
    final returned = letters.skip(rackSize).toList();

    final rack = <String?>[...kept, ...List<String?>.filled(rackSize - kept.length, null)];
    final dealt = List<String>.from(data.dealtLetters);
    for (final letter in returned) {
      dealt.remove(letter);
    }

    data = VillageSaveData(
      boardCells: data.boardCells,
      rackCells: rack,
      pool: [...data.pool, ...returned],
      dealtLetters: dealt,
      lastCashedOutScore: data.lastCashedOutScore,
      reachedLandmarks: data.reachedLandmarks,
      discoveredWords: data.discoveredWords,
      saveVersion: 2,
    );
  }

  // ── v2 → v3 ─────────────────────────────────────────────────────────────
  if (data.saveVersion < 3) {
    // Collect every occupied board cell.
    final occupiedCells = <int>[];
    for (var i = 0; i < data.boardCells.length; i++) {
      if (data.boardCells[i] != null) occupiedCells.add(i);
    }

    // Clear fog in a Chebyshev-3 radius around each occupied cell (the
    // non-Sprout default; we don't know the level at migration time).
    final fog = FogMap.empty(boardWidth: boardWidth, boardHeight: boardHeight)
        .clearAround(occupiedCells, radius: kClearRadiusMigration);

    data = VillageSaveData(
      boardCells: data.boardCells,
      rackCells: data.rackCells,
      pool: data.pool,
      dealtLetters: data.dealtLetters,
      lastCashedOutScore: data.lastCashedOutScore,
      reachedLandmarks: data.reachedLandmarks,
      discoveredWords: data.discoveredWords,
      saveVersion: 3,
      mapSeed: VillageSaveData.kDefaultMapSeed,
      mapVersion: VillageSaveData.kDefaultMapVersion,
      cleared: fog.toBase64(),
      everUsed: occupiedCells.toSet(),
      foundSpecials: const {},
      shrines: const {},
      levelTreats: const {},
    );
  }

  // ── v3 → v4 (spec-16) ───────────────────────────────────────────────────
  // Villagers start as an empty book; nothing else changes. A villager whose
  // square already holds a word joins on the village screen's first scan.
  if (data.saveVersion < 4) {
    data = data.copyWith(saveVersion: 4);
  }

  // ── v4 → v5 (spec-17) ───────────────────────────────────────────────────────────────────────
  if (data.saveVersion < 5) {
    data = data.copyWith(saveVersion: 5);
  }

  // ── v5 → v6 (spec-18) ───────────────────────────────────────────────────
  // The village moves onto Letterra: everything shifts so the old home cell
  // lands on harbor [planetSlot]. See [moveToLetterra].
  // Only when [planetSlot] is given; without it the version just moves on.
  if (data.saveVersion < 6 && planetSlot == null) {
    data = data.copyWith(saveVersion: 6);
  } else if (data.saveVersion < 6) {
    data = moveToLetterra(
      data,
      slot: planetSlot!,
      oldHome: homeIndex ?? (boardHeight ~/ 2) * boardWidth + boardWidth ~/ 2,
      boardWidth: boardWidth,
      boardHeight: boardHeight,
    );
  }

  // ── v6 → v7 (spec-22 D) ─────────────────────────────────────────────────
  if (data.saveVersion < 7) {
    data = cameIn == 6 && data.planetSlot != null
        ? moveOutward(data, slot: data.planetSlot!, boardWidth: boardWidth, boardHeight: boardHeight)
        : data.copyWith(saveVersion: 7);
  }

  // ── v7 → v8 (spec-22 E) ─────────────────────────────────────────────────
  // Every building word standing now stays a building wherever it is.
  if (data.saveVersion < 8) {
    data = data.copyWith(
      saveVersion: 8,
      keptBuildings: [...data.keptBuildings, ...buildingWordRuns(data.boardCells, boardWidth, boardHeight)],
    );
  }

  // ── v8 → v9 (spec-23) ─────────────────────────────────────────────────
  // The word list got smaller, so every word standing now that this village
  // has spelled before (its word history, its Journal, its kept words) is
  // kept: it keeps counting until a letter of it moves. Nothing moves.
  if (data.saveVersion < 9) {
    final known = {...data.everWords, ...data.discoveredWords, for (final r in data.keptRuns) r.word};
    final had = data.keptRuns.toSet();
    data = data.copyWith(
      saveVersion: 9,
      keptRuns: [
        ...data.keptRuns,
        for (final r in wholeRuns(data.boardCells, boardWidth, boardHeight, known.contains))
          if (!had.contains(r)) r,
      ],
    );
  }

  // ── v9 → v10 (spec-19) ───────────────────────────────────────────────────
  // Only the version: nothing is claimed or seen yet.
  if (data.saveVersion < 10) {
    data = data.copyWith(saveVersion: 10);
  }

  // ── spec-41: a village on a turned harbor is turned once, to stand its
  // harbor's way up (none existed before). Harbors 0, 1 and 7 are never
  // touched, so their saves read and write exactly as before.
  if (planetSlot != null && cameIn >= 6) {
    final quarters = (harborTurn(data.planetSlot ?? planetSlot) - data.turn) % 4;
    if (quarters != 0) {
      data = turnVillage(data, quarters).copyWith(turn: harborTurn(data.planetSlot ?? planetSlot), saveVersion: 11);
    }
  }

  // On Letterra: if any letter stands in the sea (an earlier build let old
  // words rest there), the village slides onto land.
  if (planetSlot != null && cameIn >= 6) {
    data = landOnShore(data, slot: data.planetSlot ?? planetSlot, boardWidth: boardWidth, boardHeight: boardHeight);
  }

  if (planetSlot != null && _neverBegun(data)) {
    data = data.copyWith(
      starStart: true,
      cleared: FogMap.empty(boardWidth: boardWidth, boardHeight: boardHeight)
          .clearAround([harborCell(data.planetSlot ?? planetSlot)], radius: kStartClearRadius).toBase64(),
    );
  }

  return data;
}

/// Version 5 → 6 (spec-18): shifts the whole board, the fog, the squares ever
/// used and each villager's home so the old home cell lands on harbor [slot].
/// Letters that now sit in the sea stay put as piers and still count. Found
/// specials are kept by id, so they stay found wherever the new map puts
/// them. A letter that would fall off the board goes back to the pool.
/// Running it on a v6 save changes nothing.
VillageSaveData moveToLetterra(
  VillageSaveData data, {
  required int slot,
  required int oldHome,
  int boardWidth = 500,
  int boardHeight = 500,
}) {
  if (data.saveVersion >= 6) return data;
  final newHome = harborCell(slot);
  final dRow = newHome ~/ boardWidth - oldHome ~/ boardWidth;
  final dCol = newHome % boardWidth - oldHome % boardWidth;
  final moved = shiftVillage(data, dRow, dCol, boardWidth: boardWidth, boardHeight: boardHeight);
  return landOnShore(
    moved.copyWith(saveVersion: 6, planetSlot: slot, migratedFrom: data.saveVersion),
    slot: slot,
    boardWidth: boardWidth,
    boardHeight: boardHeight,
  );
}

/// Where harbor [slot] was before spec-22 D made the planet bigger.
int oldHarborCell(int slot) {
  final a = slotAngle(slot);
  final r = (kLanternRow + kOldHarborDistance * math.cos(a)).round();
  final c = (kLanternCol + kOldHarborDistance * math.sin(a)).round();
  return r * kPlanetBoard + c;
}

/// spec-18's harbor distance.
const int kOldHarborDistance = 120;

/// Version 8 → 9 (spec-23): words standing on the board that the village
/// has spelled before become kept words, so a smaller word list never takes
/// one away.
///
/// Version 6 → 7 (spec-22 D): the whole village (board, fog, squares ever
/// used, villager homes, kept words) moves by exactly as much as its harbor
/// did, so every letter keeps its distance from the shore and its place next
/// to the port. Found things, regions reached, coins and XP are kept by name,
/// not by square, so nothing else changes. Running it on a v7 save changes
/// nothing.
VillageSaveData moveOutward(
  VillageSaveData data, {
  required int slot,
  int boardWidth = 500,
  int boardHeight = 500,
}) {
  if (data.saveVersion >= 7) return data;
  final from = oldHarborCell(slot), to = harborCell(slot);
  final moved = shiftVillage(
    data,
    to ~/ boardWidth - from ~/ boardWidth,
    to % boardWidth - from % boardWidth,
    boardWidth: boardWidth,
    boardHeight: boardHeight,
  );
  return landOnShore(moved.copyWith(saveVersion: 7), slot: slot, boardWidth: boardWidth, boardHeight: boardHeight);
}

/// Whether any letter of [data] sits in the sea (the Deep, or the bay of a
/// harbor neither it nor its family holds).
bool hasLettersInSea(VillageSaveData data, {required int slot, int boardWidth = 500}) {
  final land = {slot, ...data.landSlots};
  for (var i = 0; i < data.boardCells.length; i++) {
    if (data.boardCells[i] != null && isSeaFor(i ~/ boardWidth, i % boardWidth, land)) return true;
  }
  return false;
}

/// spec-19: slides the village, as one piece, from its harbor to harbor [to]
/// in its family. Every letter, villager home, kept word, kept building and
/// bit of cleared fog moves by the same amount; it lands on land, and one
/// square clear of [familyLetters]. Nothing turns, so every word still reads
/// the same way. Running it again changes nothing.
VillageSaveData moveToHarbor(
  VillageSaveData data,
  int to, {
  Set<int> landSlots = const {},
  Set<int> familyLetters = const {},
}) {
  final from = data.planetSlot ?? 0;
  final land = {...landSlots, to};
  // spec-41: a harbor with a turn of its own gets the village turned, round
  // its letters' middle, before it slides. Harbors 0, 1 and 7 have no turn, so
  // nothing about their moves changes.
  final quarters = (harborTurn(to) - data.turn) % 4;
  if (quarters != 0) {
    data = turnVillage(data, quarters).copyWith(turn: harborTurn(to), saveVersion: 11);
  }
  if (from == to) {
    final all = {...data.landSlots, ...land};
    return all.length == data.landSlots.length ? data : data.copyWith(landSlots: all);
  }
  final letters = [
    for (var i = 0; i < data.boardCells.length; i++)
      if (data.boardCells[i] != null) i,
  ];
  final cleared = data.cleared == null ? null : FogMap.fromBase64(data.cleared!);
  final by = slideOffset(
    letters: letters,
    from: from,
    to: to,
    landSlots: land,
    avoid: familyLetters,
    keepOnBoard: [
      ...data.everUsed,
      for (final v in data.villagers.villagers) v.cell,
      if (cleared != null)
        for (var i = 0; i < kPlanetBoard * kPlanetBoard; i++)
          if (cleared.isCleared(i)) i,
    ],
  );
  return shiftVillage(data, by.dRow, by.dCol).copyWith(planetSlot: to, landSlots: land);
}

/// Moves the whole village (board, fog, squares ever used, villager homes and
/// kept words) so every letter stands on land. Letters never rest on the water:
/// the village slides inland (from its harbor towards the Lantern) by the
/// smallest amount that clears the sea. A village with no letters in the sea is
/// returned unchanged, so this is safe to run on every load.
VillageSaveData landOnShore(
  VillageSaveData data, {
  required int slot,
  int boardWidth = 500,
  int boardHeight = 500,
}) {
  if (!hasLettersInSea(data, slot: slot, boardWidth: boardWidth)) return data;
  final letters = [
    for (var i = 0; i < data.boardCells.length; i++)
      if (data.boardCells[i] != null) i,
  ];
  final land = {slot, ...data.landSlots};
  final angle = slotAngle(slot);
  for (var up = 1; up <= 200; up++) {
    final dRow = (-up * math.cos(angle)).round(), dCol = (-up * math.sin(angle)).round();
    var ok = true;
    for (final i in letters) {
      final r = i ~/ boardWidth + dRow, c = i % boardWidth + dCol;
      if (r < 0 || isSeaFor(r, c, land)) {
        ok = false;
        break;
      }
    }
    if (ok) return shiftVillage(data, dRow, dCol, boardWidth: boardWidth, boardHeight: boardHeight);
  }
  return data;
}

/// Shifts everything that has a place on the board by ([dRow], [dCol]).
/// A letter that would fall off the board goes back to the pool.
VillageSaveData shiftVillage(
  VillageSaveData data,
  int dRow,
  int dCol, {
  int boardWidth = 500,
  int boardHeight = 500,
}) {
  int? shift(int idx) {
    final r = idx ~/ boardWidth + dRow, c = idx % boardWidth + dCol;
    if (r < 0 || c < 0 || r >= boardHeight || c >= boardWidth) return null;
    return r * boardWidth + c;
  }

  // A villager is never lost: one who would fall off the board stops at its
  // edge.
  int atEdge(int idx) =>
      (idx ~/ boardWidth + dRow).clamp(0, boardHeight - 1) * boardWidth +
      (idx % boardWidth + dCol).clamp(0, boardWidth - 1);
  final fog = data.cleared == null
      ? null
      : FogMap.fromBase64(data.cleared!, boardWidth: boardWidth, boardHeight: boardHeight)
          .shifted(dRow, dCol)
          .toBase64();
  return _remapVillage(data, shift, atEdge, fog, boardWidth: boardWidth, boardHeight: boardHeight);
}

/// spec-41: turns the village [quarters] quarter turns counter-clockwise round
/// the middle of its letters, so a word that read across still reads across in
/// the new harbor's turn (see `readingOf`). Letters, squares ever used,
/// villager homes, kept and held words turn; cleared fog stays where it was,
/// with fog cleared round every turned letter. Nothing else changes.
VillageSaveData turnVillage(VillageSaveData data, int quarters, {int boardWidth = 500, int boardHeight = 500}) {
  final q = quarters % 4;
  if (q == 0) return data;
  var minR = boardHeight, maxR = -1, minC = boardWidth, maxC = -1;
  for (var i = 0; i < data.boardCells.length; i++) {
    if (data.boardCells[i] == null) continue;
    final r = i ~/ boardWidth, c = i % boardWidth;
    minR = math.min(minR, r);
    maxR = math.max(maxR, r);
    minC = math.min(minC, c);
    maxC = math.max(maxC, c);
  }
  if (maxR < 0) return data;
  final pr = (minR + maxR) ~/ 2, pc = (minC + maxC) ~/ 2;
  (int, int) spin(int r, int c) {
    var dr = r - pr, dc = c - pc;
    for (var k = 0; k < q; k++) {
      final nr = -dc;
      dc = dr;
      dr = nr;
    }
    return (pr + dr, pc + dc);
  }

  int? turned(int idx) {
    final (r, c) = spin(idx ~/ boardWidth, idx % boardWidth);
    if (r < 0 || c < 0 || r >= boardHeight || c >= boardWidth) return null;
    return r * boardWidth + c;
  }

  int atEdge(int idx) {
    final (r, c) = spin(idx ~/ boardWidth, idx % boardWidth);
    return r.clamp(0, boardHeight - 1) * boardWidth + c.clamp(0, boardWidth - 1);
  }

  final lettersNow = <int>[
    for (var i = 0; i < data.boardCells.length; i++)
      if (data.boardCells[i] != null && turned(i) != null) turned(i)!,
  ];
  final fog = FogMap.fromBase64(data.cleared ?? FogMap.empty(boardWidth: boardWidth, boardHeight: boardHeight).toBase64(),
          boardWidth: boardWidth, boardHeight: boardHeight)
      .clearAround(lettersNow, radius: 1)
      .toBase64();
  return _remapVillage(data, turned, atEdge, fog, boardWidth: boardWidth, boardHeight: boardHeight);
}

VillageSaveData _remapVillage(
  VillageSaveData data,
  int? Function(int idx) shift,
  int Function(int idx) atEdge,
  String? fog, {
  required int boardWidth,
  required int boardHeight,
}) {
  final board = List<String?>.filled(data.boardCells.length, null);
  final pool = List<String>.from(data.pool);
  final dealt = List<String>.from(data.dealtLetters);
  for (var i = 0; i < data.boardCells.length; i++) {
    final letter = data.boardCells[i];
    if (letter == null) continue;
    final to = shift(i);
    if (to == null) {
      pool.add(letter);
      dealt.remove(letter);
    } else {
      board[to] = letter;
    }
  }

  final used = {
    for (final i in data.everUsed)
      if (shift(i) case final n?) n,
  };

  final villagers = VillagerBook([
    for (final v in data.villagers.villagers) v.moved(shift(v.cell) ?? atEdge(v.cell)),
  ]);

  // Words kept from before the real-words rule move with the board.
  final kept = <WordRun>[];
  for (final r in data.keptRuns) {
    final moved = [for (final i in r.positions) shift(i)];
    if (moved.contains(null)) continue;
    kept.add(WordRun(r.word, moved.cast<int>(), r.across));
  }

  List<WordRun> moveRuns(List<WordRun> runs) => [
        for (final r in runs)
          if (![for (final i in r.positions) shift(i)].contains(null))
            WordRun(r.word, [for (final i in r.positions) shift(i)!], r.across),
      ];

  // spec-19: held words move with their letters, borrowed squares and all.
  final held = <HeldRun>[];
  for (final h in data.held) {
    final positions = [for (final i in h.run.positions) shift(i)];
    if (positions.contains(null)) continue;
    held.add(HeldRun(
      WordRun(h.run.word, positions.cast<int>(), h.run.across),
      borrowed: {for (final i in h.borrowed) if (shift(i) case final n?) n},
      mine: h.mine,
    ));
  }

  return data.copyWith(
    held: held,
    keptRuns: kept,
    keptBuildings: moveRuns(data.keptBuildings),
    boardCells: board,
    pool: pool,
    dealtLetters: dealt,
    cleared: fog,
    everUsed: used,
    villagers: villagers,
  );
}

/// How far round its harbor a brand-new village is clear of fog.
const kStartClearRadius = 6;

/// A saved village with no letter on it, none ever used and no fog cleared:
/// an old save that was opened and never built in. It has nowhere to put a
/// first word, so it starts like a new village.
bool _neverBegun(VillageSaveData data) {
  if (data.everUsed.isNotEmpty || data.boardCells.any((c) => c != null)) return false;
  final cleared = data.cleared;
  return cleared == null || FogMap.fromBase64(cleared).clearedCount == 0;
}

/// Fixed radius used when initialising fog from an existing v2 save.
/// Does not depend on the player's level (which is unknown at migration time).
const kClearRadiusMigration = 3;
