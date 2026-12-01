// spec-19 commit 8: the week's family goal (the vote, progress from several
// phones, the coins once) and the old Town Square being retired.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';

// Monday 2026-11-30 and the Tuesday after.
final _monday = DateTime.utc(2026, 11, 30, 12);
final _tuesday = DateTime.utc(2026, 12, 1, 9);
const _three = ['a', 'b', 'c'];
const _week = '2026-11-30';

void main() {
  group('the rules', () {
    test('a week is keyed by its Monday, and goals grow with the family', () {
      expect(weekKeyFor(_monday), _week);
      expect(weekKeyFor(DateTime.utc(2026, 12, 6, 23)), _week);
      expect(weekKeyFor(DateTime.utc(2026, 12, 7)), '2026-12-07');
      expect(goalTarget(GoalKind.fog, 3), 300);
      expect(goalTarget(GoalKind.buildings, 3), 4);
      expect(goalTarget(GoalKind.words, 3), 21);
      expect(goalTitle(GoalKind.fog, 300), 'Clear 300 squares of fog');
    });

    test('the vote closes when everyone has voted; a tie goes to the first pick', () {
      var w = pickGoal(const FamilyWeek(week: _week), 'a', GoalKind.words, memberUids: _three, now: _monday);
      expect(w.voting, isTrue);
      w = pickGoal(w, 'b', GoalKind.buildings, memberUids: _three, now: _monday.add(const Duration(minutes: 1)));
      expect(w.voting, isTrue);
      w = pickGoal(w, 'c', GoalKind.fog, memberUids: _three, now: _monday.add(const Duration(minutes: 2)));
      expect(w.goal, GoalKind.words, reason: 'one vote each: the first picked');
      expect(w.target, 21);
      // Closed: no more changes.
      expect(identical(pickGoal(w, 'a', GoalKind.fog, memberUids: _three, now: _monday), w), isTrue);
    });

    test('on Tuesday it closes with the votes there are', () {
      var w = pickGoal(const FamilyWeek(week: _week), 'a', GoalKind.buildings, memberUids: _three, now: _monday);
      expect(identical(settleWeek(w, memberUids: _three, now: _monday), w), isTrue);
      w = settleWeek(w, memberUids: _three, now: _tuesday);
      expect(w.goal, GoalKind.buildings);
    });

    test('a week nobody has voted in stays open; the first vote after Monday decides it', () {
      const empty = FamilyWeek(week: _week);
      expect(identical(settleWeek(empty, memberUids: _three, now: _tuesday), empty), isTrue);
      final w = pickGoal(empty, 'b', GoalKind.words, memberUids: _three, now: _tuesday);
      expect(w.goal, GoalKind.words);
    });

    test('progress counts from Monday, whichever goal wins, and finishes it once', () {
      var w = addProgress(const FamilyWeek(week: _week), 'a', {GoalKind.fog: 120, GoalKind.words: 4},
          memberUids: _three, now: _monday);
      w = pickGoal(w, 'a', GoalKind.fog, memberUids: ['a'], now: _monday);
      expect(w.target, 100);
      expect(w.total, 120);
      expect(w.done, isTrue);
      final back = FamilyWeek.fromData(_week, w.toData());
      expect(back.toData(), w.toData());
      expect(back.progressOf('a', GoalKind.words), 4);
    });

    test('an unfinished Town Square building is finished once, for free', () {
      const square = TownSquare(building: 'fountain', bricks: 7, goal: 30, built: [BuiltThing('garden', '2026-11-01')]);
      final done = retireSquare(square, _monday);
      expect(done.retired, isTrue);
      expect(done.building, isNull);
      expect(done.built.map((b) => b.id), ['garden', 'fountain']);
      expect(done.progress, 0);
      expect(identical(retireSquare(done, _tuesday), done), isTrue);
      expect(TownSquare.fromData(done.toData()).retired, isTrue);
    });
  });

  test('three phones add up on the server, and each person gets 20 coins once', () async {
    final f = await fakeFamily(3);
    final week = weekKeyFor(_monday);
    var now = _monday;
    // Each phone's own saved state (one set of preferences, three prefixes).
    SharedPreferences.setMockInitialValues({
      for (var i = 0; i < 3; i++)
        'p$i${FamilyOnlineController.prefsKey}': savedMember(f, f.members[i]).values.single,
      'late${FamilyOnlineController.prefsKey}': savedMember(f, f.members[2]).values.single,
    });
    final all = <FamilyOnlineController>[];
    for (var i = 0; i < 3; i++) {
      final c = FamilyOnlineController(backend: Future.value(f.members[i]), prefix: 'p$i', clock: () => now);
      addTearDown(c.dispose);
      all.add(c);
    }
    await settle();
    for (final c in all) {
      expect(await c.voteGoal(GoalKind.words), isTrue);
      await settle();
    }
    expect(f.members[0].weekOf(f.id, week).goal, GoalKind.words);
    expect(f.members[0].weekOf(f.id, week).target, 21);

    await Future.wait([for (final c in all) c.addGoalProgress(words: 7, fog: 3)]);
    await settle();
    final saved = f.members[0].weekOf(f.id, week);
    expect(saved.total, 21);
    expect(saved.done, isTrue);

    for (final c in all) {
      expect(await c.claimGoalCoins(), kGoalCoins);
      expect(await c.claimGoalCoins(), 0, reason: 'once');
    }
    // Someone who first looks the week after still gets last week's.
    now = _monday.add(const Duration(days: 7));
    final late = FamilyOnlineController(backend: Future.value(f.members[2]), prefix: 'late', clock: () => now);
    addTearDown(late.dispose);
    await settle();
    expect(await late.claimGoalCoins(), kGoalCoins);
  });

  test("progress made offline waits and is sent once; the server keeps to your own", () async {
    final f = await fakeFamily(2);
    final week = weekKeyFor(_monday);
    SharedPreferences.setMockInitialValues(savedMember(f, f.members[0]));
    final c = FamilyOnlineController(backend: Future.value(f.members[0]), prefix: '', clock: () => _monday);
    addTearDown(c.dispose);
    await settle();
    f.server.offline = true;
    await c.addGoalProgress(buildings: 1);
    await c.addGoalProgress(buildings: 1);
    f.server.offline = false;
    await c.addGoalProgress(words: 2);
    await settle();
    final w = f.members[0].weekOf(f.id, week);
    expect(w.progressOf(f.uid(0), GoalKind.buildings), 2);
    expect(w.progressOf(f.uid(0), GoalKind.words), 2);
    await expectLater(
        f.members[1].changeWeek(f.id, week,
            (w) => addProgress(w, f.uid(0), {GoalKind.fog: 5}, memberUids: const [], now: _monday)),
        throwsStateError);
  });

  test('the update retires the square, finishes its building, and pays each person once', () async {
    final f = await fakeFamily(2);
    final me = f.members[0];
    me.setSquare(f.id, const TownSquare(building: 'bandstand', bricks: 4, goal: 30));
    SharedPreferences.setMockInitialValues(savedMember(f, me));
    final container = ProviderContainer(overrides: [familyBackendFactoryProvider.overrideWithValue((id) async => me)]);
    addTearDown(container.dispose);
    final c = container.read(familyOnlineProvider.notifier);
    await c.ready;
    await settle();
    expect(me.squareOf(f.id).retired, isTrue);
    expect(me.squareOf(f.id).built.map((b) => b.id), ['bandstand']);
    expect((await c.takeFinishedBuildings()).map((b) => b.id), ['bandstand']);
    expect(await c.takeFinishedBuildings(), isEmpty);
    // No more bricks, ever.
    await expectLater(me.changeSquare(f.id, (s) => const TownSquare(bricks: 5)), throwsStateError);
  });
}
