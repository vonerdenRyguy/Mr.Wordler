import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_painter.dart';
import 'package:namer_app/letterra/planet.dart' show latOfDistance;

// Roads keep their size beside the houses while the planet turns (Ryan,
// 2026-12-21).

void main() {
  const lat = 0.3;
  GlobeProjection camera() =>
      GlobeProjection(size: const Size(400, 850), centerLon: 0, centerLat: lat, zoom: 12, closeUp: true);
  Offset at(double lat, [double lon = 0]) {
    final b = sphereToBoard(lat, lon);
    return Offset(b.col, b.row);
  }

  test('a road is its usual width where the camera looks, thinner further off', () {
    final proj = camera();
    double beside(double l) => squareLookAt(proj, at(l)) / groundScale(at(l));
    expect(beside(lat), closeTo(1, 0.02));
    expect(beside(lat + 0.05), lessThan(1));
    expect(beside(lat - 0.03), greaterThan(1));
  });

  test('roads and houses are as big as the ground they stand on, all the way up the planet', () {
    const size = Size(400, 850);
    for (final d in [213.0, 160.0, 110.0, 60.0, 30.0]) {
      final here = Offset(250.5, 250.5 + d), lat = latOfDistance(d);
      final proj = GlobeProjection(size: size, centerLon: 0, centerLat: lat, zoom: 12, closeUp: true);
      // One square across, measured on the ground itself.
      final square = (boardPoint(proj, here.dy, here.dx + .5, 0).p - boardPoint(proj, here.dy, here.dx - .5, 0).p).distance;
      expect(standSpot(proj, size, here)!.cell / square, closeTo(1, 0.03), reason: '$d squares from the Lantern');
      // (cellPixels counts a square as pi / 2 of one, everywhere.)
      expect(proj.cellPixels * squareLookAt(proj, here) / square, closeTo(math.pi / 2, 0.05), reason: '$d squares from the Lantern');
    }
  });

  test('it goes by the same size as the houses', () {
    final proj = camera();
    double house(double l) => standSpot(proj, const Size(400, 850), at(l))!.cell;
    expect(squareLookAt(proj, at(lat + 0.04)) / squareLookAt(proj, at(lat)),
        closeTo(house(lat + 0.04) / house(lat), 0.001));
  });

  test('it never jumps, not even off the screen or over the horizon', () {
    final proj = camera();
    for (final sideways in [false, true]) {
      var last = squareLookAt(proj, at(lat));
      for (var a = 0.0; a < math.pi / 3; a += 0.001) {
        final now = squareLookAt(proj, sideways ? at(lat, a) : at(lat + a));
        expect((now - last).abs(), lessThan(0.05), reason: 'at $a, sideways $sideways');
        last = now;
      }
      expect(last, 0);
    }
  });
}
