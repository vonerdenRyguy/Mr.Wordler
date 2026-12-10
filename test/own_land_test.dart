import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart';

(int, int) _rc(int cell) => (cell ~/ kPlanetBoard, cell % kPlanetBoard);

void main() {
  test('your own harbor and its village are yours, a neighbour\'s are not', () {
    final (r0, c0) = _rc(harborCell(0));
    final (r1, c1) = _rc(harborCell(1));
    expect(onOthersLand(r0, c0, 0, {0, 1}), isFalse);
    expect(onOthersLand(r0 - 6, c0 + 3, 0, {0, 1}), isFalse);
    expect(onOthersLand(r1, c1, 0, {0, 1}), isTrue);
    expect(onOthersLand(r1 - 6, c1 - 3, 0, {0, 1}), isTrue);
    // And the other way round for the neighbour.
    expect(onOthersLand(r0, c0, 1, {0, 1}), isTrue);
    expect(onOthersLand(r1, c1, 1, {0, 1}), isFalse);
  });

  test('the land belongs to the nearest harbor', () {
    final (r7, c7) = _rc(harborCell(7));
    final (r1, c1) = _rc(harborCell(1));
    expect(landOwner(r7, c7, 0, {0, 1, 7}), 7);
    expect(landOwner(r1, c1, 0, {0, 1, 7}), 1);
    final (r0, c0) = _rc(harborCell(0));
    expect(landOwner(r0, c0, 0, {0, 1, 7}), isNull);
  });

  test('alone, or next to an empty harbor, everything is yours', () {
    final (r1, c1) = _rc(harborCell(1));
    expect(onOthersLand(r1, c1, 0, {0}), isFalse);
    expect(onOthersLand(r1, c1, 0, const <int>{}), isFalse);
  });

  test('two neighbours meet halfway, so a road can still join them', () {
    final (r0, c0) = _rc(harborCell(0));
    final (r1, c1) = _rc(harborCell(1));
    // Walk from one harbor to the other: the land changes hands exactly once,
    // and the two squares either side of the line are each someone's own.
    var changes = 0;
    bool? last;
    for (var t = 0; t <= 100; t++) {
      final r = (r0 + (r1 - r0) * t / 100).round();
      final c = (c0 + (c1 - c0) * t / 100).round();
      final theirs = onOthersLand(r, c, 0, {0, 1});
      if (last != null && last != theirs) changes++;
      last = theirs;
    }
    expect(changes, 1);
    // Somewhere on the line a square of mine sits right next to one of theirs.
    var touching = false;
    for (var r = 0; r < kPlanetBoard && !touching; r++) {
      for (var c = 0; c + 1 < kPlanetBoard && !touching; c++) {
        final a = onOthersLand(r, c, 0, {0, 1}), b = onOthersLand(r, c + 1, 0, {0, 1});
        if (a != b && bandAt(r, c) == Band.meadow) touching = true;
      }
    }
    expect(touching, isTrue);
  });

  test('the clouds and the Peak belong to everyone', () {
    for (var r = 0; r < kPlanetBoard; r += 7) {
      for (var c = 0; c < kPlanetBoard; c += 7) {
        final band = bandAt(r, c);
        if (band == Band.cloudCap || band == Band.northPeak) {
          expect(onOthersLand(r, c, 0, {0, 1, 7, 2}), isFalse, reason: '($r, $c)');
        }
      }
    }
  });
}
