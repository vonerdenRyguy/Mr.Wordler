import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart';
import '../players/players.dart';
import '../settings/word_level.dart';
import 'garden_words.dart';

// The Garden's word job (spec-42), once a day: a villager has planted a word
// and asks for help growing three more from it. No clock, and a wrong try
// costs nothing. A few days later one is asked about again: the words that
// needed a hint, twice, or else the last one grown, once.

const kGardenCoins = 5;

/// At most this many words wait to be asked about again.
const kMostReviews = 12;

/// Days until a word comes back: first, then once more.
const kReviewAfter = [3, 7];

/// A grown word to ask about again on [due].
@immutable
class GardenReview {
  const GardenReview(this.plant, this.word, this.due, [this.step = 0]);
  final String plant, word, due;
  final int step;

  Map<String, Object> toJson() => {'p': plant, 'w': word, 'd': due, 's': step};

  static GardenReview? fromJson(Object? raw) {
    if (raw case {'p': final String p, 'w': final String w, 'd': final String d}) {
      if (gardenPlantOf(p)?.pieceFor(w) == null) return null; // (a plant since taken out)
      final s = raw['s'];
      return GardenReview(p, w, d, s is int ? s.clamp(0, kReviewAfter.length - 1) : 0);
    }
    return null;
  }
}

/// A day's job.
@immutable
class GardenJob {
  const GardenJob({required this.day, required this.plant, required this.who, this.grown = const [], this.helped = const {}});
  final String day, plant;

  /// The villager who asked.
  final String who;
  final List<String> grown;

  /// The words that needed a hint.
  final Set<String> helped;

  GardenPlant get words => gardenPlantOf(plant)!;
  bool get inBloom => grown.length >= words.grows.length;

  GardenJob copyWith({List<String>? grown, Set<String>? helped}) =>
      GardenJob(day: day, plant: plant, who: who, grown: grown ?? this.grown, helped: helped ?? this.helped);

  Map<String, Object> toJson() => {'day': day, 'plant': plant, 'who': who, 'grown': grown, 'helped': [...helped]};

  static GardenJob? fromJson(Object? raw) {
    if (raw case {'day': final String day, 'plant': final String plant, 'who': final String who}) {
      final p = gardenPlantOf(plant);
      if (p == null) return null;
      List<String> words(Object? l) => [if (l is List) for (final w in l) if (w is String && p.pieceFor(w) != null) w];
      return GardenJob(day: day, plant: plant, who: who, grown: words(raw['grown']), helped: {...words(raw['helped'])});
    }
    return null;
  }
}

@immutable
class GardenData {
  const GardenData({this.job, this.doneOn, this.planted = const {}, this.reviews = const []});
  final GardenJob? job;

  /// The last day a job was finished and paid.
  final String? doneOn;

  /// How many plants each word level has had, so they come in turn.
  final Map<String, int> planted;
  final List<GardenReview> reviews;

  bool doneToday(DateTime now) => doneOn == dailyDateKey(now);

  /// The word to ask about again today, the one that has waited longest.
  GardenReview? dueReview(DateTime now) {
    final today = dailyDateKey(now);
    GardenReview? due;
    for (final r in reviews) {
      if (r.due.compareTo(today) <= 0 && (due == null || r.due.compareTo(due.due) < 0)) due = r;
    }
    return due;
  }

  GardenData copyWith({GardenJob? job, String? doneOn, Map<String, int>? planted, List<GardenReview>? reviews}) => GardenData(
      job: job ?? this.job, doneOn: doneOn ?? this.doneOn, planted: planted ?? this.planted, reviews: reviews ?? this.reviews);

  Map<String, Object> toJson() => {
        if (job != null) 'job': job!.toJson(),
        if (doneOn != null) 'doneOn': doneOn!,
        'planted': planted,
        'reviews': [for (final r in reviews) r.toJson()],
      };

  factory GardenData.fromJson(Map<String, dynamic> j) => GardenData(
        job: GardenJob.fromJson(j['job']),
        doneOn: j['doneOn'] is String ? j['doneOn'] as String : null,
        planted: {
          if (j['planted'] case final Map m)
            for (final e in m.entries)
              if (e.value is int) '${e.key}': e.value as int,
        },
        reviews: [
          if (j['reviews'] case final List l)
            for (final r in l)
              if (GardenReview.fromJson(r) case final r?) r,
        ],
      );
}

/// Today's job: the one already begun, or a new plant for [level], asked for by
/// [who].
GardenData beginGardenJob(GardenData d, DateTime now, WordLevel level, String who) {
  final today = dailyDateKey(now);
  if (d.job?.day == today || d.doneToday(now)) return d;
  final plants = kGardenPlants[level]!, n = d.planted[level.name] ?? 0;
  return d.copyWith(
    job: GardenJob(day: today, plant: plants[n % plants.length].word, who: who),
    planted: {...d.planted, level.name: n + 1},
  );
}

/// Saved per player as `gardenData`. [GardenData] is null until it is read.
class GardenController extends StateNotifier<GardenData?> {
  GardenController() : super(null) {
    ready = _load();
  }

  final String _key = PlayerKeys.of('gardenData');
  late final Future<void> ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (!mounted) return;
    try {
      state = raw == null ? const GardenData() : GardenData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      state = const GardenData(); // unreadable: as if new
    }
  }

  void _set(GardenData d) {
    state = d;
    SharedPreferences.getInstance().then((p) => p.setString(_key, jsonEncode(d.toJson())));
  }

  GardenJob? begin(DateTime now, WordLevel level, String who) {
    final d = state;
    if (d == null) return null;
    _set(beginGardenJob(d, now, level, who));
    return state!.job;
  }

  /// [word] has been grown.
  void grow(String word) {
    final d = state, job = d?.job;
    if (d == null || job == null || job.grown.contains(word)) return;
    _set(d.copyWith(job: job.copyWith(grown: [...job.grown, word])));
  }

  /// [word] needed help.
  void needHelp(String word) {
    final d = state, job = d?.job;
    if (d == null || job == null || job.helped.contains(word)) return;
    _set(d.copyWith(job: job.copyWith(helped: {...job.helped, word})));
  }

  /// Marks today's job done. True only the first time, when all of it is in
  /// bloom: the caller then pays.
  bool finish(DateTime now) {
    final d = state, job = d?.job;
    if (d == null || job == null || !job.inBloom || d.doneToday(now)) return false;
    final due = dailyDateKey(addCalendarDays(now, kReviewAfter.first));
    _set(d.copyWith(doneOn: dailyDateKey(now), reviews: [
      for (final r in d.reviews)
        if (r.plant != job.plant) r,
      for (final w in job.helped) GardenReview(job.plant, w, due),
      if (job.helped.isEmpty) GardenReview(job.plant, job.grown.last, due, kReviewAfter.length - 1),
    ].reversed.take(kMostReviews).toList().reversed.toList()));
    return true;
  }

  /// The answer to [r]: remembered, it waits longer (and after that is done
  /// with); not, it starts again.
  void answered(GardenReview r, DateTime now, {required bool right}) {
    final d = state;
    if (d == null) return;
    final step = right ? r.step + 1 : 0;
    _set(d.copyWith(reviews: [
      for (final o in d.reviews)
        if (o.word != r.word || o.plant != r.plant) o,
      if (step < kReviewAfter.length)
        GardenReview(r.plant, r.word, dailyDateKey(addCalendarDays(now, kReviewAfter[step])), step),
    ]));
  }
}

final gardenProvider = StateNotifierProvider<GardenController, GardenData?>((ref) {
  ref.watch(currentPlayerIdProvider);
  return GardenController();
});
