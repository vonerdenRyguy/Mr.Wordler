// spec-18b: Home's planet turns by itself and swipes pass it; planet mode
// spins, dives and comes back; other players get their own harbor.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/fair/carnival.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/letterra/street.dart' show kHouseZoom, kStreetZoom;
import 'package:namer_app/main.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/home_screen.dart';
import 'package:namer_app/screens/infinite_estate_screen.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;
import 'saved_board.dart';

const _me = Player(id: kFirstPlayerId, name: 'Me', colorIndex: 0);
const _sam = Player(id: 'p2', name: 'Sam', colorIndex: 1);

int _c(int r, int c) => r * kPlanetBoard + c;

void main() {
  setUpAll(loadAppFonts);

  group('HomeTurn', () {
    test('starts from you and comes back round', () {
      const t = HomeTurn(2);
      expect(t.lonAt(0), closeTo(slotAngle(2), 1e-9));
      expect(lonDelta(t.lonAt(HomeTurn.seconds / 2), slotAngle(6)).abs(), lessThan(1e-9));
      expect(lonDelta(t.lonAt(HomeTurn.seconds), slotAngle(2)).abs(), lessThan(1e-9));
    });

    test('never stops or slows, all the way round and into the next turn', () {
      const t = HomeTurn(0);
      const step = 2 * math.pi / HomeTurn.seconds * 0.25;
      for (var s = 0.0; s < HomeTurn.seconds * 2; s += 0.25) {
        expect(lonDelta(t.lonAt(s), t.lonAt(s + 0.25)), closeTo(step, 1e-9));
      }
    });
  });

  group('PlanetData', () {
    test('another player on the same harbor is shown next door, slid, letters intact', () {
      final letters = {for (var i = 0; i < 4; i++) _c(366, 248 + i): 'WELL'[i]};
      final fog = FogMap.empty().clearAround([_c(366, 250)]);
      final d = PlanetData.of(
        PlanetVillage(player: _me, slot: 0, letters: letters, fog: FogMap.empty()),
        // Row 366 is past the Meadow: the WELL stands as a kept building (spec-22 E).
        [
          PlanetVillage(
              player: _sam,
              slot: 0,
              letters: letters,
              runs: magicRunsOn(letters, kept: [WordRun('WELL', letters.keys.toList()..sort(), true)]),
              fog: fog)
        ],
      );
      expect(d.players[0], _me);
      expect(d.players[1], _sam);
      final sam = d.villages[1];
      expect(sam.letters.length, 4);
      // Slid as one piece: still reading left to right, square by square.
      final cells = sam.buildingRuns.single.cells;
      expect([for (final c in cells) sam.letters[c]].join(), 'WELL');
      expect([for (final c in cells) c - cells.first], [0, 1, 2, 3]);
      // Sam's cleared land is where Sam's village now stands.
      expect(d.isHushed(cells.first ~/ kPlanetBoard, cells.first % kPlanetBoard, 0), isFalse);
      expect(d.isHushed(366, 250, 0), isTrue);
    });

    test('a phone full of players all get a harbor', () {
      final d = PlanetData.of(const PlanetVillage(player: _me, slot: 0), [
        for (var i = 2; i <= 6; i++)
          PlanetVillage(player: Player(id: 'p$i', name: 'P$i', colorIndex: i % 6), slot: 0),
      ]);
      expect(d.takenSlots, {0, 1, 7, 2, 6, 3});
    });
  });

  Widget app({bool turns = false}) => ProviderScope(
        overrides: [
          homePlanetTurnsProvider.overrideWithValue(turns),
          wordCheckProvider.overrideWithValue((w) async => w == 'WELL'),
        ],
        child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
      );

  Future<void> start(WidgetTester tester, {Map<String, Object> prefs = const {}, bool turns = false}) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues(prefs);
    await skipHomeIntro();
    await tester.pumpWidget(app(turns: turns));
    if (turns) {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    } else {
      await tester.pumpAndSettle();
    }
  }

  final globe = find.byType(GlobeView);
  double lonOf(WidgetTester tester) => (tester
          .widgetList<CustomPaint>(find.descendant(of: globe, matching: find.byType(CustomPaint)))
          .map((p) => p.painter)
          .whereType<GlobePainter>()
          .first)
      .centerLon;

  testWidgets('a swipe over the planet changes pages; there are no zoom buttons on Home', (tester) async {
    await start(tester);
    expect(find.byKey(const ValueKey('globe-zoom-in')), findsNothing);
    await tester.fling(globe, const Offset(-250, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Play with your family'), findsOneWidget);
  });

  testWidgets("Home's planet turns at one steady speed", (tester) async {
    await start(tester, turns: true);
    const step = 2 * math.pi / HomeTurn.seconds;
    var before = lonOf(tester);
    // More than one whole turn, second by second.
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(seconds: 1));
      final now = lonOf(tester);
      expect(lonDelta(before, now), closeTo(step, 1e-3));
      before = now;
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Reduce motion keeps it still: nothing is animating', (tester) async {
    await start(tester, prefs: {'reduceMotion': true}, turns: true);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    expect(lonOf(tester), 0);
  });

  testWidgets('tap the planet, spin, find, dive to the streets and stay, Build, Planet, back Home', (tester) async {
    await start(tester);
    await tester.tap(globe);
    await tester.pumpAndSettle();
    expect(find.byType(InfiniteEstateScreen), findsOneWidget);
    expect(find.text('Letterra'), findsOneWidget);
    expect(find.text('Daily puzzle'), findsNothing);

    await tester.timedDrag(globe, const Offset(-250, 0), const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(lonOf(tester), isNot(0));
    // My village dives down into the town, where the villagers walk.
    await tester.tap(find.byKey(const ValueKey('planet-visit')));
    await tester.pumpAndSettle();
    expect(tester.state<GlobeViewState>(globe).zoom, kHouseZoom);
    expect(find.byType(GridBoardView), findsNothing);
    tester.state<GlobeViewState>(globe).showWhole(0);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('globe-village-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('planet-build')), findsNothing); // still flying
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 20));
    expect(tester.state<GlobeViewState>(globe).zoom, kStreetZoom);
    expect(find.byType(GridBoardView), findsNothing);

    // A new village has no building: its helper leads to Words.
    await tester.tap(find.text('Go to Words'));
    await tester.pumpAndSettle();
    expect(find.byType(GridBoardView), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('words-planet')));
    await tester.pumpAndSettle();
    expect(tester.state<GlobeViewState>(globe).zoom, kStreetZoom);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-build')), findsOneWidget);
  });

  final raft = find.byKey(const ValueKey('planet-carnival'));

  testWidgets('the carnival is at the South Pole of planet mode: its button goes down there, and back up', (tester) async {
    await start(tester);
    expect(raft, findsNothing, reason: "not on Home's planet");
    await tester.tap(globe);
    await tester.pumpAndSettle();
    expect(raft, findsNothing, reason: 'round the bottom of the planet');
    await tester.tap(find.byKey(const ValueKey('planet-to-carnival')));
    await tester.pumpAndSettle();
    expect(raft.hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('planet-goal')), findsNothing);
    // The land above is a real coast, not a thread along the planet's edge,
    // and the carnival floats on the sea, not half off the planet.
    final paint = tester
        .widgetList<CustomPaint>(find.descendant(of: globe, matching: find.byType(CustomPaint)))
        .map((p) => p.painter)
        .whereType<GlobePainter>()
        .first;
    final proj = GlobeProjection(
        size: tester.getSize(globe), centerLon: paint.centerLon, centerLat: paint.centerLat, zoom: paint.zoom, closeUp: true);
    final planet = proj.silhouette().getBounds();
    expect(proj.harborAt(0)!.dy - planet.top, greaterThan(planet.height * 0.05));
    final box = tester.getRect(raft).shift(-tester.getTopLeft(globe));
    expect(box.bottom - 30, lessThanOrEqualTo(planet.bottom));
    await tester.tap(raft);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fair-card-tug')), findsOneWidget);
    await tester.tap(find.byTooltip('Back').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('carnival-play')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('fair-card-tug')), findsOneWidget);
    await tester.tap(find.byTooltip('Back').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('carnival-up')));
    await tester.pumpAndSettle();
    expect(raft, findsNothing);
    expect(find.byKey(const ValueKey('planet-visit')), findsOneWidget);
  });

  testWidgets('dragging up goes down to the carnival, small at the edge; zooming in there makes it bigger, then stops', (tester) async {
    await start(tester);
    await tester.tap(globe);
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.timedDrag(globe, const Offset(0, -220), const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
    }
    expect(raft.hitTestable(), findsOneWidget);
    final far = tester.getSize(raft).width;
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('globe-zoom-in')));
      await tester.pumpAndSettle();
    }
    expect(tester.getSize(raft).width, greaterThan(far * 1.3));
    expect(find.byKey(const ValueKey('carnival-play')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('the carnival is part of the planet: gone round the back, small at the edge, bigger as you come to it', () {
    double wide(double lat, [double zoom = 1]) =>
        GlobeProjection(size: const Size(411, 891), centerLon: 0, centerLat: lat, zoom: zoom, closeUp: true).southPole?.wide ?? 0;
    expect(wide(0.46), 0);
    expect(wide(-0.3), 0);
    expect(wide(-0.45), inExclusiveRange(1, wide(kCarnivalLat) * 0.5));
    expect(wide(-0.6), inExclusiveRange(wide(-0.45), wide(kCarnivalLat)));
    expect(wide(kCarnivalLat, 1.6), greaterThan(wide(kCarnivalLat) * 1.3));
    // Its name and red number wait until it is big enough to carry them.
    expect(CarnivalRaft.signsFor(wide(-0.45)), 0);
    expect(CarnivalRaft.signsFor(wide(kCarnivalLat)), 1);
  });

  testWidgets('empty harbors are waiting shores: land, a card, Invite family; tiles still refused there',
      (tester) async {
    await start(tester);
    await tester.tap(globe);
    await tester.pumpAndSettle();
    final paint = tester
        .widgetList<CustomPaint>(find.descendant(of: globe, matching: find.byType(CustomPaint)))
        .map((p) => p.painter)
        .whereType<GlobePainter>()
        .first;
    expect(paint.takenSlots, kAllHarbors);
    expect(paint.emptyHarbors, {1, 2, 3, 4, 5, 6, 7});
    // Only the picture: the village map still treats the bay as sea.
    expect(IslandMap.letterra(seed: 1, slot: 0).isSeaIndex(harborCell(4)), isTrue);

    tester.state<GlobeViewState>(globe).showWhole(4);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('globe-village-4')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('globe-harbor-4')));
    await tester.pumpAndSettle();
    expect(find.text('Room for family'), findsOneWidget);
    await tester.tap(find.text('Invite family'));
    await tester.pumpAndSettle();
    expect(find.text('Players on this phone'), findsOneWidget);
  });

  testWidgets("with two players, the other's village opens to look at", (tester) async {
    final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
    for (var i = 0; i < 4; i++) {
      board[_c(366, 248 + i)] = 'WELL'[i];
    }
    await start(tester, prefs: {
      'reduceMotion': true,
      'playersData': jsonEncode({
        'players': [_me.toJson(), _sam.toJson()],
        'currentId': kFirstPlayerId,
        'nextNumber': 3,
      }),
      'p2_infiniteEstateVillageSave': jsonEncode({
        'boardCells': board,
        'rackCells': List<String>.filled(10, 'E'),
        'pool': List<String>.filled(50, 'E'),
        'dealtLetters': [...'WELL'.split(''), ...List<String>.filled(10, 'E')],
        'lastCashedOutScore': 0,
        'discoveredWords': <String>[],
        'saveVersion': 6,
        'planetSlot': 0,
        'tidiedLoose': true,
      }),
    });
    // Who's playing?
    if (find.text('Me').evaluate().isNotEmpty && globe.evaluate().isEmpty) {
      await tester.tap(find.text('Me').first);
      await tester.pumpAndSettle();
    }
    await tester.tap(globe);
    await tester.pumpAndSettle();
    tester.state<GlobeViewState>(globe).showWhole(1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('globe-village-1')));
    await tester.pumpAndSettle();
    expect(find.text("Sam's village"), findsOneWidget);
    // Sam's streets, close up, to look at only (spec-22 C).
    for (var i = 0; i < 50 && globe.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
    }
    final visit = find.byType(GlobeView).last;
    expect(tester.widget<GlobeView>(visit).closeUp, isTrue);
    expect(tester.state<GlobeViewState>(visit).zoom, kStreetZoom);
    expect(find.byKey(const ValueKey('planet-build')), findsNothing);
    final paint = tester
        .widgetList<CustomPaint>(find.descendant(of: visit, matching: find.byType(CustomPaint)))
        .map((p) => p.painter)
        .whereType<GlobePainter>()
        .first;
    final proj = GlobeProjection(
        size: tester.getSize(visit), centerLon: paint.centerLon, centerLat: paint.centerLat, zoom: paint.zoom, closeUp: true);
    final well = TinyTown.of(paint.villages.first).things.firstWhere((t) => t.pic == 'well');
    final at = standSpot(proj, tester.getSize(visit), well.far)!;
    await tester.tapAt(at.at.translate(0, -at.cell * 0.5));
    await tester.pumpAndSettle();
    expect(find.text('Well'), findsWidgets);
    expect(find.text('Build here'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back').last);
    await tester.pumpAndSettle();
    expect(find.text("Sam's village"), findsNothing);
    final saved = jsonDecode((await SharedPreferences.getInstance()).getString('p2_infiniteEstateVillageSave')!);
    expect(savedBoard(saved), board);
  });
}
