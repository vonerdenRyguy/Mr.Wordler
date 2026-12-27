import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/board_turn.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/letterra/find_scene.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/build_scene.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show loadAppFonts;

// The one Build view (2026-12-15): the planet's land, fog and houses under the
// letters. Set SHOTS=1 to save pictures to build/shots/build-*.png.
const _n = kPlanetBoard;

const _village = [
  ('WINGS', 0, 0, false), ('TAB', -1, 6, true), ('SLOT', 0, 4, true), ('LABOR', 1, 4, false), //
  ('RAVE', 1, 8, true), ('PAVE', 3, 6, false), ('PLUGS', 3, 6, true), ('STONE', 7, 6, false),
  ('TRAIL', 7, 7, true), ('MAIL', 11, 4, false), ('MUSE', 11, 4, true), ('FIVE', 14, 1, false),
  ('ELOPE', 7, 10, true), ('LODGE', 9, 9, false), ('ANT', 10, 12, false), ('GARB', 9, 12, true),
  ('GARDEN', 5, 13, true), ('BRIDGE', 12, 12, false), ('RAN', 12, 13, true), ('SIN', 14, 11, false),
  ('DROVE', 12, 15, true), ('VIDEO', 15, 15, false), ('GET', 11, 17, true), ('TRAIN', 13, 17, false),
  ('IODINE', 9, 21, true), ('ADO', 10, 19, false), ('IODINE', 12, 21, false), ('TOASTED', 6, 23, true),
  ('FOUR', 7, 22, false), ('MORE', 5, 25, true), ('MIT', 5, 25, false), ('NOT', 3, 27, true),
  ('FUN', 10, 25, true), ('ENTER', 12, 26, true), ('HUT', 14, 24, false), ('HAILED', 14, 24, true),
];

void main() {
  setUpAll(loadAppFonts);

  final shots = Platform.environment['SHOTS'] == '1';

  // The village on harbor [slot], read that harbor's own way up, with its top
  // left square at ([row], [col]) of the turned board.
  Map<int, String> lay(int slot, List<(String, int, int, bool)> words, int row, int col) => {
        for (final (w, r, c, down) in words)
          for (var i = 0; i < w.length; i++)
            boardIndexAtScreen(row + r + (down ? i : 0), col + c + (down ? 0 : i), harborTurn(slot), _n): w[i],
      };

  Future<void> open(WidgetTester tester, Map<int, String> letters, Set<String> words,
      {int slot = 0, List<int>? paid = const [9, 9, 9, 9, 9], List<String>? rack, List<Villager> people = const []}) async {
    final board = List<String?>.filled(_n * _n, null);
    letters.forEach((i, l) => board[i] = l);
    SharedPreferences.setMockInitialValues({
      'homeIntroSeen': true,
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
        boardCells: board,
        rackCells: rack ?? List.filled(10, 'E'),
        pool: List.filled(60, 'E'),
        dealtLetters: [...letters.values, ...rack ?? List.filled(10, 'E')],
        lastCashedOutScore: 0,
        planetSlot: slot,
        landSlots: {slot},
        tidiedLoose: true,
        joinRule: true,
        homesPaid: paid,
        // (Its gold chests are open already.)
        builtChests: paid == null ? 0 : (2 + paid.first) ~/ 5,
        everUsed: letters.keys.toSet(),
        everWords: words,
        levelTreats: {for (var i = 1; i < 60; i++) i},
        bandsReached: const {0, 1, 2, 3, 4, 5, 6, 7},
        turn: harborTurn(slot),
        discoveredWords: const {'GARDEN', 'HUT'},
        villagers: VillagerBook(people),
        cleared: FogMap.empty().clearAround(letters.keys.toList(), radius: 4).toBase64(),
      ).toJson()),
    });
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(GlobeArt.load);
    await tester.pumpWidget(ProviderScope(
      overrides: [wordCheckProvider.overrideWithValue((w) async => words.contains(w))],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const RepaintBoundary(key: ValueKey('all'), child: MyApp())),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    }
    await tester.pump();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!shots) return;
    final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('all')));
    await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: 2.625);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/shots/build-$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  // What lies under the letters of homes and building words.
  List<Object> mats(WidgetTester tester) {
    final board = tester.widget<GridBoardView>(find.byType(GridBoardView));
    final cells = ProviderScope.containerOf(tester.element(find.byType(GridBoardView))).read(gridGameControllerProvider).boardCells;
    return (board.scene! as BuildScene).standing(cells, 0).toList();
  }

  void look(WidgetTester tester, int slot, double row, double col, double scale) {
    final v = tester.widget<InteractiveViewer>(
        find.descendant(of: find.byType(GridBoardView), matching: find.byType(InteractiveViewer)));
    final size = tester.getSize(find.byType(GridBoardView));
    v.transformationController!.value = Matrix4.identity()
      ..translate(size.width / 2 - col * 44 * scale, size.height / 2 - row * 44 * scale)
      ..scale(scale);
  }

  final allWords = {for (final w in _village) w.$1, 'GE', 'AN', 'EN'};

  for (final slot in const [0, 1, 2]) {
    testWidgets('the village in Build, harbor $slot', (tester) async {
      // Where the harbor's shore is on the turned board.
      final a = slotAngle(slot);
      final at = (row: (250 + 205 * _cos(a)).round(), col: (250 + 205 * _sin(a)).round());
      final s = screenOfBoard(at.row, at.col, harborTurn(slot), _n);
      final row = s.row - 10, col = s.col - 14;
      final letters = lay(slot, _village, row, col);
      await open(tester, letters, allWords, slot: slot, people: [
        Villager(id: 'v0', name: 'Pip', cell: boardIndexAtScreen(row + 12, col + 15, harborTurn(slot), _n)),
        Villager(id: 'v3', name: 'Moss', cell: boardIndexAtScreen(row + 7, col + 9, harborTurn(slot), _n)),
      ]);
      expect(find.byType(GlobeView), findsNothing);
      look(tester, slot, row + 10.0, col + 13.5, 0.9);
      await tester.pump();
      // Every letter is a tile; the hut and a cottage lie on mats. GARDEN's E
      // and N are in the cottage's block, so GARDEN is part of the house, not
      // a building (a house comes first, Ryan 2026-12-21).
      expect(find.byType(LetterTile).evaluate().length, greaterThan(20));
      expect(mats(tester), hasLength(2));
      await shot(tester, 'real$slot-close');
      look(tester, slot, row + 8.0, col + 13.5, 0.3);
      await tester.pump();
      await shot(tester, 'real$slot-far');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an old village gets its fog pushed back to where it stands now, for nothing', (tester) async {
    final letters = lay(0, const [('CAT', 0, 0, false)], 445, 249);
    await open(tester, letters, {'CAT'});
    Future<VillageSaveData> saved() async => VillageSaveData.fromJson(
        jsonDecode((await SharedPreferences.getInstance()).getString('infiniteEstateVillageSave')!) as Map<String, dynamic>);
    final save = (await tester.runAsync(saved))!;
    final fog = FogMap.fromBase64(save.cleared!);
    // An eight-letter word fits outward from the last letter.
    for (var i = 1; i <= 6; i++) {
      expect(fog.isCleared(445 * _n + 251 + i), isTrue, reason: '$i');
    }
    final homes = (await tester.runAsync(SharedPreferences.getInstance))!.getString('portfolioData') ?? '';
    expect(homes, isNot(contains(RegExp(r'"(xp|totalXp|coins|currency)":[1-9]'))));
  });

  testWidgets('letters of buildings still pick up, and a tap opens the card', (tester) async {
    final letters = lay(0, _village, 440, 238);
    await open(tester, letters, allWords);
    look(tester, 0, 450, 251, 1);
    await tester.pump();
    final origin = tester.getTopLeft(find.byType(GridBoardView));
    final size = tester.getSize(find.byType(GridBoardView));
    Offset on(int r, int c) =>
        origin + Offset(size.width / 2 + (c + 0.5 - 251) * 44, size.height / 2 + (r + 0.5 - 450) * 44);
    // GARDEN's R: part of a house, so only a word.
    await tester.tapAt(on(447, 251));
    await tester.pumpAndSettle();
    expect(find.text('This GARDEN is part of a house. Spell GARDEN on its own to build it.'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    // The cottage's A: the home.
    await tester.tapAt(on(450, 250));
    await tester.pumpAndSettle();
    expect(find.text('Build here'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    // Drag GARDEN's G away: ARDEN is no word, so its letters are unsure and
    // the cottage they held up is only letters again.
    final ref = ProviderScope.containerOf(tester.element(find.byType(GridBoardView)));
    final before = mats(tester).length;
    final g = 445 * _n + 251;
    expect(ref.read(gridGameControllerProvider).boardCells[g], 'G');
    final drag = await tester.startGesture(on(445, 251));
    await drag.moveBy(const Offset(30, 0));
    await drag.moveTo(on(445, 253) );
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(ref.read(gridGameControllerProvider).boardCells[g], isNull);
    expect(ref.read(gridGameControllerProvider).boardCells[445 * _n + 253], 'G');
    expect(mats(tester).length, lessThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('what is still to be found stands on its square in Build', (tester) async {
    await open(tester, lay(0, _village, 445, 240), allWords);
    final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed, slot: 0);
    final seen = <String>{};
    for (final sp in map.specials) {
      final pic = findScene(sp, map.bandAtIndex(sp.cell), 0).pic;
      if (!seen.add(pic)) continue;
      look(tester, 0, sp.cell ~/ _n + 0.5, sp.cell % _n + 0.5, 1.6);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.bySemanticsLabel(RegExp('Something to find: ')), findsWidgets, reason: pic);
      await shot(tester, 'find-$pic');
    }
    expect(seen.length, greaterThan(9));
    expect(tester.takeException(), isNull);
  });

  testWidgets('zooming from far to near and back draws at every step', (tester) async {
    await open(tester, lay(0, _village, 440, 238), allWords);
    for (var i = 0; i <= 80; i++) {
      final k = (i <= 40 ? i : 80 - i) / 40;
      look(tester, 0, 450 + k, 251 - k, 0.12 + 2.3 * k);
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'step $i');
    }
  });

  testWidgets('a new home drops into place in Build, without leaving it', (tester) async {
    final letters = lay(0, [('TO', 0, 0, false), ('ON', 1, 0, false)], 445, 250);
    await open(tester, letters, {'TO', 'ON'}, paid: null);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      if (i == 4) await shot(tester, 'drop');
    }
    expect(find.byType(GlobeView), findsNothing);
    expect(find.text('A home grew!'), findsOneWidget);
    await shot(tester, 'grew');
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect(find.byType(GridBoardView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

double _cos(double a) => Offset.fromDirection(a).dx;
double _sin(double a) => Offset.fromDirection(a).dy;
