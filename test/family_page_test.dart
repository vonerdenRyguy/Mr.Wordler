// spec-19 commit 8: the online Family page: the way to the Lantern, this week's
// goal and its vote, all on one screen at the Samsung's text size.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/family_screens.dart';
import 'package:namer_app/screens/lantern_screens.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;
import 'widget_test.dart' show loadAppFonts;

/// Set FAMILY_PREVIEW=1 to write PNGs of these screens to test/preview/ (for
/// looking at, not checked in).
final _preview = Platform.environment['FAMILY_PREVIEW'] == '1';

Future<void> _loadIcons() async {
  var dir = File(Platform.resolvedExecutable).parent;
  File f() => File('${dir.path}/material_fonts/materialicons-regular.otf');
  while (!f().existsSync() && dir.parent.path != dir.path) {
    dir = dir.parent;
    if (Directory('${dir.path}/artifacts').existsSync()) dir = Directory('${dir.path}/artifacts');
  }
  if (!f().existsSync()) return;
  final loader = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(f().readAsBytesSync().buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    if (_preview) await _loadIcons();
  });
  final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());

  late FakeFamily f;

  /// Me (on this phone), Nana and Sam, each on a harbor with a few letters.
  Future<void> family(WidgetTester tester, {Future<void> Function()? more}) async {
    await tester.runAsync(() async {
      f = await fakeFamily(3);
      for (var i = 0; i < 3; i++) {
        final slot = (await f.members[i].claimSlot(f.id))!;
        final start = harborCell(slot) - 10 * kPlanetBoard;
        await f.members[i].putLand(
            f.id,
            FamilyLand(
              uid: f.uid(i),
              slot: slot,
              letters: {start: 'C', start + 1: 'A', start + 2: 'T'},
              buildings: const [],
            ));
        await f.members[i].setSeen(f.id, _today());
      }
      await more?.call();
    });
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[0], neighboursSeen: true),
      // My own village, standing on harbor 0.
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('CAT').toJson()),
    });
    await skipHomeIntro();
  }

  Future<void> pumpHome(WidgetTester tester, {Size size = const Size(411, 891), double text = 1.15}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordsOfTheDayProvider.overrideWith((ref) async => words),
        familyBackendFactoryProvider.overrideWithValue((id) async => f.members[0]),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!_preview) return;
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('preview/$name.png'));
  }

  /// Nothing on the Family page needs scrolling: the goal card ends above the
  /// tabs.
  void fitsOneScreen(WidgetTester tester, Finder lowest, double height) {
    expect(tester.getRect(lowest).bottom, lessThan(height - 84));
    final scroll = tester.state<ScrollableState>(
        find.descendant(of: find.byType(FamilyPlanetPage), matching: find.byType(Scrollable)).first);
    expect(scroll.position.maxScrollExtent, 0);
  }

  testWidgets('the way to the Lantern, and the vote, fit one screen at 1.15', (tester) async {
    await family(tester);
    await pumpHome(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('The Rivera family'), findsOneWidget);
    expect(find.text('Joined: 0 of 3 of us'), findsOneWidget);
    expect(find.text('The clouds open when everyone is joined'), findsOneWidget);
    expect(find.textContaining('squares apart.'), findsOneWidget);
    expect(find.text("Vote for this week's goal"), findsOneWidget);
    expect(find.bySemanticsLabel('Ryan (you)'), findsNothing);
    expect(find.bySemanticsLabel('Nana (you)'), findsOneWidget);
    expect(find.bySemanticsLabel('The Great Lantern'), findsOneWidget);
    fitsOneScreen(tester, find.textContaining('voted ·'), 891);
    await shot(tester, 'family_vote');

    await tester.tap(find.text('Vote'));
    await tester.pumpAndSettle();
    expect(find.text('Clear 300 squares of fog'), findsOneWidget);
    expect(find.text('Build 4 buildings'), findsOneWidget);
    expect(find.text('Spell 21 words of 4+ letters'), findsOneWidget);
    await tester.tap(find.text('Build 4 buildings'));
    await tester.pumpAndSettle();
    await shot(tester, 'goal_vote');
    // The others vote on their phones: it's decided.
    await tester.runAsync(() async {
      for (var i = 1; i < 3; i++) {
        await f.members[i].changeWeek(
            f.id,
            weekKeyFor(DateTime.now()),
            (w) => pickGoal(w, f.uid(i), GoalKind.buildings,
                memberUids: [for (var j = 0; j < 3; j++) f.uid(j)], now: DateTime.now()));
      }
      await settle();
    });
    await tester.pumpAndSettle();
    expect(find.textContaining("It's decided: Build 4 buildings."), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('This week: build 4 buildings'), findsOneWidget);
    expect(find.text('0 of 4'), findsOneWidget);
  });

  testWidgets('a road, progress, and the goal done: 20 coins once', (tester) async {
    await family(tester, more: () async {
      await f.members[1].createRoad(f.id, Road.made(by: f.uid(1), other: f.uid(0), word: 'OPEN'));
      final uids = [for (var j = 0; j < 3; j++) f.uid(j)];
      for (var i = 0; i < 3; i++) {
        await f.members[i].changeWeek(f.id, weekKeyFor(DateTime.now()),
            (w) => pickGoal(w, f.uid(i), GoalKind.buildings, memberUids: uids, now: DateTime.now()));
      }
      await f.members[1].changeWeek(f.id, weekKeyFor(DateTime.now()),
          (w) => addProgress(w, f.uid(1), {GoalKind.buildings: 2}, memberUids: uids, now: DateTime.now()));
      f.members[0].setSquare(f.id, const TownSquare(building: 'library', goal: 45));
    });
    await pumpHome(tester);
    // The free Town Square building's card and the road's, in either order.
    for (var i = 0; i < 4; i++) {
      for (final button in ['Collect', 'Hooray!']) {
        if (find.text(button).evaluate().isNotEmpty) {
          await tester.tap(find.text(button).last);
          await tester.pumpAndSettle();
        }
      }
    }
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
    expect(find.text('Joined: 2 of 3 of us'), findsOneWidget);
    expect(find.textContaining('Me and Ryan: joined.'), findsOneWidget);
    expect(find.text('2 of 4 · Ryan 2'), findsOneWidget);
    expect(find.bySemanticsLabel('Library, built by the family'), findsOneWidget);
    expect(find.textContaining('How to add bricks'), findsNothing);
    fitsOneScreen(tester, find.text('2 of 4 · Ryan 2'), 891);
    await shot(tester, 'family_goal');
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    final before = container.read(portfolioProvider).currency;
    expect(before, kRoadCoins + kSquareCoins);

    await tester.runAsync(() async {
      await f.members[2].changeWeek(
          f.id,
          weekKeyFor(DateTime.now()),
          (w) => addProgress(w, f.uid(2), {GoalKind.buildings: 2},
              memberUids: [for (var j = 0; j < 3; j++) f.uid(j)], now: DateTime.now()));
      await settle();
    });
    await tester.pumpAndSettle();
    expect(find.text('The family did it!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + kGoalCoins);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect(find.text('Done!'), findsOneWidget);
    expect(find.text('The family did it!'), findsNothing);
  });

  testWidgets('a member opens their plot, and Visit shows their village to look at', (tester) async {
    await family(tester);
    await pumpHome(tester);
    await tester.tap(find.bySemanticsLabel('Ryan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Visit Ryan's village"));
    await tester.pumpAndSettle();
    expect(find.byType(VisitVillageScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('planet-build')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the clouds open: the Lantern button, and the Lantern', (tester) async {
    await family(tester, more: () async {
      await f.members[0].changePlanet(f.id, (p) => p.opened(at: 1));
    });
    await pumpHome(tester);
    // The clouds' own card first.
    expect(find.text('The clouds opened!'), findsOneWidget);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
    expect(find.text('The clouds are open!'), findsOneWidget);
    expect(find.text('Panes lit: 0 of 3'), findsOneWidget);
    await shot(tester, 'family_clouds_open');
    await tester.tap(find.text('Lantern'));
    await tester.pumpAndSettle();
    expect(find.byType(LanternScreen), findsOneWidget);
    expect(find.text('Go to my pane'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot(tester, 'lantern');
  });

  testWidgets('Extra large text on a small screen: no overflow', (tester) async {
    await family(tester);
    await pumpHome(tester, size: const Size(390, 844), text: 1.45);
    expect(tester.takeException(), isNull);
    expect(find.text('The clouds open when everyone is joined'), findsOneWidget);
  });
}

String _today() {
  final now = DateTime.now().toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${now.year}-${two(now.month)}-${two(now.day)}';
}
