// Plays a family of eight against LOCAL Firebase test servers, through the
// app's real server code (FirebaseFamilyBackend) and the real rules. It only
// ever talks to the demo project on this computer, never the family's server.
//
// Not part of `flutter test`: it runs on the Android simulator. See README.md
// beside this file.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/fair/big_balloon.dart';
import 'package:namer_app/fair/bottle_words.dart';
import 'package:namer_app/fair/helter_skelter.dart';
import 'package:namer_app/fair/picture_post.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/fair/word_bridge.dart';
import 'package:namer_app/game/word_runs.dart' show WordRun;
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/firebase_family_backend.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/village/magic_word.dart' show kMagicWords;
import 'package:namer_app/villagers/planet_news.dart' show NewsWeek;

const _host = String.fromEnvironment('TEST_HOST', defaultValue: '10.0.2.2');
const _authPort = 9099;
const _dbPort = 8089;

/// A "demo-" project only exists on the local test servers.
const _project = 'demo-mr-wordler';

const _today = '2026-11-30';
const _yesterday = '2026-11-29';

int _passed = 0, _failed = 0;

void _log(String line) {
  // ignore: avoid_print
  print('CHECK $line');
}

/// [body] must work.
Future<void> check(String name, Future<void> Function() body) async {
  try {
    await body().timeout(const Duration(seconds: 40));
    _passed++;
    _log('ok    $name');
  } catch (e) {
    _failed++;
    final text = '$e'.replaceAll('\n', ' ');
    _log('FAIL  $name: ${text.length > 300 ? text.substring(0, 300) : text}');
  }
}

/// [write] for the first four one after another, then for the rest at the
/// very same moment, so a rules problem and a crowding problem show apart.
/// Anything that failed is written again afterwards so later checks can run.
Future<void> turnsThenCrowd(String what, List<Person> people, Future<void> Function(Person p) write) async {
  final missed = <Person>[];
  Future<void> one(Person p) async {
    try {
      await write(p);
    } catch (_) {
      missed.add(p);
      rethrow;
    }
  }

  await check('$what: four in turn', () async {
    for (final p in people.take(4)) {
      await one(p);
    }
  });
  await check('$what: ${people.length - 4} at the same moment',
      () => Future.wait([for (final p in people.skip(4)) one(p)]));
  for (final p in missed) {
    try {
      await write(p);
    } catch (_) {}
  }
}

/// The server's rules must refuse [body].
Future<void> refused(String name, Future<Object?> Function() body) => check('refused: $name', () async {
      try {
        await body();
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') return;
        rethrow;
      }
      throw StateError('the server allowed it');
    });

void expectThat(bool ok, String what) {
  if (!ok) throw StateError('expected $what');
}

/// Waits for [stream] to show what [test] is looking for.
Future<T> seen<T>(Stream<T> stream, bool Function(T value) test) =>
    stream.firstWhere(test).timeout(const Duration(seconds: 20));

/// One person with their own sign-in, like one phone.
class Person {
  Person(this.name, this.adult, this.db, this.backend);

  final String name;
  final bool adult;
  final FirebaseFirestore db;
  final FirebaseFamilyBackend backend;

  String get uid => backend.account!.uid;
  MemberInfo get info => MemberInfo(name: name, colorIndex: name.length % 6, level: WordLevel.wordsmith);
}

Future<Map<String, dynamic>> _fetchJson(String url) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(Uri.parse(url))).close();
    return jsonDecode(await response.transform(utf8.decoder).join()) as Map<String, dynamic>;
  } finally {
    client.close();
  }
}

Future<Person> person(int n, String name, {required bool adult}) async {
  final app = await Firebase.initializeApp(
    name: 'player_m$n',
    options: const FirebaseOptions(
        apiKey: 'demo-key', appId: '1:1234567890:android:abcdef', messagingSenderId: '1234567890', projectId: _project),
  );
  await FirebaseAuth.instanceFor(app: app).useAuthEmulator(_host, _authPort);
  final db = FirebaseFirestore.instanceFor(app: app)..useFirestoreEmulator(_host, _dbPort);
  final backend = await FirebaseFamilyBackend.forPlayer('m$n');
  expectThat(app.options.projectId == _project, 'the demo project');
  await backend.signOut();
  if (adult) {
    // A grown-up signs in with an emailed link; the test server keeps it.
    final email = '${name.toLowerCase()}@example.com';
    await backend.sendEmailLink(email);
    final codes = await _fetchJson('http://$_host:$_authPort/emulator/v1/projects/$_project/oobCodes');
    final link = (codes['oobCodes'] as List).cast<Map<String, dynamic>>().lastWhere((c) => c['email'] == email);
    await backend.finishEmailLink(email: email, link: link['oobLink'] as String);
  } else {
    await backend.signInAsChild();
  }
  await backend.saveProfile(birthYear: adult ? 1980 : 2018, group: adult ? AgeGroup.adult : AgeGroup.child);
  return Person(name, adult, db, backend);
}

Future<OnlineFamily> familyAs(Person p, String fid, [bool Function(OnlineFamily f)? test]) async =>
    (await seen<OnlineFamily?>(p.backend.watchFamily(fid), (f) => f != null && (test == null || test(f))))!;

/// [p] asks to join and [grownUp] says yes.
Future<void> joinFamily(Person p, Person grownUp, String fid, String code) async {
  final preview = (await p.backend.findFamily(code))!;
  await p.backend.requestToJoin(
      family: preview,
      code: code,
      me: p.info,
      birthYear: p.adult ? 1980 : 2018,
      group: p.adult ? AgeGroup.adult : AgeGroup.child);
  await seen(p.backend.watchRequest(fid), (s) => s == RequestStatus.waiting);
  final family = await familyAs(grownUp, fid, (f) => f.requests.any((r) => r.uid == p.uid));
  await grownUp.backend.approve(fid, family.requests.firstWhere((r) => r.uid == p.uid));
  await seen(p.backend.watchRequest(fid), (s) => s == RequestStatus.accepted);
}

/// A village far bigger than anyone's so far.
FamilyLand bigLand(Person p, int slot) {
  final first = 200000 + slot * 3000;
  var fog = FogMap.empty();
  for (var i = 0; i < 20; i++) {
    fog = fog.clearAround([first + i * 500], radius: 20);
  }
  return FamilyLand(
    uid: p.uid,
    slot: slot,
    letters: {for (var i = 0; i < 2500; i++) first + i: 'A'},
    fog: fog.toBase64(),
    buildings: [
      for (var i = 0; i < 200; i++) (word: kMagicWords[i % kMagicWords.length].word, cells: [first, first + 1, first + 2, first + 3]),
    ],
    villagers: [for (var i = 0; i < 20; i++) (id: 'v$i', name: 'Villager $i')],
    farm: true,
    well: true,
    updated: DateTime.now().millisecondsSinceEpoch,
    // Every other person uses a Shop tile colour, the rest the classic tiles.
    tile: slot.isEven ? 'tile_lilac' : null,
  );
}

OnlineBridge freshBridge(String id, Person a, Person b) => OnlineBridge(
      id: id,
      a: a.uid,
      b: b.uid,
      game: const BridgeGame(length: 4, hands: [
        ['W', 'O', 'R', 'D', 'S'],
        ['W', 'O', 'R', 'D', 'S'],
      ]),
      startA: 'WORDS',
      startB: 'WORDS',
    );

OnlineTug freshTug(String id, Person a, Person b, {int first = 0}) => OnlineTug(TugGame(
      id: id,
      seats: [TugSeat(id: a.uid, level: WordLevel.sprout), TugSeat(id: b.uid, level: WordLevel.wordsmith)],
      letters: 'TRAINES'.split(''),
      first: first,
    ));

/// The match after [seat]'s round, with their [words].
OnlineTug played(OnlineTug t, int seat, [List<TugPlay> words = const [TugPlay(4, 'TRAIN', 2), TugPlay(11, 'AT', 1)]]) =>
    t.withGame(t.game.withRound(seat, words));

/// [p] writes match [t] straight to the server, past the app's own checks (a
/// plain write: a refused one leaves nothing locked on the test server).
Future<void> putTug(Person p, String fid, OnlineTug t) => p.db
    .doc('families/$fid/tugs/${t.id}')
    .set({...t.toData(), 'movedAt': FieldValue.serverTimestamp()});

Future<void> run() async {
  const names = ['Nana', 'Ryan', 'Sam', 'Leo', 'Ada', 'Max', 'Ivy', 'Bo'];
  final f = <Person>[];
  for (var i = 0; i < 8; i++) {
    await check('${names[i]} signs in', () async => f.add(await person(i + 1, names[i], adult: i < 3)));
  }
  final cal = await person(9, 'Cal', adult: false);
  if (f.length < 8) return;
  final nana = f[0], ryan = f[1], sam = f[2], leo = f[3];
  final bo = f[7];

  // ---- Starting a family and joining it ----
  late final String fid, code;
  await refused('a child starting a family', () => leo.backend.createFamily(name: 'No', me: leo.info));
  await check('a grown-up starts a family', () async {
    final made = await nana.backend.createFamily(name: 'The Test family', me: nana.info);
    fid = made.id;
    code = made.code;
  });
  await refused('a stranger reading the family', () => cal.db.doc('families/$fid').get(const GetOptions(source: Source.server)));
  for (final p in f.skip(1)) {
    await check('${p.name} asks to join and gets a yes', () => joinFamily(p, nana, fid, code));
  }
  await check('everyone sees all eight', () async {
    for (final p in f) {
      await familyAs(p, fid, (x) => x.members.length == 8);
    }
  });
  await check('everyone is listed in the order they joined', () async {
    for (final p in [nana, bo]) {
      final family = await familyAs(p, fid, (x) => x.members.length == 8);
      final listed = [for (final m in family.members) m.name].join(', ');
      expectThat(listed == names.join(', '), '${names.join(', ')}, not $listed');
    }
  });
  await check('a ninth person is told the family is full', () async {
    final preview = (await cal.backend.findFamily(code))!;
    await cal.backend.requestToJoin(family: preview, code: code, me: cal.info, birthYear: 2018, group: AgeGroup.child);
    final family = await familyAs(ryan, fid, (x) => x.requests.any((r) => r.uid == cal.uid));
    try {
      await ryan.backend.approve(fid, family.requests.firstWhere((r) => r.uid == cal.uid));
      throw StateError('a ninth was let in');
    } on FamilyFull {
      await cal.backend.cancelRequest(fid);
    }
  });

  // ---- Everyday family writes ----
  await check('everyone marks seen, played, renames themselves and asks for a letter', () async {
    await Future.wait([
      for (final p in f) ...[
        p.backend.setSeen(fid, _today),
        p.backend.setPlayedDay(fid, _today),
        p.backend.updateMe(fid, p.info),
        p.backend.setWants(fid, 'E', _today),
      ],
    ]);
    await ryan.backend.setWants(fid, null, _today);
  });
  await check('buildings: a few', () async {
    await ryan.backend
        .updateBuildings(fid, buildings: {'BARN': 1, 'FARM': 2}, newBuildings: ['BARN'], newOn: _today);
  });
  await check('buildings: one of every kind (${kMagicWords.length})', () async {
    await sam.backend.updateBuildings(fid,
        buildings: {for (final m in kMagicWords) m.word: 1},
        newBuildings: [for (final m in kMagicWords) m.word],
        newOn: _today);
  });
  await refused('changing someone else\'s name', () => leo.db.doc('families/$fid/members/${nana.uid}').update({'name': 'X'}));
  await refused('making yourself a grown-up', () => leo.db.doc('families/$fid/members/${leo.uid}').update({'adult': true}));
  // spec-38: the family word is a guessing game; each person writes their own
  // guesses and letters, and nobody else's.
  await turnsThenCrowd('the family word', f, (p) async {
    await p.backend.changeDay(fid, _today,
        yesterdayKey: _yesterday,
        change: (day, y) => guessLetterOn(day, uid: p.uid, letter: 'ABCDEFGH'[f.indexOf(p)], word: 'QUARTZITE', yesterday: y));
  });
  await check('all eight guesses are there', () async {
    final day = await nana.backend.getDay(fid, _today);
    expectThat(day.guesses.length == 8, 'eight guesses, got ${day.guesses}');
    expectThat(day.missed.toSet().containsAll({'D', 'F', 'H'}), 'missed letters ${day.missed}');
  });
  await refused("writing someone else's guess", () => leo.backend.changeDay(fid, _today,
      yesterdayKey: _yesterday,
      change: (day, _) => day.copyWith(guesses: {...day.guesses, nana.uid: 0})));
  await refused('a second set of found letters as someone else', () => leo.backend.changeDay(fid, _today,
      yesterdayKey: _yesterday,
      change: (day, _) => day.copyWith(found: {...day.found, nana.uid: [0, 1, 2]})));
  await check('gifts and cheers', () async {
    await ryan.backend.sendNote(
        fid, FamilyNote(kind: NoteKind.gift, from: ryan.uid, to: sam.uid, day: _today, letter: 'Q', at: 1));
    await leo.backend.sendNote(
        fid, FamilyNote(kind: NoteKind.cheer, from: leo.uid, to: sam.uid, day: _today, sticker: 'thanks', at: 2));
    await ryan.backend.sendNote(
        fid, FamilyNote(kind: NoteKind.gift, from: ryan.uid, to: sam.uid, day: '2026-11-20', letter: 'Z', at: 0));
    await seen(sam.backend.watchNotes(fid, [_today, _yesterday]), (n) => n.length == 2);
    await sam.backend.cleanUpNotes(fid, [_today, _yesterday]);
  });
  await refused('sending a gift as someone else', () => leo.backend.sendNote(
      fid, FamilyNote(kind: NoteKind.gift, from: ryan.uid, to: sam.uid, day: _today, letter: 'Q', at: 3)));
  await check('the old Town Square is retired', () async {
    await nana.backend.changeSquare(fid, (_) => const TownSquare(building: 'fountain', bricks: 3));
    final after = await ryan.backend.changeSquare(fid, (s) => retireSquare(s, DateTime.utc(2026, 11, 30)));
    expectThat(after.retired, 'retired');
  });

  // ---- One planet ----
  await turnsThenCrowd('taking a harbor', f, (p) async => expectThat(await p.backend.claimSlot(fid) != null, 'a harbor'));
  await check('eight different harbors', () async {
    final got = await leo.backend.getSlots(fid);
    expectThat(got.length == 8 && got.values.toSet().length == 8, 'eight, got $got');
    await seen(leo.backend.watchSlots(fid), (s) => s.length == 8);
  });
  var slots = <String, int>{};
  await check('read the harbors', () async => slots = await nana.backend.getSlots(fid));
  await refused('taking someone else\'s harbor', () => leo.db.doc('families/$fid/planet/slots').update({leo.uid: slots[nana.uid]}));
  await refused('moving someone else', () => leo.db.doc('families/$fid/planet/slots').update({nana.uid: 5}));
  await check('everyone shares a very big village', () async {
    await Future.wait([for (final p in f) p.backend.putLand(fid, bigLand(p, slots[p.uid]!))]);
    await check('(sharing it again)', () => ryan.backend.putLand(fid, bigLand(ryan, slots[ryan.uid]!)));
    final lands = await bo.backend.getLands(fid);
    expectThat(lands.length == 8, 'eight villages, got ${lands.length}');
    expectThat(lands[sam.uid]!.sameLand(bigLand(sam, slots[sam.uid]!)), 'the same village back');
    await seen(leo.backend.watchLands(fid), (l) => l.length == 8);
  });
  await check('a tile colour comes back with the village', () async {
    final lands = await bo.backend.getLands(fid);
    expectThat(lands.values.where((l) => l.tile == 'tile_lilac').length == 4, 'four in lilac');
    expectThat(lands.values.where((l) => l.tile == null).length == 4, 'four classic');
  });
  await refused('a far too long tile colour', () => leo.db.doc('families/$fid/land/${leo.uid}').set(
      {...bigLand(leo, slots[leo.uid]!).toData(), 'tile': 'x' * 40}));
  await refused('a tile colour that is not words', () => leo.db.doc('families/$fid/land/${leo.uid}').set(
      {...bigLand(leo, slots[leo.uid]!).toData(), 'tile': 7}));
  await refused('writing someone else\'s village', () => leo.db.doc('families/$fid/land/${nana.uid}').set(bigLand(nana, 0).toData()));
  await refused('a stranger reading villages', () => cal.backend.getLands(fid));

  // ---- Roads ----
  await check('eight roads, each made from both ends at once', () async {
    await Future.wait([
      for (var i = 0; i < 8; i++) ...[
        f[i].backend.createRoad(fid, Road.made(by: f[i].uid, other: f[(i + 1) % 8].uid, word: 'OPEN', at: i)),
        f[(i + 1) % 8].backend.createRoad(fid, Road.made(by: f[(i + 1) % 8].uid, other: f[i].uid, word: 'PEA', at: i)),
      ],
    ]);
    await seen(sam.backend.watchRoads(fid), (r) => r.length == 8);
  });
  await refused('joining two other people', () {
    final r = Road.made(by: nana.uid, other: sam.uid, word: 'X', at: 1);
    return leo.db.doc('families/$fid/roads/${r.id}').set(r.toData());
  });

  // ---- This week's goal ----
  final week = weekKeyFor(DateTime.utc(2026, 11, 30, 12));
  final now = DateTime.utc(2026, 11, 30, 12);
  final uids = [for (final p in f) p.uid];
  await turnsThenCrowd('voting', f, (p) async {
    await p.backend.changeWeek(fid, week,
        (w) => pickGoal(w, p.uid, f.indexOf(p) < 5 ? GoalKind.words : GoalKind.fog, memberUids: uids, now: now));
  });
  await check('the vote closed on words', () async {
    final w = await nana.backend.getWeek(fid, week);
    expectThat(w.picks.length == 8 && w.goal == GoalKind.words, 'eight votes and words, got ${w.picks.length} ${w.goal}');
  });
  for (var round = 1; round <= 2; round++) {
    await turnsThenCrowd('progress, round $round', f, (p) async {
      await p.backend.changeWeek(
          fid, week, (w) => addProgress(w, p.uid, {GoalKind.words: 4, GoalKind.fog: 3}, memberUids: uids, now: now));
    });
  }
  await check('the goal is done, with everything counted', () async {
    final w = await nana.backend.getWeek(fid, week);
    expectThat(w.total == 64 && w.done, '64 and done, got ${w.total} ${w.done}');
    await seen(bo.backend.watchWeek(fid, week), (w) => w.done);
  });
  await check('progress: all eight at the very same moment', () async {
    await Future.wait([
      for (final p in f)
        p.backend.changeWeek(fid, week, (w) => addProgress(w, p.uid, {GoalKind.words: 1}, memberUids: uids, now: now)),
    ]);
    final w = await nana.backend.getWeek(fid, week);
    expectThat(w.total == 72, '72, got ${w.total}');
  });
  await refused('lowering someone\'s progress', () => leo.db.doc('families/$fid/week/$week').update({'progress.${nana.uid}.words': 0}));
  await refused('undoing a done goal', () => leo.db.doc('families/$fid/week/$week').update({'done': false}));

  // ---- The clouds and the Great Lantern ----
  await check('the clouds open (all eight try at once)', () async {
    await Future.wait([
      for (final p in f)
        p.backend.changePlanet(fid, (s) => s.opened(by: p.uid, word: 'OPEN', at: 5)),
    ]);
    await seen(bo.backend.watchPlanet(fid), (s) => s.wallOpen);
  });
  await refused('closing the clouds', () => leo.db.doc('families/$fid/planet/state').update({'wallOpen': false}));
  PlanetState lit(PlanetState s, Person owner, Person by, int run) => lightPane(s,
      owner: owner.uid, by: by.uid, run: WordRun('GLOW', [run, run + 1, run + 2, run + 3], true), members: uids, at: 6);
  await check('Ryan lights a pane for Bo, who is away', () async {
    final after = await ryan.backend.changePlanet(fid, (s) => lit(s, bo, ryan, 100));
    expectThat(after.panes[bo.uid]?.by == ryan.uid, 'Bo\'s pane lit by Ryan');
  });
  await refused('lighting a pane in someone else\'s name', () => leo.backend.changePlanet(fid, (s) => lit(s, leo, nana, 200)));
  await turnsThenCrowd('lighting your pane', f.sublist(0, 7), (p) async {
    await p.backend.changePlanet(fid, (s) => lit(s, p, p, 300 + f.indexOf(p) * 10));
  });
  await check('the Lantern shines', () async {
    final s = await seen(nana.backend.watchPlanet(fid), (s) => s.panes.length == 8);
    expectThat(s.lanternLit, 'shining');
  });
  await refused('putting out a pane', () => leo.db.doc('families/$fid/planet/state').update({'panes.${nana.uid}': FieldValue.delete()}));
  await refused('putting out the Lantern', () => leo.db.doc('families/$fid/planet/state').update({'lanternLit': false}));

  // ---- Word Bridge ----
  await check('a bridge between two, one move each', () async {
    final started = await ryan.backend
        .startBridge(fid, partner: sam.uid, from: 0, make: (id) => freshBridge(id, ryan, sam));
    OnlineBridge move(OnlineBridge now, int seat, String letter) => now.withGame(
          now.game.copyWith(
            hands: [
              for (var s = 0; s < 2; s++)
                if (s == seat) ([...now.game.hands[s]]..remove(letter)) else now.game.hands[s],
            ],
            planks: [...now.game.planks, Plank(letter, seat, now.game.moves)],
            turn: 1 - seat,
          ),
        );
    await ryan.backend.changeBridge(fid, started.id, (b) => move(b, 0, 'W'));
    await sam.backend.changeBridge(fid, started.id, (b) => move(b, 1, 'O'));
    await seen(ryan.backend.watchBridges(fid), (b) => b.length == 1 && b.single.game.planks.length == 2);
    await sam.backend.deleteBridge(fid, started.id);
  });

  // ---- Tug of Words ----
  late OnlineTug tug;
  await check('a match between two: Ryan plays his round', () async {
    tug = await ryan.backend.startTug(fid, partner: sam.uid, from: 0, make: (id) => freshTug(id, ryan, sam));
    await ryan.backend.changeTug(fid, tug.id, (t) => played(t, 0));
    await seen(sam.backend.watchTugs(fid), (t) => t.length == 1 && t.single.game.finished[0]);
  });
  late OnlineTug before; // as it stands: Sam's round is next
  await check('read the match', () async {
    before = (await seen(sam.backend.watchTugs(fid), (t) => t.length == 1 && t.single.game.finished[0])).single;
  });
  await refused("Ryan playing Sam's round too soon", () => putTug(ryan, fid, played(before, 1)));
  await refused('a third person playing in a match', () => putTug(leo, fid, played(before, 1)));
  await refused('rewriting a played round', () {
    final next = played(before, 1);
    return putTug(sam, fid, next.withGame(next.game.withRound(0, const [TugPlay(1, 'IN', 1)])));
  });
  await refused('changing the letters', () {
    final next = played(before, 1);
    return putTug(
        sam,
        fid,
        OnlineTug(TugGame(
            id: next.id, seats: next.game.seats, letters: 'ZZZZZZZ'.split(''), plays: next.game.plays, finished: next.game.finished)));
  });
  await refused('changing who plays first', () {
    final next = played(before, 1);
    return putTug(
        sam,
        fid,
        OnlineTug(TugGame(
            id: next.id, seats: next.game.seats, letters: next.game.letters, plays: next.game.plays, finished: next.game.finished, first: 1)));
  });
  await refused('changing a level', () => sam.db.doc('families/$fid/tugs/${tug.id}').update({'levelB': 'sprout'}));
  await refused('too many words in a round', () => putTug(sam, fid, played(before, 1, [for (var i = 0; i < 41; i++) TugPlay(i, 'AT', 1)])));
  await refused('two rounds at once', () async {
    final two = freshTug(onlineBridgeId(ryan.uid, sam.uid, 9), ryan, sam);
    return putTug(ryan, fid, played(played(two, 0), 1));
  });
  await check('Sam plays his round: the match is over', () async {
    final won = await sam.backend.changeTug(fid, tug.id, (t) => played(t, 1, const [TugPlay(2, 'RAT', 2), TugPlay(8, 'ART', 2), TugPlay(20, 'STAIN', 3)]));
    expectThat(won!.game.done && won.game.winner == 1, 'done, and Sam pulled more');
  });
  await refused('playing on in a finished match', () => putTug(sam, fid, played(before, 1, const [])));
  await check('play again: the partner plays first', () async {
    final again = await ryan.backend
        .startTug(fid, partner: sam.uid, from: 1, make: (id) => freshTug(id, ryan, sam, first: 1));
    await sam.backend.changeTug(fid, again.id, (t) => played(t, 1));
    await ryan.backend.changeTug(fid, again.id, (t) => played(t, 0, const []));
    await seen(sam.backend.watchTugs(fid), (t) => t.where((x) => x.game.done).length == 2);
    await sam.backend.deleteTug(fid, again.id);
    await ryan.backend.deleteTug(fid, tug.id);
  });
  await refused("a match started in the other's name",
      () => putTug(leo, fid, freshTug(onlineBridgeId(leo.uid, sam.uid, 7), ryan, sam)));
  await refused('a match that starts already played',
      () => putTug(leo, fid, played(freshTug(onlineBridgeId(leo.uid, sam.uid, 8), leo, sam), 0)));
  // Left for later: one whose partner is removed, and one left for the
  // family's closing.
  late OnlineTug waiting;
  await check('two matches left waiting', () async {
    waiting = await ryan.backend
        .startTug(fid, partner: f[6].uid, from: 0, make: (id) => freshTug(id, ryan, f[6], first: 1));
    await leo.backend.startTug(fid, partner: f[4].uid, from: 0, make: (id) => freshTug(id, leo, f[4]));
  });
  await refused("playing a partner's round too soon", () => putTug(ryan, fid, played(waiting, 1)));

  // ---- Bottle Words (spec-26) ----
  Map<String, Object> bottleData({String day = '2026-12-01', int letters = 5, int tries = 3, bool found = true, String word = 'SHORE'}) =>
      {'day': day, 'letters': letters, 'tries': tries, 'found': found, 'word': word};
  Future<Object?> putBottle(Person who, String uid, Map<String, Object> data) =>
      who.db.doc('families/$fid/members/$uid').update({'bottle': data});
  Future<Object?> addNote(Person who, Map<String, Object> data) => who.db.collection('families/$fid/notes').add(data);
  Map<String, Object> bottleNote(Person from, Person to, {String word = 'BOAT'}) =>
      {'kind': 'bottle', 'from': from.uid, 'to': to.uid, 'day': _today, 'word': word, 'at': 1};
  await check('Ryan shares how his bottle went; Sam sees it', () async {
    await ryan.backend.setBottleResult(
        fid, const BottleResult(day: '2026-12-01', letters: 5, tries: 3, found: true, word: 'SHORE'));
    await seen<OnlineFamily?>(sam.backend.watchFamily(fid), (x) => x?.member(ryan.uid)?.bottle?.tries == 3);
  });
  await check('Ryan shares how they look; Sam sees it', () async {
    await ryan.backend.setLook(fid, '3,curly,0,grin,none,hoodie,5,crown,2,round');
    await seen<OnlineFamily?>(
        sam.backend.watchFamily(fid), (x) => x?.member(ryan.uid)?.look?.startsWith('3,curly') ?? false);
  });
  await refused("writing someone else's look",
      () => sam.db.doc('families/$fid/members/${ryan.uid}').update({'look': '1,bald'}));
  await refused('a look with words typed in it',
      () => ryan.db.doc('families/$fid/members/${ryan.uid}').update({'look': 'Hello there!'}));
  await refused("writing someone else's bottle result", () => putBottle(sam, ryan.uid, bottleData()));
  await refused('a result with 6 letters', () => putBottle(ryan, ryan.uid, bottleData(letters: 6)));
  await refused('a result with 9 tries', () => putBottle(ryan, ryan.uid, bottleData(tries: 9)));
  await refused('a result with a lower-case word', () => putBottle(ryan, ryan.uid, bottleData(word: 'shore')));
  await refused('a result with a word of 7 letters', () => putBottle(ryan, ryan.uid, bottleData(word: 'SEASHORE')));
  await refused('a result with an extra field', () => putBottle(ryan, ryan.uid, {...bottleData(), 'note': 'hi'}));
  late String bottleId;
  await check('Ryan sends Sam a bottle; it waits as its own kind of note', () async {
    final sent = await ryan.backend.sendNote(
        fid, FamilyNote(kind: NoteKind.bottle, from: ryan.uid, to: sam.uid, day: _today, word: 'BOAT', at: 5));
    bottleId = sent.id;
    await seen(sam.backend.watchBottles(fid), (b) => b.any((n) => n.id == bottleId && n.word == 'BOAT'));
  });
  await refused('a bottle in the name of someone else', () => addNote(leo, bottleNote(ryan, sam)));
  await refused('a bottle to yourself', () => addNote(ryan, bottleNote(ryan, ryan)));
  await refused('a bottle with a lower-case word', () => addNote(ryan, bottleNote(ryan, sam, word: 'boat')));
  await refused('a bottle with a 6-letter word', () => addNote(ryan, bottleNote(ryan, sam, word: 'BOATER')));
  await refused('a bottle with no word', () => addNote(ryan, {...bottleNote(ryan, sam)}..remove('word')));
  await refused('a gift carrying a word', () => addNote(ryan, {'kind': 'gift', 'from': ryan.uid, 'to': sam.uid, 'day': _today, 'letter': 'Q', 'word': 'BOAT', 'at': 1}));
  await refused('a third person deleting the bottle', () => leo.backend.deleteNote(fid, bottleId));
  await check('Sam opens it, and deletes it', () async {
    await sam.backend.deleteNote(fid, bottleId);
    await seen(ryan.backend.watchBottles(fid), (b) => !b.any((n) => n.id == bottleId));
  });

  // ---- Duck Pond (spec-27) ----
  const pondDay = 7;
  DocumentReference<Map<String, dynamic>> pondDoc(Person who, int day) => who.db.doc('families/$fid/ponds/$day');
  Map<String, Object> pickData({List<String> words = const ['STORE', 'SNAP', 'ROPE'], Object level = 3, Object? at}) =>
      {'words': words, 'level': level, 'at': at ?? FieldValue.serverTimestamp()};
  await check('Ryan sends his three; Sam sees them', () async {
    await ryan.backend.submitPond(fid, pondDay, const ['STORE', 'SNAP', 'ROPE'], WordLevel.wordsmith);
    await seen(sam.backend.watchPond(fid, pondDay), (m) => m[ryan.uid]?.words.length == 3);
  });
  await check('Sam sends his; both see two', () async {
    await sam.backend.submitPond(fid, pondDay, const ['STORE', 'NOTE', 'POST'], WordLevel.sprout);
    await seen(ryan.backend.watchPond(fid, pondDay),
        (m) => m.length == 2 && m[sam.uid]?.level == WordLevel.sprout && m[ryan.uid]?.level == WordLevel.wordsmith);
  });
  await check('a second send changes nothing', () async {
    await ryan.backend.submitPond(fid, pondDay, const ['AAA', 'BBB', 'CCC'], WordLevel.sprout);
    final m = await ryan.backend.watchPond(fid, pondDay).first;
    expectThat(m[ryan.uid]!.words.first == 'STORE', "Ryan's first words");
  });
  await refused("changing your own pick afterwards", () => pondDoc(ryan, pondDay).update({'picks.${ryan.uid}': pickData(words: const ['AAA', 'BBB', 'CCC'])}));
  await refused("writing someone else's pick", () => pondDoc(leo, pondDay).update({'picks.${sam.uid}': pickData()}));
  await refused('a pick with two words', () => pondDoc(leo, pondDay).update({'picks.${leo.uid}': pickData(words: const ['STORE', 'SNAP'])}));
  await refused('a pick with a lower-case word', () => pondDoc(leo, pondDay).update({'picks.${leo.uid}': pickData(words: const ['STORE', 'snap', 'ROPE'])}));
  await refused('a pick with a 9-letter word', () => pondDoc(leo, pondDay).update({'picks.${leo.uid}': pickData(words: const ['STORE', 'SNAP', 'SEASHORES'])}));
  await refused('a pick with level 5', () => pondDoc(leo, pondDay).update({'picks.${leo.uid}': pickData(level: 5)}));
  await refused('a pick with a made-up time', () => pondDoc(leo, pondDay).update({'picks.${leo.uid}': pickData(at: Timestamp.fromMillisecondsSinceEpoch(5))}));
  await refused('a pick with an extra field', () => pondDoc(leo, pondDay).update({'picks.${leo.uid}': {...pickData(), 'note': 'hi'}}));
  await refused('a pond with an extra field', () => pondDoc(leo, pondDay).update({'note': 'hi'}));
  await refused('a pond day that is not a number', () => pondDoc(leo, 0).parent.doc('abc').set({'picks': {leo.uid: pickData()}}));
  await check('Leo sends his; three see three', () async {
    await leo.backend.submitPond(fid, pondDay, const ['TAPERS', 'PEAR', 'PAST'], WordLevel.wordsmith);
    await seen(ryan.backend.watchPond(fid, pondDay), (m) => m.length == 3);
  });
  await check('ponds over a week old are cleared, newer ones stay', () async {
    await ryan.backend.submitPond(fid, 1, const ['STORE', 'SNAP', 'ROPE'], WordLevel.wordsmith);
    await ryan.backend.cleanUpPonds(fid, pondDay + 2);
    final old = await pondDoc(ryan, 1).get();
    final fresh = await pondDoc(ryan, pondDay).get();
    expectThat(!old.exists && fresh.exists, 'day 1 gone and day $pondDay kept');
  });

  // ---- Helter Skelter (spec-28) ----
  DocumentReference<Map<String, dynamic>> slideDoc(Person who, String id) => who.db.doc('families/$fid/slides/$id');
  Map<String, Object?> newSlideData({String top = 'CAT', String bottom = 'DOG', Object? letters, Object par = 3, List<Object> steps = const [], Object done = false}) =>
      {'top': top, 'bottom': bottom, 'letters': letters ?? top.length, 'par': par, 'steps': steps, 'done': done};
  Map<String, Object> stepData(Person who, String word, {Object? at, String? by}) => {'word': word, 'by': by ?? who.uid, 'at': at ?? 1000};
  const fresh1 = Slide(id: 's1', top: 'CAT', bottom: 'DOG', par: 3);
  await check('Ryan starts a slide; Sam sees it, and a second start changes nothing', () async {
    await ryan.backend.startSlide(fid, fresh1);
    await ryan.backend.startSlide(fid, const Slide(id: 's1', top: 'BAT', bottom: 'HOP', par: 3));
    await seen(sam.backend.watchSlides(fid), (l) => l.length == 1 && l.single.top == 'CAT');
  });
  await check('Sam adds a step; Ryan sees it; the same step twice is refused (false)', () async {
    final first = await sam.backend.addSlideStep(fid, 's1', SlideStep(word: 'COT', by: sam.uid, at: 1000), 0);
    expectThat(first, 'the first step is taken');
    final again = await ryan.backend.addSlideStep(fid, 's1', SlideStep(word: 'COG', by: ryan.uid, at: 1001), 0);
    expectThat(!again, 'a step from an old view of the slide is not added');
    await seen(ryan.backend.watchSlides(fid), (l) => l.single.steps.length == 1 && l.single.steps.single.by == sam.uid);
  });
  await refused('a step by someone else', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), stepData(sam, 'DOT')]}));
  await refused('a step that changes an earlier one', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'CAB'), stepData(leo, 'DOT')]}));
  await refused('two steps at once', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), stepData(leo, 'DOT'), stepData(leo, 'DOG')]}));
  await refused('a step of the wrong length', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), stepData(leo, 'DOTS')]}));
  await refused('a lower-case step', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), stepData(leo, 'dot')]}));
  await refused('a step with an extra field', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), {...stepData(leo, 'DOT'), 'note': 'hi'}]}));
  await refused('done before the bottom word', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), stepData(leo, 'DOT')], 'done': true}));
  await refused('the bottom word without done', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), stepData(leo, 'DOG')]}));
  await refused('changing the top word', () => slideDoc(leo, 's1').update({'top': 'BAT', 'steps': [stepData(sam, 'COT'), stepData(leo, 'DOT')]}));
  await refused('a slide with steps already', () => slideDoc(leo, 's2').set(newSlideData(steps: [stepData(leo, 'COT')])));
  await refused('a slide with words of different lengths', () => slideDoc(leo, 's2').set(newSlideData(top: 'CAT', bottom: 'DOGS')));
  await refused('a slide with a lower-case word', () => slideDoc(leo, 's2').set(newSlideData(top: 'cat')));
  await refused('a slide that is done already', () => slideDoc(leo, 's2').set(newSlideData(done: true)));
  await refused('a slide with par 0', () => slideDoc(leo, 's2').set(newSlideData(par: 0)));
  await refused('a slide with the wrong letters count', () => slideDoc(leo, 's2').set(newSlideData(letters: 4)));
  await refused('a slide with a name that is not s and a number', () => slideDoc(leo, 'abc').set(newSlideData()));
  await check('Leo and Ryan finish it; no step after that', () async {
    expectThat(await leo.backend.addSlideStep(fid, 's1', SlideStep(word: 'DOT', by: leo.uid, at: 1002), 1), 'Leo steps');
    expectThat(await ryan.backend.addSlideStep(fid, 's1', SlideStep(word: 'DOG', by: ryan.uid, at: 1003), 2), 'Ryan finishes');
    await seen(sam.backend.watchSlides(fid), (l) => l.single.done && l.single.steps.length == 3);
    expectThat(!await sam.backend.addSlideStep(fid, 's1', SlideStep(word: 'DIG', by: sam.uid, at: 1004), 3), 'a finished slide takes no more');
  });
  await refused('a step on a finished slide, written by hand', () => slideDoc(leo, 's1').update({'steps': [stepData(sam, 'COT'), stepData(leo, 'DOT'), stepData(ryan, 'DOG'), stepData(leo, 'DIG')]}));
  await check('the next slide: the same number twice is one slide', () async {
    await sam.backend.startSlide(fid, const Slide(id: 's2', top: 'HEN', bottom: 'BUG', par: 3));
    await leo.backend.startSlide(fid, const Slide(id: 's2', top: 'PIG', bottom: 'ANT', par: 3));
    await seen(ryan.backend.watchSlides(fid), (l) => l.length == 2 && l.last.id == 's2' && l.last.top == 'HEN');
  });
  await check('finished slides over a week old are cleared; open and newer ones stay', () async {
    await ryan.backend.cleanUpSlides(fid, 1003 + const Duration(days: 8).inMilliseconds);
    final old = await slideDoc(ryan, 's1').get();
    final open = await slideDoc(ryan, 's2').get();
    expectThat(!old.exists && open.exists, 's1 gone, s2 kept');
  });

  // ---- Big Balloon (spec-29) ----
  DocumentReference<Map<String, dynamic>> balloonDoc(Person who) => who.db.doc('families/$fid/balloon/current');
  BalloonLink bl(String word, String by, {String day = '2026-12-02', int bags = 1}) =>
      BalloonLink(word: word, by: by, day: day, bags: bags);
  Balloon bb({int number = 1, String week = '2026-11-30', int goal = 3, List<BalloonLink>? links, bool done = false, int carried = 0, Balloon? prev}) =>
      Balloon(
        id: 'b$number',
        number: number,
        weekKey: week,
        theme: 'animals',
        goal: goal,
        links: links ?? [bl('BOAT', 'game', day: week, bags: 0)],
        carried: carried,
        done: done,
        prev: prev,
      );
  Map<String, Object?> bData(Balloon b, {int? bags, Map<String, String>? days}) {
    final d = <String, String>{};
    for (final l in b.links) {
      if (l.by != 'game' && l.by != 'mrw') d[l.by] = l.day;
    }
    return {...b.toJson(), 'bags': bags ?? b.bags, 'days': days ?? d};
  }

  await check('Ryan starts the balloon; Sam sees it; Sam adds a link; Ryan sees it', () async {
    final started = await ryan.backend.changeBalloon(fid, (c) => c == null ? bb() : null);
    expectThat(started, 'the balloon starts');
    final again = await sam.backend.changeBalloon(fid, (c) => c == null ? bb() : null);
    expectThat(!again, 'a second start finds one and writes nothing');
    await seen(sam.backend.watchBalloon(fid), (b) => b != null && b.links.length == 1 && b.goal == 3);
    final ok = await sam.backend.changeBalloon(fid, (c) => c!.copyWith(links: [...c.links, bl('TOAD', sam.uid, bags: 2)]));
    expectThat(ok, 'Sam adds TOAD');
    await seen(ryan.backend.watchBalloon(fid), (b) => b != null && b.links.length == 2 && b.bags == 2 && !b.done);
  });
  final b1 = bb(links: [bl('BOAT', 'game', day: '2026-11-30', bags: 0), bl('TOAD', sam.uid, bags: 2)]);
  Map<String, Object?> plus(Person who, String word,
      {int bags = 1, String day = '2026-12-02', bool? done, int? sum, Map<String, Object?> extra = const {}}) {
    final links = [
      ...b1.links.map((l) => l.toJson()),
      {'word': word, 'by': who.uid, 'day': day, 'bags': bags, ...extra},
    ];
    return {
      'links': links,
      'bags': sum ?? (b1.bags + bags),
      'done': done ?? (b1.bags + bags >= 3),
      'days': {sam.uid: '2026-12-02', who.uid: day},
    };
  }

  await refused('a link by someone else', () => balloonDoc(leo).update({
        ...plus(leo, 'DOGS'),
        'links': [
          ...b1.links.map((l) => l.toJson()),
          {'word': 'DOGS', 'by': sam.uid, 'day': '2026-12-02', 'bags': 1},
        ],
      }));
  await refused('a link that does not start with the last letter', () => balloonDoc(leo).update(plus(leo, 'CATS')));
  await refused('a second link by Sam on the same day', () => balloonDoc(sam).update(plus(sam, 'DOGS')));
  await refused('3 bags for one word', () => balloonDoc(leo).update(plus(leo, 'DOGS', bags: 3)));
  await refused('0 bags for one word', () => balloonDoc(leo).update(plus(leo, 'DOGS', bags: 0)));
  await refused('a lie about the bags so far', () => balloonDoc(leo).update(plus(leo, 'DOGS', sum: 1)));
  await refused('not done although the goal is reached', () => balloonDoc(leo).update(plus(leo, 'DOGS', done: false)));
  await refused('done with the goal not yet reached', () => balloonDoc(leo).update({...plus(leo, 'DOGS', bags: 1), 'done': true, 'goal': 9}));
  await refused('a lower-case link', () => balloonDoc(leo).update(plus(leo, 'dogs')));
  await refused('a 2-letter link', () => balloonDoc(leo).update(plus(leo, 'DO')));
  await refused('a 9-letter link', () => balloonDoc(leo).update(plus(leo, 'DOGHOUSES')));
  await refused('a link with an extra field', () => balloonDoc(leo).update(plus(leo, 'DOGS', extra: {'note': 'hi'})));
  await refused('two links at once', () => balloonDoc(leo).update({
        'links': [
          ...b1.links.map((l) => l.toJson()),
          {'word': 'DOGS', 'by': leo.uid, 'day': '2026-12-02', 'bags': 1},
          {'word': 'SEAL', 'by': leo.uid, 'day': '2026-12-02', 'bags': 1},
        ],
        'bags': 4,
        'done': true,
      }));
  await refused('a link that changes an earlier one', () => balloonDoc(leo).update({
        'links': [
          {'word': 'BOAT', 'by': 'game', 'day': '2026-11-30', 'bags': 0},
          {'word': 'TOAD', 'by': sam.uid, 'day': '2026-12-02', 'bags': 1},
          {'word': 'DOGS', 'by': leo.uid, 'day': '2026-12-02', 'bags': 1},
        ],
        'bags': 2,
        'done': false,
        'days': {sam.uid: '2026-12-02', leo.uid: '2026-12-02'},
      }));
  await refused('a link that also changes the goal', () => balloonDoc(leo).update({...plus(leo, 'DOGS'), 'goal': 1}));
  await refused('a balloon replaced by hand', () => balloonDoc(leo).set(bData(bb(links: [bl('BOAT', 'game', day: '2026-11-30', bags: 0)]), bags: 0)));

  await check('Leo adds the last sandbag: it is done', () async {
    final ok = await leo.backend.changeBalloon(fid, (c) => c!.copyWith(links: [...c.links, bl('DOGS', leo.uid)], done: true));
    expectThat(ok, 'Leo adds DOGS');
    await seen(sam.backend.watchBalloon(fid), (b) => b != null && b.done && b.bags == 3 && b.links.length == 3);
  });
  await refused('a link on a finished balloon', () => balloonDoc(ryan).update({
        'links': [
          {'word': 'BOAT', 'by': 'game', 'day': '2026-11-30', 'bags': 0},
          {'word': 'TOAD', 'by': sam.uid, 'day': '2026-12-02', 'bags': 2},
          {'word': 'DOGS', 'by': leo.uid, 'day': '2026-12-02', 'bags': 1},
          {'word': 'SEAL', 'by': ryan.uid, 'day': '2026-12-02', 'bags': 1},
        ],
        'bags': 4,
        'days': {sam.uid: '2026-12-02', leo.uid: '2026-12-02', ryan.uid: '2026-12-02'},
      }));
  final done1 = bb(links: [bl('BOAT', 'game', day: '2026-11-30', bags: 0), bl('TOAD', sam.uid, bags: 2), bl('DOGS', leo.uid)], done: true);
  await refused('the next balloon in the same week', () => balloonDoc(ryan).set(bData(bb(number: 2, week: '2026-11-30', prev: done1), bags: 0, days: {})));
  await refused('the next balloon without the finished chain', () => balloonDoc(ryan).set(bData(bb(number: 2, week: '2026-12-07'), bags: 0, days: {})));
  await refused('the next balloon skipping a number', () => balloonDoc(ryan).set(bData(bb(number: 3, week: '2026-12-07', prev: done1), bags: 0, days: {})));
  await refused('the next balloon already holding bags', () => balloonDoc(ryan).set(bData(
      bb(number: 2, week: '2026-12-07', prev: done1, links: [bl('BOAT', 'game', day: '2026-12-07', bags: 0), bl('TOAD', ryan.uid, day: '2026-12-07', bags: 2)]),
      bags: 2,
      days: {ryan.uid: '2026-12-07'})));
  await check('after the lift-off the next balloon starts in a later week and keeps the old chain', () async {
    final ok = await ryan.backend.changeBalloon(fid, (c) => c != null && c.done ? bb(number: 2, week: '2026-12-07', prev: c) : null);
    expectThat(ok, 'balloon 2 starts');
    await seen(leo.backend.watchBalloon(fid), (b) => b != null && b.number == 2 && b.bags == 0 && b.prev != null && b.prev!.links.length == 3);
  });
  await refused('rolling back to an earlier week', () => balloonDoc(ryan).update({'weekKey': '2026-11-30', 'carried': 1}));
  await refused('rolling that does not count the week carried', () => balloonDoc(ryan).update({'weekKey': '2026-12-14', 'carried': 0}));
  await check('an unfinished balloon carries into a later week with its links', () async {
    final ok = await sam.backend.changeBalloon(fid, (c) => c != null && !c.done && c.weekKey != '2026-12-14' ? rollWeek(c, '2026-12-14', people: 3) : null);
    expectThat(ok, 'the week rolls');
    await seen(ryan.backend.watchBalloon(fid), (b) => b != null && b.weekKey == '2026-12-14' && b.carried == 1 && b.links.length == 1);
  });

  // ---- Planet News (spec-46) ----
  const saturday = '2026-12-26';
  DocumentReference<Map<String, dynamic>> newsDoc(Person who, [String day = saturday]) => who.db.doc('families/$fid/news/$day');
  Map<String, Object?> show(String who, {String story = 'food', String word = 'EGG', Map<String, String> votes = const {}}) =>
      {'story': story, 'word': word, 'who': who, 'votes': votes};
  await refused('a show with a typed line', () => newsDoc(ryan).set({...show(ryan.uid), 'line': 'hi'}));
  await refused('a show about a small-letter word', () => newsDoc(ryan).set(show(ryan.uid, word: 'egg')));
  await refused('a show that already has somebody else\'s vote', () => newsDoc(ryan).set(show(ryan.uid, votes: {sam.uid: 'a'})));
  await refused('a show on no day', () => newsDoc(ryan, 'soon').set(show(ryan.uid)));
  await check('Ryan picks the story, Sam gets the same one, both vote, Leo sees it', () async {
    final mine = NewsWeek(on: saturday, story: 'food', word: 'EGG', who: ryan.uid);
    final first = await ryan.backend.changeNews(fid, saturday, (c) => c == null ? mine : null);
    final second = await sam.backend.changeNews(fid, saturday, (c) => c == null ? NewsWeek(on: saturday, story: 'nothing') : null);
    expectThat(first?.story == 'food' && second?.story == 'food' && second?.word == 'EGG', 'one story for everyone');
    await ryan.backend.changeNews(fid, saturday, (c) => c!.voting(ryan.uid, 'a'));
    await sam.backend.changeNews(fid, saturday, (c) => c!.voting(sam.uid, 'b'));
    await seen(leo.backend.watchNews(fid, saturday), (w) => w != null && w.votes.length == 2 && w.count('a') == 1 && w.count('b') == 1);
  });
  await refused('a second vote', () => newsDoc(sam).update({'votes': {ryan.uid: 'a', sam.uid: 'a'}}));
  await refused('a vote for somebody else', () => newsDoc(ryan).update({'votes': {ryan.uid: 'a', sam.uid: 'b', leo.uid: 'a'}}));
  await refused('a vote for a third ending', () => newsDoc(leo).update({'votes': {ryan.uid: 'a', sam.uid: 'b', leo.uid: 'c'}}));
  await refused('a vote that takes others away', () => newsDoc(leo).update({'votes': {leo.uid: 'a'}}));
  await refused('another story once it is picked', () => newsDoc(leo).update({'story': 'nothing'}));
  await check('old shows are cleaned up, this one stays', () async {
    await newsDoc(leo, '2026-12-19').set(show(leo.uid, votes: {leo.uid: 'b'}));
    await sam.backend.cleanUpNews(fid, saturday);
    expectThat(!(await newsDoc(leo, '2026-12-19').get()).exists && (await newsDoc(leo).get()).exists, 'only the old one is gone');
  });

  // ---- Picture Post (spec-30) ----
  const offered = ['boat', 'dock', 'anchor', 'sailboat', 'tree', 'cat'];
  Post pp(String id, Person from, Person to,
          {List<String> sent = const ['boat'], int tries = 0, bool hint = false, bool done = false, bool spelled = false}) =>
      Post(
        id: id,
        from: from.uid,
        to: to.uid,
        word: 'HARBOR',
        offered: offered,
        sent: sent,
        letters: 'HARBORQWXZ',
        tries: tries,
        hintUsed: hint,
        done: done,
        spelled: spelled,
      );
  // A plain write past the app's own checks (a refused one leaves nothing locked).
  Future<void> putPost(Person p, Post post) =>
      p.db.doc('families/$fid/posts/${post.id}').set({...OnlinePost(post: post).toData(), 'movedAt': FieldValue.serverTimestamp()});
  final p1 = onlinePostId(ryan.uid, sam.uid, 1);
  await check('Ryan sends Sam a post and Sam sees it', () async {
    await ryan.backend.createPost(fid, OnlinePost(post: pp(p1, ryan, sam)));
    await seen(sam.backend.watchPosts(fid), (l) => l.length == 1 && l.single.post.sent.length == 1);
  });
  await refused('a post sent in the name of another', () => putPost(leo, pp(onlinePostId(leo.uid, sam.uid, 3), ryan, sam)));
  await refused('a post to yourself', () => putPost(ryan, pp(onlinePostId(ryan.uid, ryan.uid, 4), ryan, ryan)));
  await refused('three pictures sent', () => putPost(ryan, pp(onlinePostId(ryan.uid, sam.uid, 5), ryan, sam, sent: const ['boat', 'dock', 'anchor'])));
  await refused('a picture that was not offered', () => putPost(ryan, pp(onlinePostId(ryan.uid, sam.uid, 6), ryan, sam, sent: const ['rocket'])));
  await refused('a post that starts with a try used', () => putPost(ryan, pp(onlinePostId(ryan.uid, sam.uid, 7), ryan, sam, tries: 1)));
  await refused('a post that starts finished', () => putPost(ryan, pp(onlinePostId(ryan.uid, sam.uid, 8), ryan, sam, done: true, spelled: true)));
  await refused('a post to someone outside the family', () => putPost(ryan, Post(
      id: onlinePostId(ryan.uid, 'stranger', 9), from: ryan.uid, to: 'stranger', word: 'HARBOR', offered: offered, sent: const ['boat'], letters: 'HARBORQWXZ')));
  await refused('Sam jumping two tries at once', () => putPost(sam, pp(p1, ryan, sam, tries: 2)));
  await refused('a third person changing it', () => putPost(leo, pp(p1, ryan, sam, tries: 1)));
  await refused("the sender spelling it before the speller has been away 20 hours", () => putPost(ryan, pp(p1, ryan, sam, done: true, spelled: true)));
  await refused('done when it is neither spelled nor out of tries', () => putPost(sam, pp(p1, ryan, sam, tries: 1, done: true)));
  await refused('changing the word', () => sam.db.doc('families/$fid/posts/$p1').update({'word': 'DOCKS', 'movedAt': FieldValue.serverTimestamp()}));
  await refused('changing the pictures sent', () => putPost(sam, pp(p1, ryan, sam, tries: 1, sent: const ['dock'])));
  await check('Sam tries a wrong real word, then uses the Hint', () async {
    final a = await sam.backend.changePost(fid, p1, (n) => OnlinePost(post: n.post.copyWith(tries: 1)));
    expectThat(a != null && a.post.tries == 1, 'a try');
    final b = await sam.backend.changePost(fid, p1, (n) => OnlinePost(post: n.post.copyWith(hintUsed: true)));
    expectThat(b != null && b.post.hintUsed, 'a hint');
  });
  await refused('taking the Hint back', () => putPost(sam, pp(p1, ryan, sam, tries: 1, hint: false)));
  await check('Sam spells it: finished for both', () async {
    final done = await sam.backend.changePost(fid, p1, (n) => OnlinePost(post: n.post.copyWith(done: true, spelled: true)));
    expectThat(done != null && done.post.done && done.post.stars == 1, 'spelled with 1 star');
    await seen(ryan.backend.watchPosts(fid), (l) => l.length == 1 && l.single.post.done);
  });
  await refused('playing on in a finished post', () => putPost(sam, pp(p1, ryan, sam, tries: 1, hint: true, done: true, spelled: true)));
  final p2 = onlinePostId(ryan.uid, sam.uid, 2);
  await check('Sam sends one back; Ryan runs out of tries; the post opens', () async {
    await sam.backend.createPost(fid, OnlinePost(post: pp(p2, sam, ryan, sent: const ['boat', 'dock'])));
    for (var i = 1; i <= 3; i++) {
      await ryan.backend.changePost(fid, p2, (n) => OnlinePost(post: n.post.copyWith(tries: i, done: i == 3)));
    }
    final last = await seen(sam.backend.watchPosts(fid), (l) => l.any((x) => x.id == p2 && x.post.done));
    expectThat(last.firstWhere((x) => x.id == p2).post.stars == 0, 'no stars');
  });
  await refused("someone else deleting a family's post", () => leo.backend.deletePost(fid, p2));
  await check('either of the two clears a finished post', () async {
    await sam.backend.deletePost(fid, p1);
    await ryan.backend.deletePost(fid, p2);
  });
  // Left for the family's closing: a post nobody has spelled.
  await check('a post left waiting', () async {
    await ryan.backend.createPost(fid, OnlinePost(post: pp(onlinePostId(ryan.uid, f[4].uid, 1), ryan, f[4])));
  });

  // ---- Grown-up jobs, leaving and removing ----
  await refused('a child changing the family code', () => leo.backend.newCode(fid));
  late String code2;
  await check('a grown-up renames the family and gets a new code', () async {
    await sam.backend.renameFamily(fid, 'Renamed');
    code2 = await nana.backend.newCode(fid);
  });
  await refused('a child removing someone', () => leo.backend.removeMember(fid, ryan.uid));
  await check('a child leaves: their harbor and village go', () async {
    final freed = slots[bo.uid];
    await bo.backend.leave(fid);
    expectThat((await nana.backend.getSlots(fid)).length == 7, 'seven harbors');
    expectThat((await nana.backend.getLands(fid)).length == 7, 'seven villages');
    await check('a newcomer takes the free harbor', () async {
      await joinFamily(cal, nana, fid, code2);
      expectThat(await cal.backend.claimSlot(fid) == freed, 'harbor $freed');
      await cal.backend.putLand(fid, bigLand(cal, freed!));
    });
  });
  await check('a grown-up removes someone', () async {
    await ryan.backend.removeMember(fid, f[6].uid);
    expectThat((await nana.backend.getSlots(fid)).length == 7, 'seven harbors');
  });
  await check('their turn is played for them once they are gone', () async {
    expectThat(await ryan.backend.changeTug(fid, waiting.id, (t) => played(t, 1)) != null, 'played');
  });
  await check('a child deletes their account', () async {
    await f[5].backend.deleteAccount(fid);
    expectThat((await nana.backend.getSlots(fid)).length == 6, 'six harbors');
  });
  await check('everyone leaves and the family closes cleanly', () async {
    for (final p in [leo, f[4], cal, sam, ryan, nana]) {
      try {
        await p.backend.leave(fid);
      } catch (e) {
        throw StateError('${p.name} (${p.adult ? 'grown-up' : 'child'}) could not leave: $e');
      }
    }
    expectThat(await nana.backend.findFamily(code2) == null, 'the code gone');
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('Family server check: see the log')))));
  try {
    await run();
  } catch (e, stack) {
    _failed++;
    _log('FAIL  the check itself stopped: $e ${'$stack'.split('\n').take(4).join(' | ')}');
  }
  _log('DONE passed=$_passed failed=$_failed');
}
