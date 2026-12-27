// Reward moments (spec-12): a card, Collect, coins fly into the counter.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/home_screen.dart';
import 'package:namer_app/sound/sound_service.dart';
import 'package:namer_app/ui/coin_pill.dart';
import 'package:namer_app/ui/reward_moment.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_test_helpers.dart';
import 'sound_test.dart' show FakeSoundBackend;

void main() {
  Future<FakeSoundBackend> open(WidgetTester tester,
      {bool reduceMotion = false, String? ribbon, String button = 'Collect', int coins = 10}) async {
    SharedPreferences.setMockInitialValues({});
    final fake = FakeSoundBackend();
    await tester.pumpWidget(ProviderScope(
      overrides: [soundBackendProvider.overrideWithValue(fake)],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Consumer(
          builder: (context, ref, _) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  await ref.read(portfolioProvider.notifier).ready;
                  ref.read(portfolioProvider.notifier).addCurrency(coins);
                  if (!context.mounted) return;
                  showRewardMoment(context,
                      title: 'Well done!', word: 'horse', coins: coins, ribbon: ribbon, buttonLabel: button);
                },
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('Collect flies the coins into the counter, which counts up, then closes', (tester) async {
    final fake = await open(tester);
    expect(find.text('Well done!'), findsOneWidget);
    expect(find.text('HORSE'), findsOneWidget);
    expect(find.text('+10'), findsOneWidget);
    expect(find.text('0'), findsOneWidget); // the counter, before Collect
    expect(fake.sfx, [Sfx.reward]);

    await tester.tap(find.text('Collect'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Mid-flight: some coins are in the air.
    final air = find.byKey(const ValueKey('flying-coins'));
    expect(tester.getSize(air), tester.getSize(find.byType(RewardMoment))); // not cut off
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.getSize(air), tester.getSize(find.byType(RewardMoment)));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('10'), findsOneWidget);
    expect(fake.sfx.where((s) => s == Sfx.coin), hasLength(3));
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsNothing);
  });

  testWidgets('the counter lies exactly on Home\'s coins, which hide meanwhile', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await skipHomeIntro();
    await tester.pumpWidget(ProviderScope(
      overrides: [soundBackendProvider.overrideWithValue(FakeSoundBackend())],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(HomeScreen));
    final portfolio = ProviderScope.containerOf(context).read(portfolioProvider.notifier);
    portfolio.addCurrency(98); // to three digits, so the pill grows
    await tester.pumpAndSettle();
    portfolio.addCurrency(10);
    showRewardMoment(context, title: 'Well done!', coins: 10);
    await tester.pumpAndSettle();

    final home = find.descendant(of: find.byKey(const ValueKey('home-coins')), matching: find.byType(CoinPill));
    final mine = find.descendant(of: find.byType(RewardMoment), matching: find.byType(CoinPill));
    expect(tester.getRect(mine), tester.getRect(home));
    double shown() => tester.widget<Opacity>(find.ancestor(of: home, matching: find.byType(Opacity)).first).opacity;
    expect(shown(), 0);

    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect(find.byType(RewardMoment), findsNothing);
    expect(shown(), 1);
  });

  testWidgets('with Reduce motion nothing flies: the number just changes', (tester) async {
    final fake = await open(tester, reduceMotion: true);
    await tester.tap(find.text('Collect'));
    await tester.pump();
    expect(find.text('10'), findsOneWidget);
    expect(fake.sfx, [Sfx.reward, Sfx.tap, Sfx.coin]);
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsNothing);
  });

  testWidgets('a building moment has its ribbon and its own button', (tester) async {
    await open(tester, ribbon: 'New building!', button: 'Hooray!');
    expect(find.text('New building!'), findsOneWidget);
    await tester.tap(find.text('Hooray!'));
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsNothing);
  });

  testWidgets('no coins: the button just closes it', (tester) async {
    await open(tester, coins: 0);
    expect(find.text('+0'), findsNothing);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect(find.text('Well done!'), findsNothing);
  });
}
