// Sprint 1: first-time tips and the word level pick after the welcome.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_speaker.dart';
import 'package:namer_app/game/grid_board_widget.dart' show GridTileWidget;
import 'package:namer_app/game/held_tile.dart' show guideSpotProvider;
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/word_level_screen.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/tips/first_tips.dart';
import 'package:namer_app/ui/home_nav.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSpeaker extends WordSpeaker {
  final said = <String>[];

  @override
  Future<void> speak(String word) async => said.add(word);
}

// A button that asks for [tip] each time it is tapped.
class _Asker extends ConsumerWidget {
  const _Asker(this.tip);

  final FirstTip tip;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: Center(
          child: ElevatedButton(onPressed: () => showFirstTip(context, ref, tip), child: Text('ask ${tip.name}')),
        ),
      );
}

void main() {
  setUp(() {
    resetFirstTipTimer();
    firstTipGap = const Duration(seconds: 20);
  });

  test('every tip is short: a title and at most two sentences', () {
    for (final tip in FirstTip.values) {
      final info = tip.info;
      expect(info.title, isNotEmpty, reason: tip.name);
      final sentences = RegExp(r'[.!?](\s|$)').allMatches(info.text).length;
      expect(sentences, inInclusiveRange(1, 2), reason: '${tip.name}: ${info.text}');
      expect(info.tiles.isNotEmpty || info.block.isNotEmpty || info.icon != null, isTrue, reason: '${tip.name} has a picture');
    }
  });

  test('each player has their own first tips', () async {
    SharedPreferences.setMockInitialValues({});
    PlayerKeys.prefix = '';
    final one = FirstTipsController();
    await one.ready;
    await one.markSeen(FirstTip.shop);
    expect(one.seen(FirstTip.shop), isTrue);

    PlayerKeys.prefix = 'p2_';
    final two = FirstTipsController();
    await two.ready;
    expect(two.seen(FirstTip.shop), isFalse);

    PlayerKeys.prefix = '';
    final again = FirstTipsController();
    await again.ready;
    expect(again.seen(FirstTip.shop), isTrue);
    await again.reset();
    final reset = FirstTipsController();
    await reset.ready;
    expect(reset.seen(FirstTip.shop), isFalse);
  });

  Future<_FakeSpeaker> pump(WidgetTester tester, FirstTip tip, {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    final speaker = _FakeSpeaker();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        firstTipsOnProvider.overrideWithValue(true),
        wordSpeakerProvider.overrideWithValue(speaker),
      ],
      child: MaterialApp(home: _Asker(tip)),
    ));
    await tester.pumpAndSettle();
    return speaker;
  }

  testWidgets('a tip shows once, with Got it, and never again for that player', (tester) async {
    await pump(tester, FirstTip.shop);
    await tester.tap(find.text('ask shop'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsOneWidget);
    expect(find.text("Mr. W's Shop"), findsOneWidget);
    expect(find.byKey(const ValueKey('first-tip-hear')), findsNothing); // Wordsmith
    await tester.tap(find.byKey(const ValueKey('first-tip-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);

    firstTipGap = Duration.zero;
    await tester.tap(find.text('ask shop'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);
  });

  testWidgets('never two back to back: a second first waits, unseen, for later', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      overrides: [firstTipsOnProvider.overrideWithValue(true)],
      child: const MaterialApp(
        home: Scaffold(body: Column(children: [_AskerInline(FirstTip.shop), _AskerInline(FirstTip.journey)])),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ask shop'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('first-tip-ok')));
    await tester.pumpAndSettle();

    // Straight after: nothing, and the building tip is still to come.
    await tester.tap(find.text('ask journey'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('firstTipsSeen'), ['shop']);

    // A quiet moment later it shows.
    firstTipGap = Duration.zero;
    await tester.tap(find.text('ask journey'));
    await tester.pumpAndSettle();
    expect(find.text('What to build next'), findsOneWidget);
  });

  testWidgets('Sprout players get a Hear button that reads the tip aloud', (tester) async {
    final speaker = await pump(tester, FirstTip.daily, prefs: {SettingsController.wordLevelKey: 'sprout'});
    await tester.tap(find.text('ask daily'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('first-tip-hear')));
    await tester.pumpAndSettle();
    expect(speaker.said.single, startsWith('The Daily puzzle.'));
  });

  testWidgets('no first tips while Show tips is off', (tester) async {
    await pump(tester, FirstTip.shop, prefs: {SettingsController.showTipsKey: false});
    await tester.tap(find.text('ask shop'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);
  });

  testWidgets('a new village: Mr. W walks you through the first word', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true, 'wordLevel': 'explorer'});
    Future<void> openVillage() async {
      await tester.pumpWidget(ProviderScope(
        overrides: [firstTipsOnProvider.overrideWithValue(true)],
        child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('home-build')));
      await tester.pumpAndSettle();
    }

    await openVillage();
    // The first word is walked through, one tap at a time: no card on top.
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);
    expect(find.byType(MrWNote), findsOneWidget);
    for (final letter in ['H', 'U', 'T']) {
      expect(find.textContaining('tap the $letter.'), findsOneWidget);
      await tester.tap(find.widgetWithText(LetterTile, letter).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Now tap the'), findsOneWidget);
      final c = ProviderScope.containerOf(tester.element(find.byType(MrWNote)));
      final spot = c.read(guideSpotProvider)!;
      await tester.tapAt(tester.getCenter(
          find.byWidgetPredicate((w) => w is GridTileWidget && w.location == spot)));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first time on the planet you are taken to see the carnival, once', (tester) async {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true, 'wordLevel': 'explorer'});
    await tester.pumpWidget(ProviderScope(
      overrides: [firstTipsOnProvider.overrideWithValue(true)],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GlobeView));
    await tester.pumpAndSettle();
    expect(find.text('There is a carnival!'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('first-tip-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('planet-carnival')).hitTestable(), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GlobeView));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('first-tip')), findsNothing);
    expect(find.byKey(const ValueKey('planet-carnival')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the level pick says how each level plays and what it tunes', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WordLevelScreen(firstTime: true))));
    await tester.pumpAndSettle();
    expect(find.text('Pick your word level'), findsOneWidget);
    // Someone new hears nothing yet about things they haven't met.
    expect(find.text(WordLevelScreen.firstIntro), findsOneWidget);
    expect(find.textContaining('villagers'), findsNothing);
    expect(find.text('Short words, like CAT.'), findsOneWidget);
    expect(find.text('Long words, like PENGUIN.'), findsOneWidget);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: WordLevelScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Short words, with the meaning shown.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Longer words. Use every letter, with 3 clues to help.'), 200);
    expect(find.text('Longer words. Use every letter, with 3 clues to help.'), findsOneWidget);
    for (final level in WordLevel.values) {
      expect(level.info.howItPlays, isNotEmpty);
    }
  });
}

class _AskerInline extends ConsumerWidget {
  const _AskerInline(this.tip);

  final FirstTip tip;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ElevatedButton(onPressed: () => showFirstTip(context, ref, tip), child: Text('ask ${tip.name}'));
}
