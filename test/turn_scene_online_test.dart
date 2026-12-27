// A family member's tug of war turn, taken on their own phone, plays on Home's
// planet: also when it lands while you are looking at Home.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_controller.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/fair/tug_screen.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;
import 'home_test_helpers.dart';
import 'tug_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

void main() {
  setUpAll(loadAppFonts);

  testWidgets('it plays when the turn lands, once, and Pull now opens the online match', (tester) async {
    tugPhone(tester, const Size(411, 914), 1.15);
    late FakeFamily f;
    late String id;
    await tester.runAsync(() async {
      f = await fakeFamily(2);
      for (final m in f.members) {
        await m.claimSlot(f.id);
      }
      final t = await f.members[0].startTug(f.id,
          partner: f.uid(1),
          from: 0,
          make: (id) => OnlineTug(tugGame(id, seats: [
                (f.uid(0), '', WordLevel.explorer),
                (f.uid(1), '', WordLevel.explorer),
              ])));
      id = t.id;
    });
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[0], neighboursSeen: true),
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('CAT').toJson()),
      'wordLevel': 'explorer',
    });
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tugRulesProvider.overrideWith((ref) async => tugRules),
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

    final scene = find.byKey(const ValueKey('turn-scene'));
    await wait();
    expect(scene, findsNothing, reason: 'nobody has pulled yet');

    // The other phone plays its round.
    await tester.runAsync(() => f.members[1]
        .changeTug(f.id, id, (x) => x.withGame(x.game.withRound(1, const [TugPlay(3, 'TRAIN', 3)]))));
    await wait(5);
    expect(scene, findsOneWidget);
    await tester.tap(scene);
    await tester.pump();
    expect(find.textContaining('pulled 3 steps!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('turn-scene-now')));
    await wait();
    expect(find.byType(TugScreen), findsOneWidget);
    expect(find.text('Long words pull harder. You have 90 seconds.'), findsOneWidget);
    Navigator.of(tester.element(find.byType(TugScreen))).pop();
    await wait(20);
    expect(scene, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
