import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/me_map.dart';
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
  await tester.pumpWidget(ProviderScope(child: MaterialApp(home: _Map(save))));
  // It may start where you last were, and take you on after a moment.
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void Function(Band) _onBuild = (_) {};

/// Your map on its own, as Me shows it.
class _Map extends StatelessWidget {
  const _Map(this.save);
  final VillageSaveData save;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: MeMap(save: save, clock: const AlwaysStoppedAnimation(0), onBuild: (band) => _onBuild(band)));
}

void main() {
  loreBookTests();
  testWidgets('a new village stands on the Shore; its list has clues, never the hidden words', (tester) async {
    await _open(tester, _save({}));
    expect(find.text('Your first building'), findsOneWidget);
    await _island(tester, Band.sunnyShore);
    expect(find.byKey(const ValueKey('b-HUT')), findsOneWidget);
    expect(find.byKey(const ValueKey('build-HUT')), findsOneWidget);
    expect(find.text('0 of 4'), findsOneWidget);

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
      await _island(tester, Band.meadow);
      expect(card, findsOneWidget);
      expect(tester.getSize(card).height, lessThan(480));
      await close();
      await tester.pumpAndSettle();
      expect(card, findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  /// The area at the front.
  String area(WidgetTester tester) => tester.widget<Text>(find.byKey(const ValueKey('map-area'))).data!;

  testWidgets('the arrows turn the ring one area at a time, and a tap on an island brings it to the front',
      (tester) async {
    await _open(tester, _save({'HUT', 'WELL'}), size: const Size(384, 854));
    expect(area(tester), 'Meadow');
    await tester.tap(find.byKey(const ValueKey('map-on')));
    await tester.pumpAndSettle();
    expect(area(tester), 'Whisper Woods');
    await tester.tap(find.byKey(const ValueKey('map-back')));
    await tester.pumpAndSettle();
    expect(area(tester), 'Meadow');
    // Only the one before and the one after stand beside it.
    expect(find.byKey(const ValueKey('island-sunnyShore')), findsOneWidget);
    expect(find.byKey(const ValueKey('island-ribbonRiver')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('island-whisperWoods')));
    await tester.pumpAndSettle();
    expect(area(tester), 'Whisper Woods');
    // Quick taps all count.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const ValueKey('map-on')));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(area(tester), 'Cloud Cap');
  });

  testWidgets('the next island teases its buildings as shapes; the Lantern is on top', (tester) async {
    await _open(tester, _save({}));
    Future<void> on() async {
      await tester.tap(find.byKey(const ValueKey('map-on')));
      await tester.pumpAndSettle();
    }

    await on();
    await on();
    await _island(tester, Band.whisperWoods);
    expect(find.byKey(const ValueKey('shape-DEN')), findsOneWidget);
    expect(find.textContaining('4 new buildings wait here'), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('shape-DEN')))).pop();
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await on();
    }
    await tester.tap(find.byKey(const ValueKey('island-peak')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('stop-peak')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('stop-peak')))).pop();
    await tester.pumpAndSettle();
    // It is a ring: on from the Lantern is the Shore again, and back.
    await on();
    expect(area(tester), 'Sunny Shore');
    await tester.tap(find.byKey(const ValueKey('map-back')));
    await tester.pumpAndSettle();
    expect(area(tester), 'The Lantern');
  });

  testWidgets('all of the Shore built: on you go to the Meadow; all of that too, and it says where next', (tester) async {
    final shore = {for (final d in buildingsOf(Band.sunnyShore)) d.word};
    await _open(tester, _save({'HUT'}));
    expect(area(tester), 'Sunny Shore');
    await _open(tester, _save(shore));
    expect(area(tester), 'Meadow');
    await tester.tap(find.byKey(const ValueKey('map-back')));
    await tester.pumpAndSettle();
    expect(find.text('All built!'), findsNWidgets(2)); // under its name, and on the card
    await _island(tester, Band.sunnyShore);
    expect(find.byKey(const ValueKey('build-HUT')), findsNothing);
    Navigator.of(tester.element(find.byKey(const ValueKey('stop-sunnyShore')))).pop();
    await tester.pumpAndSettle();
    await _open(tester, _save({...shore, for (final d in buildingsOf(Band.meadow)) d.word}));
    expect(find.textContaining('Now climb to Whisper Woods.'), findsOneWidget);
    expect(find.byKey(const ValueKey('map-build')), findsOneWidget);
  });

  testWidgets('one thing to do: the card builds here, and away from home it brings you back', (tester) async {
    final built = <Band>[];
    _onBuild = built.add;
    addTearDown(() => _onBuild = (_) {});
    await _open(tester, _save({'HUT', 'WELL'}), size: const Size(411, 891));
    expect(find.text('Build this next'), findsOneWidget);
    expect(find.text('1 of 5 built'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('map-build')));
    expect(built, [Band.meadow]);

    await tester.tap(find.byKey(const ValueKey('map-on')));
    await tester.pumpAndSettle();
    expect(find.text('Not here yet'), findsOneWidget);
    expect(find.byKey(const ValueKey('map-build')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('map-home')));
    await tester.pumpAndSettle();
    expect(area(tester), 'Meadow');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the card never names a hidden word (only the very first one)', (tester) async {
    for (final built in [
      {'HUT'},
      {for (final d in buildingsOf(Band.meadow)) d.word},
    ]) {
      await _open(tester, _save(built));
      final said = [
        for (final t in tester.widgetList<Text>(find.descendant(
            of: find.byKey(const ValueKey('map-card')), matching: find.byType(Text))))
          (t.data ?? '').toUpperCase(),
      ];
      final words = said.join(' ').split(RegExp('[^A-Z]+'));
      for (final d in kMagicWords.where((d) => !built.contains(d.word))) {
        expect(words, isNot(contains(d.word)));
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the Shore is finished: the ring turns to the Meadow, with you on it', (tester) async {
    double x(String key) => tester.getCenter(find.byKey(ValueKey(key))).dx;
    final shore = {for (final d in buildingsOf(Band.sunnyShore)) d.word};
    await _open(tester, _save(shore.skip(1).toSet()));
    final middle = x('area-0');
    expect(area(tester), 'Sunny Shore');
    await _open(tester, _save(shore));
    expect(area(tester), 'Meadow');
    expect(x('area-1'), closeTo(middle, 1));
    expect(find.descendant(of: find.byKey(const ValueKey('area-1')), matching: find.byKey(const ValueKey('me-you'))),
        findsOneWidget);
  });
}

Future<void> _island(WidgetTester tester, Band band) async {
  // Near the top, clear of you.
  final island = tester.getRect(find.byKey(ValueKey('island-${band.name}')));
  await tester.tapAt(island.topCenter + Offset(0, island.height * .28));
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
