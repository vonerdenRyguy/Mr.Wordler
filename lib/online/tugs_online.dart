import '../fair/tug_of_words.dart';
import '../settings/word_level.dart';

// Tug of Words between members of an online family (spec-25b), as saved at
// families/{fid}/tugs/{id}. Flat fields, so firebase/firestore.rules can
// check them: only letters, words and seconds, the two people and their
// levels. Each person writes only their own side, once. No names.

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
  bool turnOf(String uid) => has(uid) && game.waiting(seatOf(uid));

  /// Mr. W may play the round of the person who hasn't: they've been away
  /// [after], or are no longer in the family.
  bool mrWCanHelp(String me, DateTime now, Duration after, {required bool partnerInFamily}) =>
      seatOf(me) >= 0 &&
      !game.done &&
      !game.finished[1 - seatOf(me)] &&
      (!partnerInFamily || now.millisecondsSinceEpoch - movedAt >= after.inMilliseconds);

  OnlineTug withGame(TugGame g, {int? movedAt}) => OnlineTug(g.withTime(movedAt ?? this.movedAt));

  static List<String> _moves(List<TugPlay> plays) => [for (final p in plays) '${p.second}:${p.pulls}:${p.word}'];

  /// Without movedAt, which the server sets.
  Map<String, Object?> toData() => {
        'a': a,
        'b': b,
        'owners': [a, b],
        'levelA': game.seats[0].level.name,
        'levelB': game.seats[1].level.name,
        'first': game.first,
        'letters': game.letters.join(),
        'doneA': game.finished[0],
        'doneB': game.finished[1],
        'movesA': _moves(game.plays[0]),
        'movesB': _moves(game.plays[1]),
        'done': game.done,
      };

  static final _letters = RegExp(r'^[A-Z]{7}$');
  static final _move = RegExp(r'^([0-9]{1,3}):([1-3]):([A-Z]{2,7})$');

  static List<TugPlay>? _read(Object? list) {
    if (list is! List || list.length > 40) return null;
    final out = <TugPlay>[];
    for (final m in list) {
      final match = m is String ? _move.firstMatch(m) : null;
      if (match == null) return null;
      out.add(TugPlay(int.parse(match.group(1)!), match.group(3)!, int.parse(match.group(2)!)));
    }
    return out;
  }

  /// Null for anything that doesn't add up (the phone shows nothing for it,
  /// as for a match made by the turn-based version).
  static OnlineTug? fromData(String id, Map<String, Object?> d, {int? movedAt}) {
    final a = d['a'], b = d['b'], first = d['first'], letters = d['letters'];
    final doneA = d['doneA'], doneB = d['doneB'];
    final levelA = wordLevelFromName(d['levelA'] is String ? d['levelA'] as String : null);
    final levelB = wordLevelFromName(d['levelB'] is String ? d['levelB'] as String : null);
    if (a is! String || b is! String || first is! int || letters is! String) return null;
    if (doneA is! bool || doneB is! bool || levelA == null || levelB == null) return null;
    if (!_letters.hasMatch(letters) || (first != 0 && first != 1)) return null;
    final movesA = _read(d['movesA']), movesB = _read(d['movesB']);
    if (movesA == null || movesB == null) return null;
    return OnlineTug(TugGame(
      id: id,
      seats: [TugSeat(id: a, level: levelA), TugSeat(id: b, level: levelB)],
      letters: letters.split(''),
      plays: [movesA, movesB],
      finished: [doneA, doneB],
      first: first,
      movedAt: movedAt ?? (d['movedAt'] as num?)?.toInt() ?? 0,
    ));
  }
}
