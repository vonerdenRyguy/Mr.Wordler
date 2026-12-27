// The first ten minutes: a new village can always spell a building, and
// nothing on the way is confusing or untrue.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_game_controller.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/screens/daily_challenge_screen.dart';
import 'package:namer_app/screens/infinite_estate_screen.dart' show firstWordStep;
import 'package:namer_app/screens/word_level_screen.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/tips/first_tips.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/village/village_rewards.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, int> count(Iterable<String?> letters) {
    final out = <String, int>{};
    for (final l in letters.whereType<String>()) {
      out[l] = (out[l] ?? 0) + 1;
    }
    return out;
  }

  test('every first rack spells the first word, and no letter is made or lost', () {
    expect(magicWordFor(kFirstWord), isNotNull);
    for (var i = 0; i < 200; i++) {
      final c = GridGameController(const GridConfig(boardWidth: 10, boardHeight: 10, rackSize: 10, balancedRefill: true));
      final before = count([...c.state.rackCells, ...c.state.pool]);
      c.dealFirst(kFirstWord);
      expect(hasLettersFor(kFirstWord, c.state.rackCells), isTrue);
      expect(c.state.rackCells.whereType<String>().length, 10);
      expect(count([...c.state.rackCells, ...c.state.pool]), before);
      expect(count(c.state.dealtLetters), count(c.state.rackCells));
    }
  });

  test('Mr. W points at one thing at a time until the first word is down', () {
    const star = 33;
    final c = GridGameController(const GridConfig(boardWidth: 10, boardHeight: 10, rackSize: 10, balancedRefill: true));
    c.dealFirst(kFirstWord);
    for (var i = 0; i < kFirstWord.length; i++) {
      final letter = firstWordStep(c.state, star, null, guide: true).spot!;
      expect(letter.zone, TileZone.rack);
      expect(c.state.letterAt(letter), kFirstWord[i]);
      final square = firstWordStep(c.state, star, letter, guide: true).spot;
      expect(square, TileLocation(TileZone.board, star + i));
      c.moveTile(letter, square!);
    }
    expect(firstWordStep(c.state, star, null, guide: true).spot, isNull);
    // Taken up again, or put down out of order: he still knows what is missing.
    c.moveTile(const TileLocation(TileZone.board, star), TileLocation(TileZone.rack, c.state.rackCells.indexOf(null)));
    expect(c.state.letterAt(firstWordStep(c.state, star, null, guide: true).spot!), 'H');
    // Somewhere else, or a harbor where words run another way: no pointing.
    expect(firstWordStep(c.state, star + 1, null, guide: true).spot, isNull);
    expect(firstWordStep(c.state, star, null, guide: false).spot, isNull);
  });

  test('a word needs each of its letters, twice if it has two', () {
    expect(hasLettersFor('TOOT', ['T', 'O', 'T', null]), isFalse);
    expect(hasLettersFor('TOOT', ['T', 'O', 'T', 'O']), isTrue);
  });

  test('only Sprout is told just to find the hidden word', () {
    expect(dailyTipFor(WordLevel.sprout), startsWith('Spell the hidden word!'));
    expect(dailyTipFor(WordLevel.explorer), startsWith('Use your letters'));
    expect(dailyTipFor(WordLevel.wordsmith), startsWith('Use every letter'));
  });

  testWidgets('the Daily says which boxes are the secret word', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 340,
          child: SecretWordStrip(themeName: 'In the kitchen', secretWord: 'KETTLES', revealed: {}, found: false),
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('SECRET WORD'), findsOneWidget);
  });

  testWidgets('a new player has no level picked for them', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WordLevelScreen(firstTime: true))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap a level'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(SettingsController.wordLevelKey), isNull);
    await tester.tap(find.text('Explorer'));
    await tester.pumpAndSettle();
    expect(find.text('Use Explorer'), findsOneWidget);
  });
}
