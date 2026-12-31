import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/daily/today_list.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/screens/present_widgets.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/reminders/reminder_controller.dart';
import 'package:namer_app/reminders/reminders.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_rewards.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/words_camera.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDefinitions extends DefinitionService {
  @override
  Future<String?> getDefinition(String word) async => 'A test meaning of $word.';
}

const _size = 500;
const _mid = _size ~/ 2;

int _idx(int r, int c) => r * _size + c;

void main() {
  setUp(() {
    // WELL across the middle and LET down from its last L (every word must
    // join the village).
    final board = List<String?>.filled(_size * _size, null);
    'WELL'.split('').asMap().forEach((i, l) => board[_idx(_mid, _mid - 2 + i)] = l);
    'LET'.split('').asMap().forEach((i, l) => board[_idx(_mid + i, _mid + 1)] = l);
    SharedPreferences.setMockInitialValues({
      'homeIntroSeen': true,
      'infiniteEstateVillageSave': jsonEncode({
        'boardCells': board,
        'rackCells': List<String>.filled(10, 'E'),
        'pool': List<String>.filled(50, 'E'),
        'dealtLetters': [...'WELLET'.split(''), ...List<String>.filled(10, 'E')],
        'lastCashedOutScore': 0,
        'discoveredWords': ['WELL'],
        'saveVersion': 6,
        'planet': {'slot': 0},
      }),
    });
  });

  Future<void> openVillage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordCheckProvider.overrideWithValue((w) async => {'WELL', 'LET'}.contains(w)),
        definitionServiceProvider.overrideWithValue(_FakeDefinitions()),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await tester.pumpAndSettle();
  }

  Matrix4 wordsCamera(WidgetTester tester) => tester
      .widget<InteractiveViewer>(
          find.descendant(of: find.byType(GridBoardView), matching: find.byType(InteractiveViewer)))
      .transformationController!
      .value;

  int wordsCenter(WidgetTester tester) {
    final c = centerCellOfFlatView(wordsCamera(tester), tester.getSize(find.byType(GridBoardView)), 44,
        boardWidth: _size, boardHeight: _size);
    return c.r * _size + c.c;
  }

  GlobeViewState globe(WidgetTester tester) => tester.state<GlobeViewState>(find.byType(GlobeView));

  GlobePainter painter(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.descendant(of: find.byType(GlobeView), matching: find.byType(CustomPaint)))
      .map((p) => p.painter)
      .whereType<GlobePainter>()
      .first;

  GlobeProjection projection(WidgetTester tester) {
    final p = painter(tester);
    return GlobeProjection(
        size: tester.getSize(find.byType(GlobeView)),
        centerLon: p.centerLon,
        centerLat: p.centerLat,
        zoom: p.zoom,
        closeUp: true);
  }

  testWidgets('up close, the Well opens its card, and Build here goes to its word', (tester) async {
    await openVillage(tester);
    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await tester.pumpAndSettle();

    final v = painter(tester).villages.first;
    final run = v.buildingRuns.single;
    Future<void> expectWell(Offset at) async {
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(find.text('Well'), findsWidgets);
      expect(find.text('A test meaning of WELL.'), findsOneWidget);
      expect(find.text('Draw a free letter'), findsOneWidget);
      expect(find.text('Build here'), findsOneWidget);
      expect(painter(tester).highlight, run.cells.toSet());
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }

    final well = TinyTown.of(v).things.firstWhere((t) => t.pic == 'well');
    final at = standSpot(projection(tester), tester.getSize(find.byType(GlobeView)), well.far)!;
    await expectWell(at.at.translate(0, -at.cell * 0.5));
    await tester.tapAt(at.at.translate(0, -at.cell * 0.5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build here'));
    await tester.pumpAndSettle();
    // Words opens on the word itself.
    expect(run.cells, contains(wordsCenter(tester)));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Well\'s free letter waits by the Well, not in the top bar', (tester) async {
    await openVillage(tester);
    expect(find.byIcon(Icons.water_drop), findsNothing);
    final game = ProviderScope.containerOf(tester.element(find.byType(GridBoardView)));
    final before = game.read(gridGameControllerProvider).bag.length;
    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await tester.pumpAndSettle();
    globe(tester).walkToSpot(TinyTown.of(painter(tester).villages.first).things.firstWhere((t) => t.pic == 'well').far, kHouseZoom);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FreeLetterDrop));
    await tester.pumpAndSettle();
    expect(find.textContaining('You got the letter'), findsOneWidget);
    expect(find.byType(FreeLetterDrop), findsNothing, reason: 'it needs a few hours');
    expect(game.read(gridGameControllerProvider).bag, hasLength(before + 1));
    // Saved, so leaving and coming back doesn't fill it again.
    final prefs = await SharedPreferences.getInstance();
    final saved = VillageSaveData.fromJson(jsonDecode(prefs.getString('infiniteEstateVillageSave')!) as Map<String, dynamic>);
    expect(wellWait(saved.wellAt, DateTime.now()), greaterThan(const Duration(hours: 3)));
  });

  test('the Well fills up again after four hours', () {
    final at = DateTime(2026, 12, 25, 9);
    expect(wellWait(null, at), Duration.zero);
    expect(wellWaitLabel(wellWait(at, at)), 'Next letter in 4 hours');
    expect(wellWaitLabel(wellWait(at, at.add(const Duration(hours: 3, minutes: 1)))), 'Next letter in 59 minutes');
    expect(wellWait(at, at.add(kWellRest)), Duration.zero);
    expect(wellWait(at, at.subtract(const Duration(days: 1))), Duration.zero);
  });

  testWidgets('a tapped Word of the day note opens the village from Home', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordCheckProvider.overrideWithValue((w) async => {'WELL', 'LET'}.contains(w)),
        definitionServiceProvider.overrideWithValue(_FakeDefinitions()),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    final ref = ProviderScope.containerOf(tester.element(find.byKey(const ValueKey('home-build'))));
    ref.read(tappedReminderProvider.notifier).state = ReminderKind.word;
    await tester.pumpAndSettle();
    expect(find.byType(GridBoardView), findsOneWidget);
    expect(ref.read(tappedReminderProvider), isNull);
  });

  testWidgets('far out, the village is one tap: it flies down and stays', (tester) async {
    await openVillage(tester);
    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await tester.pumpAndSettle();
    globe(tester).showWhole(0);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('planet-build')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('globe-village-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('planet-build')), findsOneWidget);
    expect(globe(tester).zoom, kStreetZoom);
  });

  testWidgets('Planet and Build keep the same square', (tester) async {
    await openVillage(tester);
    final start = wordsCenter(tester);
    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await tester.pumpAndSettle();
    expect(globe(tester).centerCell, start);
    await tester.pump(const Duration(seconds: 3)); // the XP note goes
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('planet-build')));
    await tester.pumpAndSettle();
    expect(wordsCenter(tester), start);
  });

  testWidgets('with the planet still and nobody walking, nothing is animating', (tester) async {
    await openVillage(tester);
    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    final data = painter(tester).villages;
    await tester.pump(const Duration(seconds: 1));
    expect(identical(painter(tester).villages, data), isTrue);
  });

  for (final before in [true, false]) {
    testWidgets('LET, ${before ? 'spelled before: no XP and not in today\'s list' : 'never spelled: XP, and it counts today'}', (tester) async {
      final prefs = await SharedPreferences.getInstance();
      const key = 'infiniteEstateVillageSave';
      final save = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      final board = List<String?>.filled(_size * _size, null);
      'WELL'.split('').asMap().forEach((i, l) => board[_idx(_mid, _mid - 2 + i)] = l);
      await prefs.setString(
          key,
          jsonEncode(save
            ..['boardCells'] = board
            ..['rackCells'] = 'LTEEEEEEEE'.split('')
            ..['everWords'] = ['WELL', if (before) 'LET']));
      await openVillage(tester);
      final app = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      final game = ProviderScope.containerOf(tester.element(find.byType(GridBoardView))).read(gridGameControllerProvider.notifier);
      final xp = app.read(portfolioProvider).totalXp;
      // Down through WELL's E, on two fresh squares.
      final well = game.state.boardCells.indexWhere((l) => l == 'E');
      game.moveTile(const TileLocation(TileZone.rack, 0), TileLocation(TileZone.board, well - _size));
      game.moveTile(const TileLocation(TileZone.rack, 1), TileLocation(TileZone.board, well + _size));
      await tester.pumpAndSettle();
      expect(app.read(portfolioProvider).totalXp - xp, before ? 0 : 5 + 2 * 3);
      expect(app.read(todayListProvider).words, before ? isEmpty : ['LET']);
    });
  }

  testWidgets('a new building pays once, also when its moment is closed by Back, and Words is as it was', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    const key = 'infiniteEstateVillageSave';
    final save = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    await prefs.setString(key, jsonEncode(save..['discoveredWords'] = <String>[]));
    await openVillage(tester);
    expect(find.text('You built a Well!'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    int coins() => container.read(portfolioProvider).currency;
    final paid = coins();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('You built a Well!'), findsNothing);
    expect(find.byType(GridBoardView), findsOneWidget);
    expect(find.byType(GlobeView), findsNothing);
    expect(coins(), paid);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await tester.pumpAndSettle();
    expect(find.text('You built a Well!'), findsNothing);
    expect(coins(), paid);
    final again = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
    expect(again['discoveredWords'], ['WELL']);
  });
}
