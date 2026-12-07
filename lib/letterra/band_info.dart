import '../explore/explore_rules.dart';
import '../explore/island_map.dart';
import '../settings/word_level.dart';
import 'planet.dart';

/// The word length a [band] asks for at [level], or null when the band takes
/// no fog-clearing words (the sea). Up in the clouds it is the Mountains'.
int? bandMinLength(Band band, WordLevel level) {
  final high = band == Band.cloudCap || band == Band.northPeak;
  final ring = high ? Ring.mountains : IslandMap.ringForBand(band);
  if (ring == Ring.coast) return null;
  return minLength(ring, level);
}

/// The chip text shown on the board for the band under the view's centre,
/// for example `Whisper Woods · 4+ letters`.
String bandChipText(Band band, WordLevel level, {bool bay = false, bool clouds = false, bool reserved = false}) {
  if (bay) return 'Open bay · sea';
  if (reserved) return 'Saved for a friend · come back when they join';
  final n = bandMinLength(band, level);
  if (clouds && (band == Band.cloudCap || band == Band.northPeak)) {
    return '${band.displayName} · opens when everyone is joined';
  }
  return switch (band) {
    Band.deep => 'The Deep · open sea',
    Band.northPeak => 'North Peak · the Great Lantern',
    Band.ribbonRiver => 'Ribbon River · $n+ letters to cross',
    _ => '${band.displayName} · $n+ letters',
  };
}
