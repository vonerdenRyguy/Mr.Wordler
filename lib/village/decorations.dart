// Things from Mr. W's Shop that you put on the grass yourself (2026-12-28):
// what each one is, how much ground it takes, and where yours stand.

/// One decoration standing in a village: [what] (a key of [kDecorKinds]) in
/// the middle of board square [cell].
typedef Placed = ({String what, int cell});

/// What a villager does when they come by one.
enum DecorUse { smell, post, look, wave, sit, picnic, ride, feed, cheer, dance }

class DecorKind {
  const DecorKind(this.name, {required this.wide, required this.deep, required this.tall, required this.use, this.frames = 1, this.speed = 0});

  /// As it reads in a sentence: "a flower bed".
  final String name;

  /// Squares of ground to each side of its middle, and to the front and back.
  final double wide, deep;

  /// How many squares of ground behind it its picture hides.
  final double tall;
  final DecorUse use;

  /// How many pictures its moving part has, and how many go by in a second.
  final int frames;
  final double speed;
}

const kDecorKinds = <String, DecorKind>{
  'flowers': DecorKind('flower bed', wide: 0.95, deep: 0.65, tall: 0.6, use: DecorUse.smell),
  'mailbox': DecorKind('mailbox', wide: 0.4, deep: 0.3, tall: 1.4, use: DecorUse.post),
  'lamp': DecorKind('street lamp', wide: 0.3, deep: 0.25, tall: 2.6, use: DecorUse.look),
  'snowman': DecorKind('snowman', wide: 0.5, deep: 0.4, tall: 2.0, use: DecorUse.wave),
  'bench': DecorKind('garden bench', wide: 0.7, deep: 0.35, tall: 1.0, use: DecorUse.sit),
  'picnic': DecorKind('picnic', wide: 1.0, deep: 0.7, tall: 0.4, use: DecorUse.picnic),
  'topiary': DecorKind('bunny bush', wide: 0.45, deep: 0.45, tall: 2.3, use: DecorUse.look),
  'seesaw': DecorKind('seesaw', wide: 0.98, deep: 0.35, tall: 0.8, use: DecorUse.ride),
  'pond': DecorKind('duck pond', wide: 1.25, deep: 0.85, tall: 0.8, use: DecorUse.feed, frames: 8, speed: 5),
  'fountain': DecorKind('fountain', wide: 1.2, deep: 1.15, tall: 2.6, use: DecorUse.cheer, frames: 6, speed: 9),
  'bandstand': DecorKind('bandstand', wide: 1.3, deep: 1.35, tall: 2.9, use: DecorUse.dance),
  'gnome': DecorKind('garden gnome', wide: 0.4, deep: 0.35, tall: 1.2, use: DecorUse.wave),
  'pinwheel': DecorKind('pinwheel', wide: 0.45, deep: 0.3, tall: 2.0, use: DecorUse.look, frames: 6, speed: 11),
  'beehive': DecorKind('beehive', wide: 0.7, deep: 0.5, tall: 1.5, use: DecorUse.look, frames: 8, speed: 9),
  'campfire': DecorKind('campfire', wide: 1.0, deep: 0.6, tall: 1.2, use: DecorUse.sit, frames: 6, speed: 9),
  'lemonade': DecorKind('lemonade stand', wide: 0.95, deep: 0.45, tall: 2.8, use: DecorUse.post),
  'slide': DecorKind('slide', wide: 1.35, deep: 0.45, tall: 2.7, use: DecorUse.cheer),
  'rainbow': DecorKind('rainbow', wide: 1.45, deep: 0.4, tall: 2.1, use: DecorUse.cheer),
  'treehouse': DecorKind('treehouse', wide: 1.25, deep: 0.95, tall: 4.4, use: DecorUse.look),
  'carousel': DecorKind('carousel', wide: 1.42, deep: 1.42, tall: 3.2, use: DecorUse.cheer, frames: 12, speed: 9),
};

/// Only the ones that still exist (a save may come from a newer game).
List<Placed> decorFromJson(Object? json) => [
      for (final d in (json as List?) ?? const [])
        if (d case {'what': final String what, 'at': final int at} when kDecorKinds.containsKey(what)) (what: what, cell: at),
    ];

List<Map<String, Object>> decorToJson(List<Placed> all) => [for (final d in all) {'what': d.what, 'at': d.cell}];

/// How many of [what] are still in your box: you have [owned], and [standing]
/// are out in the village.
int inTheBox(String what, int owned, Iterable<Placed> standing) {
  final left = owned - standing.where((d) => d.what == what).length;
  return left < 0 ? 0 : left;
}
