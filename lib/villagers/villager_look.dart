import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import 'families.dart' show isKid, parentsOf;

// How a villager looks (spec-16, redrawn in spec-34). A little person drawn in
// code: hair or a hat, a face, arms, legs and an outfit. Everything comes from
// their id, so a villager never changes and neighbours rarely match.

const _outfits = <Color>[
  Color(0xFF7FB8E0),
  Color(0xFFE3A6C8),
  Color(0xFF9BCB6E),
  Color(0xFFF6C443),
  Color(0xFFE57373),
  Color(0xFFB39DDB),
  Color(0xFFFFB74D),
  Color(0xFF4DB6AC),
];

const _skins = <Color>[
  Color(0xFFF8D9B8),
  Color(0xFFEBC09A),
  Color(0xFFD29B72),
  Color(0xFFA9714B),
  Color(0xFF8E5C3A),
];

const _hairs = <Color>[
  Color(0xFF3B2A20),
  Color(0xFF6B4226),
  Color(0xFFC98B3B),
  Color(0xFFE8C46A),
  Color(0xFFB5472F),
  Color(0xFF555555),
  Color(0xFF2B3A67),
];

const _pants = <Color>[
  Color(0xFF5B6C8F),
  Color(0xFF6B5B4A),
  Color(0xFF4F7A5A),
  Color(0xFF7A5C7A),
];

/// The hair or hat on top.
enum VillagerHair { short, tuft, long, bun, cap, strawHat, beanie, bald }

const villagerSkin = Color(0xFFF8D9B8);

int _hash(String id, [int salt = 0]) {
  var h = salt * 7919;
  for (final c in id.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h;
}

// Stirs [harbor] into a look's hash so every harbor gets its own looks;
// harbor 0 leaves it as it was. (Putting the harbor in front of the id was
// not enough: harbor 7's v0 came out the same as harbor 0's.)
int _withHarbor(int x, int harbor) {
  if (harbor == 0) return x;
  x = (x ^ (harbor * 0x9E3779B1)) & 0x7fffffff;
  x = (((x >> 16) ^ x) * 0x45d9f3b) & 0x7fffffff;
  x = (((x >> 16) ^ x) * 0x45d9f3b) & 0x7fffffff;
  return (x >> 16) ^ x;
}

/// The harbor of the village whose villagers are your own: set when your
/// save is read (Home, the village). Their looks are worked out with it.
int ownVillagerHarbor = 0;

// The looks villagers were given (screens/villager_maker.dart), by village: -1
// for your own, else the harbor they live at.
final _given = <int, Map<String, String>>{};

/// The villagers of the village at [harbor] (your own when left out) who were
/// given a look, by id.
void setVillagerLooks(Map<String, String> looks, {int? harbor}) => _given[harbor ?? -1] = looks;

/// What the maker offers.
const kVillagerSkins = _skins;
const kVillagerHairColors = [..._hairs, Color(0xFFF1EDE4), Color(0xFFE58FB4), Color(0xFF6FB3E8), Color(0xFF9B7BE0)];
const kVillagerOutfits = [..._outfits, Color(0xFFD94A4A), Color(0xFF3F6FB5), Color(0xFFF7F2E6), Color(0xFF5A5560)];
const kVillagerPants = [..._pants, Color(0xFF3B3A44), Color(0xFFB5764A), Color(0xFFC9566A), Color(0xFFE9DFC8)];

/// What each hair or hat is called.
const kVillagerHairNames = {
  VillagerHair.short: 'Short hair',
  VillagerHair.tuft: 'Tuft',
  VillagerHair.long: 'Long hair',
  VillagerHair.bun: 'Bun',
  VillagerHair.cap: 'Cap',
  VillagerHair.strawHat: 'Straw hat',
  VillagerHair.beanie: 'Woolly hat',
  VillagerHair.bald: 'No hair',
};

/// What one villager looks like, worked out from their id.
class VillagerLook {
  const VillagerLook({
    required this.hair,
    required this.hairColor,
    required this.skin,
    required this.outfit,
    required this.pants,
  });

  final VillagerHair hair;
  final Color hairColor;
  final Color skin;
  final Color outfit;
  final Color pants;

  /// How villager [id] of the village on [harbor] looks (your own village's
  /// when [harbor] is left out). Every island has a `v0`, so the harbor is
  /// part of the look: two family members' villagers never look alike just
  /// because they share an id (Ryan, 2026-12-10). Harbor 0 keeps the looks
  /// villagers had before.
  factory VillagerLook.of(String id, {int? harbor}) =>
      parse(_given[harbor ?? -1]?[id]) ?? VillagerLook.born(id, harbor: harbor);

  /// How they looked before anyone gave them a new look.
  factory VillagerLook.born(String id, {int? harbor}) {
    if (parentsOf(id) case (final a, final b)) {
      return _child(id, VillagerLook.born(a, harbor: harbor), VillagerLook.born(b, harbor: harbor));
    }
    final h = harbor ?? ownVillagerHarbor;
    int pick(int salt, int count) => _withHarbor(_hash(id, salt), h) % count;
    // Hair style and outfit step round by the harbor (8 of each, 8 harbors),
    // so the same id never wears the same style or outfit on two harbors.
    int step(int salt, int count, int by) => (_hash(id, salt) + h * by) % count;
    return VillagerLook(
      hair: VillagerHair.values[step(1, VillagerHair.values.length, 1)],
      hairColor: _hairs[pick(2, _hairs.length)],
      skin: _skins[pick(3, _skins.length)],
      outfit: _outfits[step(4, _outfits.length, 3)],
      pants: _pants[pick(5, _pants.length)],
    );
  }

  // A child: one parent's hair colour, the other's skin (or in between), and
  // clothes of their own.
  static VillagerLook _child(String id, VillagerLook a, VillagerLook b) {
    const hair = [VillagerHair.tuft, VillagerHair.short, VillagerHair.bun, VillagerHair.cap, VillagerHair.long, VillagerHair.beanie];
    final h = _hash(id, 1);
    var outfit = _outfits[_hash(id, 4) % _outfits.length];
    if (outfit == a.outfit || outfit == b.outfit) outfit = _outfits[(_hash(id, 4) + 3) % _outfits.length];
    return VillagerLook(
      hair: hair[h % hair.length],
      hairColor: (h ~/ 7).isEven ? a.hairColor : b.hairColor,
      skin: switch (_hash(id, 3) % 3) { 0 => a.skin, 1 => b.skin, _ => Color.lerp(a.skin, b.skin, 0.5)! },
      outfit: outfit,
      pants: _pants[_hash(id, 5) % _pants.length],
    );
  }

  VillagerLook copyWith({VillagerHair? hair, Color? hairColor, Color? skin, Color? outfit, Color? pants}) => VillagerLook(
        hair: hair ?? this.hair,
        hairColor: hairColor ?? this.hairColor,
        skin: skin ?? this.skin,
        outfit: outfit ?? this.outfit,
        pants: pants ?? this.pants,
      );

  /// Reads a [key]; null when it isn't one.
  static VillagerLook? parse(String? key) {
    final f = key?.split('-') ?? const [];
    if (f.length != 5) return null;
    final hair = VillagerHair.values.where((h) => h.name == f[0]).firstOrNull;
    final c = [for (final x in f.skip(1)) int.tryParse(x)];
    if (hair == null || c.contains(null)) return null;
    Color of(int i) => Color(0xFF000000 | c[i]!);
    return VillagerLook(hair: hair, hairColor: of(0), skin: of(1), outfit: of(2), pants: of(3));
  }

  /// A string that is the same for two villagers only if they look alike, and
  /// how a given look is saved.
  String get key => '${hair.name}-${hairColor.value}-${skin.value}-${outfit.value}-${pants.value}';
}

Color villagerColor(String id) => VillagerLook.of(id).outfit;

String villagerInitial(String name) => name.isEmpty ? '?' : name.characters.first.toUpperCase();

/// Draws a villager standing with their feet at [base], about 44 units tall.
///
/// [walk] is 0 while standing, otherwise the walk cycle position (any number;
/// one whole step is 1.0). [facing] is 1 for right, -1 for left. [wave] is 0-1
/// and lifts an arm. [best] adds a gold scarf. [faded] draws a ghost.
void paintVillager(
  Canvas canvas,
  Offset base,
  VillagerLook look, {
  double walk = 0,
  double facing = 1,
  double wave = 0,
  double bob = 0,
  bool best = false,
  bool faded = false,
}) {
  final o = faded ? 0.55 : 1.0;
  Color c(Color x) => faded ? Color.lerp(x, const Color(0xFFD7D0C4), 0.6)!.withOpacity(o) : x;
  final ink = WColors.ink.withOpacity(o);
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = ink;
  Paint fill(Color x) => Paint()..color = c(x);

  final swing = walk == 0 ? 0.0 : math.sin(walk * math.pi * 2);
  final hop = walk == 0 ? bob : (math.sin(walk * math.pi * 4)).abs() * 2.2;
  final f = facing >= 0 ? 1.0 : -1.0;
  canvas.save();
  canvas.translate(base.dx, base.dy);
  canvas.scale(f, 1);

  // Shadow.
  canvas.drawOval(Rect.fromCenter(center: const Offset(0, 1), width: 24, height: 8), Paint()..color = const Color(0x33000000));

  // Legs.
  void leg(double dx, double lift) {
    final foot = Offset(dx + lift * 5, -(lift > 0 ? lift * 2.5 : 0.0));
    final hip = Offset(dx, -13 - hop);
    final p = Path()
      ..moveTo(hip.dx, hip.dy)
      ..lineTo(foot.dx, foot.dy - 1);
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.6
      ..strokeCap = StrokeCap.round
      ..color = ink);
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round
      ..color = c(look.pants));
    canvas.drawCircle(foot, 2.4, Paint()..color = ink);
  }

  leg(-3.2, -swing);
  leg(3.2, swing);

  // Back arm (opposite swing), then body, then front arm.
  void arm(double sx, double swingAmt, {bool up = false}) {
    final shoulder = Offset(sx, -26 - hop);
    final hand = up ? Offset(sx + 6, -38 - hop - 2 * math.sin(wave * math.pi * 6)) : Offset(sx + swingAmt * 4, -15 - hop);
    final p = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..lineTo(hand.dx, hand.dy);
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = ink);
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = c(look.outfit));
    canvas.drawCircle(hand, 2.4, Paint()..color = c(look.skin));
  }

  arm(-8, swing);

  final torso = RRect.fromRectAndCorners(
    Rect.fromLTWH(-8, -27 - hop, 16, 16),
    topLeft: const Radius.circular(7),
    topRight: const Radius.circular(7),
    bottomLeft: const Radius.circular(3),
    bottomRight: const Radius.circular(3),
  );
  canvas.drawRRect(torso, fill(look.outfit));
  canvas.drawRRect(torso, line);
  if (best) {
    final scarf = RRect.fromRectAndRadius(Rect.fromLTWH(-8, -28 - hop, 16, 4), const Radius.circular(2));
    canvas.drawRRect(scarf, fill(const Color(0xFFF2B01E)));
    canvas.drawRRect(scarf, line);
  }

  arm(8, -swing, up: wave > 0);

  // Head.
  final head = Offset(0, -35 - hop);
  const r = 9.0;
  _hairBack(canvas, head, r, look, c, line);
  canvas.drawCircle(head, r, fill(look.skin));
  canvas.drawCircle(head, r, line);
  _hairFront(canvas, head, r, look, c, line);

  // Face: two eyes and a smile, nudged towards the way they face.
  final eye = Paint()..color = ink;
  canvas.drawCircle(head + const Offset(-2.6, 0.5), 1.3, eye);
  canvas.drawCircle(head + const Offset(3.2, 0.5), 1.3, eye);
  final smile = Path()
    ..moveTo(head.dx - 2, head.dy + 4)
    ..quadraticBezierTo(head.dx + 0.8, head.dy + 6.4, head.dx + 3.6, head.dy + 4);
  canvas.drawPath(smile, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..strokeCap = StrokeCap.round
    ..color = ink);
  canvas.drawCircle(head + const Offset(-4.6, 3), 1.6, Paint()..color = const Color(0x33E2557A));

  canvas.restore();
}

void _hairBack(Canvas canvas, Offset head, double r, VillagerLook look, Color Function(Color) c, Paint line) {
  final fill = Paint()..color = c(look.hairColor);
  switch (look.hair) {
    case VillagerHair.long:
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(head.dx - r - 1.5, head.dy - 3, r * 2 + 3, r + 9), const Radius.circular(6));
      canvas.drawRRect(rr, fill);
      canvas.drawRRect(rr, line);
    case VillagerHair.bun:
      canvas.drawCircle(head + Offset(0, -r - 2), 4.5, fill);
      canvas.drawCircle(head + Offset(0, -r - 2), 4.5, line);
    default:
      break;
  }
}

void _hairFront(Canvas canvas, Offset head, double r, VillagerLook look, Color Function(Color) c, Paint line) {
  final hair = Paint()..color = c(look.hairColor);
  final cap = Paint()..color = c(look.outfit);
  Path crown(double bottom) => Path()
    ..moveTo(head.dx - r, head.dy - 1)
    ..arcToPoint(Offset(head.dx + r, head.dy - 1), radius: Radius.circular(r), clockwise: true)
    ..lineTo(head.dx + r - 2, head.dy - bottom)
    ..quadraticBezierTo(head.dx, head.dy - bottom - 3, head.dx - r + 2, head.dy - bottom)
    ..close();
  switch (look.hair) {
    case VillagerHair.short:
    case VillagerHair.long:
    case VillagerHair.bun:
      final p = crown(r * 0.35);
      canvas.drawPath(p, hair);
      canvas.drawPath(p, line);
    case VillagerHair.tuft:
      final p = crown(r * 0.2);
      canvas.drawPath(p, hair);
      canvas.drawPath(p, line);
      final tuft = Path()
        ..moveTo(head.dx - 2, head.dy - r + 0.5)
        ..quadraticBezierTo(head.dx, head.dy - r - 7, head.dx + 3, head.dy - r - 4)
        ..quadraticBezierTo(head.dx + 2, head.dy - r - 1, head.dx + 2, head.dy - r + 1)
        ..close();
      canvas.drawPath(tuft, hair);
      canvas.drawPath(tuft, line);
    case VillagerHair.cap:
      final p = crown(r * 0.2);
      canvas.drawPath(p, cap);
      canvas.drawPath(p, line);
      final peak = RRect.fromRectAndRadius(Rect.fromLTWH(head.dx - 1, head.dy - 4, r + 4, 3.6), const Radius.circular(2));
      canvas.drawRRect(peak, cap);
      canvas.drawRRect(peak, line);
    case VillagerHair.strawHat:
      final brim = Rect.fromCenter(center: Offset(head.dx, head.dy - 4), width: r * 2 + 10, height: 5);
      final straw = Paint()..color = c(const Color(0xFFE8C46A));
      canvas.drawOval(brim, straw);
      canvas.drawOval(brim, line);
      final dome = Path()
        ..moveTo(head.dx - r + 1.5, head.dy - 5)
        ..quadraticBezierTo(head.dx, head.dy - r - 9, head.dx + r - 1.5, head.dy - 5)
        ..close();
      canvas.drawPath(dome, straw);
      canvas.drawPath(dome, line);
    case VillagerHair.beanie:
      final p = crown(r * 0.3);
      canvas.drawPath(p, cap);
      canvas.drawPath(p, line);
      canvas.drawCircle(head + Offset(0, -r - 1.5), 2.6, Paint()..color = c(Colors.white));
      canvas.drawCircle(head + Offset(0, -r - 1.5), 2.6, line);
    case VillagerHair.bald:
      break;
  }
}

/// A villager as a widget: head-to-toe or, with [portrait], head and
/// shoulders cropped for cards. [size] is the height.
class VillagerFace extends StatelessWidget {
  const VillagerFace({super.key, required this.id, required this.name, this.size = 56, this.happy = false, this.wave = 0, this.harbor});

  final String id;
  final String name;
  final double size;

  /// Whose village they live in, by harbor; null for your own.
  final int? harbor;

  /// A best friend wears a gold scarf.
  final bool happy;

  /// 0-1: lifts an arm in a wave (the move-in moment).
  final double wave;

  @override
  Widget build(BuildContext context) {
    final look = VillagerLook.of(id, harbor: harbor);
    return ExcludeSemantics(
      child: SizedBox(
        width: size * 0.9,
        height: size,
        child: CustomPaint(painter: _FacePainter(look, happy, wave, isKid(id))),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.look, this.best, this.wave, this.kid);
  final bool kid;
  final VillagerLook look;
  final bool best;
  final double wave;

  // The figure is about 56 units tall (hat included) and 30 wide.
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.height / 56;
    canvas.translate(size.width / 2, size.height - 3 * s);
    canvas.scale(kid ? s * 0.76 : s); // a child is small beside a grown-up
    paintVillager(canvas, Offset.zero, look, best: best, wave: wave, bob: 0);
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.look.key != look.key || old.best != best || old.wave != wave || old.kid != kid;
}

/// 5 hearts, [filled] of them pink.
class Hearts extends StatelessWidget {
  const Hearts({super.key, required this.filled, this.size = 20});

  final int filled;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$filled of 5 hearts',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(
                i < filled ? Icons.favorite : Icons.favorite_border,
                size: size,
                color: i < filled ? const Color(0xFFE2557A) : WColors.muted,
              ),
            ),
        ],
      ),
    );
  }
}

/// The picture for the "Someone moved in!" moment: a glow, the villager pops
/// out and waves, and a little house appears beside them. With Reduce motion
/// it is just the finished picture.
class MoveInPicture extends StatefulWidget {
  const MoveInPicture({super.key, required this.id, required this.name, this.size = 110});

  final String id;
  final String name;
  final double size;

  @override
  State<MoveInPicture> createState() => _MoveInPictureState();
}

class _MoveInPictureState extends State<MoveInPicture> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = _c.isCompleted;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          // 0-0.2 pop, then wave; the house arrives at 0.25 and stays.
          final t = still ? 1.0 : _c.value;
          final pop = still ? 1.0 : Curves.elasticOut.transform((t / 0.2).clamp(0.0, 1.0));
          final house = still ? 1.0 : Curves.easeOutBack.transform(((t - 0.25) / 0.2).clamp(0.0, 1.0));
          final wave = still ? 0.0 : (t > 0.3 ? (t - 0.3) / 0.7 : 0.0);
          final s = widget.size;
          return SizedBox(
            width: s * 2,
            height: s,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Positioned.fill(
                  child: Center(
                    child: Container(
                      width: s * 1.1,
                      height: s * 1.1,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [const Color(0xFFFFF3B0).withOpacity((0.9 * pop).clamp(0.0, 1.0)), const Color(0x00FFF3B0)]),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: s * 0.12,
                  bottom: 0,
                  child: Transform.scale(
                    scale: house,
                    alignment: Alignment.bottomCenter,
                    child: Icon(Icons.cottage_rounded, size: s * 0.62, color: const Color(0xFFD9825B)),
                  ),
                ),
                Positioned(
                  left: s * 0.3,
                  bottom: 0,
                  child: Transform.scale(
                    scale: pop,
                    alignment: Alignment.bottomCenter,
                    child: VillagerFace(id: widget.id, name: widget.name, size: s, wave: wave),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
