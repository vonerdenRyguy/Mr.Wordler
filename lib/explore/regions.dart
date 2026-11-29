import '../letterra/globe_painter.dart' show reachOfBand;
import '../letterra/planet.dart';
import 'fog.dart';

/// Coins the first time a village's cleared land reaches a region (spec-18b).
const kRegionCoins = 15;

/// Every region (as a reach number, see `reachName`) with cleared land.
Set<int> regionsCleared(FogMap fog) {
  final out = <int>{};
  for (var r = kLanternRow - kShoreEdge; r <= kLanternRow + kShoreEdge; r++) {
    for (var c = kLanternCol - kShoreEdge; c <= kLanternCol + kShoreEdge; c++) {
      if (!fog.isCleared(r * kPlanetBoard + c)) continue;
      final band = bandAt(r, c);
      if (band != Band.deep) out.add(reachOfBand(band));
    }
  }
  return out;
}
