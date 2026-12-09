import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_speaker.dart';
import 'package:namer_app/learn/learn_controller.dart';
import 'package:namer_app/learn/learn_word.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/learn_screen.dart';
import 'package:namer_app/screens/word_book_screen.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show loadAppFonts;

// spec-39: the Word to Learn lesson and the Word Book.

class _QuietSpeaker extends WordSpeaker {
  @override
  Future<void> speak(String word) async {}
}

void main() {
  late List<LearnWord> words;
  setUpAll(() async {
    await loadAppFonts();
    words = parseLearnWords(File('assets/words/learn_words.json').readAsStringSync());
  });

  final day = DateTime.utc(2026, 12, 8);

  Future<ProviderContainer> pump(WidgetTester tester, Widget home, {Size size = const Size(390, 844), double text = 1.15}) async {
    SharedPreferences.setMockInitialValues({SettingsController.wordLevelKey: WordLevel.wordsmith.name});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [
      learnWordsProvider.overrideWith((ref) async => words),
      wordSpeakerProvider.overrideWithValue(_QuietSpeaker()),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(text)),
        child: MaterialApp(home: home),
      ),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('the whole lesson: meet, guess, meaning, use, your turn, finish pays once', (tester) async {
    final c = await pump(tester, LearnScreen(now: day));
    final word = learnWordFor(day, WordLevel.wordsmith, words);
    expect(find.text(word.title), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('learn-no')));
    await tester.pumpAndSettle();
    // Guess a meaning (the first card, right or wrong).
    await tester.tap(find.byKey(const ValueKey('learn-meaning-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('learn-next')));
    await tester.pumpAndSettle();
    expect(find.text('In a sentence'), findsOneWidget);
    expect(find.text(word.example), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('learn-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('learn-sentence-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('learn-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('learn-ending-1')));
    await tester.pump();
    final before = c.read(portfolioProvider).currency;
    await tester.tap(find.byKey(const ValueKey('learn-finish')));
    await tester.pumpAndSettle();
    expect(find.text('New word learned!'), findsOneWidget);
    expect(c.read(portfolioProvider).currency, before + kLearnCoins);
    expect(c.read(learnProvider).book.single.sentence, '${word.starter} ${word.endings[1]}');
    expect(c.read(learnProvider).doneToday(day), isTrue);
  });

  for (final size in const [Size(390, 844), Size(360, 640)]) {
    testWidgets('every card fits ${size.width.toInt()}x${size.height.toInt()} at large text', (tester) async {
      await pump(tester, LearnScreen(now: day), size: size);
      await tester.tap(find.byKey(const ValueKey('learn-no')));
      await tester.pumpAndSettle();
      for (final key in ['learn-meaning-0', 'learn-next', 'learn-next', 'learn-sentence-0', 'learn-next']) {
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(ValueKey(key)));
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('learn-finish')), findsOneWidget);
    });
  }

  testWidgets('the Word Book lists learned words and a review moves the stamp up', (tester) async {
    final c = await pump(tester, WordBookScreen(now: day.add(const Duration(days: 4))));
    expect(find.textContaining('stamped in here'), findsOneWidget);
    c.read(learnProvider.notifier).complete(words.first.word, day);
    await tester.pumpAndSettle();
    expect(find.text(words.first.title), findsOneWidget);
    expect(find.byKey(const ValueKey('book-review')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('book-review')));
    await tester.pumpAndSettle();
    final choices = reviewChoices(words.first, words, words.first.word.hashCode & 0xffff);
    final rightIndex = choices.indexWhere((x) => x.right);
    await tester.tap(find.byKey(ValueKey('review-choice-$rightIndex')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(c.read(learnProvider).entryFor(words.first.word)!.stage, 1);
    expect(find.byKey(const ValueKey('book-review')), findsNothing);
  });
}
