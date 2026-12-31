// spec-19: a whole family playing, one phone at a time, through the real app
// on the fake server. Each phone keeps its own saved data between visits.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart' show wordCheckProvider;
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/game/word_runs.dart' as runs_lib show joinedOnly, settle;
import 'package:namer_app/letterra/globe_view.dart' show GlobeView;
import 'package:namer_app/letterra/port_view.dart' show GoldStarMark;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/main.dart';
import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/family_screens.dart' show VisitVillageScreen;
import 'package:namer_app/screens/family_word_online_screens.dart' show PlotScreen;
import 'package:namer_app/util/theme_notifier.dart';
import 'package:namer_app/village/magic_word.dart' show kMagicWords;
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_save_migration.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';
import 'widget_test.dart' show loadAppFonts;

const _bw = kPlanetBoard;
const _saveKey = 'infiniteEstateVillageSave';

const _cardTitles = ['Neighbours now!', 'Your roads meet!', 'The clouds opened!', 'The family did it!', 'The Lantern shines!'];

/// One person's phone: their sign-in and everything saved on it.
class Phone {
  Phone(this.name, this.backend, this.prefs);

  final String name;
  final FakeFamilyBackend backend;
  Map<String, Object> prefs;

  /// Every family card this phone has shown, in order.
  final List<String> cards = [];
  int coins = 0;

  String get uid => backend.account!.uid;
  VillageSaveData? get save => prefs[_saveKey] == null
      ? null
      : VillageSaveData.fromJson(jsonDecode(prefs[_saveKey] as String) as Map<String, dynamic>);

  Map<int, String> get letters {
    final cells = save?.boardCells ?? const <String?>[];
    return {
      for (var i = 0; i < cells.length; i++)
        if (cells[i] != null) i: cells[i]!,
    };
  }
}

Phone _phone(FakeFamily f, int i, VillageSaveData? village) => Phone(kFamilyNames[i], f.members[i], {
      ...savedMember(f, f.members[i]),
      'reduceMotion': true,
      'homeIntroSeen': true,
      'showTips': false,
      if (village != null) _saveKey: jsonEncode(village.toJson()),
    });

/// Opens the app on [p], answers every card, does [play], waits out the
/// once-a-minute upload and closes the app again.
Future<void> _visit(
  WidgetTester tester,
  Phone p,
  Set<String> words, {
  Future<void> Function(ProviderContainer app)? play,
}) async {
  SharedPreferences.setMockInitialValues(Map.of(p.prefs));
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      wordCheckProvider.overrideWithValue((w) async => words.contains(w)),
      familyBackendFactoryProvider.overrideWithValue((id) async => p.backend),
    ],
    child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
  ));
  await _answerCards(tester, p);
  final app = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
  if (play != null) {
    await play(app);
    await _answerCards(tester, p);
  }
  await tester.pump(const Duration(minutes: 1, seconds: 5));
  await _answerCards(tester, p);
  p.coins = app.read(portfolioProvider).currency;
  expect(tester.takeException(), isNull, reason: p.name);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
  final saved = await SharedPreferences.getInstance();
  p.prefs = {
    for (final k in saved.getKeys())
      k: switch (saved.get(k)!) { final List<Object?> l => l.cast<String>().toList(), final v => v },
  };
}

Future<void> _answerCards(WidgetTester tester, Phone p) async {
  for (var i = 0; i < 12; i++) {
    // The word list was loaded in real time: work waiting on it needs a real
    // moment as well as a frame.
    for (var n = 0; n < 3; n++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pumpAndSettle();
    }
    Finder? button;
    for (final label in ['Later', 'Collect', 'Hooray!']) {
      final found = find.text(label).hitTestable();
      if (found.evaluate().isNotEmpty) {
        button = found.last;
        break;
      }
    }
    if (button == null) return;
    for (final title in _cardTitles) {
      if (find.text(title).evaluate().isNotEmpty) p.cards.add(title);
    }
    await tester.tap(button);
  }
}

Future<void> _openVillage(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('home-build')));
  await tester.pumpAndSettle();
}

Future<void> _leaveVillage(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Drags the rack letter in [rackIndex] onto board square [cell].
Future<void> _place(WidgetTester tester, int rackIndex, int cell) async {
  Finder tile(TileZone zone, int index) => find.byWidgetPredicate(
      (w) => w is GridTileWidget && w.location.zone == zone && w.location.index == index);
  final gesture = await tester.startGesture(tester.getCenter(tile(TileZone.rack, rackIndex)));
  await tester.pump(const Duration(milliseconds: 50));
  await gesture.moveTo(tester.getCenter(tile(TileZone.board, cell)));
  await tester.pump(const Duration(milliseconds: 50));
  await gesture.up();
  await tester.pumpAndSettle();
}

/// A village saved as it stood before it joined a family.
VillageSaveData _village(Map<int, String> letters,
    {int version = VillageSaveData.currentVersion,
    int slot = 0,
    List<String>? rack,
    Set<int> landSlots = const {},
    int cashedOut = 0}) {
  final board = List<String?>.filled(_bw * _bw, null);
  letters.forEach((i, l) => board[i] = l);
  final cells = letters.keys.toList()..sort();
  return VillageSaveData(
    boardCells: board,
    rackCells: rack ?? List<String?>.filled(10, 'Z'),
    pool: List<String>.filled(30, 'Z'),
    dealtLetters: letters.values.toList(),
    lastCashedOutScore: cashedOut,
    saveVersion: version,
    planetSlot: slot,
    landSlots: landSlots,
    cleared: FogMap.empty().clearAround(cells, radius: 6).toBase64(),
    everUsed: cells.toSet(),
    bandsReached: {for (var b = 0; b < 10; b++) b},
    tidiedLoose: true,
  );
}

/// Rows of real words just inland of harbor 0, [width] squares across.
Map<int, String> _bigVillage(Random random, List<String> words, {required int width, required int rows}) {
  final out = <int, String>{};
  final home = harborCell(0);
  for (var row = 0; row < rows; row++) {
    final r = home ~/ _bw - 8 - row * 2;
    var c = home % _bw - width ~/ 2;
    final end = c + width;
    while (true) {
      final word = words[random.nextInt(words.length)];
      if (c + word.length > end) break;
      for (var i = 0; i < word.length; i++) {
        out[r * _bw + c + i] = word[i];
      }
      c += word.length + 1;
    }
  }
  return out;
}

/// Letters as a shape: where they are from their own top left corner.
Set<String> _shape(Map<int, String> letters) {
  if (letters.isEmpty) return {};
  final row = letters.keys.map((i) => i ~/ _bw).reduce(min);
  final col = letters.keys.map((i) => i % _bw).reduce(min);
  return {for (final e in letters.entries) '${e.key ~/ _bw - row},${e.key % _bw - col},${e.value}'};
}

/// spec-41: the same letters turned [quarters] quarter turns counter-clockwise.
Map<int, String> _turned(Map<int, String> letters, int quarters) {
  var out = letters;
  for (var k = 0; k < quarters % 4; k++) {
    out = {for (final e in out.entries) (-(e.key % _bw)) * _bw + e.key ~/ _bw: e.value};
  }
  return out;
}

void main() {
  late Set<String> dictionary;
  setUpAll(() async {
    await loadAppFonts();
    // Loaded here, in real time: the village screen scores with it.
    dictionary = {for (final w in await loadWordList()) w.toUpperCase()};
  });

  void phoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(411, 891);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  test("the server's rules have room for one of every building", () {
    final rules = File('firebase/firestore.rules').readAsStringSync();
    for (final field in ['buildings', 'newBuildings']) {
      final limit = RegExp('data[.]$field[.]size[(][)] <= ([0-9]+)').firstMatch(rules)!.group(1)!;
      expect(int.parse(limit), greaterThanOrEqualTo(kMagicWords.length), reason: field);
    }
  });

  testWidgets('eight people open the new app in any order: every village moves next door whole', (tester) async {
    phoneSize(tester);
    late FakeFamily f;
    late Map<String, dynamic> real;
    final words = dictionary;
    await tester.runAsync(() async {
      f = await fakeFamily(8);
      real = jsonDecode(await File('test/fixtures/pixel_villages_2026_11_28.json').readAsString())
          as Map<String, dynamic>;
    });
    final random = Random(19);
    final short = words.where((w) => w.length >= 3 && w.length <= 7).toList()..sort();
    Map<int, String> fixture(String who) =>
        {for (final e in (real[who] as Map<String, dynamic>).entries) int.parse(e.key): e.value as String};
    final phones = [
      // The two real villages, as they were on the old, smaller planet.
      _phone(f, 0, _village(fixture('ryan'), version: 6)),
      _phone(f, 1, _village(fixture('paul'), version: 6)),
      // Big made-up ones, wider and taller than anyone's so far.
      for (var i = 2; i < 7; i++)
        _phone(f, i, _village(_bigVillage(random, short, width: 30 + i * 8, rows: 3 + i * 2))),
      // Someone who has never built anything.
      _phone(f, 7, null),
    ];
    final beforeLetters = [for (final p in phones) p.letters];
    final counts = [for (final p in phones) p.letters.length];

    // The first one to try has no internet: nothing moves, nothing breaks.
    f.server.offline = true;
    final untouched = phones[3].letters;
    await _visit(tester, phones[3], words);
    expect(phones[3].letters, untouched);
    f.server.offline = false;

    for (final i in [3, 0, 6, 1, 7, 2, 5, 4]) {
      await _visit(tester, phones[i], words);
    }
    final settled = [for (final p in phones) p.letters];
    for (final i in [0, 1, 2, 3, 4, 5, 6, 7]) {
      await _visit(tester, phones[i], words);
    }

    late Map<String, FamilyLand> lands;
    late Map<String, int> slots;
    await tester.runAsync(() async {
      lands = await f.members[0].getLands(f.id);
      slots = await f.members[0].getSlots(f.id);
    });
    expect(slots, {for (var i = 0; i < 8; i++) f.uid(i): slotForJoinIndex(i)!});
    final taken = <int, String>{};
    for (var i = 0; i < 8; i++) {
      final p = phones[i];
      expect(p.cards.where((c) => c == 'Neighbours now!'), hasLength(1), reason: p.name);
      expect(p.letters, settled[i], reason: '${p.name}: a second visit moves nothing');
      if (i == 7) continue;
      final save = p.save!;
      expect(save.planetSlot, slotForJoinIndex(i)!, reason: p.name);
      expect(p.letters.length, counts[i], reason: '${p.name}: every letter');
      // Moved as one piece; on a harbor with a turn (spec-41) turned with it, so
      // every word still reads the same. Harbors 0, 1 and 7 are never turned.
      expect(_shape(p.letters), _shape(_turned(beforeLetters[i], harborTurn(save.planetSlot!))),
          reason: '${p.name}: moved as one piece, turned only by its harbor');
      expect(hasLettersInSea(save, slot: save.planetSlot!), isFalse, reason: p.name);
      for (final cell in p.letters.keys) {
        expect(taken[cell], isNull, reason: '${p.name} stands on ${taken[cell]}');
        taken[cell] = p.name;
      }
      // The family sees these letters, on this harbor.
      final land = lands[p.uid]!;
      expect(land.slot, save.planetSlot, reason: p.name);
      for (final e in land.letters.entries) {
        expect(p.letters[e.key], e.value, reason: p.name);
      }
      // Exactly the words that count go to the family; loose letters stay private.
      // Every word must join the village: a word standing apart isn't sent.
      final read = await tester.runAsync(() async => runs_lib.joinedOnly(
          await runs_lib.settle(save.boardCells, _bw, _bw, (w) async => words.contains(w),
              kept: save.keptRuns, held: save.held, turn: harborTurn(save.planetSlot!)),
          save.boardCells,
          _bw,
          exempt: save.keptBuildings,
          home: harborCell(save.planetSlot!)));
      expect(land.letters.keys.toSet(), {for (final run in read!.settledRuns) ...run.positions}, reason: p.name);
    }
  });

  testWidgets('three people over a day: roads, clouds, the week and the Lantern pay each person once',
      (tester) async {
    phoneSize(tester);
    late FakeFamily f;
    await tester.runAsync(() async => f = await fakeFamily(3));
    final words = {'PEN', 'PEA', 'NET', 'TEA', 'AT'};
    final land = {slotForJoinIndex(0)!, slotForJoinIndex(1)!, slotForJoinIndex(2)!};
    final (nanaSlot, ryanSlot, samSlot) = (slotForJoinIndex(0)!, slotForJoinIndex(1)!, slotForJoinIndex(2)!);
    // Everyone builds only on their own land, so the roads are made where two
    // neighbours' lands meet: Nana's harbor sits between Ryan's and Sam's.
    int? owner(int cell) =>
        landOwner(cell ~/ _bw, cell % _bw, nanaSlot, land) ?? nanaSlot;
    // The row halfway between Nana's harbor and [other]'s, and Nana's last
    // square on it before [other]'s land starts (going [step] across).
    int edge(int other, int step) {
      final a = harborCell(nanaSlot), b = harborCell(other);
      final row = (a ~/ _bw + b ~/ _bw) ~/ 2;
      var col = (a % _bw + b % _bw) ~/ 2;
      while (owner(row * _bw + col) != nanaSlot) {
        col -= step;
      }
      while (owner(row * _bw + col + step) == nanaSlot) {
        col += step;
      }
      return row * _bw + col;
    }

    final east = edge(ryanSlot, 1), west = edge(samSlot, -1);
    // Nana: PEA down from the edge with Ryan, TEA down from the edge with Sam,
    // and one long row joining their A's (every word must join her village).
    expect(east ~/ _bw, west ~/ _bw, reason: 'the two edges are on one row');
    final nanaLetters = {
      east: 'P', east + _bw: 'E', //
      west: 'T', west + _bw: 'E',
      for (var c = west + 2 * _bw; c <= east + 2 * _bw; c++) c: 'A',
    };
    words.add('A' * (east - west + 1));
    // Each road grows out of the builder's own village (every word must join
    // it): Ryan's NET and Sam's NET stand one square from the line.
    final ryanWord = {east + 2: 'N', east + 2 + _bw: 'E', east + 2 + 2 * _bw: 'T'};
    final samWord = {west - 2: 'N', west - 2 + _bw: 'E', west - 2 + 2 * _bw: 'T'};
    for (final c in nanaLetters.keys) {
      expect(owner(c), nanaSlot);
    }
    for (final c in [...ryanWord.keys, east + 1]) {
      expect(owner(c), ryanSlot);
    }
    for (final c in [...samWord.keys, west - 1]) {
      expect(owner(c), samSlot);
    }
    VillageSaveData start(int i, Map<int, String> letters, List<String> rack) => _village(
          letters,
          slot: slotForJoinIndex(i)!,
          landSlots: land,
          rack: [...rack, ...List<String>.filled(10 - rack.length, 'Z')],
          // Nana's long row is worth a lot of growth coins: they aren't what
          // this checks, so they count as paid already.
          cashedOut: 1 << 20,
        );
    final nana = _phone(f, 0, start(0, nanaLetters, []));
    final ryan = _phone(f, 1, start(1, ryanWord, ['E']));
    final sam = _phone(f, 2, start(2, samWord, ['E']));

    Future<void> look(Phone p) => _visit(tester, p, words, play: (_) async {
          await _openVillage(tester);
          await _answerCards(tester, p);
          await _leaveVillage(tester);
        });

    // Nana and Sam have played today, so the clouds wait for both of them.
    await look(nana);
    await look(sam);
    expect([nana.coins, sam.coins], [0, 0]);

    // Ryan puts an E between Nana's P and his own N: PEN, one road.
    await _visit(tester, ryan, words, play: (_) async {
      await _openVillage(tester);
      await _answerCards(tester, ryan);
      // Nana's side of the line takes no letters of Ryan's; his own side does.
      bool canDrop(int cell) => tester
          .widget<GridTileWidget>(find.byWidgetPredicate(
              (w) => w is GridTileWidget && w.location.zone == TileZone.board && w.location.index == cell))
          .canDropAt!(cell);
      expect(owner(east + 3 * _bw), nanaSlot);
      expect(canDrop(east + 3 * _bw), isFalse);
      expect(canDrop(east + 1), isTrue);
      await _place(tester, 0, east + 1);
      await _answerCards(tester, ryan);
      await _leaveVillage(tester);
    });
    expect(ryan.coins, 30);
    expect(ryan.cards, contains('Your roads meet!'));
    expect(f.members[0].planetOf(f.id).wallOpen, isFalse, reason: "Sam isn't joined yet");

    // Sam puts an E between his own N and Nana's T: NET, and everyone is
    // joined.
    await _visit(tester, sam, words, play: (_) async {
      await _openVillage(tester);
      await _answerCards(tester, sam);
      await _place(tester, 0, west - 1);
      await _answerCards(tester, sam);
      await _leaveVillage(tester);
    });
    expect(f.members[0].roadsOf(f.id), hasLength(2));
    expect(f.members[0].planetOf(f.id).wallOpen, isTrue);
    expect(sam.coins, 30 + 50);

    await look(nana);
    await look(ryan);
    // Leaving a village also pays its growth coins (1 per 20 points, since the
    // End button went on 2026-12-07); those are not what this checks.
    for (final (got, want) in [(nana.coins, 30 + 30 + 50), (ryan.coins, 30 + 50), (sam.coins, 30 + 50)]) {
      expect(got, inInclusiveRange(want, want + 3));
    }

    // The week's goal: everyone votes, Sam finishes it.
    for (final p in [nana, ryan, sam]) {
      await _visit(tester, p, words,
          play: (app) async => expect(await app.read(familyOnlineProvider.notifier).voteGoal(GoalKind.words), isTrue));
    }
    await _visit(tester, sam, words,
        play: (app) async => app.read(familyOnlineProvider.notifier).addGoalProgress(words: 40));
    for (final p in [nana, ryan, sam]) {
      await look(p);
    }
    for (final (got, w) in [(nana.coins, 110 + 20), (ryan.coins, 80 + 20), (sam.coins, 80 + 20)]) {
      expect(got, inInclusiveRange(w, w + 3)); // plus any growth coins from leaving a village
    }

    // Each lights their own pane; the third one makes the Lantern shine.
    for (var i = 0; i < 3; i++) {
      final p = [nana, ryan, sam][i];
      await _visit(tester, p, words, play: (app) async {
        final pane = paneCell(slotForJoinIndex(i)!);
        final lit = await app
            .read(familyOnlineProvider.notifier)
            .lightPanes([WordRun('GLOW', [for (var k = 0; k < 4; k++) pane - 3 + k], true)]);
        expect(lit.map((l) => l.owner), [p.uid], reason: p.name);
      });
    }
    expect(f.members[0].planetOf(f.id).lanternLit, isTrue);
    for (final p in [nana, ryan, sam, nana, ryan, sam]) {
      await look(p);
    }
    for (final (got, w) in [(nana.coins, 130 + 100), (ryan.coins, 100 + 100), (sam.coins, 100 + 100)]) {
      expect(got, inInclusiveRange(w, w + 3)); // plus any growth coins from leaving a village
    }
    for (final p in [nana, ryan, sam]) {
      for (final card in _cardTitles) {
        final times = p.cards.where((c) => c == card).length;
        final due = card == 'Your roads meet!' && p == nana ? 2 : 1;
        expect(times, due, reason: '${p.name}: $card');
      }
    }
    // Nobody's own letters changed because of anybody else's.
    expect(nana.letters, nanaLetters);
    expect(ryan.letters, {...ryanWord, east + 1: 'E'});
    expect(sam.letters, {...samWord, west - 1: 'E'});
  });

  testWidgets("letters built on someone else's land go back to the builder's bag", (tester) async {
    phoneSize(tester);
    late FakeFamily f;
    await tester.runAsync(() async => f = await fakeFamily(2));
    const words = {'CAT', 'AT', 'TO'};
    final (nanaSlot, ryanSlot) = (slotForJoinIndex(0)!, slotForJoinIndex(1)!);
    final land = {nanaSlot, ryanSlot};
    // [steps] squares inland of [slot]'s harbor, toward the Lantern.
    int inland(int slot, int steps, [int across = 0]) {
      final h = harborCell(slot);
      final (r, c) = (h ~/ _bw, h % _bw);
      final len = sqrt(pow(250 - r, 2) + pow(250 - c, 2));
      final (dr, dc) = ((250 - r) / len, (250 - c) / len);
      return (r + dr * steps).round() * _bw + (c + dc * steps).round() + across;
    }

    final nanaWord = {inland(nanaSlot, 12): 'C', inland(nanaSlot, 12, 1): 'A', inland(nanaSlot, 12, 2): 'T'};
    final ryanHome = {inland(ryanSlot, 12): 'A', inland(ryanSlot, 12, 1): 'T'};
    final ryanAway = {inland(nanaSlot, 16): 'T', inland(nanaSlot, 16, 1): 'O'};
    for (final c in ryanAway.keys) {
      expect(landOwner(c ~/ _bw, c % _bw, ryanSlot, land), nanaSlot);
    }
    VillageSaveData start(int slot, Map<int, String> letters) =>
        _village(letters, slot: slot, landSlots: land, rack: List<String>.filled(10, 'Z'));
    final nana = _phone(f, 0, start(nanaSlot, nanaWord));
    final ryan = _phone(f, 1, start(ryanSlot, {...ryanHome, ...ryanAway}));

    Future<void> look(Phone p) => _visit(tester, p, words, play: (_) async {
          await _openVillage(tester);
          await _answerCards(tester, p);
          await _leaveVillage(tester);
        });
    await look(nana);
    await look(ryan);

    expect(ryan.letters, ryanHome);
    expect(ryan.save!.bag, containsAll(['T', 'O']));
    expect(nana.letters, nanaWord);
  });

  testWidgets('someone who just joined has their dock and name on the planet at once, and can be visited once they build',
      (tester) async {
    phoneSize(tester);
    late FakeFamily f;
    await tester.runAsync(() async => f = await fakeFamily(1));
    final nana = _phone(f, 0, _village({harborCell(0): 'A', harborCell(0) + 1: 'T'}, slot: 0, landSlots: {0}));
    await _visit(tester, nana, {'AT'});
    // Ryan asks, Nana says yes. Ryan's phone hasn't been opened since.
    await tester.runAsync(() => joined(f, 'Ryan'));
    final ryan = _phone(f, 1, null);
    final slot = slotForJoinIndex(1)!;

    Future<void> toPlanet() async {
      await tester.tap(find.byType(GlobeView));
      await tester.pumpAndSettle();
    }

    Future<void> nanaSeesTheDock() => _visit(tester, nana, {'AT'}, play: (_) async {
          await toPlanet();
          expect(find.bySemanticsLabel("Open Ryan's village"), findsOneWidget);
          expect(find.byKey(ValueKey('globe-harbor-$slot')), findsNothing, reason: 'not "Room for family"');
          tester.widget<GestureDetector>(find.byKey(ValueKey('globe-village-$slot'))).onTap!();
          await tester.pumpAndSettle();
          expect(find.text('Ryan just moved in!'), findsOneWidget);
          await tester.tap(find.text('Say hello'));
          await tester.pumpAndSettle();
          expect(find.byType(PlotScreen), findsOneWidget);
          expect(find.textContaining("Ryan hasn't built anything yet."), findsOneWidget);
          expect(find.text("Visit Ryan's village"), findsNothing);
          await tester.pageBack();
          await tester.pumpAndSettle();
        });
    await nanaSeesTheDock();

    // Ryan opens the game for the first time in the family: the same harbor.
    await _visit(tester, ryan, {'AT'});
    expect((await tester.runAsync(() => f.members[1].getSlots(f.id)))![f.uid(1)], slot);
    await nanaSeesTheDock();
    expect(nana.letters, {harborCell(0): 'A', harborCell(0) + 1: 'T'}, reason: "a new neighbour never moves Nana's words");

    // Ryan's first word: now there is a village to visit.
    final built = _phone(f, 1, _village({harborCell(slot): 'A', harborCell(slot) + _bw: 'T'}, slot: slot, landSlots: {0, slot}));
    await _visit(tester, built, {'AT', 'TA'});
    await _visit(tester, nana, {'AT', 'TA'}, play: (_) async {
      await toPlanet();
      tester.widget<GestureDetector>(find.byKey(ValueKey('globe-village-$slot'))).onTap!();
      await tester.pumpAndSettle();
      expect(find.text('Ryan just moved in!'), findsNothing);
      expect(find.byType(VisitVillageScreen), findsOneWidget);
      expect(find.textContaining("hasn't built anything"), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('an old save that was never built in starts on a clear shore with the gold star', (tester) async {
    phoneSize(tester);
    late FakeFamily f;
    await tester.runAsync(() async {
      f = await fakeFamily(2);
      await f.members[0].claimSlot(f.id);
    });
    // As found on the Samsung: version 2, an empty board, 13 letters in hand.
    final rack = <String?>['A', 'T', ...List<String>.filled(11, 'Z')];
    final old = VillageSaveData(
      boardCells: List<String?>.filled(_bw * _bw, null),
      rackCells: rack,
      pool: List<String>.filled(30, 'Z'),
      dealtLetters: rack.cast<String>(),
      lastCashedOutScore: 0,
      saveVersion: 2,
    );
    // Opened once by the first spec-19 build: moved next door, still all grey.
    final stuck = migrateVillageSave(old, rackSize: 10, planetSlot: 0)
        .copyWith(planetSlot: 1, landSlots: {0, 1}, starStart: false, cleared: FogMap.empty().toBase64());
    for (final (name, save) in [('old', old), ('already moved', stuck)]) {
      final now = moveToHarbor(migrateVillageSave(save, rackSize: 10, planetSlot: save.planetSlot ?? 0), 1);
      expect(now.starStart, isTrue, reason: name);
      expect(FogMap.fromBase64(now.cleared!).isCleared(harborCell(1)), isTrue, reason: name);
      expect(FogMap.fromBase64(now.cleared!).isCleared(harborCell(1) - 6 * _bw), isTrue, reason: name);
      final again = migrateVillageSave(now, rackSize: 10, planetSlot: 1);
      expect(again.cleared, now.cleared, reason: '$name: only once');
    }

    final child = _phone(f, 1, stuck);
    await _visit(tester, child, {'AT'}, play: (_) async {
      await _openVillage(tester);
      await _answerCards(tester, child);
      expect(find.byType(GoldStarMark), findsOneWidget);
      await _place(tester, 0, harborCell(1));
      await _place(tester, 1, harborCell(1) + 1);
      await _answerCards(tester, child);
      await _leaveVillage(tester);
    });
    expect(child.letters, {harborCell(1): 'A', harborCell(1) + 1: 'T'});
    expect(child.save!.starDone, isTrue);
  });

  testWidgets("a shared phone opens on Who's playing and sends nobody's village", (tester) async {
    phoneSize(tester);
    late FakeFamily f;
    await tester.runAsync(() async {
      f = await fakeFamily(2);
      await f.members[0].claimSlot(f.id);
      // The first player's village as another phone of theirs shared it.
      await f.members[0].putLand(f.id, FamilyLand(uid: f.uid(0), slot: 0, letters: {harborCell(0) - 20 * _bw: 'P'}, updated: 7));
    });
    final old = jsonEncode(_village({harborCell(0) - 8 * _bw: 'A', harborCell(0) - 8 * _bw + 1: 'T'}).toJson());
    SharedPreferences.setMockInitialValues({
      'playersData': jsonEncode({
        'players': [
          {'id': 'p1', 'name': 'Nana', 'colorIndex': 0},
          {'id': 'p2', 'name': 'Pip', 'colorIndex': 3},
        ],
        'currentId': 'p1',
        'nextNumber': 3,
      }),
      ...savedMember(f, f.members[0]),
      _saveKey: old,
      'homeIntroSeen': true,
    });
    final app = ProviderContainer(overrides: [
      wordCheckProvider.overrideWithValue((w) async => w == 'AT'),
      familyBackendFactoryProvider.overrideWithValue((id) async => f.members[id == 'p2' ? 1 : 0]),
    ]);
    // As main() does it.
    final ready = loadPlayers(app);
    await tester.pump();
    await ready;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: app,
      child: ChangeNotifierProvider(create: (_) => ThemeNotifier(), child: const MyApp()),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
    }
    expect(find.text('Pip'), findsOneWidget);
    late Map<String, FamilyLand> lands;
    await tester.runAsync(() async => lands = await f.members[0].getLands(f.id));
    expect(lands[f.uid(0)]!.updated, 7, reason: 'nobody has said who is playing');
    expect((await SharedPreferences.getInstance()).getString(_saveKey), old);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
    await tester.pumpAndSettle();
  });

  test('eight phones at the very same moment: one harbor, one road and one payment each', () async {
    final f = await fakeFamily(8);
    // A Monday, so the week's vote waits for everyone whatever day this runs.
    final monday = DateTime.utc(2026, 11, 30, 12);
    SharedPreferences.setMockInitialValues({
      for (var i = 0; i < 8; i++)
        '${i == 0 ? '' : 'p${i + 1}_'}${FamilyOnlineController.prefsKey}':
            savedMember(f, f.members[i])[FamilyOnlineController.prefsKey]!,
    });
    final apps = <ProviderContainer>[];
    final online = <FamilyOnlineController>[];
    for (var i = 0; i < 8; i++) {
      PlayerKeys.prefix = i == 0 ? '' : 'p${i + 1}_';
      final app = ProviderContainer(overrides: [
        currentPlayerIdProvider.overrideWithValue('p${i + 1}'),
        familyOnlineProvider
            .overrideWith((ref) => FamilyOnlineController(backend: Future.value(f.members[i]), clock: () => monday)),
      ]);
      apps.add(app);
      online.add(app.read(familyOnlineProvider.notifier));
      await online[i].ready;
    }
    addTearDown(() {
      PlayerKeys.prefix = '';
      for (final app in apps) {
        app.dispose();
      }
    });
    await settle();

    final harbors = await Future.wait([for (final o in online) o.ensureSlot()]);
    expect(harbors, [for (var i = 0; i < 8; i++) slotForJoinIndex(i)!]);
    await settle();

    await Future.wait([for (final o in online) o.markSeen()]);
    await settle();
    // Everyone reaches both neighbours at once.
    await Future.wait([
      for (var i = 0; i < 8; i++) online[i].makeRoads({f.uid((i + 1) % 8): 'AT', f.uid((i + 7) % 8): 'AT'}),
    ]);
    await settle();
    expect(f.members[0].roadsOf(f.id), hasLength(8));
    expect(f.members[0].planetOf(f.id).wallOpen, isTrue);

    await Future.wait([for (final o in online) o.voteGoal(GoalKind.words)]);
    await settle();
    await Future.wait([for (final o in online) o.addGoalProgress(words: 3)]);
    await Future.wait([for (final o in online) o.addGoalProgress(words: 4)]);
    await settle();
    final week = await f.members[0].getWeek(f.id, weekKeyFor(monday));
    expect(week.picks, hasLength(8));
    expect(week.goal, GoalKind.words);
    expect(week.total, 8 * 7);
    expect(week.done, isTrue);
    final paid = await Future.wait([
      for (final o in online) ...[o.claimGoalCoins(), o.claimGoalCoins()],
    ]);
    expect(paid.where((c) => c > 0), List.filled(8, kGoalCoins));

    await Future.wait([
      for (var i = 0; i < 8; i++)
        online[i].lightPanes([
          WordRun('GLOW', [for (var k = 0; k < 4; k++) paneCell(slotForJoinIndex(i)!) - 3 + k], true),
        ]),
    ]);
    await settle();
    final planet = f.members[0].planetOf(f.id);
    expect(planet.panes.keys.toSet(), {for (var i = 0; i < 8; i++) f.uid(i)});
    expect(planet.lanternLit, isTrue);

    // One leaves; a newcomer takes the free harbor and nobody else moves.
    await online[2].leave();
    await settle();
    final newcomer = await joined(f, 'Cal');
    final slot = await newcomer.claimSlot(f.id);
    expect(slot, slotForJoinIndex(2)!);
    final slots = await f.members[0].getSlots(f.id);
    expect(slots.values.toSet(), hasLength(8));
    for (final i in [0, 1, 3, 4, 5, 6, 7]) {
      expect(slots[f.uid(i)], slotForJoinIndex(i)!);
    }
  });
}
