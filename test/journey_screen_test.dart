import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/journey_screen.dart' show stopsFromSave;
import 'package:namer_app/screens/me_climb.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:shared_preferences/shared_preferences.dart';

VillageSaveData _save(Set<String> built) => VillageSaveData(
      boardCells: List<String?>.filled(250000, null),
      rackCells: const [],
      pool: const [],
      dealtLetters: const [],
      lastCashedOutScore: 0,
      discoveredWords: built,
      planetSlot: 0,
    );

Future<void> _open(WidgetTester tester, VillageSaveData save, {Size size = const Size(411, 3000)}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(child: MaterialApp(home: _Climb(save))));
  await tester.pumpAndSettle();
}

/// Your climb on its own, as Me shows it.
class _Climb extends StatelessWidget {
  const _Climb(this.save);
  final VillageSaveData save;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: MeClimb(save: save, clock: const AlwaysStoppedAnimation(0), onBuild: (_) {}));
}

void main() {
  loreBookTests();
  testWidgets('a new village stands on the Shore; its list has clues, never the hidden words', (tester) async {
    await _open(tester, _save({}));
    expect(find.text('Next: your first building'), findsOneWidget);
    await _island(tester, Band.sunnyShore);
    expect(find.byKey(const ValueKey('b-HUT')), findsOneWidget);
    expect(find.byKey(const ValueKey('build-HUT')), findsOneWidget);
    expect(find.text('0 of 4'), findsOneWidget);
    expect(find.text('HUT'), findsNothing);

    // Another building's picture tells about that one instead.
    await tester.tap(find.byKey(const ValueKey('b-DOCK')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('build-HUT')), findsNothing);
    expect(find.byKey(const ValueKey('build-DOCK')), findsOneWidget);
  });

  testWidgets('an island card fits without scrolling, and closes with its X, a swipe or a tap outside', (tester) async {
    await _open(tester, _save({'HUT', 'WELL'}), size: const Size(384, 854));
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('stop-meadow'));
    for (final close in [
      () => tester.tap(find.byKey(const ValueKey('island-close'))),
      () => tester.fling(card, const Offset(0, 300), 1200),
      () => tester.tapAt(const Offset(190, 120)),
    ]) {
      await tester.tap(find.byKey(const ValueKey('climb-next')));
      await tester.pumpAndSettle();
      expect(card, findsOneWidget);
      expect(tester.getSize(card).height, lessThan(480));
      await close();
      await tester.pumpAndSettle();
      expect(card, findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a swipe always comes to rest on an island', (tester) async {
    await _open(tester, _save({'HUT', 'WELL'}), size: const Size(384, 854));
    final list = find.byKey(const ValueKey('climb'));
    double at() => tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position.pixels;
    final home = at();
    // A little pull springs back; a flick goes one island up.
    await tester.drag(list, const Offset(0, 40));
    await tester.pumpAndSettle();
    expect(at(), closeTo(home, 1));
    await tester.fling(list, const Offset(0, 60), 700);
    await tester.pumpAndSettle();
    final step = home - at();
    expect(step, closeTo(292 * 384 / 390, 2));
    await tester.fling(list, const Offset(0, -60), 700);
    await tester.pumpAndSettle();
    expect(at(), closeTo(home, 1));
  });

  testWidgets('the next island teases its buildings as shapes; the Lantern is on top', (tester) async {
    await _open(tester, _save({}));
    await _island(tester, Band.whisperWoods);
    expect(find.byKey(const ValueKey('shape-DEN')), findsOneWidget);
    expect(find.textContaining('4 new buildings wait here'), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('shape-DEN')))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('island-peak')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stop-peak')), findsOneWidget);
  });

  testWidgets('a region with everything built says so', (tester) async {
    await _open(tester, _save({for (final d in buildingsOf(Band.sunnyShore)) d.word}));
    expect(find.text('4/4'), findsOneWidget);
    await _island(tester, Band.sunnyShore);
    expect(find.text('All built!'), findsOneWidget);
    expect(find.byKey(const ValueKey('build-HUT')), findsNothing);
  });

  testWidgets('scrolled away, Back to me brings you home; two fingers show the whole climb', (tester) async {
    await _open(tester, _save({'HUT', 'WELL'}), size: const Size(411, 891));
    expect(find.text('Next: 4 more to build here'), findsOneWidget);
    final list = find.byKey(const ValueKey('climb'));
    await tester.drag(list, const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('climb-next')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('climb-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('climb-next')), findsOneWidget);

    final a = await tester.startGesture(const Offset(200, 250)), b = await tester.startGesture(const Offset(200, 600));
    await a.moveTo(const Offset(200, 380));
    await b.moveTo(const Offset(200, 480));
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('climb-whole')), findsOneWidget);
    // Every island is there; a tap goes in on it.
    await tester.tap(find.byKey(const ValueKey('island-ruinHills')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('climb-whole')), findsNothing);
    expect(find.text('Ruin Hills'), findsOneWidget);
    expect(find.byKey(const ValueKey('climb-back')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('the bar never names a hidden word', () {
    for (final built in [<String>{}, {'HUT'}, {for (final d in buildingsOf(Band.meadow)) d.word}]) {
      final stops = stopsFromSave(_save(built), cloudsOpen: false, level: WordLevel.wordsmith);
      final line = climbNextLine(stops).toUpperCase();
      for (final d in kMagicWords) {
        expect(line.split(' '), isNot(contains(d.word)));
      }
    }
  });
}

Future<void> _island(WidgetTester tester, Band band) async {
  // Beside the middle, where your gold piece may stand.
  await tester.tapAt(tester.getCenter(find.byKey(ValueKey('island-${band.name}'))) + const Offset(75, 20));
  await tester.pumpAndSettle();
}

void loreBookTests() {
  testWidgets('the Lore Book shows a found page and hides what is ahead', (tester) async {
    final save = _save({});
    final withPage = VillageSaveData(
      boardCells: save.boardCells,
      rackCells: const [],
      pool: const [],
      dealtLetters: const [],
      lastCashedOutScore: 0,
      discoveredWords: const {},
      planetSlot: 0,
      foundSpecials: const {'t0'},
    );
    await _open(tester, withPage);
    await _island(tester, Band.sunnyShore);
    await tester.tap(find.byKey(const ValueKey('journey-lore')));
    await tester.pumpAndSettle();
    expect(find.text('Lore Book'), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-page-t0')), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-riddle-t1')), findsOneWidget);
    // The Peak chapter is not open yet.
    expect(find.text('?'), findsWidgets);
  });
}
