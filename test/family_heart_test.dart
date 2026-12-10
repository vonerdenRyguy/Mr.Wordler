// The heart that floats up from the Family tab (Ryan, 2026-12-10): it showed
// on every start, because the family's notes load a moment after Home and the
// old check only counted the list. It now shows once for a gift or cheer not
// yet seen in From your family, and never for one already seen.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart' show dailyDateKey;
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/screens/home_screen.dart' show ambientMotionProvider;
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;
import 'widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);

  late FakeFamily f;
  final today = dailyDateKey(DateTime.now());

  Finder hearts() => find.byWidgetPredicate((w) => w.runtimeType.toString() == '_FloatingHeart');

  Future<FamilyNote> gift(String letter) => f.members[1].sendNote(
        f.id,
        FamilyNote(kind: NoteKind.gift, from: f.uid(1), to: f.uid(0), day: today, letter: letter),
      );

  /// Nana's phone, with Leo's gifts in [seen] already looked at.
  Future<void> start(WidgetTester tester, {Set<String> seen = const {}}) async {
    final saved = savedMember(f, f.members[0], neighboursSeen: true);
    final online = jsonDecode(saved[FamilyOnlineController.prefsKey]! as String) as Map<String, dynamic>;
    SharedPreferences.setMockInitialValues({
      FamilyOnlineController.prefsKey: jsonEncode({...online, if (seen.isNotEmpty) 'seenNotes': seen.toList()}),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('CAT').toJson()),
      'wordLevel': 'wordsmith',
      'reduceMotion': false,
    });
    await skipHomeIntro();
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ambientMotionProvider.overrideWithValue(true),
        familyBackendFactoryProvider.overrideWithValue((id) async => f.members[0]),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.runAsync(settle);
    await tester.pump();
  }

  Future<void> family(WidgetTester tester) => tester.runAsync(() async {
        f = await fakeFamily(2);
        await f.members[0].claimSlot(f.id);
        await f.members[1].claimSlot(f.id);
      });

  testWidgets('a gift already seen: no heart on start, no red number', (tester) async {
    await family(tester);
    late FamilyNote g;
    await tester.runAsync(() async => g = await gift('E'));
    await start(tester, seen: {g.id});
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(hearts(), findsNothing);
    }
    expect(find.bySemanticsLabel(RegExp(r'^Family, \d+ new')), findsNothing);
  });

  testWidgets('a gift not seen yet: one heart on start and a red 1', (tester) async {
    await family(tester);
    await tester.runAsync(() => gift('E'));
    await start(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(hearts(), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Family, 1 new')), findsOneWidget);
    // It rises once (then sits faded out); the notes coming again bring no
    // second one.
    await tester.pump(const Duration(seconds: 3));
    await tester.runAsync(settle);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.widget(hearts()).key, const ValueKey(1));
  });

  testWidgets('a gift that arrives while Home is open: one heart', (tester) async {
    await family(tester);
    late FamilyNote old;
    await tester.runAsync(() async => old = await gift('E'));
    await start(tester, seen: {old.id});
    await tester.pump(const Duration(seconds: 1));
    expect(hearts(), findsNothing);
    await tester.runAsync(() async {
      await gift('S');
      await settle();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(hearts(), findsOneWidget);
    expect(tester.widget(hearts()).key, const ValueKey(1));
    expect(find.bySemanticsLabel(RegExp(r'^Family, 1 new')), findsOneWidget);
  });
}
