import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/journey_screen.dart';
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

Future<void> _open(WidgetTester tester, VillageSaveData save) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(411, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(child: MaterialApp(home: JourneyScreen(save: save))));
  await tester.pumpAndSettle();
}

void main() {
  loreBookTests();
  testWidgets('a new village: goal, open Shore and Meadow, Woods peek, locked Hills', (tester) async {
    await _open(tester, _save({}));
    expect(find.byKey(const ValueKey('journey-goal')), findsOneWidget);
    expect(find.text('The Journey'), findsOneWidget);
    expect(find.byKey(const ValueKey('b-HUT')), findsOneWidget);
    // The next region teases its buildings; further ones only say how many.
    expect(find.byKey(const ValueKey('shape-DEN')), findsOneWidget);
    expect(find.textContaining('Reach'), findsWidgets);
    expect(find.byKey(const ValueKey('stop-peak')), findsOneWidget);
  });

  testWidgets('a built building is ticked and the region can complete', (tester) async {
    final shore = {for (final d in buildingsOf(Band.sunnyShore)) d.word};
    await _open(tester, _save(shore));
    expect(find.text('All built!'), findsOneWidget);
  });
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
    await tester.tap(find.byKey(const ValueKey('journey-lore')));
    await tester.pumpAndSettle();
    expect(find.text('Lore Book'), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-page-t0')), findsOneWidget);
    expect(find.byKey(const ValueKey('lore-riddle-t1')), findsOneWidget);
    // The Peak chapter is not open yet.
    expect(find.text('?'), findsWidgets);
  });
}
