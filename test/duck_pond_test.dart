// spec-27: Duck Pond rules.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/fair/duck_pond.dart';
import 'package:namer_app/settings/word_level.dart';

List<Pond> loadPonds() => [
      for (final p in jsonDecode(File('assets/words/duck_ponds.json').readAsStringSync()) as List)
        Pond.fromJson(p as Map<String, dynamic>),
    ];

const pond = Pond(
  letters: 'STOREPAN',
  everyday: ['STORE', 'SNAP', 'TALONS', 'PORTS', 'ROPE', 'NOTE', 'PAST', 'TAPERS', 'ONSET'],
);

void main() {
  final ponds = loadPonds();
  final words = parseWordList(File('assets/words/words.txt').readAsStringSync());

  group('days and ponds', () {
    test('day 0 is 2026-12-01 UTC', () {
      expect(pondDayNumber(DateTime.utc(2026, 12, 1, 0, 1)), 0);
      expect(pondDayNumber(DateTime.utc(2026, 12, 1, 23, 59)), 0);
      expect(pondDayNumber(DateTime.utc(2026, 12, 2)), 1);
    });
    test('day n uses pond n mod 400', () {
      expect(pondFor(0, ponds), same(ponds[0]));
      expect(pondFor(401, ponds), same(ponds[1]));
    });
    test('another pond is never today\'s', () {
      final rng = Random(1);
      for (var i = 0; i < 300; i++) {
        expect(otherPond(5, ponds, rng), isNot(same(ponds[5])));
      }
    });
  });

  group('canSpell', () {
    test('each duck once', () {
      expect(canSpell('STORE', 'STOREPAN'), isTrue);
      expect(canSpell('TOOTS', 'STOREPAN'), isFalse);
      expect(canSpell('PEEP', 'STOREPAN'), isFalse);
      expect(canSpell('PEP', 'STOREPAN'), isFalse);
      expect(canSpell('pan', 'STOREPAN'), isTrue);
    });
    test('repeated letters in the pond', () {
      expect(canSpell('PEEP', 'PEEPSTAR'), isTrue);
      expect(canSpell('PEEPE', 'PEEPSTAR'), isFalse);
    });
    test('ducksFor picks distinct ducks', () {
      expect(ducksFor('PEEP', 'PEEPSTAR'), unorderedEquals([0, 1, 2, 3]));
      expect(ducksFor('ZZ', 'PEEPSTAR'), isNull);
    });
  });

  group('stars', () {
    test('table', () {
      const table = {
        WordLevel.sprout: [0, 0, 0, 2, 3, 4, 4, 4, 4],
        WordLevel.explorer: [0, 0, 0, 1, 2, 3, 4, 4, 4],
        WordLevel.builder: [0, 0, 0, 1, 1, 2, 3, 4, 4],
        WordLevel.wordsmith: [0, 0, 0, 1, 1, 2, 3, 4, 4],
      };
      for (final e in table.entries) {
        for (var n = 0; n <= 8; n++) {
          expect(starsFor(e.key, n), e.value[n], reason: '${e.key} $n letters');
        }
      }
    });
  });

  group('gold and the reveal', () {
    PondPick pick(String who, List<String> w, [WordLevel l = WordLevel.wordsmith]) =>
        PondPick(player: who, level: l, words: w);

    test('gold is a word nobody else picked', () {
      final g = goldOf({
        'a': ['STORE', 'SNAP', 'ROPE'],
        'b': ['STORE', 'NOTE', 'PAST'],
      });
      expect(g['a'], {'SNAP', 'ROPE'});
      expect(g['b'], {'NOTE', 'PAST'});
    });

    test('alone, everything is gold; with six, shared words are not', () {
      expect(goldOf({'a': ['X1', 'X2', 'X3']})['a']!.length, 3);
      final six = goldOf({
        for (var i = 0; i < 6; i++) 'p$i': ['STORE', 'W$i', 'V$i'],
      });
      for (final s in six.values) {
        expect(s.contains('STORE'), isFalse);
        expect(s.length, 2);
      }
    });

    test('gold doubles stars and totals add up', () {
      final r = revealOf(
          pond,
          [
            pick('nana', ['STORE', 'SNAP', 'ROPE']),
            pick('sam', ['STORE', 'NOTE', 'PAST']),
          ],
          complete: true);
      // Wordsmith: STORE 2 (shared, plain), SNAP 1 x2, ROPE 1 x2 = 6;
      // sam: STORE 2, NOTE 1 x2, PAST 1 x2 = 6.
      expect(r.cards[0].stars, 6);
      expect(r.cards[1].stars, 6);
      expect(r.familyStars, 12);
      expect(r.cards[0].chips.map((c) => c.gold), [false, true, true]);
    });

    test('"only you so far" until complete', () {
      final picks = [pick('a', ['STORE', 'SNAP', 'ROPE'])];
      final open = revealOf(pond, picks, complete: false);
      expect(open.cards[0].chips.every((c) => c.soFar), isTrue);
      final done = revealOf(pond, picks, complete: true);
      expect(done.cards[0].chips.any((c) => c.soFar), isFalse);
      expect(done.cards[0].chips.every((c) => c.gold), isTrue);
    });

    test('the fun lines: top gold word and the longest word nobody picked', () {
      final r = revealOf(
          pond,
          [
            pick('nana', ['STORE', 'ROPE', 'NOTE']),
            pick('sam', ['STORE', 'SNAP', 'PAST'], WordLevel.sprout),
          ],
          complete: true);
      expect(r.surprisePlayer, 'sam');
      expect(r.surpriseWord, 'SNAP'); // sprout 4 letters 3 stars x2
      expect(r.missedWord, 'TALONS'); // longest everyday word nobody has
    });

    test('no gold, no surprise; nothing missed when all are picked', () {
      final r = revealOf(
          const Pond(letters: 'STOREPAN', everyday: ['STORE']),
          [
            pick('a', ['STORE', 'STORE', 'STORE']),
            pick('b', ['STORE', 'STORE', 'STORE']),
          ],
          complete: true);
      expect(r.surpriseWord, isNull);
      expect(r.missedWord, isNull);
    });
  });

  group('Mr. W', () {
    test('three real, spellable, different words at every level, one 4-star at most', () {
      final rng = Random(3);
      for (final level in WordLevel.values) {
        for (final p in ponds) {
          final w = mrWPicks(p, level, rng);
          expect(w.length, 3, reason: p.letters);
          expect(w.toSet().length, 3);
          expect(w.where((x) => starsFor(level, x.length) == 4).length, lessThanOrEqualTo(1));
          for (final x in w) {
            expect(words.contains(x.toLowerCase()), isTrue, reason: x);
            expect(canSpell(x, p.letters), isTrue);
          }
        }
      }
    });
    test('hint gives a word that is not kept', () {
      final rng = Random(4);
      for (var i = 0; i < 50; i++) {
        final h = pondHintWord(pond, WordLevel.sprout, {'SNAP', 'ROPE'}, rng)!;
        expect(['SNAP', 'ROPE'].contains(h), isFalse);
        expect(pond.everyday.contains(h), isTrue);
      }
      expect(pondHintWord(const Pond(letters: 'AAAAAAAA', everyday: ['AAA']), WordLevel.sprout, {'AAA'}, rng), isNull);
    });
  });

  group('keeping words', () {
    final save = PondSave(day: 0);
    bool isWord(String w) => words.contains(w);

    test('keeps a real word the ducks spell', () {
      final (r, s) = keepWord(save, 'store', pond, isWord);
      expect(r, isNull);
      expect(s.kept, ['STORE']);
      expect(s.word, '');
    });
    test('refusals change nothing', () {
      expect(keepWord(save, 'ST', pond, isWord).$1, PondRefusal.tooShort);
      expect(keepWord(save, 'TSR', pond, isWord).$1, PondRefusal.notAWord); // not a word
      expect(keepWord(save, 'WORLD', pond, isWord).$1, PondRefusal.notAWord); // ducks can't spell
      final (_, one) = keepWord(save, 'STORE', pond, isWord);
      final (r, s) = keepWord(one, 'STORE', pond, isWord);
      expect(r, PondRefusal.alreadyKept);
      expect(s, same(one));
    });
    test('three, then no more; done can\'t change', () {
      var s = save;
      for (final w in ['STORE', 'SNAP', 'ROPE']) {
        s = keepWord(s, w, pond, isWord).$2;
      }
      expect(keepWord(s, 'NOTE', pond, isWord).$1, PondRefusal.full);
      final done = s.copyWith(done: true);
      expect(keepWord(done.copyWith(kept: ['STORE']), 'NOTE', pond, isWord).$1, PondRefusal.full);
    });
    test('save json round-trips; junk reads as nothing', () {
      final s = PondSave(day: 7, word: 'SN', kept: ['STORE'], done: false);
      final back = PondSave.fromJson(jsonDecode(jsonEncode(s.toJson())))!;
      expect(back.day, 7);
      expect(back.word, 'SN');
      expect(back.kept, ['STORE']);
      expect(PondSave.fromJson(null), isNull);
      expect(PondSave.fromJson({'kept': 3}), isNull);
    });
  });
}
