import '../fair/tug_of_words.dart';
import '../settings/word_level.dart';

// Tug of Words between members of an online family (spec-25), as saved at
// families/{fid}/tugs/{id}. Flat fields, so firebase/firestore.rules can
// check them: only letters, words, the two people and their levels; seats and
// levels never change and a finished match never changes. No names.

/// Finished matches are tidied away after this long.
const Duration kTugKeep = Duration(days: 7);

/// A match on the server. Seat 0 is [a], who started it; seat 1 is [b].
class OnlineTug {
  const OnlineTug(this.game);

  /// The seats' ids are the two uids; names come from the member list.
  final TugGame game;

  String get id => game.id;
  String get a => game.seats[0].id;
  String get b => game.seats[1].id;

  /// Last change, ms since 1970 (server time).
  int get movedAt => game.movedAt;

  bool has(String uid) => uid == a || uid == b;
  int seatOf(String uid) => uid == a ? 0 : (uid == b ? 1 : -1);
  String partnerOf(String uid) => uid == a ? b : a;

  /// Waiting on [uid] to play. Finished matches are counted by the fair, which
  /// knows what has been collected.
  bool turnOf(String uid) => has(uid) && game.turnIsWaiting(seatOf(uid));

  /// Mr. W may play for the person whose turn it is: they've been away
  /// [after], or are no longer in the family.
  bool mrWCanHelp(String me, DateTime now, Duration after, {required bool partnerInFamily}) =>
      !game.done &&
      seatOf(me) >= 0 &&
      game.turn != seatOf(me) &&
      (!partnerInFamily || now.millisecondsSinceEpoch - movedAt >= after.inMilliseconds);

  OnlineTug withGame(TugGame g, {int? movedAt}) => OnlineTug(g.copyWith(movedAt: movedAt ?? this.movedAt));

  /// Without movedAt, which the server sets.
  Map<String, Object?> toData() => {
        'a': a,
        'b': b,
        'owners': [a, b],
        'levelA': game.seats[0].level.name,
        'levelB': game.seats[1].level.name,
        'handA': game.hands[0].join(),
        'handB': game.hands[1].join(),
        'marker': game.marker,
        'turn': game.turn,
        'turns': game.turnsPlayed,
        'moves': [for (final m in game.moves) '${m.seat}:${m.steps}:${m.word ?? ''}'],
        'done': game.done,
      };

  static final _hand = RegExp(r'^[A-Z]{7}$');
  static final _move = RegExp(r'^([01]):([0-3]):([A-Z]{0,7})$');

  /// Null for anything that doesn't add up (the phone shows nothing for it).
  static OnlineTug? fromData(String id, Map<String, Object?> d, {int? movedAt}) {
    final a = d['a'], b = d['b'], marker = d['marker'], turn = d['turn'], moves = d['moves'];
    final handA = d['handA'], handB = d['handB'];
    final levelA = wordLevelFromName(d['levelA'] is String ? d['levelA'] as String : null);
    final levelB = wordLevelFromName(d['levelB'] is String ? d['levelB'] as String : null);
    if (a is! String || b is! String || marker is! int || turn is! int || moves is! List) return null;
    if (handA is! String || handB is! String || levelA == null || levelB == null) return null;
    if (!_hand.hasMatch(handA) || !_hand.hasMatch(handB)) return null;
    if (marker.abs() > kTugGoal || (turn != 0 && turn != 1) || moves.length > kTugTurns) return null;
    final read = <TugMove>[];
    for (final m in moves) {
      final match = m is String ? _move.firstMatch(m) : null;
      if (match == null) return null;
      final word = match.group(3)!;
      read.add(TugMove(int.parse(match.group(1)!), word.isEmpty ? null : word, int.parse(match.group(2)!)));
    }
    return OnlineTug(TugGame(
      id: id,
      seats: [TugSeat(id: a, level: levelA), TugSeat(id: b, level: levelB)],
      hands: [handA.split(''), handB.split('')],
      marker: marker,
      turn: turn,
      moves: read,
      movedAt: movedAt ?? (d['movedAt'] as num?)?.toInt() ?? 0,
    ));
  }
}
