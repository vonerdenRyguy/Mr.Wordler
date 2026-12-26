// spec-27 commit 5: Duck Pond between the members of an online family, on the
// fake server (which follows the same rules as firebase/firestore.rules).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/duck_pond.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fair_test_helpers.dart';

const _nana = MemberInfo(name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith);
const _sam = MemberInfo(name: 'Sam', colorIndex: 1, level: WordLevel.sprout);

Future<void> _settle() async {
  for (int i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Future<(FakeFamilyBackend nana, FakeFamilyBackend sam, String fid)> _family(FakeFamilyServer server) async {
  final nana = FakeFamilyBackend(server);
  await nana.signInWithGoogle();
  final f = await nana.createFamily(name: 'The Rivera family', me: _nana);
  final sam = FakeFamilyBackend(server)..googleEmail = 'sam@example.com';
  await sam.signInWithGoogle();
  await sam.requestToJoin(
      family: (await sam.findFamily(f.code))!, code: f.code, me: _sam, birthYear: 1990, group: AgeGroup.adult);
  await nana.approve(f.id, (await nana.watchFamily(f.id).first)!.requests.single);
  return (nana, sam, f.id);
}

void main() {
  setUpAll(openAllFairGames);
  late FakeFamilyServer server;
  final day = pondDayNumber(DateTime.now());

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PlayerKeys.prefix = '';
    server = FakeFamilyServer();
  });

  test('the server keeps each member\'s three words, once, and nothing odd', () async {
    final (nana, sam, fid) = await _family(server);
    await nana.submitPond(fid, day, const ['STORE', 'SNAP', 'ROPE'], WordLevel.wordsmith);
    await sam.submitPond(fid, day, const ['STORE', 'NOTE', 'POST'], WordLevel.sprout);
    final seen = await nana.watchPond(fid, day).first;
    expect(seen.length, 2);
    expect(seen[sam.account!.uid]!.level, WordLevel.sprout);
    expect(seen[nana.account!.uid]!.words, ['STORE', 'SNAP', 'ROPE']);

    await nana.submitPond(fid, day, const ['AAA', 'BBB', 'CCC'], WordLevel.sprout);
    expect((await nana.watchPond(fid, day).first)[nana.account!.uid]!.words.first, 'STORE', reason: 'a second send changes nothing');

    expect(() => sam.submitPond(fid, day + 1, const ['STORE', 'SNAP'], WordLevel.sprout), throwsStateError);
    expect(() => sam.submitPond(fid, day + 1, const ['store', 'SNAP', 'ROPE'], WordLevel.sprout), throwsStateError);
    expect(await sam.watchPond(fid, day + 1).first, isEmpty);
  });

  test('ponds over a week old are cleared; newer ones stay', () async {
    final (nana, _, fid) = await _family(server);
    await nana.submitPond(fid, day - 9, const ['STORE', 'SNAP', 'ROPE'], WordLevel.wordsmith);
    await nana.submitPond(fid, day - 3, const ['STORE', 'SNAP', 'ROPE'], WordLevel.wordsmith);
    await nana.cleanUpPonds(fid, day);
    expect(await nana.watchPond(fid, day - 9).first, isEmpty);
    expect((await nana.watchPond(fid, day - 3).first).length, 1);
  });

  group('the crowd', () {
    Future<(ProviderContainer, FakeFamilyBackend, FakeFamilyBackend, String)> asSam() async {
      final (nana, sam, fid) = await _family(server);
      SharedPreferences.setMockInitialValues({
        'familyOnlineData': '{"familyId":"$fid","birthYear":1990,"group":"adult"}',
      });
      final c = ProviderContainer(overrides: [
        familyBackendFactoryProvider.overrideWithValue((id) async => sam),
      ]);
      c.read(familyOnlineProvider);
      await c.read(familyOnlineProvider.notifier).ready;
      await _settle();
      return (c, nana, sam, fid);
    }

    test("Sam sees Nana's picks as they arrive, and sends his own once", () async {
      final (c, nana, sam, fid) = await asSam();
      addTearDown(c.dispose);
      var crowd = c.read(pondCrowdProvider);
      expect(crowd.others, isEmpty);
      expect(crowd.expected, 2, reason: 'two in the family');

      await nana.submitPond(fid, day, const ['STORE', 'SNAP', 'ROPE'], WordLevel.wordsmith);
      await _settle();
      crowd = c.read(pondCrowdProvider);
      expect(crowd.others.single.words, ['STORE', 'SNAP', 'ROPE']);
      expect(crowd.others.single.level, WordLevel.wordsmith);
      expect(crowd.names[crowd.others.single.player], 'Nana');

      final online = c.read(familyOnlineProvider.notifier);
      await online.submitPond(const ['STORE', 'NOTE', 'POST'], WordLevel.sprout);
      await online.submitPond(const ['XXX', 'YYY', 'ZZZ'], WordLevel.sprout);
      await _settle();
      final all = await nana.watchPond(fid, day).first;
      expect(all[sam.account!.uid]!.words, ['STORE', 'NOTE', 'POST']);
      expect(c.read(pondCrowdProvider).others.length, 1, reason: 'your own pick is not in "others"');
    });

    test('a family of one is alone: Mr. W picks with them', () async {
      final nana = FakeFamilyBackend(server);
      await nana.signInWithGoogle();
      final f = await nana.createFamily(name: 'Just me', me: _nana);
      SharedPreferences.setMockInitialValues({
        'familyOnlineData': '{"familyId":"${f.id}","birthYear":1958,"group":"adult"}',
      });
      final c = ProviderContainer(overrides: [familyBackendFactoryProvider.overrideWithValue((id) async => nana)]);
      addTearDown(c.dispose);
      c.read(familyOnlineProvider);
      await c.read(familyOnlineProvider.notifier).ready;
      await _settle();
      expect(c.read(pondCrowdProvider).expected, 0);
    });
  });
}
