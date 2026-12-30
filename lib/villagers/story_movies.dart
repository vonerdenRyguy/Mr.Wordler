import 'dart:math' as math;

import '../daily/daily_seed.dart';
import '../letterra/planet.dart' show Band, bandAt, kPlanetBoard;
import '../village/block_homes.dart';
import 'catch_up.dart';
import 'families.dart';
import 'story_lines.dart';
import 'town_story.dart';
import 'village_book.dart';
import 'villager_look.dart' show bornGirl;
import 'villager_names.dart' show nameChoicesFor;

// Two of them fall in love, move in together and have a little one, in small
// movies you steer (spec-45 part 2; Ryan, 2026-12-30): whether to ask, where the
// date is, whose house they take. When their house is too small they ask you
// for a bigger one, and building it is how you help.
//
// This file works out which movie there is and what your choice does;
// screens/village_news.dart plays it.

/// One of two things to choose: a picture and a word or two.
class StoryChoice {
  const StoryChoice(this.id, this.label, {this.play, this.place, this.home, this.build = false, this.later = false});

  final String id, label;

  /// Its picture: a scene, a building, or a home.
  final StoryPlay? play;
  final NewsThing? place;
  final BlockHome? home;

  /// "Let's build!", and "Not yet".
  final bool build, later;
}

/// One picture and what is said in it.
class StoryPage {
  const StoryPage(this.by, this.text, {this.play, this.place, this.home, this.sample, this.party = false, this.steps});

  final Villager by;
  final String text;

  /// The scene they play, or the building or home they stand in front of.
  final StoryPlay? play;
  final NewsThing? place;
  final BlockHome? home;

  /// A home they dream of: just how big it is.
  final HomeKind? sample;
  final bool party;

  /// How far they are, shown as a row of hearts.
  final TownStory? steps;
}

/// A movie about [a] and [b] (and [kid]): the last of [pages] is a choice
/// between [two], if there is one, and [after] shows what came of it.
class StoryMovie {
  const StoryMovie({required this.a, required this.b, this.kid, required this.pages, this.two, this.after, required this.band});

  final Villager a, b;
  final Villager? kid;
  final List<StoryPage> pages;
  final (StoryChoice, StoryChoice)? two;
  final List<StoryPage> Function(StoryChoice choice)? after;

  /// The country it plays in.
  final Band band;
}

/// What the two of them come to you with.
enum TaleKind {
  /// "Should I ask her on a date?"
  ask,

  /// Five dates later: "Shall we live together?"
  moveIn,

  /// "Can you build us a house?"
  needHouse,

  /// You built it.
  gotHouse,

  /// "Shall we get the house ready for a little one?"
  nest,

  /// The little one is here.
  littleOne,
}

/// Something the two of them wait to tell you. Like the news, whoever tells it
/// has a speech bubble over their head.
class StoryTale implements VillagerTale {
  StoryTale._(this.kind, this.a, this.b, this.now, {this.homes = const [], this.need, this.want, this.small, this.baby, this.had = const []});

  final TaleKind kind;
  final Villager a, b;
  final DateTime now;

  /// Where they could live (one or two), or the house it is about.
  final List<BlockHome> homes;

  /// How big a house they need, the one you were asked for, and theirs now.
  final HomeKind? need;
  final HouseWant? want;
  final BlockHome? small;

  /// The child who comes.
  final Villager? baby;

  /// Homes that are big enough, but not free.
  final List<int> had;

  @override
  Villager get teller => a;
  @override
  int? get run => null;
  @override
  int? get home => homes.firstOrNull?.cell ?? small?.cell;

  /// Whether it is about a child.
  bool get forKid => kind == TaleKind.nest || kind == TaleKind.littleOne || (want?.kid ?? kidWanted);
  late final bool kidWanted = a.partner == b.id;

  /// These may wait a day for other news; the big moments may not.
  bool get canWait => kind == TaleKind.ask || kind == TaleKind.nest || (kind == TaleKind.needHouse && kidWanted);

  Band get _band {
    final home = homes.firstOrNull ?? small;
    if (home != null) return home.band;
    final band = bandAt(a.cell ~/ kPlanetBoard, a.cell % kPlanetBoard);
    return band == Band.deep ? Band.sunnyShore : band;
  }

  /// [plot]: whether a spot for the house they need is marked in Build.
  StoryMovie movie({bool plot = false}) {
    final say = _Say(a, b, now);
    StoryPage page(Villager by, List<String> lines, {StoryPlay? play, BlockHome? home, HomeKind? sample, bool party = false}) =>
        StoryPage(by, say(by, lines), play: play, home: home, sample: sample, party: party);
    StoryMovie of(List<StoryPage> pages, {(StoryChoice, StoryChoice)? two, List<StoryPage> Function(StoryChoice)? after}) =>
        StoryMovie(a: a, b: b, kid: baby, pages: pages, two: two, after: after, band: _band);
    const notYet = StoryChoice('no', 'Not yet', later: true);

    List<StoryPage> movedIn(BlockHome home) => [page(b, kMovedIn, home: home, party: true)];
    (StoryChoice, StoryChoice) nestChoice() => (const StoryChoice('yes', "Yes, let's!", play: StoryPlay.idea), notYet);
    List<StoryPage> nestAfter(StoryChoice c) => c.id == 'no'
        ? [page(a, kNestNotYet)]
        : [
            page(b, kNestYes, play: StoryPlay.together),
            StoryPage(a, kNestRule, steps: TownStory(a: a.id, b: b.id, kid: true, need: nestDays)),
          ];

    switch (kind) {
      case TaleKind.ask:
        return of(
          [page(a, kAskFirst, play: StoryPlay.secret), page(a, kAskThen, play: StoryPlay.secret)],
          two: (const StoryChoice('yes', 'Yes, ask!', play: StoryPlay.together), notYet),
          after: (c) => c.id == 'no'
              ? [page(a, kNotYet, play: StoryPlay.secret)]
              : [
                  page(b, kSaysYes, party: true),
                  StoryPage(a, kDateRule, steps: TownStory(a: a.id, b: b.id, need: kDates)),
                ],
        );
      case TaleKind.moveIn:
        if (homes.length < 2) return of([page(a, kMoveInAsk), page(b, kOneHouse), ...movedIn(homes.first)]);
        return of(
          [page(a, kMoveInAsk), page(b, kWhichHouse)],
          two: (
            StoryChoice('home0', "${a.name}'s house", home: homes[0]),
            StoryChoice('home1', "${b.name}'s house", home: homes[1]),
          ),
          after: (c) => movedIn(c.home!),
        );
      case TaleKind.needHouse:
        final ask = kidWanted
            ? (plot ? kBuildAsk : kBuildAskAnywhere)
            : (plot ? kBuildAskSmall : kBuildAskSmallAnywhere);
        return of(
          [
            if (kidWanted) ...[page(b, kTooSmall, play: StoryPlay.idea), page(a, kTooSmallThen, home: small)] else page(a, kNoHouse),
            StoryPage(b, ask, sample: need),
          ],
          two: (const StoryChoice('build', "Let's build!", build: true), const StoryChoice('later', 'Later', later: true)),
          after: (c) => c.build ? const [] : [page(a, kBuildLater)],
        );
      case TaleKind.gotHouse:
        if (!want!.kid) return of([page(a, kGotHouse, home: homes.first, party: true), page(b, kMovedIn, home: homes.first)]);
        return of(
          [page(a, kGotHouse, home: homes.first, party: true), page(b, kNestAsk, home: homes.first)],
          two: nestChoice(),
          after: nestAfter,
        );
      case TaleKind.nest:
        return of([page(a, kNestAsk, home: homes.first)], two: nestChoice(), after: nestAfter);
      case TaleKind.littleOne:
        return of([
          page(a, kLittleFirst),
          StoryPage(b, say(b, [kLittleThen[baby!.girl ? 0 : 1]]), play: StoryPlay.little),
        ]);
    }
  }

  /// How many days they need to get ready.
  int nestDays = kNestDays.first;

  /// [book] once you have watched it and chosen [choice] (null: you left before
  /// that, which costs nothing). [plot]: where the house they need would fit.
  VillagerBook seen(VillagerBook book, String? choice, {BlockHome? plot}) {
    switch (kind) {
      case TaleKind.ask:
        final asked = book.asked(now);
        return choice == 'yes' ? asked.begin(TownStory(a: a.id, b: b.id, need: kDates)) : asked;
      case TaleKind.moveIn:
        final home = homes[choice == 'home1' && homes.length > 1 ? 1 : 0];
        return book.ended().pair(a.id, b.id, now).settleIn(a.id, b.id, home);
      case TaleKind.needHouse:
        return book.asked(now).wanting(HouseWant(a: a.id, b: b.id, kind: need!, kid: kidWanted, plot: plot, had: had));
      case TaleKind.gotHouse || TaleKind.nest:
        var next = book.wanting(null).asked(now);
        if (want case HouseWant(kid: false)) next = next.ended().pair(a.id, b.id, now);
        // (A house they lived in already stays theirs, also with "not yet".)
        next = next.settleIn(a.id, b.id, homes.first);
        return choice == 'yes' ? next.begin(TownStory(a: a.id, b: b.id, kid: true, need: nestDays)) : next;
      case TaleKind.littleOne:
        return book.ended().addKid(baby!.id, baby!.name, now);
    }
  }
}

/// The two of them have something to tell you, or null. [homes] is what stands
/// in the village and [livesIn] who lives where.
StoryTale? storyTale({
  required VillagerBook book,
  required DateTime now,
  required List<BlockHome> homes,
  required Map<String, BlockHome> livesIn,
}) {
  final today = dailyDateKey(now);

  // Where [a] and [b] can live: their own house first, then an empty one, then
  // one with room; the nearest of each.
  List<BlockHome> room(Villager a, Villager b, {bool kid = false}) {
    int far(BlockHome h) => (h.row - a.cell ~/ kPlanetBoard).abs() + (h.col - a.cell % kPlanetBoard).abs();
    int rank(BlockHome h) => livesIn[a.id] == h
        ? 0
        : livesIn[b.id] == h
            ? 1
            : livesIn.containsValue(h)
                ? 3
                : 2;
    return [for (final h in homes) if (book.fits(h, a.id, b.id, livesIn, kid: kid)) h]
      ..sort((x, y) => rank(x) != rank(y) ? rank(x) - rank(y) : far(x) - far(y));
  }

  HomeKind need(int people) => HomeKind.values.firstWhere((k) => k.room >= people, orElse: () => HomeKind.palace);

  List<int> big(HomeKind kind) => [for (final h in homes) if (h.kind.index >= kind.index) h.cell];

  // 1. The house you were asked for.
  final want = book.notes.want;
  if (want != null) {
    final a = book.byId(want.a), b = book.byId(want.b);
    if (a != null && b != null) {
      final fit = room(a, b, kid: want.kid);
      if (fit.isEmpty) return null;
      return StoryTale._(TaleKind.gotHouse, a, b, now, homes: [fit.first], want: want)
        ..nestDays = _nestDays(book, a.id);
    }
  }

  // 2. The end of a story, the day after its last step.
  final story = book.story;
  if (story != null) {
    if (!story.ripe || (story.on ?? '').compareTo(today) >= 0) return null;
    final a = book.byId(story.a), b = book.byId(story.b);
    if (a == null || b == null) return null;
    if (story.kid) {
      final id = book.nextKidId(a.id, b.id), girl = bornGirl(id);
      final names = nameChoicesFor(id, girl: girl, taken: book.names);
      return StoryTale._(TaleKind.littleOne, a, b, now,
          small: livesIn[a.id], baby: Villager(id: id, name: names.first, cell: a.cell, girl: girl));
    }
    final fit = room(a, b);
    if (fit.isEmpty) return StoryTale._(TaleKind.needHouse, a, b, now, need: need(2), had: big(need(2)));
    final own = [for (final h in fit) if (h == livesIn[a.id] || h == livesIn[b.id]) h];
    return StoryTale._(TaleKind.moveIn, a, b, now, homes: own.isEmpty ? [fit.first] : own);
  }

  // 3. A new one: once a day at most.
  if (book.askedToday(now)) return null;
  if (book.nextCouple(now) case (final a, final b)) return StoryTale._(TaleKind.ask, a, b, now);
  if (book.nextParents case (final a, final b)) {
    final fit = room(a, b, kid: true), days = _nestDays(book, a.id);
    if (fit.isNotEmpty) return StoryTale._(TaleKind.nest, a, b, now, homes: [fit.first])..nestDays = days;
    final size = need(3 + book.kidsOf(a.id).length);
    return StoryTale._(TaleKind.needHouse, a, b, now, need: size, small: livesIn[a.id], had: big(size));
  }
  return null;
}

int _nestDays(VillagerBook book, String a) => kNestDays[math.min(book.kidsOf(a).length, kNestDays.length - 1)];

const _dateLabels = {
  StoryPlay.picnic: 'A picnic',
  StoryPlay.dance: 'A dance',
  StoryPlay.stars: 'The stars',
  StoryPlay.umbrella: 'A rainy walk',
  StoryPlay.carve: 'Our letter',
};
const _nestLabels = {
  StoryPlay.sweep: 'Sweep',
  StoryPlay.paint: 'Paint',
  StoryPlay.bed: 'A small bed',
  StoryPlay.swing: 'A swing',
  StoryPlay.curtains: 'Curtains',
  StoryPlay.plant: 'Flowers',
  StoryPlay.song: 'A song',
  StoryPlay.bake: 'Biscuits',
};

/// Today's step of [story]: a date or a day of getting ready, and you choose
/// what they do. [places]: the buildings of the village, for a date there.
StoryMovie stepMovie(TownStory story, Villager a, Villager b, DateTime now, {required List<NewsThing> places, required Band band}) {
  final say = _Say(a, b, now), n = math.max(0, story.steps - 1);
  final labels = story.kid ? _nestLabels : _dateLabels, plays = labels.keys.toList();
  StoryChoice scene(int i) => StoryChoice(plays[i % plays.length].name, labels[plays[i % plays.length]]!, play: plays[i % plays.length]);

  // A building of yours each day, another one every time.
  final by = <String, NewsThing>{for (final p in places) if (kPlaceLines.containsKey(p.key)) p.key: p}.values.toList();
  final two = story.kid
      ? (scene(n * 2), scene(n * 2 + 1))
      : (
          scene(n),
          switch (by) {
            [] => scene(n + 2),
            _ => () {
                final at = by[(n + a.id.hashCode.abs() + b.id.hashCode.abs()) % by.length];
                return StoryChoice('at-${at.key}', 'The ${at.name}', place: at);
              }(),
          },
        );
  return StoryMovie(
    a: a,
    b: b,
    band: band,
    pages: [StoryPage(a, say(a, story.kid ? kNestDay : kDateAsk))],
    two: two,
    after: (c) => [
      c.place == null
          ? StoryPage(b, say(b, kSceneLines[c.id]!), play: c.play)
          : StoryPage(b, kPlaceLines[c.place!.key]!, place: c.place),
      StoryPage(a, storyNext(story), steps: story),
    ],
  );
}

/// How far they are, in their own words.
String storyNext(TownStory story) {
  final left = story.need - story.steps;
  if (left <= 0) return story.kid ? 'All done! I think someone comes tomorrow!' : 'Come back tomorrow. I have a big question!';
  final more = '${left == 1 ? 'Just one' : left} more ${story.kid ? 'day' : 'date'}${left == 1 ? '' : 's'}';
  return story.kid ? 'So nice! $more, and a little one comes!' : 'That was lovely! $more, and we move in!';
}

// Picks a line for whoever speaks: another day, another one.
class _Say {
  _Say(this.a, this.b, DateTime now) : _day = dayNumber(now);
  final Villager a, b;
  final int _day;

  String call(Villager by, List<String> lines) =>
      newsLine(lines[(_day + lines.first.length + by.id.codeUnits.fold<int>(0, (x, y) => x + y)) % lines.length], b: by.id == a.id ? b : a);
}
