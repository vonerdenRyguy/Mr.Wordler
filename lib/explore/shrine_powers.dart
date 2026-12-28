import 'island_map.dart';

/// What a shrine does when you visit it, once a day (Ryan, 2026-12-25: a
/// shrine should stand where you found it and do something). Its gift
/// ([ShrineKind.gift]) works all the time as well.
extension ShrinePower on ShrineKind {
  /// Its picture on the planet's sheet (life_sheet.dart), and what floats in it.
  String get pic => 'shrine_$name';

  /// The one button on its card.
  String get action => switch (this) {
        ShrineKind.sight => 'Look',
        ShrineKind.wind => 'Blow',
        ShrineKind.songs => 'Sing',
        ShrineKind.plenty => 'Pick a letter',
      };

  /// What the button does.
  String get power => switch (this) {
        ShrineKind.sight => 'Shows you the nearest hidden thing.',
        ShrineKind.wind => 'Blows the fog off something hidden.',
        ShrineKind.songs => 'Sings to a villager, and fills their heart a little.',
        ShrineKind.plenty => 'Gives you any letter you want.',
      };

  /// What it always does, in a few words.
  String get always => switch (this) {
        ShrineKind.sight => 'Three places glow on your planet.',
        ShrineKind.wind => 'You can hold one more free Swap.',
        ShrineKind.songs => 'Your village has its own song.',
        ShrineKind.plenty => 'A letter waits in an empty bag.',
      };
}

/// The shrines in [found], where they stand on [map].
List<({String pic, int cell})> shrineSpots(IslandMap map, Set<ShrineKind> found) => [
      for (final s in map.specials)
        if (s.shrine case final k? when found.contains(k)) (pic: k.pic, cell: s.cell),
    ];

/// What something hidden is, for the Shrine of Sight.
String hiddenName(SpecialKind kind) => switch (kind) {
      SpecialKind.chest => 'a treasure chest',
      SpecialKind.goldenSquare => 'a golden square',
      SpecialKind.boulder => 'a boulder',
      SpecialKind.shrine => 'another shrine',
      SpecialKind.landmark => 'a landmark',
      SpecialKind.villager => 'someone who wants to move in',
      SpecialKind.lore => 'a riddle stone',
    };
