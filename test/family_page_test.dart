// The online Family tab: everyone on the mountain, one card with the one thing
// to do next, and three pictures, at the Samsung's text size.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart' show dailyDateKey;
import 'package:namer_app/daily/word_of_the_day.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/letterra/globe_view.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/play/play_turn.dart';
import 'package:namer_app/players/family_word.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/family_online_screens.dart';
import 'package:namer_app/screens/family_page.dart';
import 'package:namer_app/screens/family_screens.dart';
import 'package:namer_app/screens/family_word_online_screens.dart';
import 'package:namer_app/screens/helping_screens.dart';
import 'package:namer_app/screens/infinite_estate_screen.dart';
import 'package:namer_app/screens/lantern_screens.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/home_nav.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'home_test_helpers.dart';
import 'land_sync_test.dart' show villageSpelling;
import 'widget_test.dart' show loadAppFonts;

/// Set FAMILY_PREVIEW=1 to write PNGs of these screens to test/preview/ (for
/// looking at, not checked in).
final _preview = Platform.environment['FAMILY_PREVIEW'] == '1';

Future<void> _loadIcons() async {
  var dir = File(Platform.resolvedExecutable).parent;
  File f() => File('${dir.path}/material_fonts/materialicons-regular.otf');
  while (!f().existsSync() && dir.parent.path != dir.path) {
    dir = dir.parent;
    if (Directory('${dir.path}/artifacts').existsSync()) dir = Directory('${dir.path}/artifacts');
  }
  if (!f().existsSync()) return;
  final loader = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(f().readAsBytesSync().buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    if (_preview) {
      await _loadIcons();
      PeopleArt.enabled = true;
    }
  });
  final words = parseWordsOfTheDay(File('assets/words/word_of_the_day.json').readAsStringSync());
  final today = dailyDateKey(DateTime.now());

  late FakeFamily f;

  List<String> uids() => [for (var i = 0; i < f.members.length; i++) f.uid(i)];

  /// [size] people, Nana first (on this phone unless [phone] says otherwise),
  /// each on a harbor with a few letters.
  Future<void> family(
    WidgetTester tester, {
    int size = 3,
    int phone = 0,
    bool played = false,
    Future<void> Function()? more,
  }) async {
    await tester.runAsync(() async {
      f = await fakeFamily(size);
      for (var i = 0; i < size; i++) {
        final slot = (await f.members[i].claimSlot(f.id))!;
        // Ten squares in from the harbor: the Meadow.
        final a = slotAngle(slot);
        final start = (kLanternRow + (kHarborDistance - 10) * math.cos(a)).round() * kPlanetBoard +
            (kLanternCol + (kHarborDistance - 10) * math.sin(a)).round();
        await f.members[i].putLand(
            f.id,
            FamilyLand(
              uid: f.uid(i),
              slot: slot,
              letters: {start: 'C', start + 1: 'A', start + 2: 'T'},
              buildings: const [],
            ));
        await f.members[i].setSeen(f.id, today);
      }
      await more?.call();
    });
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[phone], neighboursSeen: true),
      // My own village, standing on harbor 0.
      'infiniteEstateVillageSave': jsonEncode(villageSpelling('CAT').toJson()),
      'wordLevel': 'wordsmith',
      if (played) 'dailyChallengeData': jsonEncode({'lastPlayedDateKey': today, 'streak': 1}),
    });
    await skipHomeIntro();
  }

  Future<void> pumpHome(WidgetTester tester,
      {Size size = const Size(411, 891), double text = 1.15, int phone = 0, bool fakeWords = false}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        wordsOfTheDayProvider.overrideWith((ref) async => words),
        familyBackendFactoryProvider.overrideWithValue((id) async => f.members[phone]),
        if (fakeWords) wordCheckProvider.overrideWithValue((w) async => w == 'CAT'),
      ],
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    await tester.pumpAndSettle();
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!_preview) return;
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('preview/$name.png'));
  }

  Finder person(int i) => find.byKey(ValueKey('person-${f.uid(i)}'));
  Finder inPage(Finder finder) => find.descendant(of: find.byType(FamilyPageView), matching: finder);

  final next = find.byKey(const ValueKey('family-next'));
  final go = find.byKey(const ValueKey('family-do'));
  final goal = find.byKey(const ValueKey('family-goal'));

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(inPage(find.byType(Scrollable)).first).position;

  /// The card says [title] and its button [button].
  void nextIs(String title, String button) {
    expect(find.descendant(of: next, matching: find.text(title)), findsOneWidget, reason: title);
    expect(find.descendant(of: go, matching: find.text(button)), findsOneWidget, reason: button);
  }

  Future<void> sendGift(int from, int to, String letter) => f.members[from].sendNote(
      f.id, FamilyNote(kind: NoteKind.gift, from: f.uid(from), to: f.uid(to), day: today, at: 1, letter: letter));

  Future<FamilyDay> changeDay(int by, FamilyDay to) => f.members[by].changeDay(f.id, today,
      yesterdayKey: dailyDateKey(DateTime.now().subtract(const Duration(days: 1))), change: (_, __) => to);

  Future<void> road(int by, int other) =>
      f.members[by].createRoad(f.id, Road.made(by: f.uid(by), other: f.uid(other), word: 'OPEN'));

  Future<void> vote(int i, GoalKind kind) => f.members[i].changeWeek(f.id, weekKeyFor(DateTime.now()),
      (w) => pickGoal(w, f.uid(i), kind, memberUids: uids(), now: DateTime.now()));

  /// Taps away the moments Home shows first (roads, squares, clouds).
  Future<void> collect(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      for (final button in ['Collect', 'Hooray!', 'Later']) {
        if (find.text(button).evaluate().isNotEmpty) {
          await tester.tap(find.text(button).last);
          await tester.pumpAndSettle();
        }
      }
    }
    await goToHomePage(tester, 'Family');
    await tester.pumpAndSettle();
  }

  testWidgets('somebody in the family with no name has to give one, and the family gets it', (tester) async {
    await family(tester, more: () async {
      await f.members[0].updateMe(f.id, const MemberInfo(name: 'Me', colorIndex: 0, level: WordLevel.wordsmith));
    });
    await pumpHome(tester);
    final box = find.byKey(const ValueKey('me-name-field')), save = find.byKey(const ValueKey('me-name-save'));
    expect(find.text("What's your name?"), findsOneWidget);
    // No way round it: not Back, not beside it, not "Me".
    await tester.binding.handlePopRoute();
    await tester.tapAt(const Offset(5, 5));
    await tester.enterText(box, ' Me ');
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(box, findsOneWidget);
    await tester.enterText(box, 'Brock');
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(box, findsNothing);
    final app = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    expect(app.read(familyOnlineProvider).me!.name, 'Brock');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the mountain, one thing to do and three pictures; no lists', (tester) async {
    await family(tester, more: () async {
      await changeDay(1, FamilyDay(found: {f.uid(1): [0, 2]}, guesses: {f.uid(1): 1}));
    });
    await pumpHome(tester);
    expect(find.text('The Rivera family'), findsOneWidget);
    nextIs('Guess the family word', 'Guess');
    expect(find.textContaining('guesses left. 2 of'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(person(i), findsOneWidget);
    }
    for (final tile in ['Our word', 'Games', 'Our goal']) {
      expect(find.text(tile), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('tile-done')), findsNothing);
    for (final old in ['TODAY', 'THIS WEEK', 'no guess yet', 'TOWARD THE LANTERN', 'wants to join']) {
      expect(find.textContaining(old), findsNothing, reason: old);
    }
    expect(find.byType(TipBar), findsNothing);
    await shot(tester, 'family_day_one');
  });

  group('one screen, nothing to scroll', () {
    for (final screen in [
      (size: const Size(390, 844), text: 1.0),
      (size: const Size(411, 891), text: 1.15),
      // The A53, with its clock and its three buttons taking room.
      (size: const Size(384, 853), text: 1.15),
    ]) {
      for (final people in [2, 4, 8]) {
        testWidgets('$people people at ${screen.size.width.round()} text ${screen.text}', (tester) async {
          await family(tester, size: people, more: () async {
            await road(1, 0);
            for (var i = 0; i < people; i++) {
              await vote(i, GoalKind.fog);
            }
            await sendGift(1, 0, 'R');
          });
          if (screen.size.width == 384) {
            tester.view.padding = const FakeViewPadding(top: 31, bottom: 48);
            tester.view.viewPadding = const FakeViewPadding(top: 31, bottom: 48);
            addTearDown(tester.view.resetPadding);
            addTearDown(tester.view.resetViewPadding);
          }
          await pumpHome(tester, size: screen.size, text: screen.text);
          await collect(tester);
          expect(tester.takeException(), isNull);
          nextIs('Ryan sent you an\u00a0R!', 'Open');
          expect(tester.getSize(go).height, greaterThanOrEqualTo(WSize.tapTarget));
          expect(position(tester).maxScrollExtent, 0);
          expect(tester.getRect(goal).bottom, lessThanOrEqualTo(tester.getRect(find.byType(HomeTabBar)).top));
          // Everyone stands clear of the card.
          for (var i = 0; i < people; i++) {
            expect(tester.getRect(person(i)).center.dy, lessThan(tester.getRect(next).top));
          }
          await shot(tester, 'family_${people}_${screen.size.width.round()}');
        });
      }
    }
  });

  testWidgets('someone asking to join: a grown-up sees it and can look', (tester) async {
    await family(tester, more: () async => asking(f, 'Pip'));
    await pumpHome(tester);
    nextIs('Pip wants to join', 'Look');
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(find.byType(FamilyOnlineScreen), findsOneWidget);
  });

  testWidgets('someone asking to join: a child is not told', (tester) async {
    await family(tester, size: 2, more: () async {
      // A child joins, then someone else asks.
      final bo = FakeFamilyBackend(f.server);
      await bo.signInAsChild();
      await bo.requestToJoin(
        family: (await bo.findFamily(f.code))!,
        code: f.code,
        me: const MemberInfo(name: 'Bo', colorIndex: 3, level: WordLevel.sprout),
        birthYear: 2020,
        group: AgeGroup.child,
      );
      final now = (await f.members.first.watchFamily(f.id).first)!;
      await f.members.first.approve(f.id, now.requests.single);
      f.members.add(bo);
      await asking(f, 'Pip');
    });
    await pumpHome(tester, phone: 2);
    await collect(tester);
    expect(find.text('The Rivera family'), findsOneWidget);
    expect(find.textContaining('wants to join'), findsNothing);
  });

  testWidgets('a person opens their page, with Visit; yourself, Ask for a letter', (tester) async {
    await family(tester);
    await pumpHome(tester);
    await tester.tap(person(1));
    await tester.pumpAndSettle();
    expect(find.text('Give a letter'), findsOneWidget);
    await tester.tap(find.text("Visit Ryan's village"));
    await tester.pumpAndSettle();
    expect(find.byType(VisitVillageScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('planet-build')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(person(0));
    await tester.pumpAndSettle();
    expect(find.text('Ask for a letter'), findsOneWidget);
  });

  testWidgets('visiting: when their village turns out to stand elsewhere, the view goes to it', (tester) async {
    await family(tester);
    await pumpHome(tester, fakeWords: true);
    await tester.tap(person(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Visit Ryan's village"));
    await tester.pumpAndSettle();
    GlobeViewState globe() => tester.state<GlobeViewState>(find.byType(GlobeView));
    final ryan = f.members[1];
    final old = (await ryan.getLands(f.id))[f.uid(1)]!;
    bool looksAt(Map<int, String> letters) => letters.containsKey(globe().centerCell);
    expect(looksAt(old.letters), isTrue);
    // The copy this phone opened with was old: really it stands 30 rows on.
    final moved = {for (final e in old.letters.entries) e.key - 30 * kPlanetBoard: e.value};
    await ryan.putLand(f.id, FamilyLand(uid: old.uid, slot: old.slot, letters: moved, fog: old.fog));
    await tester.pumpAndSettle();
    expect(looksAt(moved), isTrue);
    // News that changes nothing where you look leaves the view alone.
    final at = globe().centerCell;
    await ryan.putLand(f.id, FamilyLand(uid: old.uid, slot: old.slot, letters: moved, fog: old.fog, farm: true));
    await tester.pumpAndSettle();
    expect(globe().centerCell, at);
  });

  testWidgets('a gift: Open leads to From your family, then the next thing comes', (tester) async {
    await family(tester, more: () => sendGift(1, 0, 'R'));
    await pumpHome(tester);
    nextIs('Ryan sent you an\u00a0R!', 'Open');
    await shot(tester, 'family_gift');
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(find.byType(FromFamilyScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    nextIs('Guess the family word', 'Guess');
  });

  testWidgets('a request: Send gives the letter', (tester) async {
    await family(tester, more: () => f.members[2].setWants(f.id, 'E', today));
    await pumpHome(tester);
    nextIs('Sam needs an\u00a0E', 'Send an\u00a0E');
    await tester.tap(go);
    await tester.pumpAndSettle();
    final notes = (await tester.runAsync(() => f.members[2].watchNotes(f.id, [today]).first))!;
    expect(notes.single.letter, 'E');
    expect(notes.single.to, f.uid(2));
    expect(find.textContaining('needs an'), findsNothing);
  });

  testWidgets('Guess and the word picture both open the family word', (tester) async {
    await family(tester);
    await pumpHome(tester);
    for (final way in [go, find.byKey(const ValueKey('family-word-card'))]) {
      await tester.tap(way);
      await tester.pumpAndSettle();
      expect(find.byType(OnlineFamilyWordScreen), findsOneWidget);
      expect(find.text('Pick a letter'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Our word: a right letter opens its blocks, a wrong one is crossed out, then nothing is left to guess',
      (tester) async {
    await family(tester);
    // The test phone, with its own bar at the top and buttons at the bottom.
    tester.view.padding = const FakeViewPadding(top: 26, bottom: 48);
    addTearDown(tester.view.resetPadding);
    await pumpHome(tester, size: const Size(384, 853), text: 1.1);
    await tester.tap(find.byKey(const ValueKey('family-word-card')));
    await tester.pumpAndSettle();
    final word = familyWordFor(DateTime.now(), words).word;
    final wrong = 'QXZJVK'.split('').firstWhere((l) => !word.contains(l));
    Future<void> guess(String letter) async {
      await tester.tap(find.bySemanticsLabel('Letter $letter'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('word-guess')));
      await tester.pumpAndSettle();
      await tester.runAsync(settle);
      await tester.pumpAndSettle();
    }

    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent, 0);
    await shot(tester, 'word_start');
    await guess(word[0]);
    expect(find.text('Yes! ${word[0]} is in the word!'), findsOneWidget);
    await shot(tester, 'word_yes');
    await tester.tap(find.text('I know it!'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Letter E'));
    await tester.pumpAndSettle();
    await shot(tester, 'word_typing');
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await guess(wrong);
    expect(find.text('No $wrong in this word. Good try!'), findsOneWidget);
    expect(find.text('Now the others can help.'), findsOneWidget);
    expect(find.byKey(const ValueKey('word-guess')), findsNothing);
    await shot(tester, 'word_out');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(go, findsOneWidget);
  });

  testWidgets('Our word and Our goal at a small size with big text, and the goal half way', (tester) async {
    await family(tester, size: 5, more: () async {
      for (var i = 0; i < 5; i++) {
        await vote(i, GoalKind.fog);
      }
      await f.members[1].changeWeek(f.id, weekKeyFor(DateTime.now()),
          (w) => addProgress(w, f.uid(1), {GoalKind.fog: 400}, memberUids: uids(), now: DateTime.now()));
    });
    await pumpHome(tester, size: const Size(360, 640), text: 1.7);
    Future<void> look(Finder tile, String name) async {
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await shot(tester, name);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await look(find.byKey(const ValueKey('family-word-card')), 'word_small');
    await look(goal, 'goal_small');
  });

  testWidgets('the word found: a tick, the days in a row, and the next thing to do', (tester) async {
    await family(tester, played: true, more: () async {
      await changeDay(0, const FamilyDay(solved: true, streak: 3));
    });
    await pumpHome(tester);
    await collect(tester);
    expect(find.text('3 days in a row'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('family-word-card')), matching: find.byKey(const ValueKey('tile-done'))),
        findsOneWidget);
    nextIs("Pick this week's goal", 'Pick');
    await tester.tap(find.byKey(const ValueKey('family-word-card')));
    await tester.pumpAndSettle();
    expect(find.text('You found it together!'), findsOneWidget);
    expect(find.text('3 days in a row'), findsOneWidget);
    expect(find.text('?'), findsNothing);
    await shot(tester, 'word_found');
  });

  testWidgets('all of it done: something to make, say hi to each, then a game', (tester) async {
    await family(tester, size: 2, played: true, more: () async {
      await changeDay(0, const FamilyDay(solved: true, streak: 1));
      await vote(0, GoalKind.fog);
      await vote(1, GoalKind.fog);
    });
    await pumpHome(tester);
    await collect(tester);
    // A hen or a drawing first, in turns by the day; then it waits for Ryan.
    expect(find.descendant(of: next, matching: find.textContaining(RegExp('Hide the hen|Draw'))), findsWidgets);
    await tester.runAsync(() async {
      final (a, b) = (f.uid(0), f.uid(1));
      await f.members[0].createPlay(
          f.id, PlayTurn.hen(id: playId(PlayKind.hen, a, b, 1), from: a, to: b, place: '', x: 30, y: 0));
      await settle();
    });
    await tester.pumpAndSettle();
    nextIs('Say hi to Ryan', 'Say hi');
    await shot(tester, 'family_hello');
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(find.byType(PlotScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await f.members[0].sendNote(
          f.id, FamilyNote(kind: NoteKind.cheer, from: f.uid(0), to: f.uid(1), day: today, at: 2, sticker: 'wow'));
      await settle();
    });
    await tester.pumpAndSettle();
    nextIs('All done for today!', 'Play a game');
    await shot(tester, 'family_done');
  });

  testWidgets('this week: vote, then the goal', (tester) async {
    await family(tester);
    await pumpHome(tester);
    await tester.tap(goal);
    await tester.pumpAndSettle();
    await shot(tester, 'goal_pick');
    expect(find.text('Clear 540 squares of fog'), findsOneWidget);
    expect(find.text('Spell 21 words of 4+ letters'), findsOneWidget);
    await tester.tap(find.text('Build 4 buildings'));
    await tester.pumpAndSettle();
    // On Monday the others still get to pick; after that the first pick decides.
    if (DateTime.now().weekday == DateTime.monday) {
      expect(find.textContaining('Waiting for '), findsOneWidget);
      await shot(tester, 'goal_vote');
      await tester.tap(find.text('Done'));
    } else {
      expect(find.text('Go and help'), findsOneWidget);
      await tester.pageBack();
    }
    await tester.pumpAndSettle();
    // The others vote on their phones: it's decided.
    await tester.runAsync(() async {
      for (var i = 1; i < 3; i++) {
        await vote(i, GoalKind.buildings);
      }
      await settle();
    });
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Our goal: Build 4 buildings, 0 of 4'), findsOneWidget);
    await tester.tap(goal);
    await tester.pumpAndSettle();
    expect(find.text('0 of 4'), findsOneWidget);
    await shot(tester, 'goal_start');
    // The button goes to the village.
    await tester.tap(find.text('Go and help'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byType(InfiniteEstateScreen), findsOneWidget);
  });

  testWidgets('a road, progress, and the goal done: 20 coins once', (tester) async {
    await family(tester, more: () async {
      await road(1, 0);
      for (var i = 0; i < 3; i++) {
        await vote(i, GoalKind.buildings);
      }
      await f.members[1].changeWeek(f.id, weekKeyFor(DateTime.now()),
          (w) => addProgress(w, f.uid(1), {GoalKind.buildings: 2}, memberUids: uids(), now: DateTime.now()));
      f.members[0].setSquare(f.id, const TownSquare(building: 'library', goal: 45));
    });
    await pumpHome(tester);
    // The free Town Square building's card and the road's, in either order.
    await collect(tester);
    expect(find.bySemanticsLabel('Our goal: Build 4 buildings, 2 of 4'), findsOneWidget);
    await shot(tester, 'family_goal');
    await tester.tap(goal);
    await tester.pumpAndSettle();
    await shot(tester, 'goal_half');
    await tester.pageBack();
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    final before = container.read(portfolioProvider).currency;
    expect(before, kRoadCoins + kSquareCoins);

    await tester.runAsync(() async {
      await f.members[2].changeWeek(f.id, weekKeyFor(DateTime.now()),
          (w) => addProgress(w, f.uid(2), {GoalKind.buildings: 2}, memberUids: uids(), now: DateTime.now()));
      await settle();
    });
    await tester.pumpAndSettle();
    expect(find.text('The family did it!'), findsOneWidget);
    expect(container.read(portfolioProvider).currency, before + kGoalCoins);
    await tester.tap(find.text('Collect'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: goal, matching: find.byKey(const ValueKey('tile-done'))), findsOneWidget);
    expect(find.text('The family did it!'), findsNothing);
    await tester.tap(goal);
    await tester.pumpAndSettle();
    expect(find.text('We did it!'), findsOneWidget);
    await shot(tester, 'goal_done');
  });

  testWidgets('the clouds open: the next thing is your pane, which leads to the Great Lantern', (tester) async {
    await family(tester, more: () async {
      await f.members[0].changePlanet(f.id, (p) => p.opened(at: 1));
    });
    await pumpHome(tester);
    // The clouds' own card first.
    expect(find.text('The clouds opened!'), findsOneWidget);
    await collect(tester);
    // Down in the Meadow there is nothing to light yet.
    nextIs('Guess the family word', 'Guess');
    await tester.runAsync(() async {
      final mine = (await f.members[0].getLands(f.id))[f.uid(0)]!;
      const up = (kLanternRow + 20) * kPlanetBoard + kLanternCol;
      await f.members[0].putLand(
          f.id,
          FamilyLand(
              uid: mine.uid, slot: mine.slot, letters: {...mine.letters, up: 'C', up + 1: 'A', up + 2: 'T'}, fog: mine.fog));
      await settle();
    });
    await tester.pumpAndSettle();
    nextIs('Light the Lantern', 'Light it');
    await shot(tester, 'family_clouds_open');
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(find.byType(LanternScreen), findsOneWidget);
    expect(find.text('Go to my pane'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot(tester, 'lantern');
  });

  testWidgets('alone in the family: Invite your family shows the code', (tester) async {
    await family(tester, size: 1);
    await pumpHome(tester);
    nextIs('Invite your family', 'Show the code');
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(find.byType(FamilyCodeScreen), findsOneWidget);
  });

  testWidgets('Extra large text on a small screen: nothing overflows, and all of it can be reached', (tester) async {
    await family(tester, more: () async {
      await road(1, 0);
      await sendGift(1, 0, 'R');
      await asking(f, 'Pip');
    });
    await pumpHome(tester, size: const Size(390, 844), text: 1.45);
    await collect(tester);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(goal);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, 'family_extra_large');
  });
}
