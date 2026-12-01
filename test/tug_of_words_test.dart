// spec-25b: Tug of Words, the rules (rounds, the clock, the replay, Mr. W).

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_easy_words.dart';
import 'package:namer_app/dictionary/local_meanings.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/settings/word_level.dart';

import 'tug_helpers.dart';

const _two = [('p1', 'Ana', WordLevel.wordsmith), ('p2', 'Sam', WordLevel.sprout)];

List<TugSeat> _seats(WordLevel a, WordLevel b) =>
    [TugSeat(id: 'a', level: a), TugSeat(id: 'b', level: b)];

void main() {
  final all = File('assets/words/words.txt').readAsLinesSync();
  final full = TugRules(
    TugWords(all),
    everyday: {
      for (final e in jsonDecode(File('assets/words/bridge_words.json').readAsStringSync()) as List)
        e['word'] as String,
      for (final list in kEasyWords.values)
        for (final e in list) e.word,
    },
    meanings: parseMeaningsJson(File('assets/words/meanings.json').readAsStringSync()),
  );

  test('the pull table and the clock, for every level', () {
    const table = {
      // lengths 2..7
      WordLevel.sprout: [1, 2, 3, 3, 3, 3],
      WordLevel.explorer: [1, 2, 3, 3, 3, 3],
      WordLevel.builder: [1, 1, 2, 3, 3, 3],
      WordLevel.wordsmith: [1, 1, 1, 2, 3, 3],
    };
    for (final e in table.entries) {
      expect([for (var n = 2; n <= 7; n++) stepsFor(e.key, n)], e.value, reason: e.key.name);
      expect(stepsFor(e.key, 1), 0);
    }
    expect([for (final l in WordLevel.values) tugSecondsFor(l)], [90, 90, 60, 60]);
  });

  test('the rope: one square for every 2 pulls ahead, never past the end', () {
    expect([for (var d = -9; d <= 9; d += 1) ropeSquares(d)], [
      -4, -4, -4, -3, -3, -2, -2, -1, -1, 0, 1, 1, 2, 2, 3, 3, 4, 4, 4, //
    ]);
  });

  test('whose round it is, who is waiting, who won', () {
    var g = tugGame('g', seats: _two);
    expect(g.roundOf, 0);
    expect(g.waiting(0), isFalse, reason: 'you started it and have not played');
    expect(g.waiting(1), isFalse, reason: 'not their round yet');
    g = g.withRound(0, const [TugPlay(5, 'TRAIN', 2), TugPlay(12, 'AT', 1)]);
    expect(g.roundOf, 1);
    expect(g.waiting(1), isTrue);
    expect(g.totalOf(0), 3);
    expect(g.pullsAt(0, 4), 0);
    expect(g.pullsAt(0, 5), 2);
    expect(g.pullsAt(0, 60), 3);
    expect(g.winner, isNull, reason: 'not over');
    var end = g.withRound(1, const [TugPlay(3, 'TEA', 2)]);
    expect([end.done, end.roundOf, end.winner], [true, null, 0]);
    end = g.withRound(1, const [TugPlay(3, 'TRAINS', 3)]);
    expect(end.winner, isNull, reason: 'dead even');
    end = g.withRound(1, const [TugPlay(3, 'RETAINS', 3), TugPlay(9, 'AT', 1)]);
    expect(end.winner, 1);
    // They play first ("Play again"): it is waiting on them, and then on you.
    final theirFirst = tugGame('g', seats: _two, first: 1);
    expect(theirFirst.roundOf, 1);
    expect(theirFirst.waiting(1), isTrue);
    final then = theirFirst.withRound(1, const []);
    expect([then.roundOf, then.waiting(0)], [0, true]);
  });

  test('a match survives saving; one from the turn-based version is not read', () {
    final g = tugGame('g', seats: _two, one: const [TugPlay(5, 'TRAIN', 2)], done0: true, first: 1);
    final back = TugGame.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect(jsonEncode(back.toJson()), jsonEncode(g.toJson()));
    expect(back.seats[1].level, WordLevel.sprout);
    expect(back.plays[0], const [TugPlay(5, 'TRAIN', 2)]);
    expect(back.first, 1);
    final old = {
      'id': 'x',
      'seats': [g.seats[0].toJson(), g.seats[1].toJson()],
      'hands': ['TRAINES', 'CATOXSU'],
      'marker': 2,
      'turn': 1,
      'moves': [],
    };
    expect(() => TugGame.fromJson(old), throwsA(anything));
  });

  test('a word that is not in the letters, not a word, or played already is refused', () {
    const letters = ['T', 'R', 'A', 'I', 'N', 'E', 'S'];
    const sofar = [TugPlay(4, 'TRAIN', 2)];
    TugRefusal? why(String w) => tugRules.refuse(letters, sofar, w);
    expect(why('RAIN'), isNull);
    expect(why('TRAIN'), TugRefusal.alreadyPlayed);
    expect(why('SN'), TugRefusal.notAWord);
    expect(why('A'), TugRefusal.notAWord);
    expect(why('CAT'), TugRefusal.notInHand);
    expect(why('TT'), TugRefusal.notInHand, reason: 'one T only');
    expect(tugRules.refuse(letters, const [], 'TRAIN'), isNull, reason: 'the other side may play it too');
  });

  test('every deal gives both seats the same 7 letters, enough words, and normal-length ones', () {
    var pairs = 0;
    for (final a in WordLevel.values) {
      for (final b in WordLevel.values) {
        final random = Random(pairs++);
        for (var i = 0; i < 60; i++) {
          final g = full.deal('m', _seats(a, b), random);
          expect(g.letters, hasLength(kTugHand));
          final can = full.words.from(g.letters);
          expect(can.length, greaterThanOrEqualTo(10), reason: '${g.letters} for ${a.name}/${b.name}');
          for (final level in [a, b]) {
            expect(can.where((w) => w.length == normalLengthFor(level)).length, greaterThanOrEqualTo(2),
                reason: '${g.letters} for ${level.name}');
          }
          expect([g.finished, g.first], [[false, false], 0]);
        }
      }
    }
    expect(full.deal('m', _seats(WordLevel.sprout, WordLevel.sprout), Random(1), first: 1).first, 1);
  });

  test('even with almost no words, a deal still has letters that make one', () {
    final tiny = TugRules(TugWords(['ZZ']));
    expect(tiny.words.from(tiny.deal('m', _seats(WordLevel.sprout, WordLevel.sprout), Random(1)).letters), contains('ZZ'));
  });

  test('Mr. W: gentle, in time, from the letters, never three pulls', () {
    for (final level in WordLevel.values) {
      final random = Random(level.index + 20);
      for (var i = 0; i < 200; i++) {
        final g = full.deal('m', _seats(level, level), random);
        final round = full.mrWRound(g.letters, level, random);
        expect(round, isNotEmpty, reason: '${g.letters}');
        final left = [...g.letters];
        var last = -1;
        for (final p in round) {
          expect(p.second, inInclusiveRange(0, tugSecondsFor(level)));
          expect(p.second, greaterThanOrEqualTo(last), reason: 'in order');
          last = p.second;
          expect(p.pulls, lessThan(3));
          expect(p.pulls, stepsFor(level, p.word.length));
          expect(full.words.isWord(p.word), isTrue);
          expect(round.where((q) => q.word == p.word), hasLength(1), reason: 'once each');
          final spare = [...g.letters];
          for (final l in p.word.split('')) {
            expect(spare.remove(l), isTrue, reason: '${p.word} from ${g.letters}');
          }
        }
        left.clear();
        // About a word every 8 seconds (10 for the young): not a flood.
        final gap = level == WordLevel.sprout || level == WordLevel.explorer ? 10 : 8;
        expect(round.length, lessThanOrEqualTo(tugSecondsFor(level) ~/ (gap - 1) + 1));
      }
    }
  });

  test('Mr. W pulls one more often than two (when he has the words), and plays a whole match', () {
    // For the young a one-pull word is a two-letter word, so he runs out of
    // them and the share of twos is higher; only a loose limit there.
    for (final (level, low, high) in [(WordLevel.wordsmith, 0.30, 0.47), (WordLevel.sprout, 0.16, 0.85)]) {
      final random = Random(7);
      var two = 0, words = 0;
      for (var i = 0; i < 300; i++) {
        final g = full.deal('m', _seats(level, level), random);
        for (final p in full.mrWRound(g.letters, level, random)) {
          words++;
          if (p.pulls == 2) two++;
        }
      }
      expect(two / words, inInclusiveRange(low, high), reason: level.name);
    }
    final g = full.dealWithMrW('m', _seats(WordLevel.builder, WordLevel.builder), Random(3));
    expect([g.finished, g.roundOf, g.waiting(0)], [[false, true], 0, false]);
    expect(g.totalOf(1), greaterThan(0));
  });

  test('a hint is never empty and only uses your own letters', () {
    final random = Random(11);
    for (var i = 0; i < 300; i++) {
      final level = WordLevel.values[i % 4];
      final g = full.deal('m', _seats(level, level), random);
      final h = full.hint(g.letters, const {}, level);
      expect(h.word, isNotNull);
      final left = [...g.letters];
      for (final letter in h.word!.split('')) {
        expect(left.remove(letter), isTrue, reason: '${h.word} from ${g.letters}');
      }
      expect(g.letters[h.tile!], h.word![0]);
      if (h.meaning != null) {
        final word = h.word!.toLowerCase();
        expect(h.meaning!.toLowerCase(), isNot(matches(RegExp(word.length > 2 ? '\\b$word' : '\\b$word\\b'))));
      }
      expect(full.hint(g.letters, const {}, level).word, h.word, reason: 'a second tap stays on the same word');
    }
  });

  test('a hint picks your normal length, skips played words, and says when there are none', () {
    final letters = tugLetters.split('');
    final h = tugRules.hint(letters, const {}, WordLevel.wordsmith);
    expect(h.word!.length, 5);
    expect(h.meaning, isNotNull);
    expect(tugRules.hint(letters, {h.word!}, WordLevel.wordsmith).word, isNot(h.word));
    expect(tugRules.hint(letters, const {}, WordLevel.builder).word!.length, 4);
    expect(tugRules.hint(['Z', 'Z', 'Z', 'Z', 'Z', 'Z', 'Z'], const {}, WordLevel.sprout).word, isNull);
  });

  test('looking through the letters is quick', () {
    final random = Random(2);
    final hands = [for (var i = 0; i < 200; i++) full.deal('m', _seats(WordLevel.wordsmith, WordLevel.wordsmith), random).letters];
    final watch = Stopwatch()..start();
    for (final h in hands) {
      full.words.from(h);
    }
    expect(watch.elapsedMicroseconds / hands.length, lessThan(5000), reason: 'well under 30 ms on a phone');
  });
}
