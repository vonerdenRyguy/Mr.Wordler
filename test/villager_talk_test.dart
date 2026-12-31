// What villagers say about town: one line at a time, never twice in a visit.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/villagers/villager_talk.dart';
import 'package:namer_app/village/decorations.dart';

import 'town_life_test.dart' show folk, town;

void main() {
  test('a villager is born with one way of talking and one favourite place', () {
    expect(traitOf('v3'), traitOf('v3'));
    expect(hobbyOf('v3'), hobbyOf('v3'));
    final traits = {for (var i = 0; i < 40; i++) traitOf('v$i')};
    expect(traits.length, greaterThan(3));
  });

  test('lines fit the moment: the place first, their wish, the hour, a friend', () {
    final at = talkLines(
        const TalkFacts(name: 'Pip', id: 'v1', place: 'shell', hour: 7, wish: 'a word about cats', friend: 'Bo'));
    expect(at, contains('Shh... I can hear the sea!'));
    expect(at, contains('Good morning!'));
    expect(at, contains('I wish someone would spell a word about cats.'));
    expect(at, contains('Have you seen Bo?'));
    final night = talkLines(const TalkFacts(name: 'Pip', id: 'v1', hour: 23));
    expect(night, contains('So many stars...'));
    expect(night, isNot(contains('Good morning!')));
    // nobody talks about a friend they don't have
    expect(talkLines(const TalkFacts(name: 'Pip', id: 'v1', place: 'garden')).any((l) => l.contains('{f}')), isFalse);
  });

  test('they have something to say at every shop thing, and on special days', () {
    expect(kDecorTalk.toSet(), kDecorKinds.keys.toSet());
    final fire = talkLines(const TalkFacts(name: 'Pip', id: 'v1', place: 'campfire'));
    expect(fire, contains('Warm toes. Best kind of toes.'));
    expect(talkLines(TalkFacts(name: 'Pip', id: 'v1', day: DateTime(2027))), contains('Happy New Year!'));
    expect(talkLines(TalkFacts(name: 'Pip', id: 'v1', day: DateTime(2027, 1, 2))), isNot(contains('Happy New Year!')));
  });

  test('every line is short enough for a bubble', () {
    const buildings = [
      'shell',
      'well',
      'farm',
      'barn',
      'mill',
      'windmill',
      'tower',
      'fort',
      'castle',
      'bridge',
      'dock',
      'boat',
      'canoe',
      'dam',
      'statue',
      'den',
      'cave',
      'mine',
      'igloo',
      'tunnel',
      'cabin',
      'house',
      'lodge',
      'swing',
      'bell',
      'kite',
      'balloon',
      'garden',
      'hut'
    ];
    for (final place in [...buildings, ...kDecorTalk]) {
      for (var i = 0; i < 12; i++) {
        final lines = talkLines(TalkFacts(
            name: 'Pip',
            id: 'v$i',
            place: place,
            hour: i * 2,
            wish: 'a word with a Q',
            friend: 'Bartholomew',
            best: i.isEven,
            visitor: i == 3));
        for (final l in lines) {
          expect(l.length, lessThanOrEqualTo(60), reason: l);
        }
      }
    }
  });

  test('pickLine never repeats one already said', () {
    const f = TalkFacts(name: 'Pip', id: 'v1', place: 'well');
    final said = <String>{}, rnd = math.Random(1);
    final all = talkLines(f).toSet();
    for (var i = 0; i < all.length; i++) {
      final l = pickLine(f, said, rnd)!;
      expect(said.add(l), isTrue);
    }
    expect(pickLine(f, said, rnd), isNull);
  });

  test('in town: someone talks after a while, one at a time, a quiet gap, no repeats', () {
    final life = TownLife(TinyTown.of(town(0, 440, 245)), folk(4))..hourNow = () => 12;
    final lines = <String>[];
    var gaps = 0, talking = false;
    for (var i = 0; i < 20 * 240; i++) {
      life.tick(0.05);
      // (Two who meet have a talk of a few lines: that counts as one.)
      final t = life.talk, now = t != null || life.talking != null;
      if (now && !talking) lines.add('');
      if (t != null && lines.last.isEmpty) lines.last = t.text;
      if (!now && talking) gaps++;
      talking = now;
    }
    // 4 minutes: lines come, but with quiet in between (not more than one
    // every 14 seconds or so)
    expect(lines.length, greaterThanOrEqualTo(4));
    expect(lines.length, lessThanOrEqualTo(240 ~/ 14 + 1));
    expect(lines.toSet().length, lines.length);
    expect(gaps, greaterThanOrEqualTo(lines.length - 1));
  });

  test('no talk when the town is told to keep quiet', () {
    final life = TownLife(TinyTown.of(town(0, 440, 245)), folk(3))..talks = false;
    for (var i = 0; i < 20 * 60; i++) {
      life.tick(0.05);
      expect(life.talk, isNull);
    }
  });
}
