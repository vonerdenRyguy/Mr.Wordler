import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_speaker.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/screens/lore_book_screen.dart';
import 'package:namer_app/screens/settings_screen.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/story/opening_story.dart';
import 'package:namer_app/story/story_scenes.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:namer_app/story/story_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show loadAppFonts;

// The opening story (Sprint 1): five scenes, Skip, Hear, played once.

class _FakeSpeaker extends WordSpeaker {
  final said = <String>[];
  int stops = 0;
  @override
  Future<void> speak(String word) async => said.add(word);
  @override
  Future<void> stop() async => stops++;
}

void main() {
  setUpAll(loadAppFonts);

  void phone(WidgetTester tester, [Size size = const Size(390, 844)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  // The story never settles (it moves all the time), so pump by hand.
  Future<void> run(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<_FakeSpeaker> pumpStory(WidgetTester tester, VoidCallback onDone, {bool still = false, double text = 1}) async {
    final speaker = _FakeSpeaker();
    await tester.pumpWidget(ProviderScope(
      overrides: [wordSpeakerProvider.overrideWithValue(speaker)],
      child: MaterialApp(
        theme: buildWordlerTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still, textScaler: TextScaler.linear(text)),
            child: OpeningStory(onDone: onDone),
          ),
        ),
      ),
    ));
    await run(tester, 0.3);
    return speaker;
  }

  String line(int i) => i == kStoryScenes.length - 1 ? '"${kStoryScenes[i].line}"' : kStoryScenes[i].line;

  testWidgets('it plays by itself to the last scene in under 30 seconds, then waits for a tap', (tester) async {
    phone(tester);
    var done = 0;
    await pumpStory(tester, () => done++);
    expect(kStoryScenes, hasLength(5));
    expect(find.text(line(0)), findsOneWidget);
    await run(tester, 5.5);
    expect(find.text(line(1)), findsOneWidget);
    await run(tester, 18);
    expect(find.text(line(4)), findsOneWidget);
    await run(tester, 15);
    expect(done, 0);
    await tester.tap(find.byKey(const ValueKey('story-go')));
    expect(done, 1);
  });

  testWidgets('a tap moves on, and Skip is in the same corner on every scene', (tester) async {
    phone(tester);
    var done = 0;
    await pumpStory(tester, () => done++);
    final corner = tester.getTopRight(find.byKey(const ValueKey('story-skip')));
    for (var i = 1; i < 5; i++) {
      await tester.tapAt(const Offset(195, 300));
      await run(tester, 0.8);
      expect(find.text(line(i)), findsOneWidget);
      expect(tester.getTopRight(find.byKey(const ValueKey('story-skip'))), corner);
    }
    await tester.tap(find.byKey(const ValueKey('story-skip')));
    expect(done, 1);
  });

  testWidgets('Hear reads the line and the scene waits; moving on stops the voice', (tester) async {
    phone(tester);
    final speaker = await pumpStory(tester, () {});
    await tester.tap(find.byKey(const ValueKey('story-hear')));
    await run(tester, 12);
    expect(speaker.said, [line(0)]);
    expect(find.text(line(0)), findsOneWidget);
    await tester.tapAt(const Offset(195, 300));
    await run(tester, 0.8);
    expect(speaker.stops, 1);
    expect(find.text(line(1)), findsOneWidget);
  });

  testWidgets('it fits a small phone with the largest text, with Reduce motion on', (tester) async {
    phone(tester, const Size(360, 640));
    await pumpStory(tester, () {}, still: true, text: 1.5);
    for (var i = 1; i < 5; i++) {
      await tester.tapAt(const Offset(60, 120));
      await run(tester, 1);
    }
    expect(find.text(line(4)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('painted layers are found by file name, and the notes file is not one', () {
    expect(introArtByName(['assets/intro/boat.webp', 'assets/intro/hush.png', 'assets/intro/README.md', 'assets/fair/fair.jpg']),
        {'boat': 'assets/intro/boat.webp', 'hush': 'assets/intro/hush.png'});
  });

  Future<void> pumpApp(WidgetTester tester) async {
    phone(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [openingStoryOnProvider.overrideWithValue(true)],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await run(tester, 1);
  }

  testWidgets('a new phone: story, then the word level once, then the welcome', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpApp(tester);
    expect(find.byType(OpeningStory), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('story-skip')));
    await run(tester, 1);
    expect(find.text('Pick your word level'), findsOneWidget);
    await tester.pageBack();
    await run(tester, 1);
    expect(find.text('Who are you?'), findsOneWidget);
    await tester.pageBack();
    await run(tester, 1);
    // Nobody starts without a name, whichever way they leave the page.
    expect(find.text("What's your name?"), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('me-name-field')), 'Ada');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('me-name-save')));
    await run(tester, 1);
    expect(find.byType(OpeningStory), findsNothing);
    expect(find.text('Welcome to Letterra!'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await run(tester, 1);
    expect(find.text('Pick your word level'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(SettingsController.storySeenKey), isTrue);
  });

  testWidgets('watched to the end, the story goes on: whom Mr. W is looking for, then the word level', (tester) async {
    SharedPreferences.setMockInitialValues({});
    phone(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [openingStoryOnProvider.overrideWithValue(true), chapterMoviesOnProvider.overrideWithValue(true)],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await run(tester, 1);
    for (var i = 1; i < 5; i++) {
      await tester.tapAt(const Offset(195, 300));
      await run(tester, 0.8);
    }
    await tester.tap(find.byKey(const ValueKey('story-go')));
    await run(tester, 6);
    expect(find.text('Chapter 1: Sunny Shore'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('news-next')));
    await run(tester, 1);
    await tester.tap(find.byKey(const ValueKey('news-next')));
    await run(tester, 2);
    expect(find.byType(OpeningStory), findsNothing);
    expect(find.text('Pick your word level'), findsOneWidget);
  });

  testWidgets('a phone that was played on before the story existed never gets it by itself', (tester) async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true});
    await pumpApp(tester);
    expect(find.byType(OpeningStory), findsNothing);
  });

  testWidgets('the Lore Book plays it again', (tester) async {
    SharedPreferences.setMockInitialValues({});
    phone(tester);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: buildWordlerTheme(), home: const LoreBookScreen(stops: [], found: {})),
    ));
    await tester.tap(find.byKey(const ValueKey('lore-replay-story')));
    await run(tester, 1);
    expect(find.byType(OpeningStory), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('story-skip')));
    await run(tester, 1);
    expect(find.byType(OpeningStory), findsNothing);
    expect(find.text('Lore Book'), findsOneWidget);
  });

  testWidgets('Settings > Help plays it again and comes back', (tester) async {
    SharedPreferences.setMockInitialValues({});
    phone(tester);
    await tester.pumpWidget(ProviderScope(
      child: ChangeNotifierProvider(
        create: (_) => ThemeNotifier(),
        child: MaterialApp(theme: buildWordlerTheme(), home: const HelpScreen()),
      ),
    ));
    await run(tester, 0.5);
    final row = find.byKey(const ValueKey('settings-watch-story'));
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(row);
    await run(tester, 0.3);
    await tester.tap(row);
    await run(tester, 1);
    expect(find.byType(OpeningStory), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('story-skip')));
    await run(tester, 1);
    expect(find.byType(OpeningStory), findsNothing);
    expect(row, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
