import '../explore/island_map.dart';
import 'planet.dart';
import 'town_life.dart';

/// What waits on a square to be found out, as a little scene (Ryan,
/// 2026-12-26, in place of gold circles): a shrine as a ruin of itself, a
/// villager stuck somewhere and waving for help, a half-buried chest. The
/// pictures are in tool/globe_art/finds_part.js.
class FindScene {
  const FindScene(this.pic, this.label, {this.who});

  /// Its picture; for somebody stuck, `stuck_…` with a `_b` behind them and a
  /// `_f` in front.
  final String pic;

  /// What a screen reader says is there.
  final String label;

  /// Who is stuck there: the very villager who will move in.
  final TownFolk? who;

  /// Next to a villager; a ruin is as big as the shrine it was.
  double get size => pic.startsWith('ruin_') ? 1.25 : 1;

  /// How wide the picture is, in units.
  double get wide => switch (pic) {
        'find_landmark' => 2.2,
        'find_boulder' || 'find_chest' => 1.3,
        'find_gold' || 'find_lore' => 1.0,
        _ => who == null ? 2.0 : 1.4,
      };
}

/// The scene on [sp]'s square, for the village at harbor [slot].
FindScene findScene(SpecialTile sp, Band band, int slot) => switch (sp.kind) {
      SpecialKind.shrine => FindScene('ruin_${sp.shrine!.name}', 'a broken-down shrine'),
      SpecialKind.villager => FindScene('stuck_${_stuckIn(band, sp.cell)}', 'someone who is stuck',
          who: TownFolk(id: sp.id, name: '', harbor: slot)),
      SpecialKind.chest => const FindScene('find_chest', 'a half-buried chest'),
      SpecialKind.goldenSquare => const FindScene('find_gold', 'a golden square'),
      SpecialKind.boulder => const FindScene('find_boulder', 'a boulder'),
      SpecialKind.landmark => const FindScene('find_landmark', 'an old ruin'),
      SpecialKind.lore => const FindScene('find_lore', 'a riddle stone'),
    };

String _stuckIn(Band band, int cell) => switch (band) {
      Band.northPeak || Band.cloudCap || Band.echoMountains => 'snow',
      Band.ribbonRiver || Band.whisperWoods => cell.isEven ? 'log' : 'bramble',
      _ => cell.isEven ? 'hole' : 'bramble',
    };
