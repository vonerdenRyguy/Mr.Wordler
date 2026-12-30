import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/people/people_sheet.dart';
import 'package:namer_app/people/person_look.dart';
import 'package:namer_app/people/person_moves.dart';
import 'package:namer_app/people/person_view.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/person_maker.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

// The characters players make for themselves (2026-12-26).

void main() {
  setUpAll(loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a look survives its line of text; odd ones never crash', () {
    final r = math.Random(1);
    for (var i = 0; i < 200; i++) {
      final look = PersonLook.surprise(r);
      expect(PersonLook.parse(look.code), look);
      // What the server's rules allow.
      expect(RegExp(r'^[0-9a-z,]+$').hasMatch(look.code), isTrue);
      expect(look.code.length, lessThan(120));
    }
    expect(PersonLook.parse(null), isNull);
    expect(PersonLook.parse('hello'), isNull);
    // From a newer game: parts this one doesn't have become plain ones.
    final odd = PersonLook.parse('99,beehive,-3,smile,none,cape,4,halo,1,none')!;
    expect(odd.hair, 'short');
    expect(odd.hat, 'none');
    expect(odd.clothes, 'tile');
    expect(odd.skin, kSkinShades.length - 1);
  });

  test('every choice has its pictures', () {
    for (final f in {for (final p in kPersonParts.values) p.$1}) {
      expect(File('assets/people/$f.webp').existsSync(), isTrue, reason: f);
    }
    bool has(String start) => kPersonParts.keys.any((k) => k.startsWith(start));
    for (final h in kHairStyles.keys.where((h) => h != 'bald')) {
      expect(has('hair_$h'), isTrue, reason: h);
      expect(kPersonParts.containsKey('hair_${h}_u'), isTrue, reason: '$h under a hat');
    }
    for (final f in kFaces.keys) {
      expect(kPersonParts.containsKey('face_${f}_plain'), isTrue, reason: f);
    }
    for (final b in kBeards.keys.skip(1)) {
      expect(kPersonParts.containsKey('beard_$b'), isTrue, reason: b);
    }
    for (final c in {...kClothes, ...kShopClothes}.keys) {
      for (final part in ['', '_l', '_r']) {
        expect(has('clothes_$c$part'), isTrue, reason: '$c$part');
      }
      for (final hand in ['open', 'shut']) {
        expect(has('arm_${c}_$hand'), isTrue, reason: '$c arm, hand $hand');
      }
    }
    for (final h in kHats.keys.skip(1)) {
      expect(has('hat_${h}_'), isTrue, reason: h);
    }
    for (final g in kGlasses.keys.skip(1)) {
      expect(kPersonParts.containsKey('glasses_$g'), isTrue, reason: g);
    }
  });

  test('without a character: the same one for the same name, on every phone', () {
    const a = Player(id: 'p2', name: 'Leo', colorIndex: 1), b = Player(id: 'someuid', name: 'Leo ', colorIndex: 1);
    expect(a.person, b.person);
    expect(PersonLook.of('Leo', 1).clothes, 'tile');
    // It never guesses skin or hair from a name.
    for (final n in ['Leo', 'Max', 'Nana', '']) {
      final look = PersonLook.of(n, 3);
      expect((look.skin, look.hair, look.hairColor), (2, 'short', 2));
    }
    // Nobody in particular stays a letter.
    expect(const Player(id: '?', name: '?', colorIndex: 5).isSomebody, isFalse);
    expect(const Player(id: '', name: 'Someone', colorIndex: 0).isSomebody, isFalse);
  });

  test('a look is saved with the player, and a new name keeps it', () async {
    final players = PlayersController();
    await players.ready;
    await players.update('p1', look: '3,curly,0,grin,none,hoodie,5,crown,2,round');
    await players.update('p1', name: 'Ryan');
    final again = PlayersController();
    await again.ready;
    expect(again.state.current.name, 'Ryan');
    expect(again.state.current.person.hat, 'crown');
    // Someone who never made one doesn't turn into someone else either.
    final leo = (await again.add(name: 'Leo', colorIndex: 1, level: WordLevel.explorer))!;
    await again.update(leo.id, name: 'Leonard');
    expect(again.state.byId(leo.id)!.person, leo.person);
  });

  test('the family sees how a member looks', () async {
    final server = FakeFamilyServer();
    final me = FakeFamilyBackend(server);
    await me.signInWithGoogle();
    final f = await me.createFamily(
        name: 'Us', me: const MemberInfo(name: 'Ryan', colorIndex: 0, level: WordLevel.wordsmith));
    await me.setLook(f.id, '1,bald,0,smile,none,tile,5,none,0,none');
    final seen = await me.watchFamily(f.id).firstWhere((x) => x?.members.single.look != null);
    expect(seen!.members.single.look, startsWith('1,bald'));
  });

  test('an old look still reads, a new one keeps its eyes and lashes, and ready-made people are real', () {
    final old = PersonLook.parse('3,curly,0,grin,none,hoodie,5,crown,2,round')!;
    expect((old.kind, old.eyes, old.hair), (PersonKind.boy, 0, 'curly'));
    for (final kind in PersonKind.values) {
      expect(kind.people.toSet().length, 12);
      for (final who in kind.people) {
        expect(who.kind, kind);
        expect(PersonLook.parse(who.code), who);
        // Every part has its picture.
        final names = [for (final p in partsOf(who)) p.name];
        for (final need in ['face_${who.face}_plain', if (who.hair != 'bald' && who.hat != 'scarf') 'hair_${who.hair}']) {
          expect(names, contains(need));
          expect(kPersonParts, contains(need));
        }
        expect(names.contains('face_${who.face}_lash'), kind == PersonKind.girl);
      }
    }
    for (final h in kHairStyles.keys.where((h) => h != 'bald')) {
      expect(kPersonParts, contains('hair_$h'));
    }
    for (final c in kClothes.keys) {
      expect(kPersonParts.keys.any((k) => k.startsWith('clothes_${c}_')), isTrue, reason: c);
    }
    for (final f in kFaces.keys) {
      expect(kPersonParts, contains('face_${f}_plain'));
    }
    // Short enough for the family's server.
    expect(PersonLook.surprise(math.Random(1)).code, matches(RegExp(r'^[0-9a-z,]{1,120}$')));
  });

  test('an arm that moves is not drawn hanging down too; hair is away under a scarf', () {
    const look = PersonLook(hat: 'scarf', hair: 'long');
    final names = [for (final p in partsOf(look, rightArm: false)) p.name];
    expect(names.where((n) => n.contains('_r_')), isEmpty);
    expect(names.where((n) => n.contains('_l_')), isNotEmpty);
    expect(names.where((n) => n.startsWith('hair_')), isEmpty);
  });

  test('every move starts and ends standing still, and never jumps', () {
    double gap(ArmPose? a, ArmPose? b) => math.max(((a ?? ArmPose.rest).hand - (b ?? ArmPose.rest).hand).distance,
        ((a ?? ArmPose.rest).elbow - (b ?? ArmPose.rest).elbow).distance);
    void smooth(PersonPose a, PersonPose b, String why) {
      expect(gap(a.left, b.left), lessThan(.16), reason: '$why, left arm');
      expect(gap(a.right, b.right), lessThan(.16), reason: '$why, right arm');
      expect((a.head - b.head).abs(), lessThan(.04), reason: '$why, head');
      expect((a.lean - b.lean).abs(), lessThan(.04), reason: '$why, lean');
      expect((a.hop - b.hop).abs(), lessThan(.05), reason: '$why, hop');
      expect((a.squash - b.squash).abs(), lessThan(.04), reason: '$why, squash');
    }

    for (final move in PersonMove.values) {
      for (var s = -.1; s < move.seconds + .1; s += 1 / 60) {
        smooth(poseOf(move, s), poseOf(move, s + 1 / 60), '${move.name} at ${s.toStringAsFixed(2)}');
      }
    }
    // Standing around, over the moment the clock starts again.
    for (var t = 0.0; t < 91; t += 1 / 60) {
      smooth(idlePose(t % 90), idlePose((t + 1 / 60) % 90), 'idle at ${t.toStringAsFixed(2)}');
    }
  });

  testWidgets('the maker: pick a hat, leave with Back, and it is kept', (tester) async {
    PersonLook? got;
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => got = await Navigator.of(context).push(MaterialPageRoute<PersonLook>(
                builder: (_) => const PersonMaker(player: Player(id: 'p1', name: 'Ryan', colorIndex: 0)))),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    for (final tab in ['people', 'hair', 'face', 'clothes', 'glasses', 'hat']) {
      await tester.tap(find.byKey(ValueKey('person-tab-$tab')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.bySemanticsLabel('Woolly hat'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(got!.hat, 'beanie');
  });

  Future<void> pumpHome(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: const [],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Me: tap yourself, dress up, and it is saved', (tester) async {
    await skipHomeIntro();
    await pumpHome(tester);
    await goToHomePage(tester, 'Me');
    await tester.tap(find.byKey(const ValueKey('me-look')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('person-tab-hat')));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Woolly hat'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('person-done')));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString(PlayersController.prefsKey)!) as Map<String, dynamic>;
    expect(((saved['players'] as List).first as Map)['look'], contains(',beanie,'));
  });
}
