import 'dart:math' as math;

import 'planet.dart';

// Footbridges (spec-21): each Word Bridge finished with a person adds a small
// wooden footbridge over the Ribbon River in front of your harbor, at most 3.
// Picture only, like the port: not on the board, moves nothing, no word rules.
// Spec-19's roads take these spots later.

const int kMaxFootbridges = 3;

/// Where footbridge [i] (0, 1, 2) of the village at harbor [slot] crosses the
/// river: its two ends as distances from the Lantern and an angle (radians,
/// as [slotAngle]). The first is straight in front of the harbor, the next two
/// either side of it.
({double from, double to, double angle}) footbridgeSpot(int slot, int i) {
  const sideways = [0.0, -9.0, 9.0]; // squares along the river
  final inner = Band.ruinHills.outerEdge.toDouble(), outer = Band.ribbonRiver.outerEdge.toDouble();
  final mid = (inner + outer) / 2;
  return (
    from: inner - 1.2,
    to: outer + 1.6,
    angle: slotAngle(slot) + sideways[i.clamp(0, 2)] / mid,
  );
}

/// The board cell under a point [d] from the Lantern at [angle].
int footbridgeCell(double d, double angle) {
  final row = (kLanternRow + d * math.cos(angle)).floor();
  final col = (kLanternCol + d * math.sin(angle)).floor();
  return row * kPlanetBoard + col;
}
