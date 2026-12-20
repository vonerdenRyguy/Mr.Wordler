// spec-21 commit 1: the Word Bridge rules.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/settings/word_level.dart';

void main() {
  final dictionary = File('assets/words/words.txt').readAsLinesSync();
  final bundled = [
    for (final e in jsonDecode(File('assets/words/bridge_words.json').readAsStringSync()) as List)
      BridgeWord(e['word'] as String, e['meaning'] as String),
  ];
  final rules = BridgeRules(BridgeWords(dictionary), bundled: bundled);

  test('the bundled words are real, not repeated, and their meanings never give them away', () {
    final seen = <String>{};
    for (final b in bundled) {
      expect(rules.words.isWord(b.word), isTrue, reason: b.word);
      expect(seen.add(b.word), isTrue, reason: b.word);
      expect(b.meaning.toUpperCase().contains(b.word), isFalse, reason: b.word);
    }
    for (final n in [4, 5, 6, 7]) {
      expect(bundled.where((b) => b.word.length == n), isNotEmpty, reason: '$n');
    }
  });

  test('the length follows the lower word level', () {
    expect(bridgeLengthFor(WordLevel.sprout, WordLevel.wordsmith), 4);
    expect(bridgeLengthFor(WordLevel.wordsmith, WordLevel.explorer), 5);
    expect(bridgeLengthFor(WordLevel.wordsmith, WordLevel.wordsmith), 7);
  });

  for (final length in [4, 5, 6, 7]) {
    test('200 deals of $length letters all finish with Mr. W on both sides', () {
      final random = Random(length);
      for (var i = 0; i < 200; i++) {
        var g = rules.deal(length, random);
        expect(g.hands.every((h) => h.length == kBridgeHand), isTrue);
        expect(rules.canFinish(g), isTrue);
        var guard = 0;
        while (!g.done) {
          final move = rules.mrWMove(g, random: random);
          expect(move, isNotEmpty, reason: 'stuck at ${g.word}');
          final r = rules.lay(g, move);
          expect(r.game, isNotNull, reason: '${g.word} + $move');
          g = r.game!;
          expect(rules.canFinish(g), isTrue);
          expect(++guard, lessThan(10));
        }
        expect(rules.words.isWord(g.word), isTrue);
      }
    });
  }

  test('a refused move changes nothing', () {
    const g = BridgeGame(length: 4, hands: [
      ['C', 'A', 'E', 'X', 'Q'],
      ['T', 'S', 'O', 'Z', 'J'],
    ]);
    final before = jsonEncode(g.toJson());
    expect(rules.lay(g, ['Q', 'X']).refused, BridgeRefusal.cantCross);
    expect(rules.lay(g, ['T']).refused, BridgeRefusal.notInHand);
    expect(rules.lay(g, ['C', 'A', 'E', 'X']).refused, BridgeRefusal.tooMany);
    expect(rules.lay(g, const []).refused, BridgeRefusal.tooMany);
    expect(jsonEncode(g.toJson()), before);
    expect(rules.lay(g, ['C', 'A']).game, isNotNull); // CATS, COAT...
  });

  test('the hint is never empty, and its letter is always in your own hand', () {
    final random = Random(9);
    for (final length in [4, 5, 6, 7]) {
      for (var i = 0; i < 20; i++) {
        var g = rules.deal(length, random);
        while (!g.done) {
          final one = rules.hint(g, 1), two = rules.hint(g, 2);
          expect(one.count, greaterThan(0));
          expect(one.meaning != null || one.count > 0, isTrue);
          expect(two.letter, isNotNull);
          expect(g.hands[g.turn], contains(two.letter));
          g = rules.lay(g, rules.mrWMove(g, random: random)).game!;
        }
      }
    }
  });

  test('try another way gives the letters back to their owner, once', () {
    const start = BridgeGame(length: 4, hands: [
      ['C', 'A', 'E', 'R', 'S'],
      ['T', 'S', 'O', 'N', 'D'],
    ]);
    final one = rules.lay(start, ['C', 'A']).game!;
    expect(one.turn, 1);
    final back = rules.tryAnotherWay(one)!;
    expect(back.planks, isEmpty);
    expect(back.turn, 0);
    expect(back.hands[0]..sort(), ['A', 'C', 'E', 'R', 'S']);
    expect(back.hands[1], start.hands[1]);
    expect(back.triedAgain, isTrue);
    final again = rules.lay(back, ['C']).game!;
    expect(rules.tryAnotherWay(again), isNull); // once per bridge
    expect(rules.tryAnotherWay(start), isNull); // nothing to lift
  });

  test('a bridge saves and loads the same', () {
    final g = rules.lay(rules.deal(5, Random(1)), rules.mrWMove(rules.deal(5, Random(1)))).game!;
    expect(jsonEncode(BridgeGame.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>).toJson()),
        jsonEncode(g.toJson()));
  });
}
