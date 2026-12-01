// spec-24: what the plain Family page says, worked out from data alone.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_seed.dart' show dailyDateKey;
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/family_page_lines.dart';
import 'package:namer_app/online/helping.dart';
import 'package:namer_app/players/player_summary.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';

/// A square [distance] straight below the Lantern (toward harbor 0).
int _at(int distance, [int across = 0]) => (kLanternRow + distance) * kPlanetBoard + kLanternCol + across;

/// A village saved before spec-22 D (v6), with its fog 3 squares round the
/// letters.
VillageSaveData _v6(Map<int, String> letters) {
  final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
  letters.forEach((i, l) => board[i] = l);
  return VillageSaveData(
    boardCells: board,
    rackCells: List<String?>.filled(10, 'A'),
    pool: const [],
    dealtLetters: letters.values.toList(),
    lastCashedOutScore: 0,
    saveVersion: 6,
    planetSlot: 0,
    cleared: FogMap.empty().clearAround(letters.keys.toList(), radius: 3).toBase64(),
  );
}

void main() {
  group('how far someone has climbed', () {
    test('nothing: no region', () {
      expect(regionOf(), isNull);
      expect(regionOf(fog: FogMap.empty()), isNull);
    });

    test('letters only', () {
      expect(regionOf(letters: [_at(215)]), Band.sunnyShore);
      expect(regionOf(letters: [_at(215), _at(Band.meadow.outerEdge)]), Band.meadow);
      expect(regionOf(letters: [_at(Band.ruinHills.outerEdge)]), Band.ruinHills);
      expect(regionOf(letters: [_at(5)]), Band.northPeak);
    });

    test('fog only: the cleared square nearest the Lantern counts', () {
      final fog = FogMap.empty().clearAround([_at(Band.meadow.outerEdge + 2)], radius: 3);
      expect(regionOf(fog: fog), Band.meadow);
      expect(regionOf(fog: FogMap.empty().clearAround([_at(210)])), Band.sunnyShore);
    });

    test('both: whichever is further up', () {
      final fog = FogMap.empty().clearCells([_at(Band.whisperWoods.outerEdge)]);
      expect(regionOf(fog: fog, letters: [_at(210)]), Band.whisperWoods);
      expect(regionOf(fog: fog, letters: [_at(Band.echoMountains.outerEdge)]), Band.echoMountains);
    });

    test('the Deep is not a region', () {
      expect(regionOf(letters: [_at(kShoreEdge + 5)]), isNull);
    });

    test('a shared land is read from its own fog and letters', () {
      final land = FamilyLand(
        uid: 'a',
        slot: 0,
        letters: {_at(212): 'C'},
        fog: FogMap.empty().clearCells([_at(Band.ribbonRiver.outerEdge)]).toBase64(),
      );
      expect(landRegion(land), Band.ribbonRiver);
      expect(landRegion(land), Band.ribbonRiver);
      expect(landRegion(const FamilyLand(uid: 'b', slot: 1)), isNull);
    });

    test("Ryan's and Paul's real villages (Pixel, 2026-11-28)", () {
      final real =
          jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
      final found = <Band?>[];
      for (final who in real.keys) {
        final letters = {
          for (final e in (real[who] as Map<String, dynamic>).entries) int.parse(e.key): e.value as String,
        };
        // Saved before the planet grew: read after the move out to its harbor.
        found.add(savedRegion(_v6(letters), rackSize: 10));
      }
      expect(found, [Band.meadow, Band.meadow]);
    });

    test('every region has a short name', () {
      expect([for (final b in Band.values.where((b) => b != Band.deep)) shortRegionName(b)],
          ['Peak', 'Cloud Cap', 'Mountains', 'Hills', 'River', 'Woods', 'Meadow', 'Shore']);
    });

    test('reaching a region includes everything past it', () {
      expect(hasReached(null, Band.ruinHills), isFalse);
      expect(hasReached(Band.ribbonRiver, Band.ruinHills), isFalse);
      expect(hasReached(Band.ruinHills, Band.ruinHills), isTrue);
      expect(hasReached(Band.cloudCap, Band.ruinHills), isTrue);
    });
  });

  group("a person's line", () {
    const members = [
      OnlineMember(uid: 'n', name: 'Nana', colorIndex: 0, level: WordLevel.wordsmith, adult: true),
      OnlineMember(uid: 'me', name: 'Ryan', colorIndex: 1, level: WordLevel.wordsmith, adult: true),
      OnlineMember(uid: 's', name: 'Sam', colorIndex: 2, level: WordLevel.sprout, adult: false),
    ];
    const regions = {'me': Band.meadow, 'n': Band.ruinHills, 's': Band.whisperWoods};
    const day = '2026-11-30';

    FamilyNote gift(String id, String letter, {String from = 'n', String to = 'me'}) =>
        FamilyNote(id: id, kind: NoteKind.gift, from: from, to: to, day: day, at: 0, letter: letter);
    FamilyNote cheer(String id) =>
        FamilyNote(id: id, kind: NoteKind.cheer, from: 'n', to: 'me', day: day, at: 0, sticker: 'wow');

    List<PersonLine> lines({
      List<OnlineMember> who = members,
      List<FamilyNote> notes = const [],
      Set<String> seen = const {},
      FamilyDay today = const FamilyDay(),
      bool playedHere = false,
      Map<String, Band?> far = regions,
    }) =>
        familyLines(
            me: 'me',
            members: who,
            regions: far,
            notes: notes,
            seen: seen,
            day: today,
            dayKey: day,
            playedHere: playedHere);

    OnlineMember asking(OnlineMember m, String letter) => m.copyWith(wants: letter, wantsOn: day);

    test('you first, then the others as they joined', () {
      final l = lines(today: const FamilyDay(found: {'s': [0]}), playedHere: true);
      expect([for (final p in l) p.name], ['Me', 'Nana', 'Sam']);
      expect([for (final p in l) p.text], [
        'Meadow · played today',
        'Ruin Hills · not played yet',
        'Whisper Woods · played today',
      ]);
      expect(l.every((p) => p.button == PersonButton.none && !p.waiting), isTrue);
    });

    test('a finished Daily shared by their phone says they played', () {
      final l = lines(who: [members[1], members[2].copyWith(playedDay: day)]);
      expect(l[1].text, 'Whisper Woods · played today');
    });

    test('no land shared yet: only played or not', () {
      expect(lines(far: const {})[1].text, 'Not played yet');
      expect(lines(far: const {}, notes: [gift('g', 'R')])[1].text, 'Sent you an R');
    });

    test('a new gift, a new cheer, several', () {
      final nana = lines(notes: [gift('g', 'R')])[1];
      expect(nana.text, 'Ruin Hills · sent you an R');
      expect(nana.button, PersonButton.open);
      expect(nana.waiting, isTrue);
      expect(lines(notes: [cheer('c')])[1].text, 'Ruin Hills · cheered you');
      expect(lines(notes: [gift('g', 'R'), gift('h', 'B'), cheer('c')])[1].text,
          'Ruin Hills · sent you 3 things');
    });

    test("looked at: the arrow is back; someone else's gifts are not yours", () {
      final seen = lines(notes: [gift('g', 'R')], seen: {'g'})[1];
      expect(seen.button, PersonButton.none);
      expect(seen.text, 'Ruin Hills · not played yet');
      expect(lines(notes: [gift('g', 'R', to: 's')])[1].button, PersonButton.none);
    });

    test('a request: Send, or the arrow with no letters left', () {
      final who = [members[0], members[1], asking(members[2], 'E')];
      var sam = lines(who: who)[2];
      expect(sam.text, 'Whisper Woods · needs an E');
      expect(sam.button, PersonButton.send);
      expect(sam.letter, 'E');
      final spent = [for (var i = 0; i < kGiftsPerDay; i++) gift('x$i', 'A', from: 'me', to: 'n')];
      sam = lines(who: who, notes: spent)[2];
      expect(sam.text, 'Whisper Woods · needs an E');
      expect(sam.button, PersonButton.none);
      expect(sam.waiting, isTrue);
    });

    test('a gift comes before a request; once seen the request shows', () {
      final who = [asking(members[0], 'B'), members[1], members[2]];
      var nana = lines(who: who, notes: [gift('g', 'R')])[1];
      expect(nana.button, PersonButton.open);
      nana = lines(who: who, notes: [gift('g', 'R')], seen: {'g'})[1];
      expect(nana.button, PersonButton.send);
      expect(nana.text, 'Ruin Hills · needs a B');
    });

    test('your own line says what you asked for, until someone sends it', () {
      final who = [members[0], asking(members[1], 'E'), members[2]];
      final me = lines(who: who)[0];
      expect(me.text, 'Meadow · you asked for an E');
      expect(me.button, PersonButton.none);
      expect(me.waiting, isFalse);
      expect(lines(who: who, notes: [gift('g', 'E', from: 's', to: 'me')])[0].text, 'Meadow · not played yet');
    });
  });

  group('the family word card', () {
    ({String line, WordButton button}) card({
      bool solved = false,
      bool played = false,
      bool onePhone = false,
      Map<String, List<int>> found = const {},
    }) =>
        familyWordCard(
            solved: solved,
            played: played,
            onePhone: onePhone,
            found: found,
            me: 'me',
            nameOf: (id) => const {'n': 'Nana', 's': 'Sam'}[id]);

    test('the four rows online', () {
      expect(card(), (line: 'Play your puzzle to find your letters.', button: WordButton.play));
      expect(card(found: {'n': [0, 2]}), (line: 'Nana found 2 letters. Your turn!', button: WordButton.play));
      expect(card(found: {'n': [0]}).line, 'Nana found 1 letter. Your turn!');
      expect(card(found: {'n': [0, 2], 's': [3]}).line, 'Your family found 3 letters. Your turn!');
      expect(card(found: {'gone': [1]}).line, 'Your family found 1 letter. Your turn!');
      expect(card(found: {'n': []}).line, 'Play your puzzle to find your letters.');
      expect(card(played: true), (line: 'Waiting for the family to play.', button: WordButton.guess));
      expect(card(solved: true), (line: 'Found together!', button: WordButton.none));
      expect(card(solved: true, played: true).button, WordButton.none);
    });

    test('one phone: Play, Pass, then nothing', () {
      expect(card(onePhone: true).button, WordButton.play);
      expect(card(onePhone: true, played: true),
          (line: 'Pass the phone on to find more letters.', button: WordButton.pass));
      expect(card(onePhone: true, solved: true).button, WordButton.none);
    });
  });

  test('someone asking to join', () {
    expect(joinLine(const []), isNull);
    expect(joinLine(const ['Pip']), 'Pip wants to join');
    expect(joinLine(const ['Pip', 'Bo']), '2 people want to join');
  });

  test('what you have looked at is remembered, for you alone', () async {
    final f = await fakeFamily(3);
    SharedPreferences.setMockInitialValues({
      ...savedMember(f, f.members[0]),
      'p2_${FamilyOnlineController.prefsKey}': savedMember(f, f.members[1]).values.single,
    });
    Future<FamilyOnlineController> phone(int i) async {
      final c = FamilyOnlineController(backend: Future.value(f.members[i]), prefix: i == 0 ? '' : 'p2_');
      await c.ready;
      await settle();
      return c;
    }

    final today = dailyDateKey(DateTime.now());
    await f.members[2].sendNote(
        f.id, FamilyNote(kind: NoteKind.gift, from: f.uid(2), to: f.uid(0), day: today, at: 1, letter: 'R'));
    await f.members[2].sendNote(
        f.id, FamilyNote(kind: NoteKind.cheer, from: f.uid(2), to: f.uid(1), day: today, at: 2, sticker: 'wow'));
    var first = await phone(0);
    expect(first.state.seenNotes, isEmpty);
    await first.markNotesSeen();
    final mine = first.state.notes.where((n) => n.to == f.uid(0)).map((n) => n.id).toSet();
    expect(mine, hasLength(1));
    expect(first.state.seenNotes, mine);
    first.dispose();

    // Still seen after a restart; the other player on the phone has their own.
    first = await phone(0);
    expect(first.state.seenNotes, mine);
    final second = await phone(1);
    expect(second.state.seenNotes, isEmpty);
    first.dispose();
    second.dispose();
  });

  test("a player on this phone: their region comes from their village", () async {
    final fog = FogMap.empty().clearCells([_at(Band.whisperWoods.outerEdge)]);
    SharedPreferences.setMockInitialValues({
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
        boardCells: List<String?>.filled(kPlanetBoard * kPlanetBoard, null)..[_at(212)] = 'A',
        rackCells: List<String?>.filled(10, 'A'),
        pool: const [],
        dealtLetters: const [],
        lastCashedOutScore: 0,
        planetSlot: 0,
        cleared: fog.toBase64(),
      ).toJson()),
    });
    final first = await PlayerSummary.load(const Player(id: 'p1', name: 'Me', colorIndex: 0), DateTime.now());
    expect(first.region, Band.whisperWoods);
    final other = await PlayerSummary.load(const Player(id: 'p2', name: 'Leo', colorIndex: 1), DateTime.now());
    expect(other.region, isNull);
  });
}
