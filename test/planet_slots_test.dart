// spec-19 commit 1: neighbouring harbors, claimed on the server in a
// transaction, and who has been seen lately.

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('join order gives harbors 0, 1, 7, 2, 6, 3, 5, 4, and a 9th is refused', () async {
    final f = await fakeFamily(8);
    final got = [for (final m in f.members) await m.claimSlot(f.id)];
    expect(got, [0, 1, 7, 2, 6, 3, 5, 4]);
    // Asking again changes nothing.
    expect(await f.members[2].claimSlot(f.id), 7);

    final ninth = await asking(f, 'P8');
    final request = (await f.members.first.watchFamily(f.id).first)!.requests.single;
    await expectLater(f.members.first.approve(f.id, request), throwsA(isA<FamilyFull>()));
    expect(await ninth.watchRequest(f.id).first, RequestStatus.waiting);
    expect(slotToClaim(f.members.first.slotsOf(f.id), uid: 'new', joinOrder: const ['new']), isNull);
  });

  test('whoever opens the game first, each gets the harbor for their place in the family', () async {
    final f = await fakeFamily(3);
    expect(await f.members[2].claimSlot(f.id), 7);
    expect(await f.members[1].claimSlot(f.id), 1);
    expect(await f.members[0].claimSlot(f.id), 0);
  });

  test('two claiming at once never get the same harbor', () async {
    final f = await fakeFamily(5);
    final got = await Future.wait([for (final m in f.members) m.claimSlot(f.id)]);
    expect(got.toSet(), hasLength(5));
    expect(got.toSet(), {0, 1, 7, 2, 6});
  });

  test('leaving frees the harbor for the next one to join', () async {
    final f = await fakeFamily(3);
    for (final m in f.members) {
      await m.claimSlot(f.id);
    }
    await f.members[1].leave(f.id);
    expect(f.members.first.slotsOf(f.id).values.toSet(), {0, 7});
    final next = await joined(f, 'Zed');
    // Third in the family now, but harbor 7 is taken: the first free one.
    expect(await next.claimSlot(f.id), 1);
  });

  test('the controller takes a harbor, follows the others, and marks this player seen once a day', () async {
    final f = await fakeFamily(2);
    final me = f.members[1];
    SharedPreferences.setMockInitialValues(savedMember(f, me));
    final now = DateTime.utc(2026, 11, 30, 12);
    final c = FamilyOnlineController(backend: Future.value(me), prefix: '', clock: () => now);
    addTearDown(c.dispose);
    await settle();
    expect(await c.ensureSlot(), 1);
    await settle();
    expect(c.state.mySlot, 1);
    await f.members[0].claimSlot(f.id);
    await settle();
    expect(c.state.slots, {f.uid(0): 0, f.uid(1): 1});

    await c.markSeen(now);
    await settle();
    expect(c.state.me!.seenOn, '2026-11-30');
    expect(c.state.family!.member(f.uid(0))!.seenOn, isNull);
  });

  test('outside a family there is no harbor to take', () async {
    final c = FamilyOnlineController(backend: Future.value(FakeFamilyBackend(FakeFamilyServer())), prefix: '');
    addTearDown(c.dispose);
    expect(await c.ensureSlot(), isNull);
  });

  test('a member keeps the word level they joined with', () async {
    final f = await fakeFamily(1);
    expect((await f.members.first.watchFamily(f.id).first)!.members.single.level, WordLevel.wordsmith);
  });
}
