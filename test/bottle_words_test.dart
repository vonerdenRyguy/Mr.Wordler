// spec-26: Bottle Words lists and rules.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/fair/bottle_words.dart';
import 'package:namer_app/settings/word_level.dart';

BottleWords loadReal() {
  final json = jsonDecode(File('assets/words/bottle_words.json').readAsStringSync()) as Map<String, dynamic>;
  final words = parseWordList(File('assets/words/words.txt').readAsStringSync());
  return BottleWords(
    answers: {
      for (final e in json.entries)
        int.parse(e.key): [for (final w in e.value as List) BottleEntry(w['word'] as String, w['meaning'] as String)],
    },
    guesses: words.where((w) => w.length == 4 || w.length == 5),
  );
}

void main() {
  final real = loadReal();
  final words = parseWordList(File('assets/words/words.txt').readAsStringSync());

  group('answer lists', () {
    for (final n in [4, 5]) {
      test('$n-letter answers are real, meant, the right length, once', () {
        final list = real.answers[n]!;
        expect(list.length, greaterThanOrEqualTo(400));
        expect({for (final e in list) e.word}.length, list.length);
        for (final e in list) {
          expect(e.word.length, n, reason: e.word);
          expect(e.word, e.word.toUpperCase());
          expect(words.contains(e.word.toLowerCase()), isTrue, reason: e.word);
          expect(e.meaning.trim(), isNotEmpty, reason: e.word);
        }
      });
    }

    test('same word for the same day and length; no repeat within 400 days', () {
      final seen = <String>{};
      for (var d = 0; d < 400; d++) {
        final day = kBottleDayZero.add(Duration(days: d));
        final w = bottleWordFor(day, 5, real);
        expect(bottleWordFor(day.add(const Duration(hours: 20)), 5, real).word, w.word);
        expect(seen.add(w.word), isTrue, reason: 'repeat on day $d');
      }
    });
  });

  group('markGuess', () {
    test('plain', () {
      expect(markGuess('CRANE', 'CRANE'), everyElement(Mark.right));
      expect(markGuess('ABCDE', 'FGHIJ'), everyElement(Mark.absent));
    });
    test('repeats: SPEED vs ERASE', () {
      expect(markGuess('SPEED', 'ERASE'), [Mark.inWord, Mark.absent, Mark.inWord, Mark.inWord, Mark.absent]);
    });
    test('a right spot uses the letter before an earlier wrong spot', () {
      expect(markGuess('LLAMA', 'ALLOY'), [Mark.inWord, Mark.right, Mark.inWord, Mark.absent, Mark.absent]);
    });
    test('extra copies are not in the word', () {
      expect(markGuess('EERIE', 'THEME'), [Mark.inWord, Mark.absent, Mark.absent, Mark.absent, Mark.right]);
    });
  });

  group('BottleGame', () {
    final list = BottleWords(answers: {
      5: [const BottleEntry('SHORE', 'Land by the sea.')],
      4: [const BottleEntry('BOAT', 'It floats.')],
    }, guesses: ['SHORE', 'CRANE', 'STONE', 'BOAT', 'BEAT', 'COAT']);
    const lvl = BottleLevel(letters: 5, tries: 2, firstShown: false);
    const g0 = BottleGame(answer: 'SHORE', level: lvl);

    test('a refused guess changes nothing and costs no try', () {
      final r = g0.tryGuess('ZZZZZ', list);
      expect(r.refusal, BottleRefusal.notAWord);
      expect(g0.guesses, isEmpty);
      expect(g0.tryGuess('CAT', list).refusal, BottleRefusal.wrongLength);
    });

    test('finding it and running out', () {
      final a = g0.tryGuess('crane', list).game!;
      expect(a.done, isFalse);
      expect(g0.guesses, isEmpty);
      final b = a.tryGuess('STONE', list).game!;
      expect(b.done, isTrue);
      expect(b.found, isFalse);
      expect(b.tryGuess('SHORE', list).refusal, BottleRefusal.finished);
      final c = g0.tryGuess('SHORE', list).game!;
      expect(c.found && c.done, isTrue);
    });

    test('letter marks keep the best', () {
      final m = g0.tryGuess('STONE', list).game!.letterMarks();
      expect(m['S'], Mark.right);
      expect(m['T'], Mark.absent);
      expect(m['O'], Mark.right);
      expect(m['E'], Mark.right);
      expect(m['Z'], isNull);
    });

    test('Sprout: guesses must keep the shown first letter', () {
      final sprout = BottleGame(answer: 'BOAT', level: bottleLevelFor(WordLevel.sprout));
      expect(sprout.tryGuess('COAT', list).refusal, BottleRefusal.wrongFirstLetter);
      expect(sprout.tryGuess('BEAT', list).game, isNotNull);
    });

    test('levels', () {
      expect(bottleLevelFor(WordLevel.sprout).letters, 4);
      expect(bottleLevelFor(WordLevel.sprout).tries, 7);
      expect(bottleLevelFor(WordLevel.explorer).tries, 7);
      expect(bottleLevelFor(WordLevel.wordsmith).tries, 6);
      expect(bottleLevelFor(WordLevel.wordsmith).letters, 5);
    });

    test('json round trip', () {
      final g = g0.tryGuess('CRANE', list).game!;
      final back = BottleGame.fromJson(g.toJson() as Map<String, dynamic>, lvl);
      expect(back.guesses, g.guesses);
    });
  });
}
