// spec-24: the plain online Family tab: today's word, a line for each person,
// this week and the card toward the Lantern, under The Climb, at the Samsung's
// text size.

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
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/family_online_screens.dart';
import 'package:namer_app/screens/family_page.dart';
import 'package:namer_app/screens/family_screens.dart';
import 'package:namer_app/screens/family_word_online_screens.dart';
import 'package:namer_app/screens/helping_screens.dart';
import 'package:namer_app/screens/lantern_screens.dart';
import 'package:namer_app/screens/square_art.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/ui/chunky_button.dart';
import 'package:namer_app/ui/home_nav.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/ui/wallpaper.dart';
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
    if (_preview) await _loadIcons();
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
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('preview/$name.png'));
  }

  Finder person(int i) => find.byKey(ValueKey('person-${f.uid(i)}'));
  Finder inPage(Finder finder) => find.descendant(of: find.byType(FamilyPageView), matching: finder);

  /// Scrolls to [finder] (the lines are under The Climb), then taps it.
  Future<void> tapShown(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
  }

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(inPage(find.byType(Scrollable)).first).position;

  /// Nothing on the Family tab overflows, and scrolled down (The Climb sits
  /// on top since 2026-12-21) the last card ends above the tab bar.
  Future<void> fitsOneScreen(WidgetTester tester, Finder lowest, String why) async {
    expect(tester.takeException(), isNull, reason: why);
    await tester.drag(inPage(find.byType(Scrollable)).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: why);
    expect(tester.getRect(lowest).bottom, lessThanOrEqualTo(tester.getRect(find.byType(HomeTabBar)).top), reason: why);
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

  testWidgets('title, word, a line each and this week; nothing from the old page', (tester) async {
    await family(tester, more: () async {
      await changeDay(1, FamilyDay(found: {f.uid(1): [0, 2]}, guesses: {f.uid(1): 1}));
    });
    await pumpHome(tester);
    expect(find.text('The Rivera family'), findsOneWidget);
    expect(find.text("TODAY'S FAMILY WORD"), findsOneWidget);
    expect(find.textContaining('guesses left. 2 of'), findsOneWidget);
    expect(inPage(find.text('Guess')), findsOneWidget);
    expect(find.text('Me'), findsNWidgets(2)); // the tab and your line
    expect(find.text('Meadow · no guess yet'), findsNWidgets(2));
    expect(find.text('Meadow · guessed today'), findsOneWidget);
    expect(tester.getRect(person(0)).top, lessThan(tester.getRect(person(1)).top));
    expect(tester.getRect(person(1)).top, lessThan(tester.getRect(person(2)).top));
    expect(find.text('Pick our family goal'), findsOneWidget);
    expect(find.text('+20 coins each when done'), findsOneWidget);
    expect(find.byKey(const ValueKey('toward-the-lantern')), findsNothing);
    expect(find.textContaining('wants to join'), findsNothing);
    for (final old in ['Joined:', 'squares apart', 'Family map', 'Cheer someone', 'FROM YOUR FAMILY']) {
      expect(find.textContaining(old), findsNothing, reason: old);
    }
    expect(find.byTooltip('From your family'), findsNothing);
    expect(find.bySemanticsLabel('The Great Lantern'), findsNothing);
    expect(find.byType(SquareBuildingArt), findsNothing);
    // The letter pattern behind the page (Ryan, 2026-12-10; spec-24 had none).
    expect(find.byWidgetPredicate((w) => w is Wallpaper && w.kind == WallpaperKind.pattern), findsWidgets);
    expect(find.byType(TipBar), findsNothing);
    fitsOneScreen(tester, find.text('+20 coins each when done'), 'day one');
    await shot(tester, 'family_day_one');
  });

  group('one screen', () {
    for (final screen in [(size: const Size(390, 844), text: 1.0), (size: const Size(411, 891), text: 1.15)]) {
      for (final people in [2, 4, 8]) {
        testWidgets('$people people at ${screen.size.width.round()} text ${screen.text}', (tester) async {
          await family(tester, size: people, more: () async {
            await road(1, 0);
            for (var i = 0; i < people; i++) {
              await vote(i, GoalKind.fog);
            }
            await sendGift(1, 0, 'R');
            // Two people with every card there is, the join card too.
            if (people == 2) await asking(f, 'Pip');
          });
          await pumpHome(tester, size: screen.size, text: screen.text);
          await collect(tester);
          expect(find.text('Pip wants to join'), people == 2 ? findsOneWidget : findsNothing);
          // Every button on the page is big enough to tap.
          for (final button in inPage(find.byType(ChunkyButton)).evaluate()) {
            expect(tester.getSize(find.byWidget(button.widget)).height, greaterThanOrEqualTo(WSize.tapTarget));
          }
          final last = find.byKey(const ValueKey('toward-the-lantern'));
          expect(last, findsOneWidget);
          await fitsOneScreen(tester, last, '$people people');
          await shot(tester, 'family_${people}_${screen.size.width.round()}');
        });
      }
    }
  });

  testWidgets('eight people: two names a line, short regions, a red dot', (tester) async {
    await family(tester, size: 8, more: () => sendGift(1, 0, 'R'));
    await pumpHome(tester);
    expect(find.text('Meadow'), findsNWidgets(8));
    // only The Climb's "0 of 8 played today", none on the lines
    expect(find.textContaining('played'), findsOneWidget);
    expect(find.text('Open'), findsNothing);
    expect(tester.getRect(person(0)).top, tester.getRect(person(1)).top);
    expect(find.byKey(ValueKey('waiting-${f.uid(1)}')), findsOneWidget);
    expect(find.byKey(ValueKey('waiting-${f.uid(2)}')), findsNothing);
    // Without a dot: their page. With one: what is waiting.
    await tester.tap(person(2));
    await tester.pumpAndSettle();
    expect(find.byType(PlotScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(person(1));
    await tester.pumpAndSettle();
    expect(find.byType(FromFamilyScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('waiting-${f.uid(1)}')), findsNothing);
  });

  testWidgets('someone asking to join: a grown-up sees it and can look', (tester) async {
    await family(tester, more: () async => asking(f, 'Pip'));
    await pumpHome(tester);
    expect(find.text('Pip wants to join'), findsOneWidget);
    await tester.tap(find.text('Look'));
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

  testWidgets('a person opens their page, with Visit; your own line, Ask for a letter', (tester) async {
    await family(tester);
    await pumpHome(tester);
    await tapShown(tester, find.text('Ryan').last);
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
    await tapShown(tester, find.text('Ryan').last);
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

  testWidgets('a gift: Open leads to From your family, then the arrow is back', (tester) async {
    await family(tester, more: () => sendGift(1, 0, 'R'));
    await pumpHome(tester);
    expect(find.text('Meadow · sent you an R'), findsOneWidget);
    await shot(tester, 'family_gift');
    await tapShown(tester, find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(FromFamilyScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsNothing);
    expect(find.textContaining('sent you'), findsNothing);
  });

  testWidgets('a request: Send gives the letter', (tester) async {
    await family(tester, more: () => f.members[2].setWants(f.id, 'E', today));
    await pumpHome(tester);
    expect(find.text('Meadow · needs an E'), findsOneWidget);
    await tapShown(tester, find.text('Send'));
    await tester.pumpAndSettle();
    final notes = (await tester.runAsync(() => f.members[2].watchNotes(f.id, [today]).first))!;
    expect(notes.single.letter, 'E');
    expect(notes.single.to, f.uid(2));
    expect(find.text('Send'), findsNothing);
    expect(find.textContaining('needs an'), findsNothing);
  });

  testWidgets('Guess opens the family word game', (tester) async {
    await family(tester);
    await pumpHome(tester);
    expect(find.text('2 guesses left. 0 of', skipOffstage: false).evaluate().isEmpty, isTrue);
    expect(find.textContaining('2 guesses left'), findsOneWidget);
    await tester.tap(inPage(find.text('Guess')));
    await tester.pumpAndSettle();
    expect(find.byType(OnlineFamilyWordScreen), findsOneWidget);
    expect(find.text('Pick a letter'), findsOneWidget);
  });

  testWidgets('Guess and the card open the family word page', (tester) async {
    await family(tester, played: true);
    await pumpHome(tester);
    await tester.tap(find.text('Guess'));
    await tester.pumpAndSettle();
    expect(find.byType(OnlineFamilyWordScreen), findsOneWidget);
    expect(find.text('The family map'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text("TODAY'S FAMILY WORD"));
    await tester.pumpAndSettle();
    expect(find.byType(OnlineFamilyWordScreen), findsOneWidget);
  });

  testWidgets('the word found: no button, and the days in a row', (tester) async {
    await family(tester, played: true, more: () async {
      await changeDay(0, const FamilyDay(solved: true, streak: 3));
    });
    await pumpHome(tester);
    await collect(tester);
    expect(find.text('Found together!'), findsOneWidget);
    expect(find.text('3 days in a row'), findsOneWidget);
    expect(find.text('Guess'), findsNothing);
    expect(inPage(find.text('Guess')), findsNothing);
  });

  testWidgets('this week: vote, then the goal', (tester) async {
    // The vote stays open through Monday (UTC); after that one pick decides it
    // once the others have had their say or the day is over.
    final monday = DateTime.now().toUtc().weekday == DateTime.monday;
    await family(tester);
    await pumpHome(tester);
    await tapShown(tester, find.text('Vote'));
    await tester.pumpAndSettle();
    expect(find.text('Clear 540 squares of fog'), findsOneWidget);
    expect(find.text('Spell 21 words of 4+ letters'), findsOneWidget);
    await tester.tap(find.text('Build 4 buildings'));
    await tester.pumpAndSettle();
    await shot(tester, 'goal_vote');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    if (monday) {
      expect(find.text('1 of 3 voted'), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);
    }
    // The others vote on their phones: it's decided.
    await tester.runAsync(() async {
      for (var i = 1; i < 3; i++) {
        await vote(i, GoalKind.buildings);
      }
      await settle();
    });
    await tester.pumpAndSettle();
    expect(find.text('Build 4 buildings'), findsOneWidget);
    expect(find.text('0 of 4'), findsOneWidget);
    expect(find.text('Change'), findsNothing);
  });

  testWidgets("this week's card, in each state", (tester) async {
    var taps = 0;
    Future<void> card(FamilyWeek? week) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: FamilyWeekCard(week: week, me: 'a', members: const ['a', 'b', 'c'], onTap: () => taps++),
          ),
        ));
    await card(null);
    expect(find.text("This week's goal is on its way."), findsOneWidget);
    await card(const FamilyWeek(week: 'w'));
    expect(find.text('Pick our family goal'), findsOneWidget);
    expect(find.text('+20 coins each when done'), findsOneWidget);
    await tapShown(tester, find.text('Vote'));
    expect(taps, 1);
    await card(const FamilyWeek(week: 'w', picks: {'a': GoalKind.fog}));
    expect(find.text('1 of 3 voted'), findsOneWidget);
    expect(find.text('Change'), findsOneWidget);
    const going = FamilyWeek(
        week: 'w',
        goal: GoalKind.fog,
        target: 300,
        progress: {
          'a': {GoalKind.fog: 186}
        });
    await card(going);
    expect(find.text('Clear 300 squares of fog'), findsOneWidget);
    expect(find.text('186 of 300'), findsOneWidget);
    await tester.tap(find.text('186 of 300'));
    expect(taps, 2);
    await card(going.copyWith(done: true));
    expect(find.text('Done! +20 coins each'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 1);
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
    expect(find.text('Me and Ryan have a road'), findsOneWidget);
    expect(find.text("Sam doesn't have one yet."), findsOneWidget);
    expect(find.text('2 of 4'), findsOneWidget);
    expect(find.textContaining('Ryan 2'), findsNothing); // no shares
    await shot(tester, 'family_goal');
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
    expect(find.text('Done! +20 coins each'), findsOneWidget);
    expect(find.text('The family did it!'), findsNothing);
  });

  testWidgets('the clouds open: the card leads to the Great Lantern', (tester) async {
    await family(tester, more: () async {
      await f.members[0].changePlanet(f.id, (p) => p.opened(at: 1));
    });
    await pumpHome(tester);
    // The clouds' own card first.
    expect(find.text('The clouds opened!'), findsOneWidget);
    await collect(tester);
    expect(find.text('Great Lantern: 0 of 3 lit'), findsOneWidget);
    expect(find.text('3 panes are still dark.'), findsOneWidget);
    await shot(tester, 'family_clouds_open');
    await tapShown(tester, find.text('Great Lantern: 0 of 3 lit'));
    await tester.pumpAndSettle();
    expect(find.byType(LanternScreen), findsOneWidget);
    expect(find.text('Go to my pane'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot(tester, 'lantern');
  });

  testWidgets('alone in the family: Invite your family shows the code', (tester) async {
    await family(tester, size: 1);
    await pumpHome(tester);
    await tapShown(tester, find.text('Invite your family'));
    await tester.pumpAndSettle();
    expect(find.byType(FamilyCodeScreen), findsOneWidget);
  });

  testWidgets('Extra large text on a small screen: it scrolls, and nothing overflows', (tester) async {
    await family(tester, more: () async {
      await road(1, 0);
      await sendGift(1, 0, 'R');
      await asking(f, 'Pip');
    });
    await pumpHome(tester, size: const Size(390, 844), text: 1.45);
    await collect(tester);
    expect(tester.takeException(), isNull);
    expect(position(tester).maxScrollExtent, greaterThan(0));
    await tester.ensureVisible(find.byKey(const ValueKey('toward-the-lantern')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await shot(tester, 'family_extra_large');
  });
}
