import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_game_controller.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/settings_screen.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/shop/shop_controller.dart';
import 'package:namer_app/shop/shop_items.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('shuffling the rack', () {
    GridGameController build() => GridGameController(
          const GridConfig(
            boardWidth: 10,
            boardHeight: 10,
            rackSize: 6,
            initialRack: ['C', 'A', 'T', 'S', 'O', 'N'],
          ),
        );

    test('keeps the same letters and leaves pinned slots alone', () {
      final c = build();
      final before = List<String?>.from(c.state.rackCells);
      expect(c.shuffleRack(keepIndices: {0, 5}, random: Random(3)), isTrue);
      final after = c.state.rackCells;
      expect(after[0], before[0]);
      expect(after[5], before[5]);
      expect([...after]..sort(), [...before]..sort());
      expect(after, isNot(before));
    });

    test('says no when fewer than two letters are free to move', () {
      final c = build();
      expect(c.shuffleRack(keepIndices: {0, 1, 2, 3, 4}), isFalse);
      expect(c.state.rackCells, ['C', 'A', 'T', 'S', 'O', 'N']);
    });
  });

  group('the swap pack', () {
    test('five swaps for 20 coins, held up to ten, used one at a time', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      LetterTile.faceTint = null;
      final shop = c.read(shopProvider.notifier);
      await shop.ready;
      final wallet = c.read(portfolioProvider.notifier);
      await wallet.ready;
      wallet.addCurrency(100);
      final pack = shopItemById(kSwapPack)!;
      expect(shop.buy(pack, wallet), isNull);
      expect(shop.buy(pack, wallet), isNull);
      expect(c.read(shopProvider).heldOf(kSwapPack), 10);
      expect(shop.buy(pack, wallet), ShopRefusal.holdingMax);
      expect(c.read(portfolioProvider).currency, 60);
      expect(shop.useSwap(), isTrue);
      expect(c.read(shopProvider).heldOf(kSwapPack), 9);
    });
  });

  test('Replay the welcome clears the seen flag so Home shows it again', () async {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final settings = c.read(settingsProvider.notifier);
    await settings.ready;
    expect(c.read(settingsProvider).homeIntroSeen, isTrue);
    await settings.replayWelcome();
    expect(c.read(settingsProvider).homeIntroSeen, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(SettingsController.homeIntroSeenKey), isFalse);
  });

  test('sharing feedback says false when the phone has no share sheet', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await shareFeedbackNote('hello'), isFalse);
  });

  test('the feedback note says what is running and leaves room to write', () {
    final note = feedbackDetails(
      version: '0.1.0',
      phone: 'Android 14',
      textSize: 'Large',
      wordLevel: 'builder',
      reduceMotion: false,
    );
    expect(note, contains('Mr. Wordler 0.1.0'));
    expect(note, contains('Phone: Android 14'));
    expect(note, contains('Text size: Large, word level: builder, reduce motion: off'));
    expect(note, contains('What I was doing:'));
  });
}
