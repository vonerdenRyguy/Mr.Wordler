import '../game/word_runs.dart';

// spec-19: a village's words when family letters stand around it: what counts,
// what is yours, and what to remember for next time.

class VillageWords {
  const VillageWords(this.board, this.mine, this.held);

  /// Settled, loose and misspelled, with family letters spelled through.
  final BoardWords board;

  /// The settled words that count for you: yours alone, and the ones through
  /// family letters that you completed.
  final List<WordRun> mine;

  /// What to remember (see [HeldRun]). Empty outside a family.
  final List<HeldRun> held;
}

/// Reads [cells]. [placed] are the squares you have just put a letter on: a
/// word through family letters is yours if it holds one of them, or if it was
/// yours already. With [inFamily] every settled word is remembered, so a
/// family member's letters can never break it later.
Future<VillageWords> readVillageWords(
  List<String?> cells,
  int width,
  int height,
  Future<bool> Function(String word) isValid, {
  List<WordRun> kept = const [],
  Map<int, String> family = const {},
  List<HeldRun> held = const [],
  Set<int> placed = const {},
  bool inFamily = false,
  Iterable<WordRun> joinExempt = const [],
  int? home,
  int turn = 0,
}) async {
  var remembered = held;
  if (inFamily && held.isEmpty && family.isNotEmpty) {
    // The first reading with the family there: what already stood without them
    // is remembered first, so a letter of theirs beside it can't spoil it.
    final alone = await settle(cells, width, height, isValid, kept: kept, turn: turn);
    remembered = [
      for (final run in alone.settledRuns)
        if (!run.positions.any(placed.contains)) HeldRun(run),
    ];
  }
  final board = joinedOnly(
    await settle(cells, width, height, isValid, kept: kept, fixed: family, held: remembered, turn: turn),
    cells,
    width,
    fixed: family,
    home: home,
    // A word that shared family letters stays: if they move theirs it must
    // not cut yours off (nothing a family member does breaks your word).
    exempt: [...joinExempt, for (final h in remembered) if (h.borrowed.isNotEmpty) h.run],
  );
  final before = {for (final h in remembered) h.run: h};
  final mine = <WordRun>[];
  final next = <HeldRun>[];
  for (final run in board.settledRuns) {
    final was = before[run];
    final borrowed = board.borrowed[run] ?? const <int>{};
    final shared = borrowed.isNotEmpty || (was?.borrowed.isNotEmpty ?? false);
    final yours = !shared || (was?.mine ?? false) || run.positions.any(placed.contains);
    if (yours) mine.add(run);
    if (inFamily || shared) {
      // A square borrowed once stays borrowed until you put your own letter there.
      final lent = {
        ...borrowed,
        for (final p in was?.borrowed ?? const <int>{})
          if (cells[p] == null) p,
      };
      next.add(HeldRun(run, borrowed: lent, mine: yours));
    }
  }
  return VillageWords(board, mine, next);
}
