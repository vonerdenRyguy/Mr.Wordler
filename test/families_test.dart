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
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/villager_look.dart';
import 'package:namer_app/villagers/villager_scenes.dart';
import 'package:namer_app/villagers/wish.dart';

import 'town_life_test.dart' show town;

Villager who(String id, {int hearts = 0, int cell = 5000}) => Villager(id: id, name: id.toUpperCase(), cell: cell, hearts: hearts);

void main() {
  final day = DateTime(2026, 12, 27);
  VillagerBook family() => VillagerBook([who('v1', hearts: 2), who('v2', hearts: 1), who('v3')]).pair('v1', 'v2', day);

  test('the two who like it best move in together, never someone without a heart', () {
    expect(VillagerBook([who('v1'), who('v2', hearts: 3)]).nextCouple, isNull);
    final (a, b) = VillagerBook([who('v1', hearts: 1), who('v2', hearts: 1), who('v3', hearts: 4)]).nextCouple!;
    expect([a.id, b.id], ['v3', 'v1']);
    expect(family().partners, {'v1': 'v2', 'v2': 'v1'});
    expect(family().nextCouple, isNull);
  });

  test('a child comes, then another two days later, and no more', () {
    var book = family();
    final (_, _, first) = book.nextKid(day)!;
    book = book.addKid(first, 'Dot', day);
    expect(isKid(first), isTrue);
    expect(parentsOf(first), ('v1', 'v2'));
    expect(book.nextKid(day.add(const Duration(days: 1))), isNull);
    final later = day.add(const Duration(days: 2));
    book = book.addKid(book.nextKid(later)!.$3, 'Bo', later);
    expect(book.kids.map((k) => k.name), ['Dot', 'Bo']);
    expect(book.nextKid(day.add(const Duration(days: 40))), isNull);
    expect(book.familyLine('v1'), 'Lives with V2 · parent of Dot and Bo');
    expect(book.familyLine(first), 'Child of V1 and V2');
    // Saved and read again.
    final again = VillagerBook.fromJson(book.toJson());
    expect(again.partners, book.partners);
    expect(again.kids.map((k) => k.since), book.kids.map((k) => k.since));
  });

  test('a child never wishes for anything, nor counts as a friend to win', () {
    final book = family().addKid(kidId(0, 'v1', 'v2'), 'Dot', day);
    final wished = book.refreshWishes(day.add(const Duration(days: 9)), (_) => const Wish.topic('animals'));
    expect(wished.kids.single.wish, isNull);
    expect(wished.grownUps.every((v) => v.wish != null), isTrue);
    expect(book.thank(book.kids.single.id).gained, isFalse);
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
