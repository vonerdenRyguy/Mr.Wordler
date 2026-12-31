import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/village/structures.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/game/board_grid.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/infinite_estate_screen.dart' show estateTheme;
import 'package:namer_app/village/drop_reasons.dart';

// Sprint 1: grid styles and region glow, the reason a letter went back, the
// names on harbor tags, and the camera turn by the harbors.
void main() {
  group('board grid', () {
    test('the grid button goes round every style and back', () {
      var s = BoardGridStyle.off;
      final seen = <BoardGridStyle>[];
      for (var i = 0; i < BoardGridStyle.values.length; i++) {
        s = s.next;
        seen.add(s);
      }
      expect(seen.toSet(), BoardGridStyle.values.toSet());
      expect(s, BoardGridStyle.off);
    });

    test('an unknown or missing saved style is the soft grid the board always had', () {
      expect(BoardGridStyle.fromName(null), BoardGridStyle.soft);
      expect(BoardGridStyle.fromName('nonsense'), BoardGridStyle.soft);
      expect(BoardGridStyle.fromName('dots'), BoardGridStyle.dots);
    });

    testWidgets('every style but Off can be seen on the village grass, Bold the most', (tester) async {
      // How far the painted board's pixels are from the bare ground, at most.
      Future<int> contrast(BoardGridStyle style) async {
        final recorder = ui.PictureRecorder();
        BoardGridPainter(
          style: style,
          cell: 40,
          ground: estateTheme.boardColor,
          line: estateTheme.boardBorderColor,
          firstRow: 0,
          lastRow: 3,
          firstCol: 0,
          lastCol: 3,
        ).paint(Canvas(recorder), const Size(120, 120));
        final image = await recorder.endRecording().toImage(120, 120);
        final bytes = (await image.toByteData())!;
        final ground = estateTheme.boardColor;
        var most = 0;
        for (var i = 0; i < bytes.lengthInBytes; i += 4) {
          final d = (bytes.getUint8(i) - ground.red).abs() +
              (bytes.getUint8(i + 1) - ground.green).abs() +
              (bytes.getUint8(i + 2) - ground.blue).abs();
          most = math.max(most, d);
        }
        return most;
      }

      await tester.runAsync(() async {
        final soft = await contrast(BoardGridStyle.soft);
        expect(await contrast(BoardGridStyle.off), lessThan(5));
        expect(soft, greaterThan(30));
        expect(await contrast(BoardGridStyle.dots), greaterThan(30));
        expect(await contrast(BoardGridStyle.bold), greaterThan(soft));
      });
    });

    // A 4x4 board: the left two columns are region 1, the right two region
    // 2, and the bottom row is sea (null).
    int? region(int i) {
      final row = i ~/ 4, col = i % 4;
      if (row == 3) return null;
      return col < 2 ? 1 : 2;
    }

    test('a region border glows between two regions, never along the sea', () {
      final e = regionEdges(
          firstRow: 0, lastRow: 4, firstCol: 0, lastCol: 4, boardWidth: 4, boardHeight: 4, turn: 0, regionOf: region);
      // The right edge of column 1, in the three land rows.
      expect(e.right, [(0, 1), (1, 1), (2, 1)]);
      // Land over sea is no region border.
      expect(e.below, isEmpty);
    });

    test('a turned board glows where it is drawn', () {
      final e = regionEdges(
          firstRow: 0, lastRow: 4, firstCol: 0, lastCol: 4, boardWidth: 4, boardHeight: 4, turn: 1, regionOf: region);
      // A quarter turn lays the border across the screen.
      expect(e.right, isEmpty);
      expect(e.below.length, 3);
    });
  });

  group('why a letter went back', () {
    String? why({
      bool fogged = false,
      bool sea = false,
      bool saved = false,
      bool family = false,
      String? land,
      bool clouds = false,
    }) =>
        refusedDropReason(
            fogged: fogged, sea: sea, savedForFriend: saved, familyLetter: family, othersLand: land, cloudsClosed: clouds);

    test('a square that takes letters needs no note', () => expect(why(), isNull));

    test('each refusal says why', () {
      expect(why(fogged: true), contains('Fog'));
      expect(why(sea: true), contains('sea'));
      expect(why(saved: true), contains('saved for a friend'));
      expect(why(family: true), contains('family'));
      expect(why(land: 'Brocc'), "That is Brocc's land. You build on your own side of the planet.");
      expect(why(land: ''), contains("someone else's land"));
      expect(why(clouds: true), contains('clouds'));
    });

    test('fog is said first, as the drop gate checks it first', () {
      expect(why(fogged: true, sea: true, clouds: true), contains('Fog'));
    });

    test('the tidy note says why the letters left', () {
      expect(tidiedLettersNote(1), contains("it wasn't part of any real word"));
      expect(tidiedLettersNote(3), startsWith('Mr. W tidied 3 letters into your bag'));
    });
  });

  group('harbor names', () {
    test('a real name is shown as it is', () => expect(harborName('Ryan'), 'Ryan'));

    test('the default "Me" is never on a tag', () {
      expect(harborName('Me', familyName: 'Ryan'), 'Ryan');
      expect(harborName('Me'), 'You');
      expect(harborName('Me', familyName: 'Me', fallback: kNoNameYet), kNoNameYet);
      expect(harborName('Me', familyName: kNoNameYet), 'You', reason: 'that is no name either');
      expect(harborName('  '), 'You');
      expect(isDefaultPlayerName(kDefaultPlayerName), isTrue);
    });
  });

  group('camera turn by a harbor', () {
    const phone = Size(411, 891);

    test('the turn is taken the short way round, so the camera never spins on the way down', () {
      // Harbor 7's angle wraps to about 5.5 radians; halfway down it used to
      // turn the camera about 2.7 radians instead of about -0.4.
      final rollBase = harborRollNear(7 * math.pi / 4);
      for (final zoom in [3.0, 5.0, 8.0, 12.0]) {
        final proj = GlobeProjection(size: phone, centerLon: 7 * math.pi / 4, zoom: zoom, rollBase: rollBase, closeUp: true);
        expect(proj.roll.abs(), lessThanOrEqualTo(math.pi / 4 + 1e-9), reason: 'zoom $zoom');
      }
    });

    test('a turn just under a full circle is the same as just over none', () {
      final a = GlobeProjection(size: phone, centerLon: 0, zoom: 6, rollBase: 2 * math.pi - 0.01, closeUp: true);
      final b = GlobeProjection(size: phone, centerLon: 0, zoom: 6, rollBase: -0.01, closeUp: true);
      expect(a.roll, closeTo(b.roll, 1e-9));
    });
  });

  group('a building word outside its region', () {
    const edge = kShoreEdge; // the shore starts just inside this
    WordRun run(String word, int row) =>
        WordRun(word, [for (var i = 0; i < word.length; i++) row * kPlanetBoard + kLanternCol - 2 + i], true);

    test('says where it builds as it lands, once', () {
      final garden = run('GARDEN', kLanternRow + edge - 5);
      expect(regionOfRun(garden.positions), Band.sunnyShore);
      final built = computeStructures([garden]);
      expect(built, isEmpty);
      expect(wrongRegionNote([garden], {garden.positions.last}, built),
          'GARDEN is a Meadow building. Spell it in the Meadow to build it.');
      expect(wrongRegionNote([garden], {}, built), isNull); // a later word says nothing
    });

    test('a building that stands, a kept one and an ordinary word say nothing', () {
      final hut = run('HUT', kLanternRow + edge - 5);
      expect(wrongRegionNote([hut], hut.positions.toSet(), computeStructures([hut])), isNull);
      final garden = run('GARDEN', kLanternRow + edge - 5);
      expect(wrongRegionNote([garden], garden.positions.toSet(), computeStructures([garden], kept: [garden])), isNull);
      final cat = run('CAT', kLanternRow + edge - 5);
      expect(wrongRegionNote([cat], cat.positions.toSet(), const []), isNull);
    });
  });
}
