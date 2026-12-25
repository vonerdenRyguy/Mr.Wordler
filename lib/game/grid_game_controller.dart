import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../components/bananagramsTiles.dart';
import '../components/valid_word_check.dart';
import 'balanced_draw.dart';
import 'grid_config.dart';
import 'grid_game_state.dart';
import 'tile_location.dart';
import 'word_runs.dart';

// Shared game logic for every grid-based mode (Free Play, Time Attack,
// Daily Estate Challenge, Theme Rush, Infinite Estate). Holds no
// BuildContext/UI state -- just the board/rack/pool and the operations a
// player can perform on them. UI-specific behavior (timers, win/lose
// screens, rewards) lives in each mode's screen, built on top of this.
class GridGameController extends StateNotifier<GridGameState> {
  GridGameController(GridConfig config, {Random? random})
      : _random = random ?? Random(),
        super(_initialState(config));

  final WordValidator _validator = WordValidator();
  final Random _random;

  /// spec-41: the harbor's quarter turns; words are read in it. 0 = as always.
  int readingTurn = 0;

  static GridGameState _initialState(GridConfig config) {
    final fixedRack = config.initialRack;
    if (fixedRack != null) {
      assert(fixedRack.length == config.rackSize, 'initialRack must hold rackSize letters');
      // A fixed set of letters and nothing to draw from (the Daily).
      return GridGameState(
        config: config,
        boardCells: List<String?>.filled(config.boardCellCount, null),
        rackCells: List<String?>.from(fixedRack),
        pool: const [],
        dealtLetters: List<String>.from(fixedRack),
      );
    }

    final pool = LetterGenerator.generateLetters(
      config.totalPoolSize,
      seed: config.randomSeed,
    );
    final dealt = pool.sublist(0, config.rackSize);
    final remainingPool = pool.sublist(config.rackSize);

    return GridGameState(
      config: config,
      boardCells: List<String?>.filled(config.boardCellCount, null),
      rackCells: List<String?>.from(dealt),
      pool: remainingPool,
      dealtLetters: List<String>.from(dealt),
    );
  }

  List<String?> _cellsFor(TileZone zone) =>
      zone == TileZone.board ? state.boardCells : state.rackCells;

  // Moves a tile from one slot to another (board<->board, rack<->rack, or
  // board<->rack). No-ops if `from` is empty or `to` is already occupied.
  void moveTile(TileLocation from, TileLocation to) {
    if (from.zone == TileZone.bag || to.zone == TileZone.bag) return _moveWithBag(from, to);
    final fromCells = List<String?>.from(_cellsFor(from.zone));
    final letter = fromCells[from.index];
    if (letter == null) return;

    final sameZone = from.zone == to.zone;
    final toCells = sameZone ? fromCells : List<String?>.from(_cellsFor(to.zone));
    if (toCells[to.index] != null) return;

    fromCells[from.index] = null;
    toCells[to.index] = letter;

    List<String?> board = state.boardCells;
    List<String?> rack = state.rackCells;
    if (from.zone == TileZone.board) board = fromCells;
    if (from.zone == TileZone.rack) rack = fromCells;
    if (to.zone == TileZone.board) board = toCells;
    if (to.zone == TileZone.rack) rack = toCells;

    // Infinite Estate: refilling a rack slot the instant its tile leaves
    // for the board keeps the rack at a constant size forever. Bonus slots
    // (index >= rackSize, see drawBonusLetter) are the exception: a bonus
    // letter is one extra letter, not a permanently bigger rack, so its
    // slot is never refilled -- it just goes away once it's empty.
    if (state.config.refillRackOnPlace &&
        from.zone == TileZone.rack &&
        to.zone == TileZone.board &&
        from.index < state.config.rackSize &&
        rack.whereType<String>().length < state.config.rackSize &&
        (state.bag.isNotEmpty || state.pool.isNotEmpty)) {
      // The bag keeps its letters for the player to use; only with nothing
      // left to deal does the rack fill up from it.
      if (state.pool.isEmpty) {
        final newBag = List<String>.from(state.bag);
        rack = List<String?>.from(rack);
        rack[from.index] = newBag.removeAt(0);
        state = state.copyWith(boardCells: board, rackCells: rack, bag: newBag);
        return;
      }
      final newPool = List<String>.from(state.pool);
      // `rack` still has this slot empty, which is exactly what
      // drawBalanced expects.
      final drawn = _drawRefill(newPool, rack);
      rack = List<String?>.from(rack);
      rack[from.index] = drawn;
      state = state.copyWith(
        boardCells: board,
        rackCells: rack,
        pool: newPool,
        dealtLetters: [...state.dealtLetters, drawn],
      );
      return;
    }

    state = state.copyWith(boardCells: board, rackCells: _trimEmptyBonusSlots(rack));
  }

  // A bag letter goes onto an empty board square or into the rack; a rack
  // letter and a bag letter dropped on each other trade places. Nothing is
  // dealt for it: the bag just gets smaller.
  void _moveWithBag(TileLocation from, TileLocation to) {
    if (from.zone == TileZone.board || to.zone == from.zone) return;
    if (to.zone != TileZone.board) {
      final (bagAt, rackAt) = from.zone == TileZone.bag ? (from.index, to.index) : (to.index, from.index);
      swapBagWithRack(bagAt, rackAt);
      return;
    }
    if (from.index >= state.bag.length || state.boardCells[to.index] != null) return;
    final bag = List<String>.from(state.bag);
    final board = List<String?>.from(state.boardCells);
    board[to.index] = bag.removeAt(from.index);
    state = state.copyWith(boardCells: board, bag: bag);
  }

  // Drops empty bonus slots (index >= rackSize) off the end of the rack,
  // so a used-up bonus letter's slot disappears instead of lingering as a
  // permanently empty gap. Only trailing slots are removed, so no other
  // tile's index ever shifts.
  List<String?> _trimEmptyBonusSlots(List<String?> rack) {
    final base = state.config.rackSize;
    if (rack.length <= base || rack.last != null) return rack;
    final trimmed = List<String?>.from(rack);
    while (trimmed.length > base && trimmed.last == null) {
      trimmed.removeLast();
    }
    return trimmed;
  }

  // Mutates `pool` (removing the drawn letter) and returns it.
  String _drawRandomLetter(List<String> pool) {
    pool.shuffle();
    return pool.removeLast();
  }

  // One refill draw for a rack slot. `rack` must have that slot empty.
  String _drawRefill(List<String> pool, List<String?> rack) =>
      state.config.balancedRefill ? drawBalanced(pool, rack, _random) : _drawRandomLetter(pool);

  // Infinite Estate's "Swap letters": every base rack slot (index <
  // rackSize) holding a letter and not in `keepIndices` (the player's
  // pins) goes back to the pool, and is refilled one at a time. Bonus
  // slots are left alone. New letters are drawn before the old ones go
  // back into the pool, so a swap never just hands back what it took
  // (unless the pool would otherwise run dry). Returns false, changing
  // nothing, if the pool is empty or there's nothing to swap. Paying for
  // it is the caller's job, and only after this returns true.
  bool swapRack({required Set<int> keepIndices}) {
    if (state.pool.isEmpty) return false;
    final base = state.config.rackSize;
    final rack = List<String?>.from(state.rackCells);
    final swapIndices = [
      for (int i = 0; i < base && i < rack.length; i++)
        if (rack[i] != null && !keepIndices.contains(i)) i,
    ];
    if (swapIndices.isEmpty) return false;

    final returned = <String>[];
    for (final i in swapIndices) {
      returned.add(rack[i]!);
      rack[i] = null;
    }
    final dealt = List<String>.from(state.dealtLetters);
    for (final letter in returned) {
      dealt.remove(letter);
    }

    final pool = List<String>.from(state.pool);
    for (final i in swapIndices) {
      if (pool.isEmpty) {
        pool.addAll(returned);
        returned.clear();
      }
      final drawn = _drawRefill(pool, rack);
      rack[i] = drawn;
      dealt.add(drawn);
    }
    pool.addAll(returned);

    state = state.copyWith(rackCells: rack, pool: pool, dealtLetters: dealt);
    return true;
  }

  /// Makes sure [word] can be spelled from the first rack slots, trading each
  /// letter with the pool so no letter is made or lost. Changes nothing if the
  /// pool lacks one. (A brand-new village only.)
  void dealFirst(String word) {
    final rack = List<String?>.from(state.rackCells);
    final pool = List<String>.from(state.pool);
    final dealt = List<String>.from(state.dealtLetters);
    if (word.length > rack.length) return;
    for (var i = 0; i < word.length; i++) {
      final here = rack[i];
      if (here == word[i]) continue;
      final at = rack.indexOf(word[i], i);
      if (at > i) {
        rack[at] = here;
      } else {
        if (!pool.remove(word[i])) return;
        if (here != null) {
          pool.add(here);
          dealt.remove(here);
        }
        dealt.add(word[i]);
      }
      rack[i] = word[i];
    }
    state = state.copyWith(rackCells: rack, pool: pool, dealtLetters: dealt);
  }

  // Fills any empty base rack slot (index < rackSize) from the pool, e.g.
  // right after a migrated save that held fewer letters than the rack
  // size, so the player opens to a full rack. No-op if nothing is empty.
  void fillEmptyBaseRackSlots() {
    final base = state.config.rackSize;
    final rack = List<String?>.from(state.rackCells);
    final pool = List<String>.from(state.pool);
    final bag = List<String>.from(state.bag);
    final drawnLetters = <String>[];
    var changed = false;
    for (int i = 0; i < base && i < rack.length; i++) {
      if (rack[i] != null) continue;
      if (pool.isEmpty) {
        if (bag.isEmpty) break;
        rack[i] = bag.removeAt(0);
        changed = true;
        continue;
      }
      final drawn = _drawRefill(pool, rack);
      rack[i] = drawn;
      drawnLetters.add(drawn);
      changed = true;
    }
    if (!changed) return;
    state = state.copyWith(
      rackCells: rack,
      pool: pool,
      bag: bag,
      dealtLetters: [...state.dealtLetters, ...drawnLetters],
    );
  }

  // Trades one rack tile back into the pool for 3 fresh ones (classic
  // Bananagrams "dump"). Returns false (and changes nothing) if there
  // aren't at least 3 open rack slots to receive the new letters, matching
  // the original single-mode rule.
  bool tradeIn(int rackIndex) {
    final letter = state.rackCells[rackIndex];
    if (letter == null) return false;

    final rack = List<String?>.from(state.rackCells);
    rack[rackIndex] = null;
    final openSlots = rack.where((c) => c == null).length;
    if (openSlots < 3) return false;

    final pool = List<String>.from(state.pool)..add(letter);
    pool.shuffle();

    final dealt = List<String>.from(state.dealtLetters)..remove(letter);

    final newLetters = <String>[];
    for (int i = 0; i < 3 && pool.isNotEmpty; i++) {
      newLetters.add(pool.removeLast());
    }
    final emptyIndices = [
      for (int i = 0; i < rack.length; i++)
        if (rack[i] == null) i,
    ];
    for (int i = 0; i < newLetters.length && i < emptyIndices.length; i++) {
      rack[emptyIndices[i]] = newLetters[i];
    }
    dealt.addAll(newLetters);

    state = state.copyWith(rackCells: rack, pool: pool, dealtLetters: dealt);
    return true;
  }

  // Draws one extra letter from the pool -- a pure bonus, no cost. Goes
  // into the first empty rack slot if there is one; otherwise (always the
  // case in Infinite Estate, whose rack refills itself and so is never
  // short) a new bonus slot is added to the end of the rack, so the reward
  // actually arrives instead of silently doing nothing. Returns whether a
  // letter was drawn: false only if the pool is empty, so callers can
  // avoid using up a one-time reward that gave the player nothing. Also
  // false when the letter would have to wait in a full bag.
  // Generic, not landmark-specific: any mode/event that wants to hand the
  // player a free letter can use this.
  bool drawBonusLetter() {
    if (state.pool.isEmpty) return false;
    final rack = List<String?>.from(state.rackCells);
    final emptyIndex = _firstEmptyBaseSlot(rack);
    if (emptyIndex == -1 && state.bag.length >= kBagSize) return false;

    final pool = List<String>.from(state.pool)..shuffle();
    final drawn = pool.removeLast();
    var bag = state.bag;
    if (emptyIndex == -1) {
      bag = [...bag, drawn];
    } else {
      rack[emptyIndex] = drawn;
    }

    state = state.copyWith(
      rackCells: rack,
      pool: pool,
      bag: bag,
      dealtLetters: [...state.dealtLetters, drawn],
    );
    return true;
  }

  int _firstEmptyBaseSlot(List<String?> rack) {
    for (int i = 0; i < state.config.rackSize && i < rack.length; i++) {
      if (rack[i] == null) return i;
    }
    return -1;
  }

  // Adds a given letter (a gift from the family, spec-10). It doesn't come
  // from the pool. It takes an empty rack slot if there is one; otherwise
  // it waits in the letter bag (spec-17), so the rack never grows. Returns
  // the rack index it went to, or -1 when it went to the bag. A gift always
  // arrives: a full bag's oldest letter goes back to the pool to make room.
  int addGiftLetter(String letter) {
    final rack = List<String?>.from(state.rackCells);
    final slot = _firstEmptyBaseSlot(rack);
    if (slot == -1) {
      final bag = [...state.bag, letter], dealt = [...state.dealtLetters, letter];
      if (state.bag.length >= kBagSize) {
        final oldest = bag.removeAt(0);
        dealt.remove(oldest);
        state = state.copyWith(bag: bag, pool: [...state.pool, oldest], dealtLetters: dealt);
      } else {
        state = state.copyWith(bag: bag, dealtLetters: dealt);
      }
      return -1;
    }
    rack[slot] = letter;
    state = state.copyWith(rackCells: rack, dealtLetters: [...state.dealtLetters, letter]);
    return slot;
  }

  // Shrine of Plenty: with nothing in the letter bag, one letter from the pool
  // (picked like a refill) waits there. Never piles up. Returns false when
  // nothing was added.
  bool addPlentyLetter() {
    if (state.bag.isNotEmpty || state.pool.isEmpty) return false;
    final pool = List<String>.from(state.pool);
    final drawn = _drawRefill(pool, state.rackCells);
    state = state.copyWith(pool: pool, bag: [drawn], dealtLetters: [...state.dealtLetters, drawn]);
    return true;
  }

  // Swaps a bag letter with a rack letter (or, for an empty slot, just
  // moves it in). Returns false when either index is out of range.
  bool swapBagWithRack(int bagIndex, int rackIndex) {
    if (bagIndex < 0 || bagIndex >= state.bag.length) return false;
    if (rackIndex < 0 || rackIndex >= state.rackCells.length) return false;
    final bag = List<String>.from(state.bag);
    final rack = List<String?>.from(state.rackCells);
    final incoming = bag.removeAt(bagIndex);
    final outgoing = rack[rackIndex];
    rack[rackIndex] = incoming;
    if (outgoing != null) bag.add(outgoing);
    state = state.copyWith(rackCells: rack, bag: bag);
    return true;
  }

  // Replaces the current board/rack/pool wholesale, e.g. to resume a
  // previously-saved session (Infinite Estate's persisted village).
  // Ignored (no-op) if the saved shapes don't match this controller's
  // config -- e.g. an old save from before a board-size change -- so a
  // stale save can't corrupt a fresh session; the caller should treat a
  // no-op as "nothing to restore" and fall back to a fresh board.
  void restoreState({
    required List<String?> boardCells,
    required List<String?> rackCells,
    required List<String> pool,
    required List<String> dealtLetters,
    List<String> bag = const [],
  }) {
    if (boardCells.length != state.config.boardCellCount) return;
    if (rackCells.length < state.config.rackSize) return;
    // Letters past the base rack (older saves let the rack grow) go to the
    // bag, so the rack never takes over the screen. Nothing is lost.
    final base = state.config.refillRackOnPlace ? state.config.rackSize : rackCells.length;
    final fixedRack = List<String?>.from(rackCells.take(base));
    final extra = [
      for (final c in rackCells.skip(base))
        if (c != null) c,
    ];
    state = state.copyWith(
      boardCells: boardCells,
      rackCells: fixedRack,
      pool: pool,
      dealtLetters: dealtLetters,
      bag: [...bag, ...extra],
    );
  }

  Future<WordCheckResult> checkWords({Future<bool> Function(String word)? isValid}) {
    final validator = isValid == null ? _validator : WordValidator(isValid);
    return validator.findValidWords(
      state.boardCells,
      state.config.boardWidth,
      state.config.boardHeight,
    );
  }

  // Every valid word currently on the board, freshly re-scanned, mapped to
  // its tile positions. Generic (no notion of "magic words" -- that's a
  // Village-specific concept layered on top by callers, e.g.
  // lib/village/, so the shared engine stays mode-agnostic).
  // Every valid word on the board as its own WordRun, repeats included
  // (unlike currentWordPositions, where a second copy of a word
  // overwrites the first). Village view and building detection use this.
  // [isValid] defaults to the dictionary.
  Future<List<WordRun>> currentWordRuns({
    Future<bool> Function(String word)? isValid,
    List<WordRun> kept = const [],
  }) async =>
      (await settledBoard(isValid: isValid, kept: kept)).settledRuns;

  // The board split into settled words, misspelled runs and loose letters
  // (spec-17: only settled words count).
  Future<BoardWords> settledBoard({Future<bool> Function(String word)? isValid, List<WordRun> kept = const []}) {
    return settle(
      state.boardCells,
      state.config.boardWidth,
      state.config.boardHeight,
      isValid ?? _validator.isValidWord,
      kept: kept,
      turn: readingTurn,
    );
  }

  // Board indices of letters that aren't in a real word, or that sit in a
  // run with one that isn't.
  Future<Set<int>> looseCells({Future<bool> Function(String word)? isValid}) async =>
      (await settledBoard(isValid: isValid)).looseCells;

  // Moves every stray letter (loose and in no real word at all) from the
  // board back to the player: empty rack slots first, then the letter bag.
  // A loose letter that is also part of a real word stays, and so does any
  // cell in [keep] (a building, a found special or a villager's square).
  // Returns how many went back.
  Future<int> returnLooseToRack({
    Future<bool> Function(String word)? isValid,
    Set<int> keep = const {},
  }) async {
    final stray = {...(await settledBoard(isValid: isValid)).strayCells}..removeAll(keep);
    if (stray.isEmpty) return 0;
    final moved = returnLoose(state.boardCells, state.rackCells, state.bag, stray, rackSize: state.config.rackSize);
    _takeBack(moved);
    return moved.count;
  }

  // Letters a full bag had no room for go back to the pool.
  void _takeBack(({List<String?> board, List<String?> rack, List<String> bag, List<String> back, int count}) moved) {
    final dealt = List<String>.from(state.dealtLetters);
    moved.back.forEach(dealt.remove);
    state = state.copyWith(
      boardCells: moved.board,
      rackCells: moved.rack,
      bag: moved.bag,
      pool: [...state.pool, ...moved.back],
      dealtLetters: dealt,
    );
  }

  /// Takes the letters on [cells] off the board into the rack, then the bag.
  int returnCellsToBag(Set<int> cells) {
    if (cells.isEmpty) return 0;
    final moved = returnLoose(state.boardCells, state.rackCells, state.bag, cells, rackSize: state.config.rackSize);
    _takeBack(moved);
    return moved.count;
  }

  Future<Map<String, Set<int>>> currentWordPositions() async {
    await _validator.findValidWords(
      state.boardCells,
      state.config.boardWidth,
      state.config.boardHeight,
    );
    return _validator.validWordPositions;
  }

  // The valid dictionary word (if any) currently occupying board index
  // `boardIndex`, freshly re-scanned. Used for tap-for-definition -- a
  // long-press only shows a definition for a word that's actually validly
  // formed right now, not stale from an earlier Check.
  Future<String?> validWordAtBoardIndex(int boardIndex) async {
    await _validator.findValidWords(
      state.boardCells,
      state.config.boardWidth,
      state.config.boardHeight,
    );
    return _validator.validWordContaining(boardIndex);
  }
}
