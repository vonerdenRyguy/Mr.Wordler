// spec-28 commit 5: Helter Skelter between the members of an online family, on
// the fake server (which follows the same rules as firebase/firestore.rules).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/helter_skelter.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

const _nana = MemberInfo(name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith);
const _sam = MemberInfo(name: 'Sam', colorIndex: 1, level: WordLevel.sprout);

SkelterData _data() => SkelterData(
      graphs: {
        3: SkelterGraph(letters: 3, everyday: ['CAT', 'COT', 'DOT', 'DOG', 'CAB'], all: ['CAT', 'COT', 'DOT', 'DOG', 'CAB', 'COG']),
        4: SkelterGraph(letters: 4, everyday: ['BARN', 'BORN', 'CORN', 'COIN'], all: ['BARN', 'BORN', 'CORN', 'COIN']),
      },
      ends: {
        3: ['CAT', 'DOG'],
        4: ['BARN', 'COIN'],
      },
    );

Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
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
  setUpAll(loadAppFonts);

  late FakeFamilyServer server;
  setUp(() {
    PlayerKeys.prefix = '';
    server = FakeFamilyServer();
  });

  test('the server keeps steps in order, once each, and refuses anything odd', () async {
    SharedPreferences.setMockInitialValues({});
    final (nana, sam, fid) = await _family(server);
    await nana.startSlide(fid, const Slide(id: 's1', top: 'CAT', bottom: 'DOG', par: 3));
    await nana.startSlide(fid, const Slide(id: 's1', top: 'BAT', bottom: 'HOP', par: 3));
    expect((await sam.watchSlides(fid).first).single.top, 'CAT', reason: 'the first one stays');

    SlideStep step(FakeFamilyBackend who, String w, {int at = 1000}) => SlideStep(word: w, by: who.account!.uid, at: at);
    expect(await sam.addSlideStep(fid, 's1', step(sam, 'COT'), 0), isTrue);
    expect(await nana.addSlideStep(fid, 's1', step(nana, 'COG'), 0), isFalse, reason: 'an old view of the slide');
    expect(await nana.addSlideStep(fid, 's1', step(nana, 'DOT'), 1), isTrue);
    final one = (await sam.watchSlides(fid).first).single;
    expect(one.words, ['CAT', 'COT', 'DOT']);
    expect(one.steps.map((s) => s.by), [sam.account!.uid, nana.account!.uid]);

    expect(() => sam.addSlideStep(fid, 's1', SlideStep(word: 'DOG', by: nana.account!.uid, at: 1), 2), throwsStateError);
    expect(() => sam.addSlideStep(fid, 's1', step(sam, 'dog'), 2), throwsStateError);
    expect(() => sam.startSlide(fid, const Slide(id: 'x1', top: 'CAT', bottom: 'DOG', par: 3)), throwsStateError);
    expect(() => sam.startSlide(fid, const Slide(id: 's2', top: 'CAT', bottom: 'DOGS', par: 3)), throwsStateError);
    expect(() => sam.startSlide(fid, Slide(id: 's2', top: 'CAT', bottom: 'DOG', par: 3, steps: [step(sam, 'COT')])), throwsStateError);

    expect(await sam.addSlideStep(fid, 's1', step(sam, 'DOG'), 2), isTrue);
    expect((await nana.watchSlides(fid).first).single.done, isTrue);
    expect(await nana.addSlideStep(fid, 's1', step(nana, 'DIG'), 3), isFalse, reason: 'finished');
  });

  test('finished slides over a week old are cleared; open and newer ones stay', () async {
    SharedPreferences.setMockInitialValues({});
    final (nana, _, fid) = await _family(server);
    final uid = nana.account!.uid;
    Slide done(String id, int at) => Slide(id: id, top: 'CAT', bottom: 'DOG', par: 3, steps: [SlideStep(word: 'DOG', by: uid, at: at)]);
    await nana.startSlide(fid, const Slide(id: 's1', top: 'CAT', bottom: 'DOG', par: 3));
    await nana.addSlideStep(fid, 's1', SlideStep(word: 'DOG', by: uid, at: 1000), 0);
    await nana.startSlide(fid, const Slide(id: 's2', top: 'HEN', bottom: 'BUG', par: 3));
    expect(done('x', 1).done, isTrue);
    await nana.cleanUpSlides(fid, 1000 + const Duration(days: 8).inMilliseconds);
    final left = await nana.watchSlides(fid).first;
    expect(left.map((s) => s.id), ['s2']);
  });

  group('the fair', () {
    Future<(ProviderContainer, FakeFamilyBackend, String)> asSam(WidgetTester tester) async {
      tugPhone(tester, const Size(411, 891));
      await tester.pumpWidget(const SizedBox());
      final (nana, sam, fid) = await tester.runAsync(() => _family(server)) as (FakeFamilyBackend, FakeFamilyBackend, String);
      await tester.runAsync(() => nana.startSlide(fid, const Slide(id: 's1', top: 'CAT', bottom: 'DOG', par: 3)));
      SharedPreferences.setMockInitialValues({
        'familyOnlineData': '{"familyId":"$fid","birthYear":1990,"group":"adult"}',
        'wordLevel': 'sprout',
      });
      await tester.pumpWidget(ProviderScope(
        overrides: [
          familyBackendFactoryProvider.overrideWithValue((id) async => sam),
          skelterDataProvider.overrideWith((ref) async => _data()),
          definitionServiceProvider.overrideWithValue(DefinitionService(localMeanings: () async => const {'cot': 'A narrow bed.'})),
        ],
        child: const MaterialApp(home: FairScreen()),
      ));
      await tester.pumpAndSettle();
      final c = ProviderScope.containerOf(tester.element(find.byType(FairScreen)));
      await tester.runAsync(() async {
        await c.read(familyOnlineProvider.notifier).ready;
        await _settle();
      });
      await tester.pumpAndSettle();
      return (c, nana, fid);
    }

    Future<void> change(WidgetTester tester, int tile, String letter) async {
      await tester.tap(find.byKey(ValueKey('skelter-tile-$tile')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('skelter-key-$letter')));
      await tester.pump();
    }

    Future<void> open(WidgetTester tester) async {
      await openTent(tester, 'skelter', 'skelter-open');
      await tester.ensureVisible(find.byKey(const ValueKey('skelter-open')));
      await tester.tap(find.byKey(const ValueKey('skelter-open')));
      await tester.pumpAndSettle();
    }

    testWidgets("Sam steps, Nana steps, Sam finishes and collects 10 once; the slide is the family's", (tester) async {
      final (c, nana, fid) = await asSam(tester);
      expect(c.read(skelterTableProvider).mode, SkelterMode.online);
      await lookAt(tester, 'skelter');
      expect(find.text('CAT to DOG, 3 steps to go. Your turn!'), findsOneWidget);
      expect(c.read(slideWaitingProvider), 1);
      final nanaUid = nana.account!.uid;

      await open(tester);
      await change(tester, 1, 'O');
      await tester.tap(find.byKey(const ValueKey('skelter-slide')));
      await tester.pumpAndSettle();
      expect(find.text('Your step is on the slide. Nana can go next.'), findsOneWidget);
      expect(find.byKey(const ValueKey('skelter-back-fair')), findsOneWidget);
      expect((await tester.runAsync(() => nana.watchSlides(fid).first))!.single.words, ['CAT', 'COT']);
      expect(c.read(slideWaitingProvider), 0);

      await tester.tap(find.byKey(const ValueKey('skelter-back-fair')));
      await tester.pumpAndSettle();
      await lookAt(tester, 'skelter');
      expect(find.text("Sam added COT. Wait for someone else's step."), findsOneWidget);

      // Nana steps from her phone.
      await tester.runAsync(() async {
        await nana.addSlideStep(fid, 's1', SlideStep(word: 'DOT', by: nanaUid, at: DateTime.now().millisecondsSinceEpoch), 1);
        await _settle();
      });
      await tester.pumpAndSettle();
      await lookAt(tester, 'skelter');
      expect(find.text('DOT to DOG, 1 step to go. Your turn!'), findsOneWidget);
      expect(c.read(slideWaitingProvider), 1);

      await c.read(portfolioProvider.notifier).ready;
      final before = c.read(portfolioProvider).currency;
      await open(tester);
      await change(tester, 2, 'G');
      await tester.tap(find.byKey(const ValueKey('skelter-slide')));
      await tester.pumpAndSettle();
      expect(find.text('Down together, on par!'), findsOneWidget);
      expect(find.text('Nana'), findsOneWidget);
      expect(find.text('+10 coins'), findsOneWidget);
      expect(c.read(portfolioProvider).currency, before + 10);
      expect(c.read(fairProvider).claimed, contains('slide:s1'));
      expect((await tester.runAsync(() => nana.watchSlides(fid).first))!.single.done, isTrue);

      // The same page again pays nothing; Next slide starts s2 for the family.
      await tester.tap(find.byKey(const ValueKey('skelter-back')));
      await tester.pumpAndSettle();
      await open(tester);
      expect(find.text('+10 coins'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('skelter-next')));
      await tester.pumpAndSettle();
      final all = (await tester.runAsync(() => nana.watchSlides(fid).first))!;
      expect(all, hasLength(2));
      expect(all.first.id, 's1');
      expect(int.parse(all.last.id.substring(1)), greaterThan(1), reason: 'a new number, never one paid before');
      expect(all.last.steps, isEmpty);
      expect(all.last.letters, 3, reason: 'Sam is a Sprout: 3 letters');
      expect(c.read(skelterTableProvider).slide!.id, all.last.id);
      expect(tester.takeException(), isNull);
    });

    testWidgets('someone else finishes the slide while you watch: the end shows, no coins for you', (tester) async {
      final (c, nana, fid) = await asSam(tester);
      final uid = nana.account!.uid;
      await open(tester);
      expect(find.byKey(const ValueKey('skelter-tile-0')), findsOneWidget);
      await tester.runAsync(() async {
        await nana.addSlideStep(fid, 's1', SlideStep(word: 'COT', by: uid, at: 1), 0);
        await nana.addSlideStep(fid, 's1', SlideStep(word: 'DOT', by: uid, at: 2), 1);
        await nana.addSlideStep(fid, 's1', SlideStep(word: 'DOG', by: uid, at: 3), 2);
        await _settle();
      });
      await tester.pumpAndSettle();
      expect(find.text('Down together, on par!'), findsOneWidget);
      expect(find.text('+10 coins'), findsNothing, reason: 'Sam added no step');
      expect(c.read(fairProvider).slidesSeen, contains('s1'));
      expect(c.read(fairProvider).claimed, isEmpty);
    });
  });
}
