import '../village/block_homes.dart';
import 'planet.dart' show kZoomGrow;

// A town on the planet: how near you are, and what a tap finds (town_layer.dart).

/// Zoom from which Build shows and the village is no longer one tap area.
const double kBuildZoom = 3 * kZoomGrow;

/// Zoom from which the houses and villagers answer taps.
const double kStreetZoom = 5.5 * kZoomGrow;

/// Where a new house drops in: it and the words round it fill the screen.
const double kHouseZoom = 11 * kZoomGrow;

/// As near as you can come: a cottage is half the screen wide, and you can see
/// what is in a villager's hand.
const double kTownZoom = 22 * kZoomGrow;

/// How near a tap has to be.
const double kTapReach = 28;

sealed class StreetHit {
  const StreetHit();
}

class StreetVillager extends StreetHit {
  const StreetVillager(this.id);
  final String id;
}

/// A building (its picture, or any letter of its word), by its place in
/// [GlobeVillage.buildingRuns].
class StreetBuilding extends StreetHit {
  const StreetBuilding(this.run);
  final int run;
}

/// A decoration, by its place in [GlobeVillage.decor].
class StreetDecor extends StreetHit {
  const StreetDecor(this.index);
  final int index;
}

/// A shrine, by its picture.
class StreetShrine extends StreetHit {
  const StreetShrine(this.pic);
  final String pic;
}

/// A villager home: the house, and the letters in its walls.
class StreetHome extends StreetHit {
  const StreetHome(this.home);
  final BlockHome home;
}

class StreetLetter extends StreetHit {
  const StreetLetter(this.cell);
  final int cell;
}
