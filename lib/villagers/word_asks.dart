import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart';
import '../players/players.dart';
import 'garden_job.dart';
import 'word_jobs.dart';

// Who needs a hand today, and at which building (Ryan, 2026-12-21): a villager
// holds one request at most, and stands by its building with a ! until you
// have helped. Nobody asks twice in a day, so a village with two villagers has
// two requests a day, however many buildings have a job; the buildings take
// turns from day to day.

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

@immutable
class WordAsks {
  const WordAsks({this.day, this.by = const {}});
  final String? day;

  /// Villager id to building word.
  final Map<String, String> by;

  Map<String, Object> toJson() => {if (day != null) 'day': day!, 'by': by};

  factory WordAsks.fromJson(Map<String, dynamic> j) => WordAsks(
        day: j['day'] is String ? j['day'] as String : null,
        by: {
          if (j['by'] case final Map m)
            for (final e in m.entries)
              if (e.value is String) '${e.key}': e.value as String,
        },
      );
}

/// Saved per player as `wordAsksData`; null until it is read.
class WordAsksController extends StateNotifier<WordAsks?> {
  WordAsksController(this._ref) : super(null) {
    ready = _load();
  }

  final Ref _ref;
  final String _key = PlayerKeys.of('wordAsksData');
  late final Future<void> ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (!mounted) return;
    try {
      state = raw == null ? const WordAsks() : WordAsks.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      state = const WordAsks();
    }
  }

  /// Hands out today's requests to [villagers] at the standing [buildings].
  Future<void> handOutToday(Iterable<String> villagers, Iterable<String> buildings, DateTime now) async {
    final who = villagers.toList(), where = buildings.toList();
    final garden = _ref.read(gardenProvider.notifier), jobs = _ref.read(wordJobsProvider.notifier);
    await Future.wait([ready, garden.ready, jobs.ready]);
    if (!mounted) return;
    final s = state, g = _ref.read(gardenProvider), today = dailyDateKey(now);
    if (s == null) return;
    final by = handOut(
      had: s.day == today ? s.by : const {},
      villagers: who,
      buildings: where,
      done: (b) => _doneToday(b, g, _ref.read(wordJobsProvider), now),
      day: dayNumber(now),
      gardener: g?.job?.day == today ? g!.job!.who : null,
    );
    if (s.day == today && mapEquals(by, s.by)) return;
    final next = WordAsks(day: today, by: by);
    state = next;
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(next.toJson()));
  }
}

bool _doneToday(String building, GardenData? garden, WordJobsData? jobs, DateTime now) {
  if (building == 'GARDEN') return garden?.doneToday(now) ?? true;
  final kind = jobFor(building);
  return kind == null || (jobs?.doneToday(kind, now) ?? true);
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
      if (!_doneToday(e.value, garden, jobs, now)) e.key: e.value,
  };
});
