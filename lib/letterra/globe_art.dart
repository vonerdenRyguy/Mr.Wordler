import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show State, StatefulWidget, ValueNotifier;

import 'planet.dart';

// The planet's art (spec-18b): a painted map of the land seen from above and
// one sheet of small ready-made 3D pictures. Both are made by
// tool/globe_art/ (make_map.py and sprites.html).

/// The map pictures cover these board rows/columns (the rest is plain sea).
const double kMapFrom = 5;
const double kMapSpan = 490;

/// The pictures on assets/globe/sprites.webp, left to right, top to bottom.
enum GlobeSprite {
  oak,
  oakSmall,
  pine,
  pineSmall,
  puff,
  puffWide,
  cloud,
  boulder,
  peakA,
  peakB,
  peakC,
  ruin,
  lantern,
  port,
  boatGold,
  flagGold,
  houseRed,
  houseBlue,
  houseGold,
  houseGreen,
  barn,
  mill,
  well,
  star,
  whale,
  octopus,
  lamp,
  boatCoral,
  boatGreen,
  flagCoral,
  flagGreen,
  housePurple,
  farm,
  tower,
  bridge,
  garden,
  flagBlank,
  // spec-22 E: the new region buildings (cells 37-53).
  hut,
  dock,
  boat,
  shell,
  den,
  cabin,
  swing,
  lodge,
  dam,
  canoe,
  fort,
  castle,
  statue,
  cave,
  mine,
  igloo,
  tunnel,
  // The tiny town seen from afar (cells 54-61): a timber cottage in each
  // region's colours, and a field.
  cotShore,
  cotMeadow,
  cotWoods,
  cotRiver,
  cotHills,
  cotMountains,
  cotClouds,
  field;

  static const double cell = 384;

  ui.Rect get rect => ui.Rect.fromLTWH((index % 8) * cell, (index ~/ 8) * cell, cell, cell);
}

class GlobeArt {
  GlobeArt._(this._land, this.sprites, this.town, this.life, this.grass, this.bits, this.sand, this.rock, this.water, this.decor);

  final ui.Image _land;
  final ui.Image sprites;

  /// The buildings and the parts of the cottages (town_sheet.dart).
  final ui.Image town;

  /// The towns on the planet: houses, trees and the parts of their people
  /// (life_sheet.dart).
  final ui.Image life;

  /// The meadow close to: a patch of grass that repeats every [grassCells]
  /// squares, and what grows on it (as [groundBits]).
  final ui.Image grass, bits;
  static const double grassCells = 6;

  /// The other ground (make_ground.py), which repeats as the grass does: sand,
  /// also the snow; rock; and threads of light on water. Pale, so the painter
  /// gives each its colour.
  final ui.Image sand, rock, water;

  /// What the shop sells for the village, and a few more poses for its people
  /// (decor_sheet.dart).
  final ui.Image decor;

  /// The art once it is loaded (null until then, and always in tests).
  static GlobeArt? loaded;
  static Future<GlobeArt>? _loading;

  static Future<GlobeArt> load() => _loading ??= _read();

  /// For a screen that shows the art: [then] runs once it has loaded, if it
  /// wasn't already. Does nothing in tests (one that wants the art calls
  /// [load]), or whether it arrives in time would depend on the computer.
  static void whenLoaded(void Function() then) {
    if (loaded != null || Platform.environment.containsKey('FLUTTER_TEST')) return;
    load().then((_) => then(), onError: (_) {});
  }

  static Future<GlobeArt> _read() async {
    // All at once: the phone unpacks them side by side, so the game opens
    // sooner.
    final all = await Future.wait(
        [
          for (final n in const [
            'map_land.jpg', 'sprites.webp', 'town.webp', 'life.webp', 'grass.webp', 'bits.webp', 'sand.webp', 'rock.webp', 'water.webp', 'decor.webp' //
          ])
            _picture(n)
        ]);
    return loaded = GlobeArt._(all[0], all[1], all[2], all[3], all[4], all[5], all[6], all[7], all[8], all[9]);
  }

  /// People and small things drawn large, for the movies and the big cards
  /// (close_sheet.dart). It is about 50 MB once unpacked, so it is only here
  /// while a screen with [CloseUpArt] is open, and a little after.
  static final closeUp = ValueNotifier<ui.Image?>(null);
  static int _closeUsers = 0;
  static Timer? _closeEnd;

  static Future<void> loadCloseUp() async {
    if (closeUp.value != null) return;
    final image = await _picture('close.webp');
    closeUp.value == null ? closeUp.value = image : image.dispose();
  }

  static void _useCloseUp(bool on) {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    _closeUsers += on ? 1 : -1;
    _closeEnd?.cancel();
    if (on) return unawaited(loadCloseUp().catchError((_) {}));
    if (_closeUsers > 0) return;
    _closeEnd = Timer(const Duration(seconds: 40), () {
      final old = closeUp.value;
      closeUp.value = null;
      old?.dispose();
    });
  }

  static Future<ui.Image> _picture(String name) async {
    final data = await rootBundle.load('assets/globe/$name');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  }

  // Each map is about 40 MB once unpacked, so only two are ever kept: the one
  // with land everywhere, and the last one with open bays.
  ui.Image? _mixed;
  int _mixedKey = -1;
  final _making = <int, Future<void>>{};

  static int _keyOf(Set<int> taken) => taken.fold(0, (key, s) => key | 1 << s);

  /// Is the map for these harbors ready to draw?
  bool hasMapFor(Set<int> taken) => taken.length >= kHarborSlots || _mixedKey == _keyOf(taken);

  /// Makes the map for these harbors, reading the bays picture only for as
  /// long as it takes.
  Future<void> prepareMapFor(Set<int> taken) {
    if (hasMapFor(taken)) return Future.value();
    final key = _keyOf(taken);
    return _making.putIfAbsent(key, () async {
      try {
        final bays = await _picture('map_bays.jpg');
        _mixed = _mix(bays, taken);
        _mixedKey = key;
        bays.dispose();
      } finally {
        unawaited(_making.remove(key));
      }
    });
  }

  /// The map with land at the [taken] harbors and open bays at the others.
  /// Until [prepareMapFor] has made it: the last one, or land everywhere.
  ui.Image mapFor(Set<int> taken) => taken.length >= kHarborSlots ? _land : _mixed ?? _land;

  ui.Image _mix(ui.Image bays, Set<int> taken) {
    final w = _land.width.toDouble();
    final centre = ui.Offset(w * (kLanternCol + 0.5 - kMapFrom) / kMapSpan, w * (kLanternRow + 0.5 - kMapFrom) / kMapSpan);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImage(bays, ui.Offset.zero, ui.Paint());
    for (final s in taken) {
      const half = math.pi / kHarborSlots;
      ui.Offset at(double lon) => centre + ui.Offset(math.sin(lon), math.cos(lon)) * w;
      final a = slotAngle(s);
      canvas.save();
      canvas.clipPath(ui.Path()..addPolygon([centre, at(a - half), at(a), at(a + half)], true));
      canvas.drawImage(_land, ui.Offset.zero, ui.Paint());
      canvas.restore();
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_land.width, _land.height);
    picture.dispose();
    return image;
  }
}

/// For a screen that shows people or things large: keeps the sharp close-up
/// pictures ready while it is open.
mixin CloseUpArt<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    GlobeArt._useCloseUp(true);
  }

  @override
  void dispose() {
    GlobeArt._useCloseUp(false);
    super.dispose();
  }
}

/// How thickly the planet draws the Hush over still-covered land, 0-1. (Inside
/// the village the fog is unchanged; this is only the view from space.)
double hushThickness(Band band) => switch (band) {
      Band.sunnyShore || Band.deep => 0,
      Band.meadow => 0.10,
      Band.whisperWoods => 0.42,
      Band.echoMountains => 0.75,
      _ => 1,
    };

/// Something standing on the planet: a tree, a peak, a puff of the Hush.
class GlobeDecor {
  const GlobeDecor(this.row, this.col, this.x, this.y, this.z, this.sprite, this.cells, {this.hush = false});

  final int row, col;

  /// Where it stands on the unit sphere.
  final double x, y, z;
  final GlobeSprite sprite;

  /// Width of the whole picture, in board cells.
  final double cells;

  /// A puff of the Hush: shown only while its land is still covered.
  final bool hush;
}

final _decorCache = <int, List<GlobeDecor>>{};

/// Everything that stands on the land for these taken harbors (the same every
/// time).
List<GlobeDecor> globeDecorFor(Set<int> taken) {
  var key = 0;
  for (final s in taken) {
    key |= 1 << s;
  }
  return _decorCache.putIfAbsent(key, () {
    final rnd = math.Random(18);
    final out = <GlobeDecor>[];
    void put(double row, double col, GlobeSprite sprite, double cells, {bool hush = false}) {
      final r = row.round(), c = col.round();
      if (bandAt(r, c) == Band.deep || isBay(r, c, taken)) return;
      final dr = row - kLanternRow, dc = col - kLanternCol;
      final d = math.sqrt(dr * dr + dc * dc);
      final lat = latOfDistance(d), lon = math.atan2(dc, dr);
      out.add(GlobeDecor(
          r, c, math.cos(lat) * math.sin(lon), math.sin(lat), math.cos(lat) * math.cos(lon), sprite, cells * kPlanetGrow,
          hush: hush));
    }

    // Rings round the Lantern, so things are as far apart on the globe as on
    // the ground (the board's disc is squeezed towards the shore).
    void rings(double from, double to, double gap, void Function(double r, double c, double u) place) {
      gap *= kPlanetGrow;
      for (var d = from; d < to; d += gap) {
        final lat = latOfDistance(d);
        final around = 4 * kHarborDistance * math.cos(lat).abs();
        final n = math.max(1, (around / gap).round());
        for (var i = 0; i < n; i++) {
          final lon = (i + rnd.nextDouble() * 0.8) * 2 * math.pi / n;
          final dd = d + (rnd.nextDouble() - 0.5) * gap;
          place(kLanternRow + dd * math.cos(lon), kLanternCol + dd * math.sin(lon), rnd.nextDouble());
        }
      }
    }

    // Ranges follow the bands; gaps and sizes grow with the planet, so it
    // looks the same from afar (spec-22 D).
    int e(Band b) => b.outerEdge;
    rings(e(Band.whisperWoods) + 2.0, e(Band.meadow) - 1.0, 9, (r, c, u) {
      if (u < 0.5) put(r, c, u < 0.3 ? GlobeSprite.oak : GlobeSprite.oakSmall, 17);
    });
    rings(e(Band.ribbonRiver) + 2.0, e(Band.whisperWoods) + 1.0, 5.4, (r, c, u) {
      put(r, c, GlobeSprite.values[u < 0.4 ? 2 : (u < 0.7 ? 3 : (u < 0.85 ? 0 : 1))], 18 + u * 4);
    });
    rings(e(Band.echoMountains) + 3.0, e(Band.ruinHills) - 1.0, 8, (r, c, u) {
      if (u < 0.2) put(r, c, GlobeSprite.ruin, 13);
      if (u > 0.5) put(r, c, u > 0.75 ? GlobeSprite.boulder : GlobeSprite.oakSmall, 12);
    });
    rings(e(Band.cloudCap) + 2.0, e(Band.echoMountains).toDouble(), 10, (r, c, u) {
      put(r, c, u < 0.4 ? GlobeSprite.peakA : (u < 0.75 ? GlobeSprite.peakB : GlobeSprite.peakC), 23 + u * 9);
    });
    rings(e(Band.northPeak) + 2.0, kShoreEdge.toDouble(), 13, (r, c, u) {
      // The Hush thins towards the shore, so the planet always shows where you
      // could go next instead of a blank white ball.
      // A few big soft clouds: the mist on the ground does the covering.
      final t = hushThickness(bandAt(r.round(), c.round()));
      if (rnd.nextDouble() > t * t * 0.8) return;
      put(r, c, u < 0.3 ? GlobeSprite.puff : GlobeSprite.puffWide, 24 + u * 12, hush: true);
    });
    return out;
  });
}
