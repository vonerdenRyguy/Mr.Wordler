// spec-19 commit 4: family letters in Words and on the planet, and fog anyone
// clears is cleared for everyone.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/planet_moments.dart' show kCloudCoins;
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _bw = kPlanetBoard;

/// Squares inland of harbor 1, where the test village stands.
int _at(int row, int col) => harborCell(1) + (row - 12) * _bw + col;

const _words = {'OPEN', 'PEA', 'AT'};

void main() {
  setUpAll(loadAppFonts);

  testWidgets('their letters show, stay put, and your word spells through one; shared fog lets you build',
      (tester) async {
    late FakeFamily f;
    await tester.runAsync(() async {
      f = await fakeFamily(2);
      await f.members[0].claimSlot(f.id);
      await f.members[1].claimSlot(f.id);
      // Nana's PEA runs down, its P in your row; she cleared the land east of it.
      await f.members[0].putLand(
        f.id,
        FamilyLand(
          uid: f.uid(0),
          slot: 0,
          letters: {_at(0, 1): 'P', _at(1, 1): 'E', _at(2, 1): 'A'},
          fog: FogMap.empty().clearAround([_at(0, 1)], radius: 5).toBase64(),
          farm: true,
          villagers: const [(id: 'v0', name: 'Pip')],
        ),
      );
    });

    // Your village on harbor 1: O to the left of Nana's P, fog only round it.
    final board = List<String?>.filled(_bw * _bw, null);
    board[_at(0, 0)] = 'O';
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[1], neighboursSeen: true),
      'reduceMotion': true,
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
        boardCells: board,
        rackCells: ['E', 'N', ...List<String>.filled(8, 'Z')],
        pool: List<String>.filled(30, 'Z'),
        dealtLetters: ['O', 'E', 'N'],
        lastCashedOutScore: 0,
        planetSlot: 1,
        landSlots: const {0, 1},
        cleared: FogMap.empty().clearAround([_at(0, 0)], radius: 1).toBase64(),
        bandsReached: const {0, 1},
        tidiedLoose: true,
        // One villager of your own: the family sees them, in your village.
        villagers: VillagerBook([Villager(id: 'v1', name: 'Moss', cell: _at(3, 0))]),
      ).toJson()),
    });
    await skipHomeIntro();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordCheckProvider.overrideWithValue((w) async => _words.contains(w)),
        familyBackendFactoryProvider.overrideWithValue((id) async => f.members[1]),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel("Nana's letter P"), findsOneWidget);
    expect(find.byKey(const ValueKey('family-chip')), findsOneWidget);
    // Theirs are theirs.
    await tester.tap(find.bySemanticsLabel("Nana's letter P"));
    await tester.pumpAndSettle();
    expect(find.textContaining("you can't move them, but you can spell through them"), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    // E and N the other side of the P: only possible on land Nana cleared.
    Future<void> place(String letter, int cell) async {
      final tile = find.byWidgetPredicate(
          (w) => w is GridTileWidget && w.location.zone == TileZone.rack && w.location.index == (letter == 'E' ? 0 : 1));
      final target = find.byWidgetPredicate(
          (w) => w is GridTileWidget && w.location.zone == TileZone.board && w.location.index == cell);
      final gesture = await tester.startGesture(tester.getCenter(tile));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.moveTo(tester.getCenter(target));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await place('E', _at(0, 2));
    await place('N', _at(0, 3));

    // spec-19 5: the word reaches Nana, so the villages are joined.
    expect(find.text('Your roads meet!'), findsOneWidget);
    expect(find.textContaining('Your word OPEN reached Nana.'), findsOneWidget);
    expect(find.textContaining("Nana's Farm gives you a free Swap too."), findsOneWidget);
    expect(find.text('See the road'), findsOneWidget);
    int coins() =>
        ProviderScope.containerOf(tester.element(find.byType(MaterialApp))).read(portfolioProvider).currency;
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    // spec-19 6: the two of you are everyone playing, so the clouds open too,
    // one card after the other.
    expect(find.text('The clouds opened!'), findsOneWidget);
    expect(coins(), kRoadCoins + kCloudCoins);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect(f.members[0].planetOf(f.id).wallOpen, isTrue);
    expect(f.members[0].roadsOf(f.id).single.word, 'OPEN');
    // Nana's Farm: two free Swaps this visit. Her villager stays in her village.
    expect(find.bySemanticsLabel('Swap letters, Free x2'), findsOneWidget);

    final saved = (await VillageSaveController().load())!;
    expect(saved.boardCells[_at(0, 2)], 'E');
    expect(saved.boardCells[_at(0, 1)], isNull, reason: "Nana's letter stays hers");
    expect(saved.held.single.run.word, 'OPEN');
    expect(saved.held.single.mine, isTrue);
    expect(saved.held.single.borrowed, {_at(0, 1)});
    expect(saved.discoveredWords, isEmpty);
    expect(saved.claimedRoads, {roadId(f.uid(0), f.uid(1))});
    // Your own fog stays yours; hers is kept beside it.
    expect(FogMap.fromBase64(saved.familyCleared!).isCleared(_at(0, 5)), isTrue);
    // XP only for your own three letters.
    expect(saved.everUsed, containsAll([_at(0, 0), _at(0, 2), _at(0, 3)]));
    expect(saved.everUsed, isNot(contains(_at(0, 1))));

    // Leaving: Home sends your village to the family, settled letters only.
    await tester.tap(find.byTooltip('Leave village (it saves automatically)'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 1, seconds: 5));
    await tester.pumpAndSettle();
    late Map<String, FamilyLand> lands;
    await tester.runAsync(() async => lands = await f.members[0].getLands(f.id));
    expect(lands[f.uid(1)]!.letters, {_at(0, 0): 'O', _at(0, 2): 'E', _at(0, 3): 'N'});
    // Your villager is shared, so the family can watch them in your village.
    expect(lands[f.uid(1)]!.villagers, [(id: 'v1', name: 'Moss')]);
    // Home never pays the same road again.
    expect(find.text('Your roads meet!'), findsNothing);
  });
}
