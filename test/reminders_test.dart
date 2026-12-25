// The notes the phone shows while the app is closed: what is planned, and
// how they are switched on and off.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart';
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/reminders/game_notes.dart';
import 'package:namer_app/reminders/reminder_backend.dart';
import 'package:namer_app/reminders/reminder_controller.dart';
import 'package:namer_app/reminders/reminder_screens.dart';
import 'package:namer_app/reminders/reminders.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeReminders implements ReminderBackend {
  bool permits = true;
  int asked = 0;
  List<Reminder> planned = const [];
  final shown = <Reminder>[];
  void Function(ReminderKind)? onTap;

  @override
  Future<void> start(void Function(ReminderKind kind) onTap) async => this.onTap = onTap;
  @override
  Future<bool> askPermission() async {
    asked++;
    return permits;
  }

  @override
  Future<bool> allowed() async => permits;
  @override
  Future<void> replaceAll(List<Reminder> notes) async => planned = notes;
  @override
  Future<void> showNow(Reminder note) async => shown.add(note);
  final games = <GameNote>[];
  bool? watching;
  @override
  Future<void> showGame(GameNote note, {String? forWhom}) async => games.add(note);
  @override
  Future<void> clearGames() async => games.clear();
  @override
  Future<void> watchGames(bool on) async => watching = on;
}

const _words = [
  WordOfDay(word: 'LANTERN', meaning: 'A light you can carry.'),
  WordOfDay(word: 'COZY', meaning: 'Warm and snug'),
];
const _all = {...ReminderKind.values};

void main() {
  final noon = DateTime(2026, 12, 15, 12);

  List<Reminder> plan(ReminderFacts facts,
          {DateTime? now, Set<ReminderKind> on = _all, ReminderTime time = ReminderTime.evening}) =>
      planReminders(facts: facts, now: now ?? noon, on: on, time: time);

  List<Reminder> onDay(List<Reminder> notes, int d) =>
      notes.where((r) => dailyDateKey(r.at) == dailyDateKey(addCalendarDays(noon, d))).toList();

  const busy = ReminderFacts(
    streak: 4,
    villagers: [(name: 'Pip', wish: 'a word about cats'), (name: 'Moss', wish: null)],
    words: _words,
  );

  test('two a day at most, one after a few days away, then silence', () {
    for (final time in ReminderTime.values) {
      for (var hour = 0; hour < 24; hour++) {
        for (final played in [true, false]) {
          final now = DateTime(2026, 12, 15, hour);
          final notes = plan(
              ReminderFacts(
                  dailyPlayedToday: played, streak: 4, villagers: busy.villagers, words: _words),
              now: now,
              time: time);
          expect(notes.every((r) => r.at.isAfter(now)), isTrue);
          expect({for (final r in notes) r.id}, hasLength(notes.length));
          for (var d = 0; d < 10; d++) {
            final limit = d >= kReminderDays ? 0 : (d >= kBusyDays ? 1 : 2);
            expect(onDay(notes, d).length, lessThanOrEqualTo(limit), reason: '$time $hour $d');
          }
          for (final r in notes) {
            expect(r.at.hour, inInclusiveRange(9, 20));
            expect(r.title.length, lessThan(23), reason: r.title);
            expect('${r.title} ${r.body}'.toLowerCase(), isNot(contains('miss')));
          }
          expect(notes.last.title, 'No hurry at all');
        }
      }
    }
  });

  test('nothing done today is asked for again', () {
    final notes = plan(const ReminderFacts(dailyPlayedToday: true, wordSpelledToday: true, streak: 3, words: _words));
    expect(onDay(notes, 0), isEmpty);
    // The streak is safe today, so its lamp waits for tomorrow evening.
    expect(onDay(notes, 1).map((r) => r.kind), [ReminderKind.daily, ReminderKind.streak]);
    final unplayed = plan(const ReminderFacts(streak: 3, words: _words));
    expect(onDay(unplayed, 0).last.kind, ReminderKind.streak);
    expect(onDay(unplayed, 0).last.title, contains('3-day'));
    expect(unplayed.where((r) => r.kind == ReminderKind.streak), hasLength(1));
    // A streak of one is no streak.
    expect(plan(const ReminderFacts(streak: 1)).where((r) => r.kind == ReminderKind.streak), isEmpty);
  });

  test("each day's note has that day's word, with one full stop after its meaning", () {
    final notes = plan(const ReminderFacts(words: _words), on: {ReminderKind.word});
    for (final r in notes.where((r) => r.title != 'No hurry at all')) {
      final w = wordOfDayFor(r.at, _words);
      expect(r.title, "Today's word: ${w.word}");
      expect(r.body, isNot(contains('..')));
      expect(r.body, endsWith('. Spell it in your village for +10 coins.'));
    }
    expect(notes, hasLength(kReminderDays));
  });

  test('villagers write now and then, with their wish', () {
    final notes = plan(busy);
    final friends = notes.where((r) => r.kind == ReminderKind.friends).toList();
    expect(friends, hasLength(1));
    expect(plan(busy, on: {ReminderKind.friends}).where((r) => r.title != 'No hurry at all'), hasLength(2));
    expect(friends.single.title, anyOf(contains('Pip'), contains('Moss')));
  });

  test('switched-off kinds never write; several players see whose it is', () {
    for (final k in ReminderKind.values) {
      expect(plan(busy, on: {..._all}..remove(k)).where((r) => r.kind == k), isEmpty);
    }
    expect(plan(busy, on: {}), isEmpty);
    final named = plan(const ReminderFacts(name: 'Leo'));
    expect(named.every((r) => r.body.startsWith('For Leo. ')), isTrue);
  });

  test('times read the way people say them', () {
    expect(whenLine(DateTime(2026, 12, 15, 18), noon), 'today at 6:00 pm');
    expect(whenLine(DateTime(2026, 12, 16, 9), noon), 'tomorrow at 9:00 am');
    expect(whenLine(DateTime(2026, 12, 18, 12, 30), noon), 'Friday at 12:30 pm');
  });

  ProviderContainer container(FakeReminders phone) {
    final c = ProviderContainer(overrides: [
      reminderBackendProvider.overrideWithValue(phone),
      wordsOfTheDayProvider.overrideWith((ref) async => _words),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('off until asked; on plans a week, off clears it, and it is remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final phone = FakeReminders();
    final c = container(phone);
    final controller = c.read(reminderProvider.notifier);
    await controller.plan();
    expect(phone.planned, isEmpty);
    expect(phone.asked, 0);
    expect(await controller.setOn(true), isTrue);
    expect(phone.asked, 1);
    expect(phone.planned.length, greaterThan(6));
    await controller.setTime(ReminderTime.morning);
    expect(phone.planned.last.at.hour, 9);
    await controller.setKind(ReminderKind.word, false);
    expect(phone.planned.any((r) => r.kind == ReminderKind.word), isFalse);

    final again = container(FakeReminders());
    await again.read(reminderProvider.notifier).ready;
    final saved = again.read(reminderProvider);
    expect((saved.on, saved.time, saved.kinds.contains(ReminderKind.word)), (true, ReminderTime.morning, false));

    await controller.setOn(false);
    expect(phone.planned, isEmpty);
  });

  test('a phone that refuses leaves them off', () async {
    SharedPreferences.setMockInitialValues({});
    final phone = FakeReminders()..permits = false;
    final c = container(phone);
    expect(await c.read(reminderProvider.notifier).setOn(true), isFalse);
    expect(c.read(reminderProvider).on, isFalse);
    expect(phone.planned, isEmpty);
  });

  Future<ProviderContainer> pump(WidgetTester tester, FakeReminders phone, Widget home, {double text = 1}) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = container(phone);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: buildWordlerTheme(),
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
        home: home,
      ),
    ));
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('Mr. W asks once', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final phone = FakeReminders();
    final c = await pump(
        tester,
        phone,
        Consumer(
            builder: (context, ref, _) => Scaffold(
                body: TextButton(onPressed: () => askAboutReminders(context, ref), child: const Text('ask')))));
    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No, thank you'));
    await tester.pumpAndSettle();
    expect(phone.asked, 0);
    expect(c.read(reminderProvider).on, isFalse);
    await tester.tap(find.text('ask'));
    await tester.pumpAndSettle();
    expect(find.text('Shall I send word?'), findsNothing);
  });

  for (final text in [1.0, 1.15, 1.6]) {
    testWidgets('the Reminders page works at text size $text', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final phone = FakeReminders()..permits = false;
      final c = await pump(tester, phone, const RemindersScreen(), text: text);
      await tester.tap(find.byKey(const ValueKey('reminders-on')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reminders-refused')), findsOneWidget);
      phone.permits = true;
      await tester.ensureVisible(find.byKey(const ValueKey('reminders-on')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reminders-on')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reminders-refused')), findsNothing);
      expect(find.byKey(const ValueKey('next-note')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('reminder-try')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reminder-try')));
      expect(phone.shown, hasLength(1));
      await tester.scrollUntilVisible(find.byKey(const ValueKey('reminder-kind-streak')), 200);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('reminder-kind-streak')));
      await tester.pumpAndSettle();
      expect(c.read(reminderProvider).kinds.contains(ReminderKind.streak), isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
