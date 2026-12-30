// News of the family's games (2026-12-25): a banner while you play, a phone
// note while the app is put away, each told once.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/helter_skelter.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/reminders/game_notes.dart';
import 'package:namer_app/reminders/reminder_backend.dart';
import 'package:namer_app/screens/home_screen.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;
import 'reminders_test.dart' show FakeReminders;
import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _ben = Player(id: 'ben', name: 'Ben', colorIndex: 1);
Player? _who(String uid) => uid == 'ben' ? _ben : null;

OnlineTug _tug(String id) => OnlineTug(tugGame(id, seats: [
      ('ana', '', WordLevel.explorer),
      ('ben', '', WordLevel.explorer),
    ]));

void main() {
  setUpAll(loadAppFonts);

  test('a turn, a bottle and a step on your slide are news; your own and paid ones are not', () {
    final mine = _tug('t1');
    final played = mine.withGame(mine.game.withRound(1, const [TugPlay(3, 'TRAIN', 3)]));
    const bottle = FamilyNote(id: 'b1', kind: NoteKind.bottle, from: 'ben', to: 'ana', day: '2026-12-25', word: 'FLAME');
    Slide slide(List<SlideStep> steps) =>
        Slide(id: 's1', top: 'FOUL', bottom: 'MILD', par: 5, steps: steps);
    List<GameNote> news(GamesNow now, {List<String> claimed = const []}) =>
        gameNotes(uid: 'ana', now: now, claimed: claimed, member: _who);

    expect(news(GamesNow(tugs: [mine])), isEmpty, reason: 'nobody has pulled');
    expect(news(GamesNow(tugs: [played])).single.title, 'Ben pulled 3 steps!');
    expect(news(const GamesNow(bottles: [bottle])).single.title, 'Ben sent you a bottle!');
    expect(news(const GamesNow(bottles: [bottle]), claimed: [bottleClaimKey('b1')]), isEmpty);
    const ana = SlideStep(word: 'FOOL', by: 'ana', at: 0), ben = SlideStep(word: 'FOOD', by: 'ben', at: 0);
    expect(news(GamesNow(slides: [slide(const [ben])])), isEmpty, reason: 'not on it yet');
    const ask = JoinRequest(
        uid: 'max', name: 'Max', colorIndex: 2, level: WordLevel.explorer, birthYear: 2000, group: AgeGroup.adult);
    expect(news(const GamesNow(asks: [ask])).single.title, 'Max wants to join your family!');
    expect(news(GamesNow(slides: [slide(const [ana])])), isEmpty, reason: 'your own step');
    expect(news(GamesNow(slides: [slide(const [ana, ben])])).single.title, 'Ben slid down to FOOD!');
  });

  test('told once, and the family is known while the app is closed', () async {
    SharedPreferences.setMockInitialValues({
      'familyOnlineData': jsonEncode({'uid': 'ana', 'familyId': 'f1'}),
    });
    const note = GameNote(key: 'k', game: 'g', title: 't', body: 'b', who: _ben);
    const told = ToldNotes('');
    expect(await told.fresh([note]), [note]);
    await told.tell([note]);
    expect(await told.fresh([note]), isEmpty);
    expect(await const ToldNotes('p2_').fresh([note]), [note], reason: 'each player hears their own');

    await saveFamilyNames('', familyNames(const [_ben]));
    final prefs = await SharedPreferences.getInstance();
    final saved = savedFamily(prefs, '')!;
    expect((saved.uid, saved.familyId, saved.members['ben']!.name), ('ana', 'f1', 'Ben'));
    expect(savedFamily(prefs, 'p2_'), isNull);
    // Never asked: the same as the other notes.
    expect(gameNotesOn(prefs), isFalse);
    await prefs.setBool('remindersOn', true);
    expect(gameNotesOn(prefs), isTrue);
    await prefs.setBool(kGameNotesOnKey, false);
    expect(gameNotesOn(prefs), isFalse);
  });

  testWidgets('a banner while you play elsewhere; a phone note once the app is put away', (tester) async {
    tugPhone(tester, const Size(411, 914), 1.15);
    late FakeFamily f;
    final ids = <String>[];
    Future<void> start(int n) => tester.runAsync(() async {
          final t = await f.members[0].startTug(f.id,
              partner: f.uid(1),
              from: n,
              make: (id) => OnlineTug(tugGame(id, seats: [
                    (f.uid(0), '', WordLevel.explorer),
                    (f.uid(1), '', WordLevel.explorer),
                  ])));
          ids.add(t.id);
        });
    Future<void> pull() => tester.runAsync(() => f.members[1].changeTug(
        f.id, ids.last, (x) => x.withGame(x.game.withRound(1, const [TugPlay(3, 'TRAIN', 3)]))));
    await tester.runAsync(() async {
      f = await fakeFamily(2);
      for (final m in f.members) {
        await m.claimSlot(f.id);
      }
    });
    await start(0);
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[0], neighboursSeen: true),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('CAT').toJson()),
      'wordLevel': 'explorer',
      kGameNotesOnKey: true,
    });
    await skipHomeIntro();
    final phone = FakeReminders();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tugRulesProvider.overrideWith((ref) async => tugRules),
        reminderBackendProvider.overrideWithValue(phone),
        familyBackendFactoryProvider.overrideWithValue((id) async => f.members[0]),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    Future<void> wait([int times = 15]) async {
      for (var i = 0; i < times; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      }
    }

    await wait();
    expect(phone.watching, isTrue, reason: 'the check for when the app is closed');
    Navigator.of(tester.element(find.byType(HomeScreen)))
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('elsewhere'))));
    await wait();
    final banner = find.byKey(const ValueKey('game-banner'));
    expect(banner, findsNothing);
    await pull();
    await wait(40);
    expect(banner, findsOneWidget);
    expect(find.textContaining('pulled 3 steps!'), findsOneWidget);
    expect(phone.games, isEmpty);
    await wait(60);
    expect(banner, findsNothing, reason: 'it goes by itself');

    // Put away: the next one goes to the phone, once.
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.runAsync(() => f.members[0].changeTug(
        f.id, ids.last, (x) => x.withGame(x.game.withRound(0, const [TugPlay(3, 'RAIN', 1)]))));
    await start(5);
    await pull();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.binding.pump(const Duration(milliseconds: 100));
    }
    expect([for (final n in phone.games) n.key], ['online:${ids.first}:end', 'online:${ids.last}:turn'],
        reason: 'the first match is over, and a new one began');
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await wait(5);
    expect(phone.games, isEmpty, reason: 'opening the app clears them');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
