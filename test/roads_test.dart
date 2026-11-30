// spec-19 commit 5: roads between family villages: finding them, the one road
// on the server, the coins paid once each, and the bonuses along it.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/family_planet.dart';
import 'package:namer_app/online/family_villages.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_rewards.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;

const _w = 20;
int _c(int r, int c) => r * _w + c;

List<String?> _board(Map<int, String> letters) {
  final out = List<String?>.filled(_w * _w, null);
  letters.forEach((i, l) => out[i] = l);
  return out;
}

void main() {
  test('a word through a family letter, or one side by side with it, reaches them', () {
    final mine = _board({_c(2, 3): 'O', _c(2, 5): 'E', _c(2, 6): 'N'});
    final open = WordRun('OPEN', [_c(2, 3), _c(2, 4), _c(2, 5), _c(2, 6)], true);
    expect(roadsMadeBy([open], mine, {_c(2, 4): 'nana'}, width: _w), {'nana': 'OPEN'});
    // Side by side: my CAT with their letter right under the A.
    final cat = WordRun('CAT', [_c(5, 2), _c(5, 3), _c(5, 4)], true);
    final board = _board({_c(5, 2): 'C', _c(5, 3): 'A', _c(5, 4): 'T'});
    expect(roadsMadeBy([cat], board, {_c(6, 3): 'sam'}, width: _w), {'sam': 'CAT'});
    // Not corner to corner, and not across the board's edge.
    expect(roadsMadeBy([cat], board, {_c(6, 5): 'sam'}, width: _w), isEmpty);
    final edge = WordRun('AT', [_c(7, 0), _c(7, 1)], true);
    expect(roadsMadeBy([edge], _board({_c(7, 0): 'A', _c(7, 1): 'T'}), {_c(6, _w - 1): 'sam'}, width: _w), isEmpty);
  });

  test('bonuses come along your own roads, and only those', () {
    final roads = [Road.made(by: 'me', other: 'nana', word: 'OPEN'), Road.made(by: 'sam', other: 'nana', word: 'AT')];
    const lands = {
      'nana': FamilyLand(uid: 'nana', slot: 0, farm: true),
      'sam': FamilyLand(uid: 'sam', slot: 1, well: true),
    };
    expect(sharedBonuses('me', roads, lands), (farm: true, well: false), reason: "Sam isn't my neighbour");
    expect(sharedBonuses('nana', roads, lands), (farm: false, well: true));
    expect(sharedBonuses('other', roads, lands), (farm: false, well: false));
    // Two Farms are still one extra Swap.
    expect(freeSwapsPerVisit(hasFarm: true), 2);
    final road = Road.made(by: 'b', other: 'a', word: 'X');
    expect((road.id, road.a, road.b, road.by, road.partnerOf('b')), ('a_b', 'a', 'b', 'b', 'a'));
    expect(Road.fromData(road.toData())!.id, 'a_b');
  });

  test('one road per pair on the server, made by one of its ends', () async {
    final f = await fakeFamily(3);
    final nana = f.members[0], ryan = f.members[1], sam = f.members[2];
    await ryan.createRoad(f.id, Road.made(by: f.uid(1), other: f.uid(0), word: 'OPEN'));
    await nana.createRoad(f.id, Road.made(by: f.uid(0), other: f.uid(1), word: 'PEAR'));
    expect(nana.roadsOf(f.id).single.word, 'OPEN', reason: 'the first one stays');
    await expectLater(sam.createRoad(f.id, Road.made(by: f.uid(0), other: f.uid(1), word: 'X')), throwsStateError);
    await expectLater(sam.createRoad(f.id, Road.made(by: f.uid(2), other: 'stranger', word: 'X')), throwsStateError);
    expect(nana.roadsOf(f.id), hasLength(1));
  });

  test('the controller joins once, even asked twice, and each person is paid once', () async {
    final f = await fakeFamily(2);
    final me = f.members[1];
    await f.members[0].claimSlot(f.id);
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, me, neighboursSeen: true),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('BARN').toJson()),
    });
    final container = ProviderContainer(overrides: [familyBackendFactoryProvider.overrideWithValue((id) async => me)]);
    addTearDown(container.dispose);
    final online = container.read(familyOnlineProvider.notifier);
    await online.ready;
    await settle();
    final planet = container.read(familyPlanetProvider);
    await planet.moveIn();
    await Future.wait([
      online.makeRoads({f.uid(0): 'OPEN'}),
      online.makeRoads({f.uid(0): 'OPEN'}),
    ]);
    await online.makeRoads({f.uid(0): 'PEAR', 'stranger': 'X'});
    await settle();
    expect(me.roadsOf(f.id).single.word, 'OPEN');
    expect(container.read(familyOnlineProvider).myRoads, hasLength(1));

    // The village screen open: it pays them itself.
    planet.villageOpened();
    expect(await planet.claimRoads(), isEmpty);
    planet.villageClosed();
    final first = await planet.claimRoads();
    expect(first.single.id, roadId(f.uid(0), f.uid(1)));
    expect(await planet.claimRoads(), isEmpty, reason: 'once');
    expect((await VillageSaveController().load())!.claimedRoads, {first.single.id});
  });

  test('roads are drawn between the two harbors', () async {
    final f = await fakeFamily(2);
    final state = FamilyOnlineState(
      stage: OnlineStage.member,
      roads: [Road.made(by: f.uid(0), other: f.uid(1), word: 'AT')],
      lands: {f.uid(0): FamilyLand(uid: f.uid(0), slot: 0), f.uid(1): FamilyLand(uid: f.uid(1), slot: 1)},
    );
    expect(roadSlotsOf(state), hasLength(1));
    expect({roadSlotsOf(state).single.$1, roadSlotsOf(state).single.$2}, {0, 1});
  });
}
