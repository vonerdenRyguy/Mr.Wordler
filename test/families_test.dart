// Villager families: who moves in together, when a child comes, where everyone
// lives, and what they talk about.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart' show kPlanetBoard;
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/topic_words.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/villager_look.dart';
import 'package:namer_app/villagers/villager_scenes.dart';
import 'package:namer_app/villagers/wish.dart';

import 'town_life_test.dart' show town;

Villager who(String id, {int hearts = 0, int cell = 5000}) => Villager(id: id, name: id.toUpperCase(), cell: cell, hearts: hearts);

void main() {
  final day = DateTime(2026, 12, 27);
  VillagerBook family() => VillagerBook([who('v1', hearts: 2), who('v2', hearts: 1), who('v3')]).pair('v1', 'v2', day);

  test('only good friends think of a date, and someone else may ask another day', () {
    expect(VillagerBook([who('v1', hearts: 2), who('v2', hearts: 3)]).nextStory(day, room: true), isNull);
    final three = VillagerBook([who('v1', hearts: 3), who('v2', hearts: 4), who('v3', hearts: 5)]);
    final pairs = {
      for (var d = 0; d < 3; d++)
        if (three.nextStory(day.add(Duration(days: d)), room: false) case final s?) {s.a, s.b}.join(),
    };
    // (v2 is a girl, the others are boys.)
    expect(pairs, {'v1v2', 'v2v3'});
    expect(three.asked(day).askedToday(day), isTrue);
    expect(three.asked(day).askedToday(day.add(const Duration(days: 1))), isFalse);
  });

  test('a story goes one step on for each day you help either of the two', () {
    var book = VillagerBook([who('v1', hearts: 3), who('v2', hearts: 5), who('v3', hearts: 3)]);
    book = book.begin(const TownStory(a: 'v1', b: 'v2', need: kDates));
    expect(book.thank('v3', day).book.story!.steps, 0, reason: 'not about them');
    // A best friend's hearts are full, and the story still goes on.
    book = book.thank('v2', day).book;
    book = book.thank('v1', day).book;
    expect((book.story!.steps, book.story!.untold), (1, true));
    book = VillagerBook.fromJson(book.told().toJson());
    expect((book.story!.steps, book.story!.untold), (1, false));
    for (var d = 1; d < kDates; d++) {
      expect(book.story!.done, isFalse);
      book = book.thank('v1', day.add(Duration(days: d))).book;
    }
    expect((book.story!.done, book.story!.ripe), (true, false));
    // The big question waits, and another day of helping adds nothing.
    book = book.told();
    expect(book.story!.ripe, isTrue);
    expect(book.thank('v1', day.add(const Duration(days: 30))).book.story!.steps, kDates);
    expect(book.ended().story, isNull);
  });

  test('a little one needs two good friends, an empty house and many days', () {
    final couple = VillagerBook([who('v1', hearts: 3), who('v2', hearts: 3)]).pair('v1', 'v2', day);
    expect(couple.nextStory(day, room: false), isNull);
    final first = couple.nextStory(day, room: true)!;
    expect((first.kid, first.need), (true, 7));
    var book = couple.addKid(couple.nextKidId('v1', 'v2'), 'Dot', day);
    expect(parentsOf(book.kids.single.id), ('v1', 'v2'));
    expect(book.nextStory(day, room: true)!.need, 10);
    book = book.addKid(book.nextKidId('v1', 'v2'), 'Bo', day);
    expect(book.kids.map((k) => k.name), ['Dot', 'Bo']);
    expect(book.nextStory(day, room: true), isNull);
    expect(book.familyLine('v1'), 'Lives with V2 · parent of Dot and Bo');
    expect(book.familyLine(book.kids.first.id), 'Child of V1 and V2');
    // Saved and read again.
    final again = VillagerBook.fromJson(book.toJson());
    expect(again.partners, book.partners);
    expect(again.kids.map((k) => k.since), book.kids.map((k) => k.since));
  });

  test('helping everyone every single day: how long it all takes', () {
    var book = VillagerBook([who('v1'), who('v2'), who('v3'), who('v4')]);
    final when = <String>[];
    for (var d = 1; d <= 120; d++) {
      final now = day.add(Duration(days: d - 1));
      if (book.story == null) {
        if (book.nextStory(now, room: true) case final s?) book = book.begin(s);
      }
      for (final v in book.grownUps) {
        book = book.thank(v.id, now).book;
      }
      final s = book.story;
      if (s == null) continue;
      book = book.told();
      if (!s.done) continue;
      if (s.kid) {
        book = book.ended().addKid(book.nextKidId(s.a, s.b), 'K', now);
        when.add('child $d');
      } else {
        book = book.ended().pair(s.a, s.b, now);
        when.add('couple $d');
      }
    }
    // ignore: avoid_print
    print(when.join(', '));
    expect(when, ['couple 11', 'couple 16', 'child 23', 'child 30', 'child 40', 'child 50']);
  });

  test('a child never wishes for anything, nor counts as a friend to win', () {
    final book = family().addKid(kidId(0, 'v1', 'v2'), 'Dot', day);
    final wished = book.refreshWishes(day.add(const Duration(days: 9)), (_) => const Wish.topic('animals'));
    expect(wished.kids.single.wish, isNull);
    expect(wished.grownUps.every((v) => v.wish != null), isTrue);
    expect(book.thank(book.kids.single.id, day).gained, isFalse);
  });

  test('couples share a home, a child takes an empty one or sleeps at theirs', () {
    BlockHome home(int row) => BlockHome(cell: row * kPlanetBoard + 10, rows: 2, cols: 2);
    final book = family().addKid(kidId(0, 'v1', 'v2'), 'Dot', day), dot = book.kids.single.id;
    var by = book.homesIn([home(10), home(20), home(30)]);
    expect(by['v1'], by['v2']);
    expect({by['v1']!.cell, by['v3']!.cell, by[dot]!.cell}.length, 3);
    expect(emptyHomes([home(10), home(20), home(30), home(40)], book.homesIn([home(10), home(20), home(30), home(40)])), hasLength(1));
    by = book.homesIn([home(10), home(20)]);
    expect(by[dot], by['v1']);
  });

  test('a child takes after both', () {
    final kid = VillagerLook.of(kidId(0, 'v1', 'v2'), harbor: 0);
    final a = VillagerLook.of('v1', harbor: 0), b = VillagerLook.of('v2', harbor: 0);
    expect([a.hairColor, b.hairColor], contains(kid.hairColor));
  });

  final news = TownNews(spelled: [for (final t in kTopics) ...t.words], me: 'Sam');
  const pip = Speaker(id: 'v1', name: 'Pip'), moss = Speaker(id: 'v2', name: 'Moss'), fig = Speaker(id: 'v4', name: 'Fig');
  final dot = Speaker(id: kidId(0, 'v1', 'v2'), name: 'Dot'), bo = Speaker(id: kidId(0, 'v4', 'v5'), name: 'Bo');

  test('every talk fills in, fits a bubble and comes once a visit', () {
    for (var seed = 0; seed < 60; seed++) {
      final rnd = math.Random(seed), said = <String>{};
      for (final (a, b, tie) in [
        (pip, fig, Tie.friends),
        (pip, moss, Tie.partners),
        (pip, dot, Tie.parentAndKid),
        (dot, bo, Tie.kids),
      ]) {
        for (var n = 0; n < 12; n++) {
          final s = pickScene(a, b, tie, said, rnd, news: news, others: const [fig, moss], places: const ['mill']);
          if (s == null) break;
          for (final (i, (by, text)) in s.indexed) {
            expect(text, isNot(contains('{')));
            expect(text.length, lessThanOrEqualTo(kLongestLine));
            if (i > 0) expect(by.id, isNot(s[i - 1].$1.id));
          }
        }
      }
      expect(pickMusing(pip, said, rnd, news: news, others: const [moss]), isNot(contains('{')));
      expect(pickMusing(dot, said, rnd, news: news, others: const [pip, moss]), isNot(contains('{')));
    }
  });

  test('nobody names a word you have not spelled', () {
    final none = TownNews(), few = TownNews(spelled: const ['CAT']);
    final animals = [for (final w in topicById('animals').words) if (w != 'CAT') RegExp('\\b${w.toLowerCase()}s?\\b', caseSensitive: false)];
    // (Some lines have an otter or a hen of their own.)
    final ours = {'otter', 'hen', 'cow', 'crab', 'bat'};
    for (var seed = 0; seed < 80; seed++) {
      for (final n in [none, few]) {
        final s = pickScene(pip, fig, Tie.friends, {}, math.Random(seed), news: n, places: const ['mill']);
        for (final (_, text) in s ?? const <(Speaker, String)>[]) {
          for (final a in animals) {
            if (ours.any((o) => a.pattern.contains(o))) continue;
            expect(a.hasMatch(text), isFalse, reason: text);
          }
        }
      }
    }
  });

  test('in town two who stand together talk in turns, standing still', () {
    final people = [
      const TownFolk(id: 'v1', name: 'Pip', partner: 'v2'),
      const TownFolk(id: 'v2', name: 'Moss', partner: 'v1'),
      TownFolk(id: dot.id, name: 'Dot'),
    ];
    final life = TownLife(TinyTown.of(town(0, 440, 245)), people)..news = news;
    var turns = 0;
    TownWalker? last;
    Offset? at;
    for (var i = 0; i < 20 * 600; i++) {
      life.tick(0.05);
      final pair = life.talking;
      if (pair == null) {
        at = last = null;
        continue;
      }
      at ??= pair.$1.at;
      expect(pair.$1.at, at, reason: 'they stand still while they talk');
      if (life.talk case final now?) {
        expect([pair.$1, pair.$2], contains(now.who));
        if (last != null && !identical(last, now.who)) turns++;
        last = now.who;
      }
    }
    expect(turns, greaterThan(3));
  });
}
