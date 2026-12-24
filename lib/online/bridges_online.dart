import 'dart:math' show max;

import '../fair/word_bridge.dart';

// Word Bridge between members of an online family (spec-21), as saved at
// families/{fid}/bridges/{id}. Flat fields, so firebase/firestore.rules can
// check them: only letters, the two people and the starting letters never
// change, a finished bridge never changes. Nothing typed, no names.

/// After this long without a move, Mr. W may lay the waiting person's turn.
const Duration kMrWHelpsAfter = Duration(hours: 20);

/// Finished bridges are tidied away after this long.
const Duration kBridgeKeep = Duration(days: 7);

/// `uidA_uidB_n` with the two uids sorted, so both phones name the n-th
/// bridge between them the same way.
String onlineBridgeId(String uid1, String uid2, int n) {
  final pair = [uid1, uid2]..sort();
  return '${pair[0]}_${pair[1]}_$n';
}

/// The number at the end of a bridge id (0 if there isn't one).
int onlineBridgeNumber(String id) => int.tryParse(id.split('_').last) ?? 0;

/// The number for the next game, given those still [there]. Finished games are
/// tidied away after a week, so counting only what's there used to start again
/// at a number already paid for, and the new game paid nothing. Every day
/// starts at its own number instead.
int nextGameNumber(Iterable<int> there, DateTime now) {
  final day = max(0, now.toUtc().difference(DateTime.utc(2026, 12)).inDays) * 10 + 1;
  return there.fold(day, (next, n) => max(next, n + 1));
}

class OnlineBridge {
  const OnlineBridge({
    required this.id,
    required this.a,
    required this.b,
    required this.game,
    required this.startA,
    required this.startB,
    this.movedAt = 0,
  });

  /// A new bridge started by [a] with [b] from a fresh deal.
  factory OnlineBridge.start({required String id, required String a, required String b, required BridgeGame game}) =>
      OnlineBridge(id: id, a: a, b: b, game: game, startA: game.hands[0].join(), startB: game.hands[1].join());

  final String id;

  /// Seat 0 (started it, plays first) and seat 1.
  final String a;
  final String b;
  final BridgeGame game;

  /// The hands as dealt; they never change.
  final String startA;
  final String startB;

  /// Last move, ms since 1970 (server time).
  final int movedAt;

  List<String> get seats => [a, b];
  bool has(String uid) => uid == a || uid == b;
  int seatOf(String uid) => uid == a ? 0 : (uid == b ? 1 : -1);
  String partnerOf(String uid) => uid == a ? b : a;

  /// Waiting on [uid] to play (a bridge they started and haven't touched
  /// isn't). Finished bridges are counted by the fair, which knows what has
  /// been collected.
  bool turnOf(String uid) => !game.done && game.turn == seatOf(uid) && (game.planks.isNotEmpty || game.triedAgain);

  /// Mr. W may play for the person whose turn it is: they've been away
  /// [kMrWHelpsAfter], or are no longer in the family.
  bool mrWCanHelp(String me, DateTime now, {required bool partnerInFamily}) =>
      !game.done &&
      seatOf(me) >= 0 &&
      game.turn != seatOf(me) &&
      (!partnerInFamily || now.millisecondsSinceEpoch - movedAt >= kMrWHelpsAfter.inMilliseconds);

  OnlineBridge withGame(BridgeGame g, {int? movedAt}) =>
      OnlineBridge(id: id, a: a, b: b, game: g, startA: startA, startB: startB, movedAt: movedAt ?? this.movedAt);

  /// Without movedAt, which the server sets.
  Map<String, Object?> toData() => {
        'a': a,
        'b': b,
        'owners': [a, b],
        'startA': startA,
        'startB': startB,
        'handA': game.hands[0].join(),
        'handB': game.hands[1].join(),
        'planks': game.word,
        'by': [for (final p in game.planks) p.seat].join(),
        'moves': [for (final p in game.planks) p.move].join(),
        'turn': game.turn,
        'length': game.length,
        'triedAgain': game.triedAgain,
        'done': game.done,
      };

  static final _letters = RegExp(r'^[A-Z]{0,7}$');
  static final _digits = RegExp(r'^[0-9]{0,7}$');

  /// Null for anything that doesn't add up (the phone shows nothing for it).
  static OnlineBridge? fromData(String id, Map<String, Object?> d, {int? movedAt}) {
    final a = d['a'], b = d['b'], length = d['length'], turn = d['turn'];
    final handA = d['handA'], handB = d['handB'], planks = d['planks'], by = d['by'], moves = d['moves'];
    if (a is! String || b is! String || length is! int || turn is! int) return null;
    if (handA is! String || handB is! String || planks is! String || by is! String || moves is! String) return null;
    if (![handA, handB, planks].every(_letters.hasMatch) || !_digits.hasMatch(by) || !_digits.hasMatch(moves)) {
      return null;
    }
    if (by.length != planks.length || moves.length != planks.length || planks.length > length) return null;
    if (length < 4 || length > 7 || (turn != 0 && turn != 1)) return null;
    final game = BridgeGame(
      length: length,
      hands: [handA.split(''), handB.split('')],
      planks: [
        for (var i = 0; i < planks.length; i++) Plank(planks[i], int.parse(by[i]) == 0 ? 0 : 1, int.parse(moves[i])),
      ],
      turn: turn,
      triedAgain: d['triedAgain'] == true,
    );
    return OnlineBridge(
      id: id,
      a: a,
      b: b,
      game: game,
      startA: d['startA'] as String? ?? '',
      startB: d['startB'] as String? ?? '',
      movedAt: movedAt ?? (d['movedAt'] as num?)?.toInt() ?? 0,
    );
  }
}
