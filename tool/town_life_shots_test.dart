import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/region_particles.dart';
import 'package:namer_app/letterra/street.dart';
import 'package:namer_app/letterra/tiny_town.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/letterra/waves.dart';
import 'package:namer_app/village/decorations.dart';
import 'package:namer_app/village/magic_word.dart';

import '../test/widget_test.dart' show loadAppFonts;

// The town up close, with its people about: build/shots/life-*.png
const _village = [
  '          W           ',
  '  F    S  E           ',
  ' BARN  H  L    GARDEN ',
  '  R HOUSE LANE A      ',
  '  M    L       T VANS ',
  '   TOP LODGE   E ARENA',
  '   ON    O       NETS ',
  '   E     CABIN     D  ',
  '        BKE   CARE    ',
  '  TAB   O     AREA    ',
  '  ONES  A     REAR    ',
  '     HUT      EARS    ',
];
const _small = ['  WELL ', '   A   ', 'CAT    ', ' N     ', 'HUT    '];
final _words = {for (final w in kMagicWords) w.word};

GlobeVillage _lay(int slot, int row, int col, List<String> rows, [List<Placed> decor = const []]) {
  final letters = <int, String>{
    for (var r = 0; r < rows.length; r++)
      for (var c = 0; c < rows[r].length; c++)
        if (rows[r][c] != ' ') (row + r) * kPlanetBoard + col + c: rows[r][c],
  };
  return _village2(slot, letters, decor);
}

GlobeVillage _village2(int slot, Map<int, String> letters, [List<Placed> decor = const []]) {
  final runs = <({String word, List<int> cells})>[];
  for (final step in [1, kPlanetBoard]) {
    for (final c in letters.keys) {
      if (letters.containsKey(c - step)) continue;
      final cells = [for (var i = c; letters.containsKey(i); i += step) i];
      final word = cells.map((i) => letters[i]).join();
      if (_words.contains(word)) runs.add((word: word, cells: cells));
    }
  }
  return GlobeVillage(slot: slot, name: 'Brocc', letters: letters, buildingRuns: runs, buildings: [for (final r in runs) r.word], decor: decor);
}

void main() {
  setUpAll(loadAppFonts);
  testWidgets('town life', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      const size = Size(411, 860);
      Future<void> shot(String name, GlobeVillage v, double zoom,
          {int people = 7, double after = 9, Offset? at, bool petals = true, double shift = 0, TownLife? now}) async {
        final town = TinyTown.of(v);
        final life = now ?? TownLife(town, [
          for (var i = 0; i < people; i++) TownFolk(id: 'v$i', name: 'V$i', harbor: v.slot, best: i == 2),
        ]);
        for (var t = 0.0; now == null && t < after; t += 1 / 60) {
          life.tick(1 / 60);
        }
        final mid = at ?? town.middle + town.front * shift;
        final s = boardToSphere(mid.dy, mid.dx);
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec)..scale(2);
        final proj = GlobeProjection(
            size: size, centerLon: s.lon, centerLat: s.lat, zoom: zoom, rollBase: harborRollNear(s.lon), closeUp: true);
        final near = proj.cellPixels >= kTownAlive;
        GlobePainter(
          centerLon: s.lon,
          centerLat: s.lat,
          rollBase: harborRollNear(s.lon),
          zoom: zoom,
          villages: [v],
          takenSlots: kAllHarbors,
          emptyHarbors: kAllHarbors.difference({v.slot}),
          isHushed: (r, c, _) => (Offset(c.toDouble(), r.toDouble()) - mid).distance > 60,
          closeUp: true,
          liveTowns: near,
          art: GlobeArt.loaded,
        ).paint(canvas, size);
        if (near) paintWaves(canvas, size, proj, [v], after);
        if (near) paintTowns(canvas, size, proj, GlobeArt.loaded!.life, [v], lives: {v.slot: life}, time: after);
        if (near && petals) ParticlePainter(band: Band.meadow, time: ValueNotifier(after)).paint(canvas, size);
        final image = await rec.endRecording().toImage(822, 1720);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/life-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      }

      // A strip of one villager: from the first moment [when] is true.
      Future<void> film(String name, GlobeVillage v, bool Function(TownLife, TownWalker) when,
          {double zoom = kTownZoom, double every = 0.7, bool home = false, int frames = 8, Offset? at}) async {
        final town = TinyTown.of(v);
        final life = TownLife(town, [TownFolk(id: 'v3', name: 'A', home: home ? town.things.firstWhere((t) => t.block != null).block : null)]);
        final w = life.walkers.single;
        var t = 0.0;
        void run(double s) {
          for (final end = t + s; t < end; t += 1 / 60) {
            life.tick(1 / 60);
          }
        }

        while (!when(life, w) && t < 900) {
          run(1 / 60);
        }
        final mid = at ?? w.at;
        for (var i = 0; i < frames; i++) {
          await shot('$name$i', v, zoom, now: life, at: mid, after: t);
          run(every);
        }
      }

      if (Platform.environment['ONLY'] == 'sea') {
        final v = _lay(0, 452, 246, _small), town = TinyTown.of(v);
        for (final (i, t) in const [(0, 3.0), (1, 4.2), (2, 5.4)].toList().indexed.map((e) => e.$2)) {
          await shot('sea$i', v, kTownZoom * 0.6, at: town.middle + town.front * 12, after: t);
        }
        for (final (i, z) in const [1.0, 0.6, 0.4, 0.25].indexed) {
          await shot('port$i', v, kTownZoom * z, at: town.anchor + town.front * (kShoreEdge - (town.anchor - const Offset(250.5, 250.5)).distance), after: 4.5);
        }
        await shot('sea3', v, kStreetZoom * 0.8, at: town.middle + town.front * 8 + town.right * 12, after: 3);
        return;
      }
      if (Platform.environment['ONLY'] == 'decor') {
        // Every decoration by a road, a villager using it, and a decorated town.
        for (final what in Platform.environment['WHAT']?.split(',') ?? kDecorKinds.keys) {
          final bare = _lay(0, 440, 245, const ['CATALOGUES']);
          final cell = TinyTown.of(bare).roomNear(what, TinyTown.spot(443 * kPlanetBoard + 250))!;
          final v = _lay(0, 440, 245, const ['CATALOGUES'], [(what: what, cell: cell)]);
          await film('decor-$what', v, (l, w) => w.going >= 10000 && w.bubble != null,
              every: 1.1, frames: 4, zoom: kTownZoom * 0.75, at: TinyTown.spot(cell));
        }
        var town = _lay(0, 440, 240, _village);
        final put = <Placed>[];
        for (final (what, r, c) in const [
          ('carousel', 452, 256), ('fountain', 445, 255), ('pond', 440, 247), ('bench', 447, 243), ('lamp', 444, 249),
          ('flowers', 449, 252), ('flowers', 443, 242), ('bandstand', 452, 236), ('mailbox', 446, 246), ('picnic', 455, 247),
          ('seesaw', 438, 254), ('snowman', 440, 262), ('topiary', 450, 262), ('treehouse', 436, 247), ('slide', 448, 262),
          ('lemonade', 446, 238), ('campfire', 455, 254), ('beehive', 442, 258), ('gnome', 448, 246), ('pinwheel', 451, 248), ('rainbow', 436, 260),
        ]) {
          final cell = TinyTown.of(town).roomNear(what, Offset(c + .5, r + .5));
          if (cell == null) continue;
          put.add((what: what, cell: cell));
          town = _lay(0, 440, 240, _village, [...put]);
        }
        for (final (i, z) in const [0.62, 0.4, 0.28].indexed) {
          await shot('decorated$i', town, kTownZoom * z, people: 9, after: 26, shift: 1);
        }
        return;
      }
      if (Platform.environment['ONLY'] == 'cards') {
        // Each building's picture for the cards: build/shots/cards.png
        final rec = ui.PictureRecorder(), canvas = Canvas(rec)..drawColor(const Color(0xFFCFE9F7), BlendMode.src);
        for (final (i, w) in _words.indexed) {
          canvas.save();
          canvas.translate(10 + (i % 8) * 190, 10 + (i ~/ 8) * 190);
          (BuildingPicture(w, silhouette: i > 23 ? const Color(0xFF4A4458) : null, fallback: const SizedBox()).build(_None()) as CustomPaint)
              .painter!
              .paint(canvas, const Size(170, 170));
          canvas.restore();
        }
        final image = await rec.endRecording().toImage(1530, 780);
        File('build/shots/cards.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        return;
      }
      // Every building at work, with somebody visiting: life-act-WORD0..5.png
      for (final word in Platform.environment['WORDS']?.split(',') ?? _words.difference(const {'DOCK'})) {
        final v = _lay(0, 440, 245, [word]), place = TinyTown.of(v).things.single;
        await film('act-$word', v, (l, w) => w.going == 0 && (w.perch != null || w.bubble != null),
            every: 1.1, frames: 6, zoom: kTownZoom * 0.75, at: place.far - TinyTown.of(v).front * 0.8);
      }
      if (Platform.environment['ONLY'] == 'acts') return;
      final through = _lay(0, 440, 247, const ['  C ', '  A ', '  TO', '  ON', '  W ', '  N ']);
      final across = _lay(0, 440, 245, const ['A     E', 'LOTONES', '  ON  T']);
      bool atDoor(TownLife l, TownWalker w) => l.doors.isNotEmpty;
      for (final (n, x) in [('through', through), ('across', across)]) {
        final house = TinyTown.of(x).things.single;
        await film(n, x, atDoor, every: 0.45, zoom: kTownZoom * 0.8, at: house.far - TinyTown.of(x).front * 0.7);
      }
      final sunny = _lay(0, 440, 245, const ['GARDEN', '   E  ', ' HUT  ']), t0 = TinyTown.of(sunny);
      final bed = t0.things.firstWhere((t) => t.pic == 'garden'), hot = t0.things.firstWhere((t) => t.pic == 'hut');
      await film('pick', sunny, (l, w) => w.pose.startsWith('bend') && w.bubble == 'b_flower', every: 1, at: bed.far - t0.front * 0.3);
      await film('sun', sunny, (l, w) => w.pose.startsWith('cheer') && w.held == 'bag', every: 1.1, at: (hot.seat ?? hot.far) * 0.6 + hot.far * 0.4 - t0.front * 0.5);

      // Real boards (letters from the Pixel), as spelled and as the town.
      final real = jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
      for (final e in real.entries) {
        final letters = {for (final l in (e.value as Map<String, dynamic>).entries) int.parse(l.key) + 60 * kPlanetBoard: l.value as String};
        final v = _village2(0, letters);
        await shot(e.key, v, kStreetZoom, petals: false, people: 4);
        await shot('${e.key}-near', v, kTownZoom * 0.7, people: 4, after: 20);
        await shot('${e.key}-far', v, 1.6, people: 4);
        await shot('${e.key}-mid', v, kBuildZoom, people: 4);
        File('build/shots/${e.key}.json').writeAsStringSync(jsonEncode({for (final l in letters.entries) '${l.key}': l.value}));
      }
      final v = _lay(0, 432, 239, _village), town = TinyTown.of(v);
      await shot('whole', v, kStreetZoom * 0.75);
      await shot('street', v, kStreetZoom);
      final garden = town.things.firstWhere((t) => t.pic == 'garden');
      await shot('near', v, kTownZoom, at: garden.far + town.front * 2, after: 14);
      final hut = town.things.firstWhere((t) => t.pic == 'hut');
      await shot('hut', v, kTownZoom * 0.7, at: hut.far - town.front * 2, after: 30);
      await shot('far', v, 1.6);
      await shot('space', v, 1.0);
      File('build/shots/whole.json').writeAsStringSync(jsonEncode({for (final l in v.letters.entries) '${l.key}': l.value}));
      await shot('small', _lay(0, 452, 246, _small), kStreetZoom, people: 2);
      await shot('new', const GlobeVillage(slot: 0, name: 'New', buildings: [], letters: {}), kStreetZoom, people: 0);
      for (final (slot, row, col) in const [(1, 380, 380), (2, 246, 432), (4, 45, 239), (6, 246, 46), (7, 380, 105)]) {
        await shot('harbor$slot', _lay(slot, row, col, _village), kStreetZoom * 0.75);
      }
    });
  });
}

class _None extends Fake implements BuildContext {}
