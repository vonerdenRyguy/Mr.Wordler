import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart';
import 'package:namer_app/explore/explore_rules.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/shop/shop_controller.dart';
import 'package:namer_app/shop/shop_items.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the day changes at local midnight', () {
    test('a local 11:59 pm and 12:01 am are different days', () {
      final late = DateTime(2026, 12, 7, 23, 59);
      final early = DateTime(2026, 12, 8, 0, 1);
      expect(dailyDateKey(late), '2026-12-07');
      expect(dailyDateKey(early), '2026-12-08');
      expect(dailySeedForDate(late) != dailySeedForDate(early), isTrue);
      expect(dayNumber(early) - dayNumber(late), 1);
    });

    test('yesterday and one missed day are found by calendar, not by 24 hours', () {
      // Day after the spring-forward clock change.
      final d = DateTime(2026, 3, 9, 0, 30);
      expect(isConsecutiveDay('2026-03-08', d), isTrue);
      expect(isOneMissedDay('2026-03-07', d), isTrue);
      expect(isOneMissedDay('2026-03-08', d), isFalse);
      expect(addCalendarDays(DateTime(2026, 12, 31), 1).day, 1);
    });
  });

  group('xp', () {
    WordRun run(String w) => WordRun(w, [for (var i = 0; i < w.length; i++) 10 + i], true);

    test('longer words earn a bonus on top of the cells', () {
      int xp(String w) => xpFor(run: run(w), everUsed: {}, everWords: {}, goldenCells: {}, hasGoldenLetter: false);
      expect(xp('CAT'), 5 + 9);
      expect(xp('PLAN'), 5 + 12);
      expect(xp('PLANT'), 5 + 15 + 4);
      expect(xp('PLANTS'), 5 + 18 + 8);
      expect(xp('PLANTED'), 5 + 21 + 14);
      expect(xp('PLANTING'), 5 + 24 + 20);
    });

    test('a game with others pays coins and twice as much XP', () {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final p = c.read(portfolioProvider.notifier);
      p.addPlayReward(10);
      expect(c.read(portfolioProvider).currency, 10);
      expect(c.read(portfolioProvider).totalXp, 20);
    });
  });

  group('rooms kept for people who have not joined', () {
    test('only inland of an empty harbor, never at the Lantern end or by your own harbor', () {
      // Slot 4 (north of... 180 degrees) is empty; the solo player holds slot 0.
      final taken = {0};
      var inFree = 0, inReserved = 0;
      for (var r = 0; r < kPlanetBoard; r++) {
        for (var c = 0; c < kPlanetBoard; c++) {
          if (isReserved(r, c, taken)) {
            inReserved++;
            final b = bandAt(r, c);
            expect([Band.whisperWoods, Band.ribbonRiver, Band.ruinHills, Band.echoMountains].contains(b), isTrue);
          } else {
            inFree++;
          }
        }
      }
      expect(inReserved, greaterThan(0));
      expect(inFree, greaterThan(inReserved));
      // Right inland of your own harbor stays open.
      const r = kLanternRow + 150, c = kLanternCol;
      expect(isReserved(r, c, taken), isFalse);
      // The same strip of an empty harbor is kept.
      const r4 = kLanternRow - 150;
      expect(isReserved(r4, c, taken), isTrue);
      // Once that harbor is taken, it opens.
      expect(isReserved(r4, c, {0, 4}), isFalse);
      // Beside the Lantern nothing is kept.
      expect(isReserved(kLanternRow - 20, c, taken), isFalse);
    });
  });

  group('the shop', () {
    late ProviderContainer c;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      c = ProviderContainer();
      addTearDown(c.dispose);
      LetterTile.faceTint = null;
    });

    test('buying needs the coins and a streak freeze stops at two', () async {
      final shop = c.read(shopProvider.notifier);
      await shop.ready;
      final wallet = c.read(portfolioProvider.notifier);
      await wallet.ready;
      final freeze = shopItemById(kStreakFreeze)!;
      expect(shop.buy(freeze, wallet), ShopRefusal.cantAfford);
      wallet.addCurrency(200);
      expect(shop.buy(freeze, wallet), isNull);
      expect(shop.buy(freeze, wallet), isNull);
      expect(shop.buy(freeze, wallet), ShopRefusal.holdingMax);
      expect(c.read(portfolioProvider).currency, 200 - 2 * freeze.cost);
      expect(shop.useStreakFreeze(), isTrue);
      expect(c.read(shopProvider).heldOf(kStreakFreeze), 1);
    });

    test('a tile colour is bought once, worn, and can be set back to classic', () async {
      final shop = c.read(shopProvider.notifier);
      await shop.ready;
      final wallet = c.read(portfolioProvider.notifier);
      await wallet.ready;
      wallet.addCurrency(100);
      final mint = shopItemById('tile_mint')!;
      expect(shop.buy(mint, wallet), isNull);
      expect(LetterTile.faceTint, mint.color);
      expect(shop.buy(mint, wallet), ShopRefusal.alreadyOwned);
      shop.equipTile(kClassicTile);
      expect(LetterTile.faceTint, isNull);
      shop.equipTile('tile_rose'); // not owned: ignored
      expect(c.read(shopProvider).tile, kClassicTile);
    });
  });
}
