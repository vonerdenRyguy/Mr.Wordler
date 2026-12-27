// The village on a turned harbor (2 to 6: a family's 4th person on) must read
// the same after every visit. It used to forget it had been turned, so each
// visit turned it again until its letters fell off (found 2026-12-24).

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/screens/infinite_estate_screen.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'saved_board.dart';

const _key = 'infiniteEstateVillageSave';
const _n = kPlanetBoard;

void main() {
  for (var slot = 0; slot < kHarborSlots; slot++) {
    testWidgets('harbor $slot: three visits change nothing', (tester) async {
      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // CAT, a little inland, laid the way it reads on this harbor.
      final h = harborCell(slot);
      final r = 250 + ((h ~/ _n - 250) * 0.9).round(), c = 250 + ((h % _n - 250) * 0.9).round();
      final turn = harborTurn(slot);
      final board = List<String?>.filled(_n * _n, null);
      final cells = <int>[];
      for (var k = 0; k < 3; k++) {
        final (dr, dc) = switch (turn) { 0 => (0, k), 1 => (-k, 0), 2 => (0, -k), _ => (k, 0) };
        cells.add((r + dr) * _n + c + dc);
        board[cells.last] = 'CAT'[k];
      }
      final save = VillageSaveData(
        boardCells: board,
        rackCells: List.filled(10, 'E'),
        pool: List.filled(200, 'A'),
        dealtLetters: const [],
        lastCashedOutScore: 0,
        planetSlot: slot,
        turn: turn,
        tidiedLoose: true,
        joinRule: true,
        everUsed: cells.toSet(),
        everWords: const {'CAT'},
        cleared: FogMap.empty().clearAround(cells, radius: 6).toBase64(),
      );
      SharedPreferences.setMockInitialValues({_key: jsonEncode(save.toJson())});
      final prefs = await SharedPreferences.getInstance();

      for (var visit = 1; visit <= 3; visit++) {
        await tester.pumpWidget(ProviderScope(
          key: ValueKey(visit),
          overrides: [wordCheckProvider.overrideWithValue((w) async => w.toUpperCase() == 'CAT')],
          child: const MaterialApp(home: InfiniteEstateScreen()),
        ));
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
        await tester.tap(find.bySemanticsLabel(RegExp('^Swap letters')));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        final now = savedBoard(jsonDecode(prefs.getString(_key)!) as Map<String, dynamic>);
        expect({for (var i = 0; i < now.length; i++) if (now[i] != null) i: now[i]}, {for (var k = 0; k < 3; k++) cells[k]: 'CAT'[k]},
            reason: 'visit $visit');
      }
      tester.takeException();
    });
  }
}
