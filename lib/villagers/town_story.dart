import '../daily/daily_seed.dart';
import 'catch_up.dart' show NewsMemory;
import 'families.dart';
import 'village_book.dart';

// The one story going on in your village (Ryan, 2026-12-28: friendships and
// families came far too fast). Two good friends go on dates and then move in
// together; later they get a house ready for a little one. Each day you help
// one of the two it goes one step on, so it is earned by coming back, and there
// is only ever one story to follow.

/// Dates before two of them move in together.
const kDates = 5;

/// Days of getting the house ready, for a couple's first child and the next.
const kNestDays = [7, 10];

/// What they do on each date, and then on each day of getting ready.
const _dates = [
  'had a picnic',
  'danced till the lamps came on',
  'counted the stars',
  'shared one big umbrella',
  'carved their names in a letter',
];
const _nest = [
  'swept the empty house',
  'painted the walls yellow',
  'built a very small bed',
  'hung a swing',
  'sewed curtains with crabs on them',
  'planted flowers by the door',
  'practised bedtime songs',
  'made a second very small bed',
  'fixed the squeaky swing',
  'baked far too many biscuits',
];

class TownStory {
  const TownStory({required this.a, required this.b, required this.need, this.kid = false, this.steps = 0, this.told = 0, this.on});

  /// The two it is about.
  final String a, b;

  /// They are getting ready for a child; else they are going on dates.
  final bool kid;

  /// Steps it takes, steps so far, and how many you have been shown.
  final int need, steps, told;

  /// The day of the last step.
  final String? on;

  bool about(String id) => id == a || id == b;
  bool get done => steps >= need;
  bool get untold => told < steps;

  /// What the two did on the latest step.
  String get did => (kid ? _nest : _dates)[(steps - 1).clamp(0, (kid ? _nest : _dates).length - 1)];

  /// "2 of 5 dates".
  String get count => '$steps of $need ${kid ? 'days of getting ready' : 'dates'}';

  TownStory step(DateTime now) =>
      TownStory(a: a, b: b, kid: kid, need: need, steps: steps + 1, told: told, on: dailyDateKey(now));

  TownStory get shown => TownStory(a: a, b: b, kid: kid, need: need, steps: steps, told: steps, on: on);

  Map<String, dynamic> toJson() =>
      {'a': a, 'b': b, 'kid': kid, 'need': need, 'steps': steps, 'told': told, if (on != null) 'on': on};

  static TownStory? fromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return TownStory(
        a: raw['a'] as String,
        b: raw['b'] as String,
        kid: raw['kid'] as bool,
        need: raw['need'] as int,
        steps: raw['steps'] as int,
        told: raw['told'] as int,
        on: raw['on'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Someone your word set free, who comes tomorrow with a packed bag.
class Packing {
  const Packing({required this.id, required this.word, required this.on});

  final String id, word;

  /// The day you found them.
  final String on;

  Map<String, dynamic> toJson() => {'id': id, 'word': word, 'on': on};

  static Packing? fromJson(Object? raw) => switch (raw) {
        {'id': final String id, 'word': final String word, 'on': final String on} => Packing(id: id, word: word, on: on),
        _ => null,
      };
}

/// What goes on in the village besides who lives there. Saved with the
/// villagers.
class TownNotes {
  const TownNotes({this.story, this.askedOn, this.packing = const [], this.cameOn, this.pals = const {}, this.news});

  final TownStory? story;

  /// The day someone last asked you to start a story: once a day at most.
  final String? askedOn;

  /// Found, and on their way.
  final List<Packing> packing;

  /// The day the last new villager came: one a day at most.
  final String? cameOn;

  /// Who you made friends of each other: "v1+v3", in order (catch_up.dart).
  final Set<String> pals;

  /// What you have been told already.
  final NewsMemory? news;

  bool get isEmpty =>
      story == null && askedOn == null && packing.isEmpty && cameOn == null && pals.isEmpty && news == null;

  static String _pair(String a, String b) => a.compareTo(b) < 0 ? '$a+$b' : '$b+$a';
  bool arePals(String a, String b) => pals.contains(_pair(a, b));
  Set<String> withPals(String a, String b) => {...pals, _pair(a, b)};

  /// Who [id] is out and about with: the friend of your latest choice.
  String? palOf(String id) {
    final pick = news?.pick;
    return pick == null || pick.to == null
        ? null
        : pick.by == id
            ? pick.to
            : pick.to == id
                ? pick.by
                : null;
  }

  TownNotes copyWith(
          {Object? story = _keep, String? askedOn, List<Packing>? packing, String? cameOn, Set<String>? pals, NewsMemory? news}) =>
      TownNotes(
        story: identical(story, _keep) ? this.story : story as TownStory?,
        askedOn: askedOn ?? this.askedOn,
        packing: packing ?? this.packing,
        cameOn: cameOn ?? this.cameOn,
        pals: pals ?? this.pals,
        news: news ?? this.news,
      );

  static const _keep = Object();

  Map<String, dynamic> toJson() => {
        if (story != null) 'story': story!.toJson(),
        if (askedOn != null) 'askedOn': askedOn,
        if (packing.isNotEmpty) 'packing': [for (final p in packing) p.toJson()],
        if (cameOn != null) 'cameOn': cameOn,
        if (pals.isNotEmpty) 'pals': pals.toList(),
        if (news != null) 'news': news!.toJson(),
      };

  factory TownNotes.fromJson(Map<dynamic, dynamic> j) => TownNotes(
        story: TownStory.fromJson(j['story']),
        askedOn: j['askedOn'] as String?,
        packing: [
          if (j['packing'] case final List<dynamic> all)
            for (final p in all)
              if (Packing.fromJson(p) case final found?) found,
        ],
        cameOn: j['cameOn'] as String?,
        pals: {
          if (j['pals'] case final List<dynamic> all)
            for (final p in all)
              if (p is String) p,
        },
        news: NewsMemory.fromJson(j['news']),
      );
}

extension VillagerStories on VillagerBook {
  TownStory? get story => notes.story;

  /// A story that could start now: two good friends, or a couple with an empty
  /// house in the village. Null while one is going on.
  TownStory? nextStory(DateTime now, {required bool emptyHouse}) {
    if (story != null) return null;
    if (nextCouple(now) case (final a, final b)) return TownStory(a: a.id, b: b.id, need: kDates);
    if (!emptyHouse) return null;
    if (nextParents case (final a, final b)) {
      return TownStory(a: a.id, b: b.id, kid: true, need: kNestDays[kidsOf(a.id).length]);
    }
    return null;
  }

  bool askedToday(DateTime now) => notes.askedOn == dailyDateKey(now);

  VillagerBook begin(TownStory story) => noting(notes.copyWith(story: story));
  VillagerBook asked(DateTime now) => noting(notes.copyWith(askedOn: dailyDateKey(now)));

  /// You were told how the story goes; a finished one is over.
  VillagerBook told() => switch (story) {
        final s? => noting(notes.copyWith(story: s.done ? null : s.shown)),
        null => this,
      };

  bool isPacking(String id) => notes.packing.any((p) => p.id == id);

  /// [id] was set free by [word]: they come tomorrow.
  VillagerBook pack(String id, String word, DateTime now) => isMet(id) || isPacking(id)
      ? this
      : noting(notes.copyWith(packing: [...notes.packing, Packing(id: id, word: word, on: dailyDateKey(now))]));

  /// Who comes today: the first one found before today, and only one a day.
  Packing? arriving(DateTime now) {
    final today = dailyDateKey(now);
    if ((notes.cameOn ?? '').compareTo(today) >= 0) return null;
    return notes.packing.where((p) => !isMet(p.id) && p.on.compareTo(today) < 0).firstOrNull;
  }

  /// [id] is here.
  VillagerBook came(String id, DateTime now) => noting(notes.copyWith(
      packing: [for (final p in notes.packing) if (p.id != id) p], cameOn: dailyDateKey(now)));
}
