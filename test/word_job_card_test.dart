import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/word_job_card.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/village/village_cards.dart';
import 'package:namer_app/villagers/word_jobs.dart';
import 'package:shared_preferences/shared_preferences.dart';

// spec-44 a: every building's job can be played to the end, and a wrong pick
// never moves the choices (on the phone the next tap missed).

final _day = DateTime(2026, 12, 20, 9);

Future<void> _open(WidgetTester tester, WordJobKind kind, {void Function()? paid}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showVillageSheet<void>(
                context,
                WordJobCard(
                  kind: kind,
                  who: 'Sage',
                  now: () => _day,
                  onDone: () {
                    paid?.call();
                    return (coins: kWordJobCoins, heart: true);
                  },
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Unset word level is Wordsmith: the hard lists.
  const level = WordLevel.wordsmith;

  for (final kind in WordJobKind.values) {
    testWidgets('${kind.name}: a wrong pick says why and moves nothing; three right ones pay', (tester) async {
      var paid = 0;
      await _open(tester, kind, paid: () => paid++);
      final p = jobPuzzleFor(kind, _day, level);
      final choices = jobChoices(p, _day);
      final wrong = choices.firstWhere((c) => !p.right.contains(c));
      final right = choices.where(p.right.contains).toList();
      final firstRight = find.byKey(ValueKey('job-choice-${right.first}'));
      final before = tester.getCenter(firstRight);

      await tester.tap(find.byKey(ValueKey('job-choice-$wrong')));
      await tester.pump();
      expect((tester.widget<Text>(find.byKey(const ValueKey('job-note')))).data, jobWrongNote(kind, p.base, wrong));
      expect(tester.getCenter(firstRight), before, reason: 'the choices moved');

      for (final r in right) {
        await tester.tap(find.byKey(ValueKey('job-choice-$r')));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(paid, 1);
      expect(find.byKey(const ValueKey('job-reward')), findsOneWidget);
      expect(find.text(jobDoneLine(kind)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
