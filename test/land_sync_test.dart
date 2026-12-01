// spec-19 commit 3: each person's piece of the family planet: packing it, the
// once-a-minute limit, the fake server, and sliding in next door.

import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/family_planet.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';

/// A saved village on harbor 0 spelling [word] just inland of it.
VillageSaveData villageSpelling(String word, {int slot = 0}) {
  final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
  final start = harborCell(0) - 8 * kPlanetBoard;
  for (var i = 0; i < word.length; i++) {
    board[start + i] = word[i];
  }
  return VillageSaveData(
    boardCells: board,
    rackCells: List<String?>.filled(10, 'E'),
    pool: List<String>.filled(20, 'E'),
    dealtLetters: word.split(''),
    lastCashedOutScore: 0,
    planetSlot: slot,
    cleared: FogMap.empty().clearAround([start], radius: 3).toBase64(),
    everUsed: {for (var i = 0; i < word.length; i++) start + i},
    tidiedLoose: true,
    bandsReached: const {0, 1},
  );
}

void main() {
  test('letters and buildings pack into a short string and back', () {
    final letters = {250: 'W', 251: 'E', 125000: 'Z'};
    expect(packLetters(letters), '250:W,251:E,125000:Z');
    expect(unpackLetters(packLetters(letters)), letters);
    expect(unpackLetters(''), isEmpty);
    expect(unpackLetters('1:a,x:B,999999999:C,3:D'), {3: 'D'}, reason: 'rubbish is skipped');
    final buildings = [
      (word: 'WELL', cells: [1, 2, 3, 4]),
      (word: 'HUT', cells: [9, 509, 1009]),
    ];
    expect(packBuildings(unpackBuildings(packBuildings(buildings))), packBuildings(buildings));
  });

  test('a land goes to the server and back, and a big village stays under 50 KB', () {
    final fog = FogMap.empty().clearAround([harborCell(0)], radius: 40).toBase64();
    final land = FamilyLand(
      uid: 'u1',
      slot: 3,
      letters: {for (var i = 0; i < 600; i++) 200000 + i: 'A'},
      fog: fog,
      buildings: [(word: 'FARM', cells: [200000, 200001, 200002, 200003])],
      villagers: [(id: 'v0', name: 'Sage')],
      farm: true,
      updated: 5,
    );
    final data = land.toData();
    final back = FamilyLand.fromData('u1', data)!;
    expect(back.sameLand(land), isTrue);
    expect(back.farm, isTrue);
    expect(back.well, isFalse);
    expect(back.updated, 5);
    expect(jsonEncode(data).length, lessThan(50 * 1024));
    expect(FamilyLand.fromData('u1', null), isNull);
    expect(FamilyLand.fromData('u1', {'slot': 1, 'fog': 'not base64!'})!.fog, isNull);
  });

  testWidgets('at most one upload a minute; a newer village waits its turn; no change, no upload', (tester) async {
    var now = DateTime.utc(2026, 11, 30, 12);
    final sent = <FamilyLand>[];
    final up = LandUploader((l) async => sent.add(l), clock: () => now);
    const a = FamilyLand(uid: 'u', slot: 0, letters: {1: 'A'});
    const b = FamilyLand(uid: 'u', slot: 0, letters: {1: 'B'});
    const c = FamilyLand(uid: 'u', slot: 0, letters: {1: 'C'});
    await up.share(a);
    expect(sent, hasLength(1));
    await up.share(a);
    expect(sent, hasLength(1), reason: 'nothing changed');
    await up.share(b);
    await up.share(c);
    expect(sent, hasLength(1), reason: 'too soon');
    expect(up.waiting!.letters[1], 'C');
    now = now.add(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 61));
    expect(sent, hasLength(2), reason: 'the newest goes when the minute is up');
    expect(sent.last.letters[1], 'C');
    expect(up.waiting, isNull);
    up.reset();
  });

  testWidgets('offline, the village waits and goes next time', (tester) async {
    var now = DateTime.utc(2026, 11, 30, 12);
    var online = false;
    final sent = <FamilyLand>[];
    final up = LandUploader((l) async {
      if (!online) throw StateError('offline');
      sent.add(l);
    }, clock: () => now);
    await up.share(const FamilyLand(uid: 'u', slot: 0, letters: {1: 'A'}));
    expect(sent, isEmpty);
    online = true;
    now = now.add(const Duration(minutes: 2));
    await up.flush();
    expect(sent, hasLength(1));
    up.reset();
  });

  test('the server keeps each land to its owner, and everyone watches them', () async {
    final f = await fakeFamily(2);
    final nana = f.members[0], ryan = f.members[1];
    final seen = <Map<String, FamilyLand>>[];
    final sub = nana.watchLands(f.id).listen(seen.add);
    await settle();
    await ryan.putLand(f.id, FamilyLand(uid: f.uid(1), slot: 1, letters: const {10: 'A'}));
    await settle();
    expect(seen.last.keys, [f.uid(1)]);
    expect(seen.last[f.uid(1)]!.letters, {10: 'A'});
    await expectLater(ryan.putLand(f.id, FamilyLand(uid: f.uid(0), slot: 0)), throwsStateError);
    await ryan.leave(f.id);
    await settle();
    expect(seen.last, isEmpty, reason: 'their village leaves with them');
    // (An async* stream's cancel only completes at its next event.)
    unawaited(sub.cancel());
  });

  test('moving in: the second member slides next door, shares it, and the first sees it', () async {
    final f = await fakeFamily(2);
    final me = f.members[1];
    final village = villageSpelling('BARN');
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, me),
      'infiniteEstateVillageSave': jsonEncode(village.toJson()),
    });
    final container = ProviderContainer(overrides: [
      familyBackendFactoryProvider.overrideWithValue((id) async => me),
    ]);
    addTearDown(container.dispose);
    final online = container.read(familyOnlineProvider.notifier);
    await online.ready;
    await settle();

    expect(await container.read(familyPlanetProvider).moveIn(), isTrue);
    final saved = (await VillageSaveController().load())!;
    expect(saved.planetSlot, 1);
    expect(saved.boardCells.whereType<String>().join(), 'BARN');
    expect(saved.landSlots, contains(1));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('infiniteEstateVillageSave_beforeSlide'), jsonEncode(village.toJson()));
    // Nothing more to do the second time.
    expect(await container.read(familyPlanetProvider).moveIn(), isFalse);

    await settle();
    final news = (await online.takeNeighbours())!;
    expect(news.moved, isTrue);
    expect(news.neighbour, 'Nana');
    expect(await online.takeNeighbours(), isNull, reason: 'once');

    await online.shareLand((uid) => FamilyLand(uid: uid, slot: 1, letters: const {10: 'A'}));
    expect((await f.members[0].getLands(f.id))[f.uid(1)]!.slot, 1);
    // A village that isn't on its own harbor is never sent.
    await online.shareLand((uid) => FamilyLand(uid: uid, slot: 4, letters: const {11: 'B'}));
    expect(f.server.landWrites, 1);
  });

  test('moving in waits while the village screen is open, and does nothing offline', () async {
    final f = await fakeFamily(2);
    final me = f.members[1];
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, me),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('BARN').toJson()),
    });
    final container = ProviderContainer(overrides: [
      familyBackendFactoryProvider.overrideWithValue((id) async => me),
    ]);
    addTearDown(container.dispose);
    await container.read(familyOnlineProvider.notifier).ready;
    await settle();
    final planet = container.read(familyPlanetProvider);
    f.server.offline = true;
    expect(await planet.moveIn(), isFalse);
    f.server.offline = false;
    planet.villageOpened();
    expect(await planet.moveIn(), isFalse);
    expect((await VillageSaveController().load())!.planetSlot, 0);
    expect(await planet.moveIn(fromVillage: true), isTrue);
    expect((await VillageSaveController().load())!.planetSlot, 1);
    planet.villageClosed();
  });
}
