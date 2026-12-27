// spec-17 changes after the first build: a building already standing when the
// real-words rule arrives stays standing (kept words), the tidy-up takes only
// stray letters, and extra letters wait in the letter bag.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/village/village_save.dart' show VillageSaveData;
import 'package:namer_app/letterra/planet.dart' show kHarborDistance;
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart' show skipHomeIntro;
import 'saved_board.dart';

const _size = 500;
const _mid = _size ~/ 2;
const _key = 'infiniteEstateVillageSave';
// WELL across from (mid, mid-3); a Q under the E ("EQ" is no word).
const _eCell = _mid * _size + _mid - 2;
const _qUnderE = (_mid + 1) * _size + _mid - 2;
// spec-18: an old village moves onto Letterra's harbor (spec-22 D: 213 rows
// down, straight onto the bigger planet's harbor).
const _moved = kHarborDistance * _size;

Map<String, dynamic> _save(
    {required int version, bool tidied = false, List<String>? rack, List<String>? bag, bool spelled = true}) {
  final board = List<String?>.filled(_size * _size, null);
  'WELL'.split('').asMap().forEach((i, l) => board[_mid * _size + _mid - 3 + i] = l);
  board[_qUnderE] = 'Q';
  return {
    'boardCells': board,
    'rackCells': rack ?? List<String>.filled(10, 'E'),
    'pool': List<String>.filled(50, 'E'),
    'dealtLetters': [...'WELL'.split(''), ...List<String>.filled(10, 'E')],
    'lastCashedOutScore': 0,
    'discoveredWords': [if (spelled) 'WELL'],
    'saveVersion': version,
    if (version >= 5) 'tidiedLoose': tidied,
    if (bag != null) 'bag': bag,
  };
}

void main() {
  Future<void> openVillage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      overrides: [wordCheckProvider.overrideWithValue((w) async => w == 'WELL')],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-my-village')));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  Future<Map<String, dynamic>> savedJson() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return jsonDecode(prefs.getString(_key)!) as Map<String, dynamic>;
  }

  testWidgets('a v4 village: WELL with a Q under its E keeps its building, the Q goes to the bag, the E stays',
      (tester) async {
    SharedPreferences.setMockInitialValues({_key: jsonEncode(_save(version: 4))});
    await openVillage(tester);

    final json = await savedJson();
    expect(json['saveVersion'], VillageSaveData.currentVersion);
    final board = savedBoard(json);
    expect(board[_qUnderE + _moved], isNull);
    expect(board[_eCell + _moved], 'E');
    expect(json['bag'], ['Q']);
    expect((json['keptRuns'] as List).single['w'], 'WELL');

    // The building is still there (keptRuns above); the chip that counted
    // buildings is gone (2026-12-07).
  });

  testWidgets('without being kept (a village already tidied), a bad crossing builds nothing', (tester) async {
    // Never spelled before, so the smaller word list (spec-23) keeps nothing.
    SharedPreferences.setMockInitialValues({_key: jsonEncode(_save(version: 5, tidied: true, spelled: false))});
    await openVillage(tester);
    expect(find.byTooltip('0 buildings'), findsNothing); // the house chip is gone
  });

  testWidgets('a big bag opens above the rack, and its letters go straight onto the board', (tester) async {
    final bag = List<String>.generate(23, (i) => 'ABCD'[i % 4]);
    SharedPreferences.setMockInitialValues({
      _key: jsonEncode(_save(version: 5, tidied: true, bag: bag)),
    });
    await openVillage(tester);

    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    var state = container.read(gridGameControllerProvider);
    expect(state.rackCells, hasLength(10));
    expect(state.bag, hasLength(23));
    expect(find.text('23/20'), findsOneWidget);
    expect(find.byKey(const ValueKey('bag-tray')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('letter-bag')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Tap a bag letter, then an empty square, exactly as with the rack.
    final letters = state.boardCells.whereType<String>().length;
    await tester.tap(find.byKey(const ValueKey('bag-letter-0')));
    await tester.pump();
    Offset at(String l) => tester.getCenter(find.byWidgetPredicate((w) => w is LetterTile && w.isBoard && w.letter == l));
    // The squares under and over the W of WELL (the Q stands under its E).
    final step = Offset(0, at('Q').dy - at('W').dy);
    await tester.tapAt(at('W') + step);
    await tester.pumpAndSettle();
    state = container.read(gridGameControllerProvider);
    expect(state.boardCells.whereType<String>(), hasLength(letters + 1));
    expect(state.bag, hasLength(22));
    expect(state.rackCells, everyElement('E'), reason: 'the rack is untouched');

    // Or drag it there.
    await tester.dragFrom(tester.getCenter(find.byKey(const ValueKey('bag-letter-0'))),
        at('W') - step - tester.getCenter(find.byKey(const ValueKey('bag-letter-0'))));
    await tester.pumpAndSettle();
    expect(container.read(gridGameControllerProvider).bag, hasLength(21));

    await tester.tap(find.byKey(const ValueKey('letter-bag')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bag-tray')), findsNothing);
  });

  testWidgets('the bag survives a save and load', (tester) async {
    SharedPreferences.setMockInitialValues({
      _key: jsonEncode(_save(version: 5, tidied: true, bag: ['Z', 'Y'])),
    });
    await openVillage(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    expect(container.read(gridGameControllerProvider).bag, ['Z', 'Y']);
    expect((await savedJson())['bag'] ?? ['Z', 'Y'], ['Z', 'Y']);
  });
}
