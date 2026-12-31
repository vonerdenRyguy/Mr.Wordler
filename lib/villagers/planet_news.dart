import 'dart:math' as math;

import '../daily/daily_seed.dart';
import '../game/word_runs.dart' show readingOf;
import '../letterra/planet.dart' show kPlanetBoard;
import 'catch_up_lines.dart' show kThingLines;
import 'families.dart';
import 'planet_news_stories.dart';
import 'topic_words.dart';
import 'village_book.dart';

// Planet News (spec-46; Ryan, 2026-12-31): once a week, on Saturday, your
// villagers put on a very serious news show about very small things. The camera
// flies to what everyone in the family built, one word somebody spelled gets out
// of hand, and the whole family votes on how it ends. What wins stands in
// everybody's village until the next show.
//
// This file works out the show; screens/planet_news_painter.dart draws it and
// screens/village_news.dart plays it. The jokes are in planet_news_stories.dart.

const kPlanetNewsCoins = 15;

/// How many villages the camera flies to.
const kNewsVisitsMost = 3;

/// One village on the planet: yours, or somebody's in the family.
class NewsPlace {
  const NewsPlace({
    required this.id,
    required this.name,
    required this.slot,
    this.me = false,
    this.buildings = const [],
    this.words = const [],
    this.cleared = 0,
    this.people = const [],
  });

  /// Whose it is: a player of this phone, or an account of the family online.
  final String id, name;
  final bool me;

  /// The harbor it is shown at.
  final int slot;
  final List<({String word, List<int> cells})> buildings;

  /// Every word that stands there, in capitals.
  final List<String> words;

  /// How many squares of Hush are gone.
  final int cleared;

  /// Villagers who live there and may say something (not in yours).
  final List<Villager> people;
}

/// Somebody who works for the news. [harbor]: whose villager, null for yours.
typedef NewsStaff = ({Villager who, int? harbor});

/// What was new in a village when you last looked.
class NewsSeen {
  const NewsSeen({this.buildings = const {}, this.words = const {}, this.cleared = 0});
  final Map<String, int> buildings;
  final Set<String> words;
  final int cleared;

  Map<String, dynamic> toJson() => {'b': buildings, 'w': words.toList(), 'c': cleared};

  static NewsSeen fromJson(Map<dynamic, dynamic> j) => NewsSeen(
        buildings: {for (final e in (j['b'] as Map).entries) e.key as String: e.value as int},
        words: {for (final w in j['w'] as List) w as String},
        cleared: j['c'] as int,
      );
}

/// Something that came of a show: it stands in the village until the next.
class NewsStay {
  const NewsStay({required this.story, required this.end, required this.word});
  final String story, end, word;

  NewsEnd get ending => newsStoryById(story).end(end);

  /// How it is going: "The egg is still mayor."
  String get said => _fill(ending.later, word: word);

  @override
  bool operator ==(Object other) => other is NewsStay && other.story == story && other.end == end && other.word == word;
  @override
  int get hashCode => Object.hash(story, end, word);

  Map<String, dynamic> toJson() => {'story': story, 'end': end, 'word': word};

  static NewsStay? fromJson(Object? raw) => switch (raw) {
        {'story': final String story, 'end': final String end, 'word': final String word} => NewsStay(story: story, end: end, word: word),
        _ => null,
      };
}

/// What you remember of the shows. Saved with the villagers (TownNotes).
class PlanetNewsMemory {
  const PlanetNewsMemory({this.on, this.left, this.seen = const {}, this.told = const [], this.stays = const [], this.unsent});

  /// The Saturday of the last show you watched to the end, and of one you left
  /// halfway: that one waits behind other news.
  final String? on, left;

  /// By [NewsPlace.id].
  final Map<String, NewsSeen> seen;

  /// The last stories, the latest at the end.
  final List<String> told;

  /// What came of the last one.
  final List<NewsStay> stays;

  /// Your own vote, while it hasn't reached the family (no internet).
  final NewsWeek? unsent;

  PlanetNewsMemory leaving(String saturday) => PlanetNewsMemory(on: on, left: saturday, seen: seen, told: told, stays: stays, unsent: unsent);
  PlanetNewsMemory staying(List<NewsStay> stays, {NewsWeek? unsent}) =>
      PlanetNewsMemory(on: on, left: left, seen: seen, told: told, stays: stays, unsent: unsent);

  Map<String, dynamic> toJson() => {
        if (on != null) 'on': on,
        if (left != null) 'left': left,
        'seen': {for (final e in seen.entries) e.key: e.value.toJson()},
        'told': told,
        'stays': [for (final s in stays) s.toJson()],
        if (unsent case final week?) 'unsent': {'on': week.on, ...week.toJson()},
      };

  static PlanetNewsMemory? fromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return PlanetNewsMemory(
        on: raw['on'] as String?,
        left: raw['left'] as String?,
        seen: {for (final e in (raw['seen'] as Map).entries) e.key as String: NewsSeen.fromJson(e.value as Map)},
        told: [for (final t in raw['told'] as List) t as String],
        stays: [
          for (final s in raw['stays'] as List)
            if (NewsStay.fromJson(s) case final stay?) stay,
        ],
        unsent: switch (raw['unsent']) { {'on': final String on} && final week => NewsWeek.fromJson(on, week), _ => null },
      );
    } catch (_) {
      return null;
    }
  }
}

/// The story of one Saturday, the same for the whole family, and who voted for
/// which ending. The first of them to watch picks the story.
class NewsWeek {
  const NewsWeek({required this.on, required this.story, this.word = '', this.who = '', this.votes = const {}});

  final String on, story, word;

  /// Who spelled (or built) it: a [NewsPlace.id].
  final String who;

  /// Voter -> `a` or `b`.
  final Map<String, String> votes;

  NewsWeek voting(String voter, String end) => NewsWeek(on: on, story: story, word: word, who: who, votes: {...votes, voter: end});

  int count(String end) => votes.values.where((v) => v == end).length;

  /// The endings that lead: both of them when it is a tie.
  List<String> get leading {
    final a = count('a'), b = count('b');
    return a == 0 && b == 0 ? const [] : [if (a >= b) 'a', if (b >= a) 'b'];
  }

  List<NewsStay> get stays => [for (final e in leading) NewsStay(story: story, end: e, word: word)];

  /// The same story, before anybody voted.
  NewsWeek get blank => NewsWeek(on: on, story: story, word: word, who: who);
  bool sameStory(NewsWeek other) => on == other.on && story == other.story && word == other.word;

  Map<String, dynamic> toJson() => {'story': story, 'word': word, 'who': who, 'votes': votes};

  static final _word = RegExp(r'^[A-Z]{0,15}$');

  static NewsWeek? fromJson(String on, Object? raw) {
    if (raw case {'story': final String story, 'word': final String word, 'who': final String who, 'votes': final Map<dynamic, dynamic> votes}
        when _word.hasMatch(word) && kNewsStories.any((s) => s.id == story)) {
      return NewsWeek(on: on, story: story, word: word, who: who, votes: {
        for (final e in votes.entries)
          if (e.value == 'a' || e.value == 'b') '${e.key}': e.value as String,
      });
    }
    return null;
  }
}

/// Every word of two letters or more that [letters] (board square -> letter)
/// spell, for a village whose "up" is [turn] quarter turns (word_runs.dart).
List<String> newsWordsOn(Map<int, String> letters, int turn) {
  final out = <String>[];
  for (final (step, isRow) in const [(1, true), (kPlanetBoard, false)]) {
    final back = readingOf(isRow, turn).reversed;
    for (final first in letters.keys) {
      if (letters.containsKey(first - step)) continue;
      final word = [for (var i = first; letters.containsKey(i); i += step) letters[i]!];
      if (word.length > 1) out.add((back ? word.reversed : word).join());
    }
  }
  return out;
}

/// What a picture of the show is.
enum PlanetShot { hello, visit, head, live, saw, silly, weather, vote, bye }

class PlanetPage {
  const PlanetPage(this.shot, this.by, this.text, {this.strip = '', this.visit});

  final PlanetShot shot;
  final NewsStaff by;
  final String text, strip;

  /// Where the camera flies: a harbor and the building on it.
  final ({int slot, String word, List<int> cells})? visit;
}

/// The last Saturday up to [now]: which show is on.
String newsSaturday(DateTime now) => dailyDateKey(addCalendarDays(now, -((now.weekday - DateTime.saturday) % 7)));

/// A whole show, ready to play.
class PlanetNews {
  const PlanetNews({
    required this.week,
    required this.fresh,
    required this.places,
    required this.staff,
    required this.pages,
    required this.sunny,
    required this.after,
  });

  /// The story, with the votes so far; [fresh]: nobody picked it before you.
  final NewsWeek week;
  final bool fresh;
  final List<NewsPlace> places;

  /// At the desk, out there, the one who saw it, and the weather. Then others.
  final List<NewsStaff> staff;
  final List<PlanetPage> pages;

  /// Whether any Hush was cleared.
  final bool sunny;

  /// What to remember once it has been watched.
  final PlanetNewsMemory after;

  NewsStory get story => newsStoryById(week.story);
  String get word => week.word;

  /// Whose word it is, when that is known.
  NewsPlace? get star => places.where((p) => p.id == week.who).firstOrNull;

  String fill(String line) => _fill(line, word: word, star: star, desk: staff[0].who.name, live: staff[1].who.name, saw: staff[2].who.name);

  /// The last picture, once you have voted: [now] has your vote in it.
  PlanetPage bye(NewsWeek now, String mine) {
    final desk = staff.first, lead = now.leading;
    final a = now.count('a'), b = now.count('b');
    if (now.votes.length < 2) return PlanetPage(PlanetShot.bye, desk, fill(story.end(mine).text), strip: fill(story.end(mine).strip));
    if (lead.length > 1) {
      return PlanetPage(PlanetShot.bye, desk, 'It is a tie! So we do both, for now. Good night.', strip: '$a TO $b. HEN IS NERVOUS.');
    }
    final won = story.end(lead.first);
    return PlanetPage(PlanetShot.bye, desk, fill(won.text), strip: '${math.max(a, b)} TO ${math.min(a, b)} FOR "${won.label.toUpperCase()}"');
  }

  /// [memory] once it was watched to the end.
  PlanetNewsMemory seen(NewsWeek now, {NewsWeek? unsent}) => after.staying(now.stays, unsent: unsent);
}

const _uncounted = {
  'JAM', 'RICE', 'SOUP', 'CORN', 'KALE', 'TOFU', 'MILK', 'BREAD', 'PASTA', 'HONEY', 'BACON', 'CANDY', 'TOAST', 'CREAM', 'CHEESE', 'BUTTER', //
};

/// Words that make no good star: they don't fit the lines, or the stomach.
const _left = <String, Set<String>>{
  'food': {'OATS', 'MEAT', 'HAM', 'FISH', 'SANDWICH'},
  'home': {'BATH', 'STAIRS', 'BASEMENT', 'ATTIC', 'KITCHEN', 'BEDROOM', 'PORCH', 'WALL', 'FLOOR', 'ROOF', 'GARDEN', 'CLOCK'},
  'weather': {'SUN', 'WET', 'ICY', 'DEW', 'WARM', 'COLD', 'HEAT', 'COOL', 'CLEAR', 'SUNNY', 'WINDY', 'RAINY', 'FOGGY', 'CHILL', 'SNOWY', 'FREEZE', 'BREEZE', 'CLOUDY', 'WINTER', 'SUMMER', 'SPRING', 'AUTUMN', 'SEASON', 'FLOOD'},
};

/// Buildings that do move.
const _moving = {'MILL', 'WINDMILL', 'BOAT', 'CANOE', 'SWING', 'KITE', 'BALLOON', 'BELL'};

/// The words of topic [id] a story may be about.
Set<String> newsWordsOf(String id) => topicById(id).words.toSet().difference(_left[id] ?? const {});

final _starWords = {for (final t in const ['food', 'animals', 'home', 'weather']) ...newsWordsOf(t)};

String _fill(String line, {required String word, NewsPlace? star, String desk = '', String live = '', String saw = ''}) {
  final low = word.toLowerCase(), you = star == null || star.me;
  final who = you ? 'you' : star.name, whose = you ? 'your' : "${star.name}'s";
  String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  return line.replaceAllMapped(RegExp(r'\{([^}]+)\}'), (m) => switch (m[1]!) {
        'word' => low,
        'WORD' => word,
        'a word' => _uncounted.contains(word) ? low : '${'AEIOU'.contains(word.isEmpty ? ' ' : word[0]) ? 'an' : 'a'} $low',
        'n' => '${word.length}',
        'who' => who,
        'Who' => cap(who),
        'WHO' => who.toUpperCase(),
        'whose' => whose,
        'Whose' => cap(whose),
        'desk' => desk,
        'live' => live,
        'LIVE' => live.toUpperCase(),
        'saw' => saw,
        'SAW' => saw.toUpperCase(),
        _ => '',
      });
}

/// This Saturday's show, or null when you have seen it or there are fewer than
/// three villagers to make it.
///
/// [places]: your village first, then the family's. [week]: the story the
/// family has already, if somebody watched before you. [real]: whether a word
/// may be brought up by the game (until the word list is here, no sports).
PlanetNews? planetNews({
  required VillagerBook book,
  required DateTime now,
  required List<NewsPlace> places,
  NewsWeek? week,
  bool Function(String word)? real,
}) {
  final saturday = newsSaturday(now), had = book.notes.show;
  if (places.isEmpty || (had?.on ?? '').compareTo(saturday) >= 0) return null;
  final rnd = math.Random(dayNumber(DateTime.parse(saturday)) * 31 + 7);

  // Who makes it. Whoever has lived here longest sits at the desk for good; the
  // others take turns. A new village borrows from the family.
  final own = [for (final v in book.grownUps) (who: v, harbor: null as int?)];
  final guests = [for (final p in places.skip(1)) for (final v in p.people) if (!isKid(v.id)) (who: v, harbor: p.slot as int?)];
  if (own.isEmpty || own.length + guests.length < 3) return null;
  final turn = [...own.skip(1)]..shuffle(rnd);
  final staff = <NewsStaff>[own.first, ...turn, ...guests];

  // What is new since your last show.
  final families = places.length > 1;
  final visits = <(NewsPlace, ({String word, List<int> cells}))>[];
  final fresh = <(NewsPlace, String)>[];
  var cleared = 0;
  final seen = <String, NewsSeen>{};
  for (final p in places) {
    final old = had?.seen[p.id], count = <String, int>{};
    final news = <({String word, List<int> cells})>[];
    for (final b in p.buildings) {
      final n = count[b.word] = (count[b.word] ?? 0) + 1;
      if (n > (old?.buildings[b.word] ?? 0)) news.add(b);
    }
    // The furthest up the planet is the biggest news.
    if (news.isNotEmpty) visits.add((p, news.reduce((a, b) => _rank(b.word) > _rank(a.word) ? b : a)));
    final stars = {for (final w in p.words) if (_starWords.contains(w)) w};
    fresh.addAll([for (final w in stars) if (!(old?.words.contains(w) ?? false)) (p, w)]);
    cleared += math.max(0, p.cleared - (old?.cleared ?? 0));
    seen[p.id] = NewsSeen(buildings: count, words: stars, cleared: p.cleared);
  }
  // The family first; you know what you built yourself.
  visits.sort((a, b) => (a.$1.me ? 1 : 0) - (b.$1.me ? 1 : 0));

  final shared = week != null && week.on == saturday;
  final story = shared ? week : _pickWeek(saturday, had?.told ?? const [], fresh, places, real, rnd);
  final star = places.where((p) => p.id == story.who).firstOrNull;
  final tale = newsStoryById(story.story);
  final desk = staff[0], live = staff[1], saw = staff[2], sky = staff[staff.length > 3 ? 3 : 2];
  String fill(String line) => _fill(line, word: story.word, star: star, desk: desk.who.name, live: live.who.name, saw: saw.who.name);

  final last = had?.stays.firstOrNull;
  final hello = last != null && rnd.nextBool()
      ? _fill(last.ending.later, word: last.word)
      : kNewsHellos[dayNumber(DateTime.parse(saturday)) ~/ 7 % kNewsHellos.length];
  final pages = <PlanetPage>[
    PlanetPage(PlanetShot.hello, desk, 'Good evening. This is Planet News. $hello', strip: families ? 'THIS WEEK ON YOUR PLANET' : 'THIS WEEK IN YOUR VILLAGE'),
    for (final (i, (p, b)) in visits.take(families ? kNewsVisitsMost : 1).indexed)
      () {
        // One of their own villagers tells it, as at home.
        final lines = [for (final l in kThingLines[b.word] ?? const <String>[]) if (!RegExp(r'\b[Yy]ou\b').hasMatch(l)) l];
        final local = p.me ? live : p.people.isEmpty ? null : (who: p.people[rnd.nextInt(p.people.length)], harbor: p.slot as int?);
        final by = local ?? live;
        final text = local != null && lines.isNotEmpty
            ? lines[rnd.nextInt(lines.length)]
            : _fill(kNewsVisits[i % kNewsVisits.length].replaceAll('{place}', b.word.toLowerCase()), word: b.word, star: p);
        final whose = p.me ? 'YOUR' : "${p.name.toUpperCase()}'S";
        return PlanetPage(PlanetShot.visit, by, text, strip: '$whose NEW ${b.word}', visit: (slot: p.slot, word: b.word, cells: b.cells));
      }(),
    PlanetPage(PlanetShot.head, desk, fill(tale.head.$1), strip: fill(tale.head.$2)),
    PlanetPage(PlanetShot.live, live, fill(tale.live.$1), strip: fill(tale.live.$2)),
    // (In a family the flights take its place.)
    if (!families || visits.length < 2) PlanetPage(PlanetShot.saw, saw, fill(tale.saw.$1), strip: fill(tale.saw.$2)),
    PlanetPage(PlanetShot.silly, live, fill(tale.silly.$1), strip: fill(tale.silly.$2)),
    PlanetPage(
      PlanetShot.weather,
      sky,
      (cleared > 0 ? kNewsSunny : kNewsGray)[rnd.nextInt(cleared > 0 ? kNewsSunny.length : kNewsGray.length)]
          .replaceAll('{You}', families ? 'You all' : 'You')
          .replaceAll('{your}', families ? 'your family\'s' : 'your'),
      strip: cleared == 0
          ? 'NEW WORDS MAKE IT SUNNY'
          : had == null
              ? 'SUNNY SO FAR: $cleared SQUARES'
              : 'NEW SUN: $cleared ${cleared == 1 ? 'SQUARE' : 'SQUARES'}',
    ),
    PlanetPage(PlanetShot.vote, desk, fill(tale.ask), strip: families ? 'EVERYONE GETS A VOTE' : 'YOU DECIDE'),
  ];

  final told = [...?had?.told]..remove(story.story);
  return PlanetNews(
    week: story,
    fresh: !shared,
    places: places,
    staff: staff,
    pages: pages,
    sunny: cleared > 0,
    after: PlanetNewsMemory(on: saturday, seen: {...?had?.seen, ...seen}, told: [...told, story.story]),
  );
}

final _order = kThingLines.keys.toList();
int _rank(String building) => _order.indexOf(building);

// The story of this Saturday: one that can be told and wasn't lately, about a
// word somebody spelled since the last show.
NewsWeek _pickWeek(String saturday, List<String> told, List<(NewsPlace, String)> fresh, List<NewsPlace> places, bool Function(String word)? real, math.Random rnd) {
  (NewsPlace, String)? starOf(NewsStory s) {
    List<(NewsPlace, String)> of;
    switch (s.id) {
      case 'nothing':
        return (places.first, '');
      case 'building':
        of = [for (final p in places) for (final b in p.buildings) if (!_moving.contains(b.word)) (p, b.word)];
      case 'sports':
        // The longest word on the whole planet.
        of = [for (final p in places) for (final w in p.words) if (w.length >= 5 && w.length <= 10 && (real?.call(w) ?? false)) (p, w)];
        final most = of.fold(0, (n, x) => math.max(n, x.$2.length));
        of = [for (final x in of) if (x.$2.length == most) x];
      case 'noise':
        of = [for (final x in fresh) if (x.$2.length <= 6) x];
      default:
        final words = newsWordsOf(s.topic!);
        of = [for (final x in fresh) if (words.contains(x.$2)) x];
    }
    if (of.isEmpty) return null;
    // One with a picture if there is one, and a different person each week.
    final drawn = [for (final x in of) if (kNewsPictures.containsKey(x.$2)) x];
    final from = drawn.isEmpty ? of : drawn;
    final people = {for (final x in from) x.$1.id}.toList();
    final who = people[(dayNumber(DateTime.parse(saturday)) ~/ 7) % people.length];
    final theirs = [for (final x in from) if (x.$1.id == who) x];
    return theirs[rnd.nextInt(theirs.length)];
  }

  // Never told first, in order; then the one told longest ago.
  final order = [
    for (final s in kNewsStories) if (!told.contains(s.id)) s,
    for (final id in told) if (kNewsStories.any((s) => s.id == id)) newsStoryById(id),
  ];
  for (final s in order) {
    if (starOf(s) case (final p, final word)) return NewsWeek(on: saturday, story: s.id, word: word, who: s.id == 'nothing' ? '' : p.id);
  }
  return NewsWeek(on: saturday, story: 'nothing');
}

/// The words there is a picture of (life_sheet.dart, decor_sheet.dart); the
/// others show as letter tiles.
const kNewsPictures = <String, String>{
  'EGG': 'egg', 'CARROT': 'carrot', 'FISH': 'fishy', 'HEN': 'hen0', 'CHICKEN': 'hen0', 'FOX': 'fox0', 'BAT': 'bat', //
  'LAMP': 'd_lamp',
};
