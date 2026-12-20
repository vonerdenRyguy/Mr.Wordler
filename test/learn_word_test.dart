import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/learn/learn_controller.dart';
import 'package:namer_app/learn/learn_word.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

// spec-39: Word to Learn rules.

void main() {
  late List<LearnWord> words;
  setUpAll(() => words = parseLearnWords(File('assets/words/learn_words.json').readAsStringSync()));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('every word is complete and its quizzes are sound', () {
    expect(words.length, greaterThanOrEqualTo(30));
    expect({for (final w in words) w.word}.length, words.length);
    for (final w in words) {
      expect(w.wrong.length, 2, reason: w.word);
      expect(w.wrong, isNot(contains(w.meaning)), reason: w.word);
      expect(w.decoys.length, 2, reason: w.word);
      expect(w.endings.length, 3, reason: w.word);
      expect(w.level, inInclusiveRange(1, 4), reason: w.word);
      expect(w.fits, contains('____'), reason: w.word);
      expect(w.example, contains(w.word), reason: w.word);
      for (final d in w.decoys) {
        expect(d, contains('____'), reason: w.word);
        expect(d, isNot(w.fits), reason: w.word);
      }
      expect(meaningChoices(w, 5).where((c) => c.right).length, 1);
      expect(sentenceChoices(w, 5).where((c) => c.right).length, 1);
    }
  });

  test('the day picks a word the level may have, and walks on', () {
    final a = DateTime.utc(2026, 12, 8);
    expect(learnWordFor(a, WordLevel.sprout, words).level, 1);
    for (var d = 0; d < 40; d++) {
      final day = a.add(Duration(days: d));
      expect(learnWordFor(day, WordLevel.explorer, words).level, lessThanOrEqualTo(2));
    }
    expect(learnWordFor(a, WordLevel.wordsmith, words).word,
        isNot(learnWordFor(a.add(const Duration(days: 1)), WordLevel.wordsmith, words).word));
    expect(learnWordFor(a, WordLevel.wordsmith, words).word, learnWordFor(a, WordLevel.wordsmith, words).word);
  });

  test('choices keep their order all day and reviews use other words', () {
    final w = words.first;
    expect([for (final c in meaningChoices(w, 9)) c.text], [for (final c in meaningChoices(w, 9)) c.text]);
    final r = reviewChoices(w, words, 4);
    expect(r.length, 3);
    expect(r.where((c) => c.right).single.text, w.meaning);
  });

  test('finishing pays once a day, builds a streak, and the streak ends after a missed day', () async {
    final c = LearnController();
    await c.loaded;
    final d1 = DateTime.utc(2026, 12, 8);
    expect(c.complete('petrichor', d1, sentence: 'I like petrichor.'), isTrue);
    expect(c.complete('gale', d1), isFalse);
    expect(c.state.streak, 1);
    expect(c.complete('gale', d1.add(const Duration(days: 1))), isTrue);
    expect(c.state.streak, 2);
    expect(c.state.liveStreak(d1.add(const Duration(days: 2))), 2);
    expect(c.state.liveStreak(d1.add(const Duration(days: 3))), 0);
    expect(c.complete('zephyr', d1.add(const Duration(days: 5))), isTrue);
    expect(c.state.streak, 1);
    expect(c.state.entryFor('petrichor')!.sentence, 'I like petrichor.');
  });

  test('reviews come due after 3 and 10 days and move the stamp up', () async {
    final c = LearnController();
    await c.loaded;
    final d = DateTime.utc(2026, 12, 8);
    c.complete('gale', d);
    expect(c.state.due(d.add(const Duration(days: 2))), isEmpty);
    expect(c.state.due(d.add(const Duration(days: 3))).single.word, 'gale');
    c.remembered('gale');
    expect(c.state.entryFor('gale')!.stage, 1);
    expect(c.state.due(d.add(const Duration(days: 9))), isEmpty);
    expect(c.state.due(d.add(const Duration(days: 10))).single.word, 'gale');
    c.remembered('gale');
    expect(c.state.entryFor('gale')!.stage, 2);
    expect(c.state.due(d.add(const Duration(days: 30))), isEmpty);
  });

  test('the save survives a round trip', () {
    final s = LearnSave(doneDay: '2026-12-08', streak: 3, book: const [BookEntry(word: 'gale', learned: '2026-12-01', stage: 1, sentence: 'x')]);
    final back = LearnSave.fromJson(s.toJson());
    expect(back.streak, 3);
    expect(back.book.single.stage, 1);
    expect(back.book.single.sentence, 'x');
  });
}
