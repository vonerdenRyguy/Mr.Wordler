// Villagers in the village screen (spec-16): a word on their square brings
// them home and you name them; a spelled wish pays once.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/villager_album.dart';
import 'package:namer_app/screens/villagers_screens.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart' show skipHomeIntro;

const _size = 500;

IslandMap get _map => IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);

/// Puts [word] across on [cell]'s row, starting [before] squares left of it.
void _across(List<String?> board, int cell, String word, {int before = 1}) {
  final start = cell - before;
  word.split('').asMap().forEach((i, l) => board[start + i] = l);
}

Map<String, dynamic> _save(List<String?> board, {int version = 7, List<dynamic>? villagers}) => {
      'boardCells': board,
      'rackCells': List<String>.filled(10, 'E'),
      'pool': List<String>.filled(50, 'E'),
      'dealtLetters': List<String>.filled(30, 'E'),
      'lastCashedOutScore': 0,
      'discoveredWords': <String>[],
      'saveVersion': version,
      if (version >= 3) 'cleared': '',
      if (version >= 6) 'planet': {'slot': 0},
      if (villagers != null) 'villagers': villagers,
      // These old villages stand at the middle of the board, up in the clouds:
      // they have had that moment (spec-19).
      'wallSeen': true,
    };

void main() {
  Future<ProviderContainer> openVillage(WidgetTester tester, Map<String, dynamic> save, Set<String> validWords) async {
    SharedPreferences.setMockInitialValues({'infiniteEstateVillageSave': jsonEncode(save)});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordCheckProvider.overrideWithValue((w) async => validWords.contains(w.toUpperCase())),
        wordsOfTheDayProvider.overrideWith((ref) async => const []),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byKey(const ValueKey('home-build'))));
    await tester.tap(find.byKey(const ValueKey('home-build')));
    await tester.pumpAndSettle(
        const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    return container;
  }

  testWidgets('a word on the villager\'s square brings them home; any typed name is kept', (tester) async {
    final tile = _map.villagers.first;
    final board = List<String?>.filled(_size * _size, null);
    _across(board, tile.cell, 'SIPS');
    final container = await openVillage(tester, _save(board), {'SIPS'});

    expect(find.text('Someone moved in!'), findsOneWidget);
    // (v0 on harbor 0 is a girl.)
    expect(find.text('Your word SIPS set her free!'), findsOneWidget);
    await tester.tap(find.text('Meet her'));
    await tester.pumpAndSettle();

    // The naming sheet: a ready name, 3 other picks, and a box for any name.
    expect(find.text("It's a girl! What's her name?"), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Captain Zed');
    await tester.pump();
    expect(find.text('Welcome home, Captain Zed!'), findsOneWidget);
    await tester.tap(find.text('Welcome home, Captain Zed!'));
    await tester.pumpAndSettle();

    expect(find.textContaining('name?'), findsNothing);
    // The save holds the villager with a first wish.
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('infiniteEstateVillageSave')!) as Map<String, dynamic>;
    expect(saved['saveVersion'], VillageSaveData.currentVersion);
    final v = (saved['villagers'] as List).first as Map<String, dynamic>;
    expect(v['id'], tile.id);
    expect(v['name'], 'Captain Zed');
    expect(v['cell'], tile.cell);
    expect(v['movedInWord'], 'SIPS');
    expect(v['wish'], isNotNull);
    expect(v['girl'], isTrue);
    expect(tester.takeException(), isNull);
    expect(container.read(portfolioProvider).currency, 0);

    // In Words view they stand beside the word; tap for the card.
    final standing = find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('Captain Zed, villager'));
    expect(standing, findsOneWidget);
    await tester.tap(standing);
    await tester.pumpAndSettle();
    // One thing she says, and one button for it.
    expect(find.textContaining('Can you spell '), findsOneWidget);
    // The pencil: another name, or a boy after all.
    await tester.tap(find.byKey(const ValueKey('villager-rename')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('villager-boy')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final village = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody')) as VillagerHost;
    expect(village.villagerBook.value.byId(tile.id)!.girl, isFalse);
    expect(village.villagerBook.value.byId(tile.id)!.name, 'Captain Zed');
    await tester.tap(find.text("OK, I'll try!"));
    await tester.pumpAndSettle();
    expect(find.textContaining('Can you spell '), findsNothing);
    Navigator.of(tester.element(find.byKey(const ValueKey('words-planet')))).push(MaterialPageRoute<void>(
        builder: (_) => VillagerAlbumPage(host: village)));
    await tester.pumpAndSettle();

    // The shelves (spec-35): everyone met, and a shape with a hint for every
    // one still hiding.
    expect(find.text('Your villagers'), findsOneWidget);
    expect(find.text('Captain Zed'), findsWidgets);
    expect(find.textContaining('1 of 20 found'), findsOneWidget);
    expect(find.text('I have a wish!'), findsOneWidget);
    expect(find.byKey(ValueKey('album-${_map.villagers.first.id}')), findsOneWidget);
    expect(find.text('Not met yet'), findsWidgets);
  });

  testWidgets('a 2-letter word on their square does not bring them home yet', (tester) async {
    final tile = _map.villagers.first;
    final board = List<String?>.filled(_size * _size, null);
    _across(board, tile.cell, 'SI');
    await openVillage(tester, _save(board), {'SI'});
    expect(find.text('Someone moved in!'), findsNothing);
  });

  testWidgets('a wish already answered by a word on the board comes true once: heart, coins, XP', (tester) async {
    final tile = _map.villagers.first;
    final board = List<String?>.filled(_size * _size, null);
    // The villager's square holds a letter of SIPS so they're already home;
    // MOONS elsewhere on the board answers their wish for a 5-letter word.
    _across(board, tile.cell, 'SIPS');
    _across(board, _size * 249 + 245, 'MOONS');
    final villager = {
      'id': tile.id,
      'name': 'Pip',
      'cell': tile.cell,
      'hearts': 0,
      'wish': {'k': 'length', 'n': 5, 'f': true},
      'granted': 0,
      'movedInWord': 'SIPS',
      'presentClaimed': false,
    };
    final container = await openVillage(tester, _save(board, villagers: [villager]), {'SIPS', 'MOONS'});

    expect(find.text('Wish came true!'), findsOneWidget);
    expect(find.textContaining('Pip wished for a 5-letter word, and MOONS did it.'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, 5);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect(find.text('Wish came true!'), findsNothing);
    expect(container.read(portfolioProvider).totalXp, greaterThanOrEqualTo(10));

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('infiniteEstateVillageSave')!) as Map<String, dynamic>;
    final v = (saved['villagers'] as List).single as Map<String, dynamic>;
    expect(v['hearts'], 1);
    expect(v['granted'], 1);
    expect(v.containsKey('wish'), isFalse);
    expect(v['nextWishOn'], isNotNull);

    // Nothing more to ask for today: they just say hello.
    final village = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody'));
    (village as VillagerHost).openVillagerCard(tile.id);
    await tester.pumpAndSettle();
    expect(find.textContaining('Can you'), findsNothing);
    expect(find.text('Bye, Pip!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Map<String, Object> friend(int n, String name, {int hearts = 3, int part = 0}) => {
        'id': _map.villagers[n].id,
        'name': name,
        'cell': _map.villagers[n].cell,
        'hearts': hearts,
        'part': part,
        'granted': 0,
        'movedInWord': 'SIPS',
        'presentClaimed': false,
        'nextWishOn': '2999-01-01',
      };

  Future<List<dynamic>> savedPeople() async =>
      (jsonDecode((await SharedPreferences.getInstance()).getString('infiniteEstateVillageSave')!)
          as Map<String, dynamic>)['villagers'] as List;

  testWidgets('the second villager you find packs a bag and comes the next day', (tester) async {
    final tile = _map.villagers[1];
    final board = List<String?>.filled(_size * _size, null);
    _across(board, _map.villagers.first.cell, 'SIPS');
    _across(board, tile.cell, 'MOONS');
    await openVillage(tester, _save(board, villagers: [friend(0, 'Pip', hearts: 0)]), {'SIPS', 'MOONS'});
    expect(find.text('You found someone!'), findsOneWidget);
    await tester.tap(find.text('See you tomorrow!'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Meet h'), findsNothing);
    final village = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody'));
    expect((village as VillagerHost).villagerBook.value.isPacking(tile.id), isTrue);

    // Found yesterday: here today.
    final people = await savedPeople();
    ((people.last as Map)['notes'] as Map)['packing'][0]['on'] = '2020-01-01';
    await tester.pumpWidget(const SizedBox());
    await openVillage(tester, _save(board, villagers: [for (final p in people) (p as Map).cast<String, Object>()]),
        {'SIPS', 'MOONS'});
    expect(find.text('Someone moved in!'), findsOneWidget);
    expect(find.text('Your word MOONS set him free!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wish coming true is a date for the two in the story, shown with their hearts', (tester) async {
    final board = List<String?>.filled(_size * _size, null);
    _across(board, _map.villagers.first.cell, 'SIPS');
    _across(board, _size * 249 + 245, 'MOONS');
    final pip = friend(0, 'Pip', part: 1)
      ..remove('nextWishOn')
      ..['wish'] = {'k': 'length', 'n': 5, 'f': true};
    await openVillage(
        tester,
        _save(board, villagers: [
          pip,
          friend(1, 'Moss'),
          {
            'notes': {
              'story': {'a': pip['id'], 'b': _map.villagers[1].id, 'kid': false, 'need': 5, 'steps': 2, 'told': 2, 'on': '2020-01-01'}
            }
          },
        ]),
        {'SIPS', 'MOONS'});
    expect(find.textContaining('Help them on 2 more days'), findsOneWidget);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    // Their date, and you choose where.
    expect(find.byKey(const ValueKey('news-gift-umbrella')), findsNothing);
    expect(find.byKey(const ValueKey('news-gift-stars')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('news-gift-stars')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('news-next')));
    await tester.pumpAndSettle();
    expect(find.text('That was lovely! 2 more dates, and we move in!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('news-next')));
    await tester.pumpAndSettle();

    final host = tester.state(find.byWidgetPredicate((w) => '${w.runtimeType}' == '_InfiniteEstateBody')) as VillagerHost;
    host.openVillagerCard(pip['id'] as String);
    await tester.pumpAndSettle();
    expect(find.text('I like Moss. Shh!'), findsOneWidget);
    // In love: a boy and a girl, and it stays that way.
    final two = [for (final v in host.villagerBook.value.villagers) v.girl];
    expect(two.toSet(), {true, false});
    expect(host.villagerBook.value.canTurn(pip['id'] as String), isFalse);
    expect(tester.takeException(), isNull);
  });
}
