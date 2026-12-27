import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_challenge_controller.dart';
import 'package:namer_app/online/bridges_online.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a village the game cannot read is set aside, and the first copy stays', () async {
    SharedPreferences.setMockInitialValues({'infiniteEstateVillageSave': '{"broken'});
    final prefs = await SharedPreferences.getInstance();
    final saves = VillageSaveController(prefix: '');
    expect(await saves.load(), isNull);
    expect(prefs.getString('infiniteEstateVillageSave_unreadable'), '{"broken');
    await prefs.setString('infiniteEstateVillageSave', 'worse');
    expect(await saves.load(), isNull);
    expect(prefs.getString('infiniteEstateVillageSave_unreadable'), '{"broken');
  });

  test('coins, stats and the rest are set aside too when they cannot be read', () async {
    SharedPreferences.setMockInitialValues({'dailyChallengeData': '{"streak": "lots"}', 'playersData': '{"players": []}'});
    final prefs = await SharedPreferences.getInstance();
    final daily = DailyChallengeController(), players = PlayersController();
    await Future.wait([daily.ready, players.ready]);
    expect(prefs.getString('dailyChallengeData_unreadable'), '{"streak": "lots"}');
    expect(prefs.getString('playersData_unreadable'), '{"players": []}');
    expect(daily.debugState.streak, 0);
    expect(players.debugState.players, hasLength(1));
  });

  test('a village saved the old way, every square written out, opens the same and is saved small', () async {
    final board = List<String?>.filled(250000, null);
    board[0] = 'A';
    board[124750] = 'Q';
    board[249999] = 'Z';
    final village = VillageSaveData(boardCells: board, rackCells: const ['B', null], pool: const [], dealtLetters: const [], lastCashedOutScore: 0);
    final now = village.toJson();
    final old = {...now, 'boardCells': board}
      ..remove('letters')
      ..remove('boardSize');
    expect(VillageSaveData.fromJson(jsonDecode(jsonEncode(old)) as Map<String, dynamic>).boardCells, board);
    final small = jsonEncode(now);
    expect(VillageSaveData.fromJson(jsonDecode(small) as Map<String, dynamic>).boardCells, board);
    expect(small.length, lessThan(3000));
    expect(jsonEncode(old).length, greaterThan(1000000));
  });

  test('a new game never gets the number of one tidied away', () {
    final monday = DateTime.utc(2026, 12, 21), later = DateTime.utc(2026, 12, 30);
    final first = nextGameNumber(const [], monday);
    // Ten a day for a week, then all of them tidied away.
    var last = first;
    for (var day = 0; day < 7; day++) {
      for (var i = 0; i < 9; i++) {
        last = nextGameNumber([last], monday.add(Duration(days: day)));
      }
    }
    expect(nextGameNumber(const [], later), greaterThan(last));
    expect(nextGameNumber(const [3], monday), first, reason: 'above any old, small number');
    expect(nextGameNumber(const [], DateTime.utc(2026, 11)), 1);
    expect('s${nextGameNumber(const [], DateTime.utc(2050))}', matches(r'^s[0-9]{1,5}$'), reason: 'the rules allow five digits');
  });
}
