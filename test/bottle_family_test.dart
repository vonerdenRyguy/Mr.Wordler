// spec-26 commit 4: Bottle Words results for your family: one phone (each
// player's own save) and online (member doc on the fake server). They show
// only after your own bottle is open.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fair_test_helpers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/bottle_save.dart';
import 'package:namer_app/fair/bottle_words.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tug_helpers.dart' show tugPhone;
import 'widget_test.dart' show loadAppFonts;

final _list = BottleWords(
  answers: {
    5: [const BottleEntry('SHORE', 'The land along the edge of the sea.')],
    4: [const BottleEntry('BOAT', 'It floats on water.')],
  },
  guesses: ['SHORE', 'CRANE', 'STONE', 'BOAT', 'BEAT'],
);

BottleResult _result(int letters, int tries, bool found, [String? day]) => BottleResult(
    day: day ?? utcDayKey(DateTime.now()),
    letters: letters,
    tries: tries,
    found: found,
    word: letters == 4 ? 'BOAT' : 'SHORE');

void main() {
  setUpAll(openAllFairGames);
  setUpAll(loadAppFonts);

  test('result lines: same length, opened itself, other length', () {
    expect(bottleResultLine('Nana', _result(5, 3, true), myLetters: 5), 'Nana: 3 tries');
    expect(bottleResultLine('Nana', _result(5, 1, true), myLetters: 5), 'Nana: 1 try');
    expect(bottleResultLine('Leo', _result(5, 6, false), myLetters: 5), 'Leo: opened itself');
    expect(bottleResultLine('Sam', _result(4, 5, true), myLetters: 5), 'Sam: BOAT, 4 letters, in 5');
    expect(bottleResultLine('Sam', _result(4, 7, false), myLetters: 5), 'Sam: BOAT, 4 letters, opened itself');
  });

  test('a result survives its saved form; odd data reads as nothing', () {
    final r = _result(5, 3, true, '2026-12-01');
    final back = BottleResult.fromData(r.toData())!;
    expect((back.day, back.letters, back.tries, back.found, back.word), ('2026-12-01', 5, 3, true, 'SHORE'));
    expect(BottleResult.fromData(null), isNull);
    expect(BottleResult.fromData({'day': 3}), isNull);
  });

  test('the server keeps a member\'s own result for the others to read', () async {
    final server = FakeFamilyServer();
    final nana = FakeFamilyBackend(server);
    await nana.signInWithGoogle();
    final f = await nana.createFamily(
        name: 'The Rivera family', me: const MemberInfo(name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith));
    await nana.setBottleResult(f.id, _result(5, 3, true));
    final family = await nana.watchFamily(f.id).first;
    expect(family!.member(nana.account!.uid)!.bottle!.tries, 3);
  });

  test('another player of this phone: their own save, today only, finished only', () async {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'p2_fairData': jsonEncode(FairData(
          bottle: BottleSave(day: utcDayKey(now), letters: 4, guesses: const ['BEAT', 'BOAT'], done: true, found: true))
          .toJson()),
      'p3_fairData': jsonEncode(
          FairData(bottle: BottleSave(day: utcDayKey(now), letters: 5, guesses: const ['CRANE'])).toJson()),
      'p4_fairData': jsonEncode(FairData(
          bottle: const BottleSave(day: '2020-01-01', letters: 5, guesses: ['CRANE'], done: true)).toJson()),
    });
    final r = await bottleResultOf(const Player(id: 'p2', name: 'Leo', colorIndex: 1), _list, now);
    expect((r!.tries, r.found, r.word, r.letters), (2, true, 'BOAT', 4));
    expect(await bottleResultOf(const Player(id: 'p3', name: 'Mia', colorIndex: 2), _list, now), isNull,
        reason: 'not opened yet');
    expect(await bottleResultOf(const Player(id: 'p4', name: 'Ben', colorIndex: 3), _list, now), isNull,
        reason: 'an older day');
    expect(await bottleResultOf(const Player(id: 'p9', name: 'Zed', colorIndex: 3), _list, now), isNull);
  });

  testWidgets('one phone: the family lines show only once your own bottle is open', (tester) async {
    tugPhone(tester);
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Ana', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Leo', 'colorIndex': 1},
        ],
        'currentId': 'p1',
        'nextNumber': 3,
      }),
      'p2_fairData': jsonEncode(FairData(
          bottle: BottleSave(day: utcDayKey(now), letters: 4, guesses: const ['BEAT', 'BOAT'], done: true, found: true))
          .toJson()),
      'fairData': jsonEncode(FairData(
          bottle: BottleSave(day: utcDayKey(now), letters: 5, guesses: const ['CRANE', 'STONE'])).toJson()),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [bottleWordsProvider.overrideWith((ref) async => _list)],
      child: const MaterialApp(home: FairScreen()),
    ));
    await tester.pumpAndSettle();
    await openTent(tester, 'bottle', 'bottle-open');
    await tester.tap(find.byKey(const ValueKey('bottle-open')));
    await tester.pumpAndSettle();
    expect(find.text('Your family'), findsNothing, reason: 'your own bottle is not open yet');
    expect(find.textContaining('Leo'), findsNothing);
    for (final c in 'SHORE'.split('')) {
      await tester.tap(find.byKey(ValueKey('bottle-key-$c')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey('bottle-try')));
    await tester.pumpAndSettle();
    expect(find.text('You opened the bottle!'), findsOneWidget);
    expect(find.text('Your family'), findsOneWidget);
    expect(find.text('Leo: BOAT, 4 letters, in 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
