import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily/daily_seed.dart';
import '../players/players.dart';
import '../util/saved_state.dart';
import 'garden_job.dart';
import 'word_jobs.dart';

// Who needs a hand today, and at which building (Ryan, 2026-12-21): a villager
// holds one request at most, and stands by its building with a ! until you
// have helped. Nobody asks twice in a day, so a village with two villagers has
// two requests a day, however many buildings have a job; the buildings take
// turns from day to day.

// Rounds through the day (Ryan, 2026-12-21: he loves finding a villager
// waiting by the Hut): once everyone of a round has been helped, a new round
// starts [kRoundGap] later, with new puzzles, up to [kAskRounds] a day. The
// Garden only asks in the first round.

/// Rounds of requests a day.
const kAskRounds = 3;

/// How long after a round is all done the next one starts
/// (`--dart-define=ROUND_GAP_MINUTES=n` for a test build).
const kRoundGap = Duration(minutes: int.fromEnvironment('ROUND_GAP_MINUTES', defaultValue: 60));

/// Coins for a building's job done again the same day (the first time pays
/// [kWordJobCoins]).
const kLaterRoundCoins = 3;

/// Who asks when nobody has moved in yet: the first building still has its job.
const kNobody = '';

/// The buildings that give a word job.
bool givesJob(String building) => building == 'GARDEN' || jobFor(building) != null;

/// Today's requests: villager id to building word. [had] is what has been
/// handed out today already; it stays, so nobody changes their mind during the
/// day, and only those without one (someone new, or whose building is gone) get
/// one now. [done] says whether a building's job is finished for today.
/// [gardener] began today's garden job already, so the garden stays theirs.
Map<String, String> handOut({
  required Map<String, String> had,
  required Iterable<String> villagers,
  required Iterable<String> buildings,
  required bool Function(String building) done,
  required int day,
  String? gardener,
}) {
  final who = villagers.isEmpty ? const [kNobody] : villagers.toList();
  final jobs = [for (final b in buildings.toSet()) if (givesJob(b)) b]..sort();
  final out = {
    for (final e in had.entries)
      if (who.contains(e.key) && (jobs.contains(e.value) || done(e.value))) e.key: e.value,
  };
  if (gardener != null && who.contains(gardener) && jobs.contains('GARDEN') && !out.containsValue('GARDEN')) {
    out[gardener] = 'GARDEN';
  }
  if (jobs.isEmpty) return out;
  final start = day * who.length % jobs.length;
  final free = [
    for (var i = 0; i < jobs.length; i++)
      if (jobs[(start + i) % jobs.length] case final b when !out.containsValue(b) && !done(b)) b,
  ];
  for (var i = 0; i < who.length && free.isNotEmpty; i++) {
    final v = who[(day + i) % who.length];
    if (!out.containsKey(v)) out[v] = free.removeAt(0);
  }
  return out;
}

/// How many times [building]'s job was done today (the Garden: once at most).
int roundsDone(String building, GardenData? garden, WordJobsData? jobs, DateTime now) {
  if (building == 'GARDEN') return (garden?.doneToday(now) ?? true) ? 1 : 0;
  final kind = jobFor(building);
  if (kind == null || jobs == null) return kAskRounds;
  return jobs.roundsToday(kind, now);
}

/// Whether [building] can't be asked about in [round] any more: its job was
/// done as often as it can be today (the Garden: once, in the first round).
bool usedUp(String building, int round, int done) =>
    building == 'GARDEN' ? round > 0 || done > 0 : done >= kAskRounds;

@immutable
class WordAsks {
  const WordAsks({this.day, this.by = const {}, this.round = 0, this.roundDone, this.start = const {}, this.marked});
  final String? day;

  /// Villager id to building word.
  final Map<String, String> by;

  /// How many times each asked-about building's job had been done today when
  /// it was asked (missing: 0); the request is open until that goes up.
  final Map<String, int> start;

  /// Whether the request at [building] is still waiting, now that its job was
  /// done [done] times today.
  bool waiting(String building, int done) => done <= (start[building] ?? 0);

  /// Today's round, from 0.
  final int round;

  /// When everyone in [round] had been helped; the next round starts
  /// [kRoundGap] after.
  final DateTime? roundDone;

  /// The last day you went to see somebody who waited. From then on nobody
  /// has a ! over them until tomorrow: they only stand by their building
  /// (Ryan, 2026-12-31: three or four a visit felt like chores).
  final String? marked;

  /// Whether one ! may still ask for you on [now]'s day.
  bool mayMark(DateTime now) => marked != dailyDateKey(now);

  WordAsks markedOn(DateTime now) =>
      WordAsks(day: day, by: by, round: round, roundDone: roundDone, start: start, marked: dailyDateKey(now));

  /// When the next round starts, or null if there is none to wait for.
  DateTime? get nextRoundAt => roundDone == null || round + 1 >= kAskRounds ? null : roundDone!.add(kRoundGap);

  Map<String, Object> toJson() => {
        if (day != null) 'day': day!,
        'by': by,
        if (round > 0) 'round': round,
        if (roundDone != null) 'roundDone': roundDone!.millisecondsSinceEpoch,
        if (start.isNotEmpty) 'start': start,
        if (marked != null) 'marked': marked!,
      };

  factory WordAsks.fromJson(Map<String, dynamic> j) => WordAsks(
        day: j['day'] is String ? j['day'] as String : null,
        by: {
          if (j['by'] case final Map m)
            for (final e in m.entries)
              if (e.value is String) '${e.key}': e.value as String,
        },
        round: j['round'] is int ? j['round'] as int : 0,
        roundDone: j['roundDone'] is int ? DateTime.fromMillisecondsSinceEpoch(j['roundDone'] as int) : null,
        start: {
          if (j['start'] case final Map m)
            for (final e in m.entries)
              if (e.value is int) '${e.key}': e.value as int,
        },
        marked: j['marked'] is String ? j['marked'] as String : null,
      );
}

/// The next state of today's requests: the same round with anyone new given
/// one, the round marked done once everyone in it was helped, or the next
/// round once [kRoundGap] has passed. [done] is how many times a building's
/// job was done today.
WordAsks nextAsks({
  required WordAsks was,
  required Iterable<String> villagers,
  required Iterable<String> buildings,
  required int Function(String building) done,
  required DateTime now,
  String? gardener,
}) {
  final today = dailyDateKey(now);
  var round = was.day == today ? was.round : 0;
  var roundDone = was.day == today ? was.roundDone : null;
  var had = was.day == today ? was.by : const <String, String>{};
  var start = was.day == today ? was.start : const <String, int>{};
  if (roundDone != null && round + 1 < kAskRounds && !now.isBefore(roundDone.add(kRoundGap))) {
    round++;
    roundDone = null;
    had = const {};
    start = const {};
  }
  final r = round;
  final by = handOut(
    had: had,
    villagers: villagers,
    buildings: buildings,
    done: (b) => usedUp(b, r, done(b)),
    day: dayNumber(now) * kAskRounds + r,
    gardener: r == 0 ? gardener : null,
  );
  final starts = {for (final b in by.values) b: start[b] ?? (had.containsValue(b) ? 0 : done(b))};
  final next = WordAsks(day: today, by: by, round: r, start: starts);
  if (roundDone == null && by.isNotEmpty && by.values.every((b) => !next.waiting(b, done(b)))) roundDone = now;
  return WordAsks(day: today, by: by, round: r, roundDone: roundDone, start: starts, marked: was.marked);
}

/// Saved per player as `wordAsksData`; null until it is read.
class WordAsksController extends SavedController<WordAsks?> {
  WordAsksController(this._ref) : super(null, saveKey: PlayerKeys.of('wordAsksData')) {
    // A finished job may finish the round, so look again.
    _ref.listen(wordJobsProvider, (_, __) => _again());
    _ref.listen(gardenProvider, (_, __) => _again());
  }

  final Ref _ref;
  ({List<String> who, List<String> where})? _last;
  Timer? _next;

  void _again() {
    if (_last case final l?) unawaited(handOutToday(l.who, l.where, DateTime.now()));
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  WordAsks fromSaved(Object? json) => WordAsks.fromJson(json as Map<String, dynamic>);

  @override
  Object toSaved(WordAsks? state) => state!.toJson();

  @override
  WordAsks get whenNothingSaved => const WordAsks();

  /// Hands out today's requests to [villagers] at the standing [buildings].
  Future<void> handOutToday(Iterable<String> villagers, Iterable<String> buildings, DateTime now) async {
    final who = villagers.toList(), where = buildings.toList();
    _last = (who: who, where: where);
    final garden = _ref.read(gardenProvider.notifier), jobs = _ref.read(wordJobsProvider.notifier);
    await Future.wait([ready, garden.ready, jobs.ready]);
    if (!mounted) return;
    final s = state, g = _ref.read(gardenProvider), j = _ref.read(wordJobsProvider), today = dailyDateKey(now);
    if (s == null) return;
    final next = nextAsks(
      was: s,
      villagers: who,
      buildings: where,
      done: (b) => roundsDone(b, g, j, now),
      now: now,
      gardener: g?.job?.day == today ? g!.job!.who : null,
    );
    _wake(next, now);
    if (s.day == next.day &&
        s.round == next.round &&
        s.roundDone == next.roundDone &&
        mapEquals(next.by, s.by) &&
        mapEquals(next.start, s.start)) {
      return;
    }
    await change(next);
  }

  /// You went to see somebody who waited: no more ! today.
  Future<void> wentToSee(DateTime now) async {
    await ready;
    final s = state;
    if (!mounted || s == null || !s.mayMark(now)) return;
    await change(s.markedOn(now));
  }

  // Looks again when the next round is due (or just after midnight).
  void _wake(WordAsks a, DateTime now) {
    _next?.cancel();
    final at = a.nextRoundAt;
    if (at == null) return;
    final wait = at.difference(now) + const Duration(seconds: 1);
    _next = Timer(wait.isNegative ? Duration.zero : wait, _again);
  }
}

final wordAsksProvider = StateNotifierProvider<WordAsksController, WordAsks?>((ref) {
  ref.watch(currentPlayerIdProvider);
  return WordAsksController(ref);
});

/// The requests still waiting for you today: villager id to building word.
final openAsksProvider = Provider<Map<String, String>>((ref) {
  final asks = ref.watch(wordAsksProvider), garden = ref.watch(gardenProvider), jobs = ref.watch(wordJobsProvider);
  final now = DateTime.now();
  if (asks == null || asks.day != dailyDateKey(now)) return const {};
  return {
    for (final e in asks.by.entries)
      if (asks.waiting(e.value, roundsDone(e.value, garden, jobs, now))) e.key: e.value,
  };
});
