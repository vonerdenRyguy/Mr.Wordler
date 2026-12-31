import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_speaker.dart';
import 'package:namer_app/journey/journey.dart';
import 'package:namer_app/village/magic_word.dart' show kBuildingBands;
import 'package:namer_app/screens/lore_book_screen.dart';
import 'package:namer_app/screens/village_news.dart';
import 'package:namer_app/story/chapter_movies.dart';
import 'package:namer_app/story/story_cast.dart';
import 'package:namer_app/story/story_progress.dart';
import 'package:namer_app/story/story_sheet.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show loadAppFonts;

// "Where is Miss M?" (spec-49): the chapter movies, and when they play.

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final monday = DateTime(2027, 1, 4), tuesday = DateTime(2027, 1, 5);

  test('nine movies of short lines, and everybody in them has a picture', () {
    expect(kStoryChapters, hasLength(9));
    for (final c in kStoryChapters) {
      expect(c.lines.length, inInclusiveRange(2, 3), reason: c.title);
      for (final l in c.lines) {
        expect(l.length, lessThan(72), reason: l);
      }
      expect(kStorySheet.keys, containsAll(c.cast), reason: c.title);
    }
  });

  test('the oldest one first, one a day, but somewhere new never waits', () {
    const fresh = StoryProgress();
    expect(fresh.next({0, 1, 2, 3}, monday), 0);
    final one = StoryProgress(seen: const {0}, day: '2027-01-04');
    expect(one.next({0, 1, 2, 3}, monday), isNull);
    expect(one.next({0, 1, 2, 3}, tuesday), 1);
    expect(one.next({0, 1, 2, 3}, monday, arrived: true), 1);
    expect(const StoryProgress(seen: {0, 1}).next({0, 1}, monday), isNull);
  });

  testWidgets('what you have seen is remembered, each player on their own', (tester) async {
    final a = StoryProgressController();
    await a.ready;
    a.markSeen(2, monday);
    await tester.pump();
    final b = StoryProgressController();
    await b.ready;
    expect(b.state.seen, {2});
    expect(jsonDecode((await SharedPreferences.getInstance()).getString('chapterMovies')!), {'seen': [2], 'day': '2027-01-04'});
  });

  Widget app(Widget home, {double text = 1}) => ProviderScope(
        overrides: [wordSpeakerProvider.overrideWithValue(_Quiet())],
        child: MaterialApp(
          theme: buildWordlerTheme(),
          builder: (context, child) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
          home: home,
        ),
      );

  void phone(WidgetTester tester, Size size) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('every movie plays to its end on a small phone with big text', (tester) async {
    phone(tester, const Size(360, 640));
    for (final c in kStoryChapters) {
      await tester.pumpWidget(app(MovieScreen(key: ValueKey(c.number), show: chapterShow(c)), text: 1.5));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text(c.title), findsOneWidget);
      for (var i = 1; i < c.lines.length; i++) {
        await tester.tap(find.byKey(const ValueKey('news-next')));
        await tester.pump(const Duration(seconds: 2));
      }
      expect(find.text(c.number > 8 ? 'The end' : "Let's go!"), findsOneWidget);
      expect(tester.takeException(), isNull, reason: c.title);
    }
  });

  testWidgets('Skip closes it, and it counts as seen', (tester) async {
    phone(tester, const Size(411, 891));
    late WidgetRef ref;
    late BuildContext page;
    await tester.pumpWidget(app(Consumer(builder: (context, r, _) {
      ref = r;
      page = context;
      r.watch(storyProgressProvider);
      return const Text('home');
    })));
    await tester.pumpAndSettle();
    // (Its pictures come from the phone's own storage, in real time.)
    await tester.runAsync(() async {
      tellChapter(page, ref, 0).ignore();
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MovieScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('news-close')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('home'), findsOneWidget);
    expect(ref.read(storyProgressProvider).seen, {0});
  });

  testWidgets('the Lore Book lists what you have seen, then one "?"', (tester) async {
    phone(tester, const Size(411, 1600));
    SharedPreferences.setMockInitialValues({'chapterMovies': '{"seen":[0,1],"day":"2027-01-04"}'});
    await tester.pumpWidget(app(const LoreBookScreen(stops: [], found: {'t0'})));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('lore-replay-story')), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-movie-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-movie-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-movie-2')), findsNothing);
    expect(find.text('?'), findsOneWidget);
    expect(find.text('Reach Whisper Woods to see what happens next.'), findsOneWidget);
  });

  testWidgets('clouds the family opened are no reason to tell you the ending', (tester) async {
    phone(tester, const Size(411, 1600));
    RegionStop stop(int i, StopState s) => RegionStop(
        band: kBuildingBands[i], reach: i, state: s, buildings: const [], built: const {}, //
        villagersFound: 0, villagersTotal: 0, findsFound: 0, findsTotal: 0, minLetters: 3);
    await tester.pumpWidget(app(LoreBookScreen(found: const {}, stops: [
      for (var i = 0; i < 7; i++) stop(i, i < 2 || i == 6 ? StopState.here : StopState.later),
    ])));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('lore-movie-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-movie-6')), findsNothing);
    expect(find.text('Reach Whisper Woods to see what happens next.'), findsOneWidget);
  });

  tearDown(StoryCast.clear);
}

class _Quiet implements WordSpeaker {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}
