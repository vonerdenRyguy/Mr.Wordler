// The Games picture on the Family page, and its card when it is your turn.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/fair_screen.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/home_nav.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart';
import 'fair_test_helpers.dart';
import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

String _players(int n) => jsonEncode({
      'players': [
        for (var i = 1; i <= n; i++)
          {'id': 'p$i', 'name': ['Ana', 'Sam', 'Leo', 'Ada'][i - 1], 'colorIndex': i - 1},
      ],
      'currentId': 'p1',
      'nextNumber': n + 1,
    });

PhoneTug _fromSam(String id) => PhoneTug(
      game: tugGame(
        id,
        seats: const [('p2', 'Sam', WordLevel.wordsmith), ('p1', 'Ana', WordLevel.wordsmith)],
        one: const [TugPlay(5, 'TRAIN', 2)],
        done0: true,
      ),
    );

void main() {
  setUpAll(loadAppFonts);

  test('the line under the button', () {
    expect(playTogetherLine(const [], 1), '1 game is waiting for you');
    expect(playTogetherLine(const [(partner: 'Sam', finished: false)], 1), 'Sam has played, your turn');
    expect(playTogetherLine(const [(partner: 'Sam', finished: true)], 1), '1 game is waiting for you');
    expect(playTogetherLine(const [(partner: null, finished: false)], 1), '1 game is waiting for you');
    expect(playTogetherLine(const [(partner: 'Sam', finished: false), (partner: 'Mr. W', finished: true)], 2),
        '2 games are waiting for you');
  });

  Future<void> pumpHome(WidgetTester tester, Map<String, Object> saved, Size size) async {
    tugPhone(tester, size);
    SharedPreferences.setMockInitialValues(saved);
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    // Several players: say who is holding the phone.
    if (find.text('Ana').evaluate().isNotEmpty && find.byType(HomeTabBar).evaluate().isEmpty) {
      await tester.tap(find.text('Ana'));
      await tester.pumpAndSettle();
    }
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(390, 844), Size(411, 891)]) {
    for (final people in [2, 4]) {
      testWidgets('one phone, $people people: a game waits, and both ways lead to it ($size)', (tester) async {
        await pumpHome(tester, {
          'playersData': _players(people),
          FairPhoneTugController.prefsKey: jsonEncode([_fromSam('tf1').toJson()]),
        }, size);
        final card = find.byKey(const ValueKey('play-together'));
        expect(find.bySemanticsLabel('Games, 1 waiting for you'), findsOneWidget);
        expect(find.text('Your turn!'), findsOneWidget);
        expect(find.text('Sam has played, your turn.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('family-do')));
        await tester.pumpAndSettle();
        expect(find.byType(FairScreen), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byType(FairScreen), findsOneWidget);
        expect(onCard('tug', 'Sam is waiting. Your turn!'), findsOneWidget);
      });
    }
  }

  testWidgets('no family, no button', (tester) async {
    await pumpHome(tester, {}, const Size(411, 891));
    expect(find.byKey(const ValueKey('play-together')), findsNothing);
  });
}
