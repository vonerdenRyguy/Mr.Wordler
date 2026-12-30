import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import 'families.dart' show parentsOf;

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
enum VillagerHair { short, tuft, long, bun, cap, strawHat, beanie, bald, pigtails, bow }

/// How girls and boys come: hair no one mistakes. (You can give either of them
/// anything you like.)
const _girlHair = [VillagerHair.long, VillagerHair.pigtails, VillagerHair.bun, VillagerHair.bow];
const _boyHair = [
  VillagerHair.short,
  VillagerHair.cap,
  VillagerHair.tuft,
  VillagerHair.strawHat,
  VillagerHair.beanie,
  VillagerHair.bald,
];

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
  VillagerHair.pigtails: 'Pigtails',
  VillagerHair.bow: 'Bow',
};

/// Whether villager [id] is a girl, before anyone is met: every other one, so
/// boys and girls come about equally often on every harbor. A second child is
/// the other of the first. Once met it is kept with them (`Villager.girl`).
bool bornGirl(String id, {int? harbor}) {
  final h = harbor ?? ownVillagerHarbor;
  if (parentsOf(id) case (final a, final b)) {
    final nth = int.tryParse(id.substring(1, id.indexOf('-'))) ?? 0;
    return (_hash('$a-$b', 6) + nth).isEven;
  }
  final n = int.tryParse(id.replaceAll(RegExp(r'\D'), '')) ?? _hash(id, 6);
  return (n + h).isEven;
}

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
      return _child(id, VillagerLook.of(a, harbor: harbor), VillagerLook.of(b, harbor: harbor), girl: bornGirl(id));
    }
    final h = harbor ?? ownVillagerHarbor, girl = bornGirl(id, harbor: h);
    final hair = girl ? _girlHair : _boyHair;
    int pick(int salt, int count) => _withHarbor(_hash(id, salt), h) % count;
    // Hair style and outfit step round by the harbor (the same id is a girl on
    // every other one), so it never wears the same style or outfit on two.
    int step(int salt, int count, int by) => (_hash(id, salt) + h * by) % count;
    return VillagerLook(
      hair: hair[(_hash(id, 1) + h ~/ 2) % hair.length],
      hairColor: _hairs[pick(2, _hairs.length)],
      skin: _skins[pick(3, _skins.length)],
      outfit: _outfits[step(4, _outfits.length, 3)],
      pants: _pants[pick(5, _pants.length)],
    );
  }

  // A child: one parent's hair colour, the other's skin (or in between), and
  // clothes of their own.
  static VillagerLook _child(String id, VillagerLook a, VillagerLook b, {required bool girl}) {
    const boys = [VillagerHair.tuft, VillagerHair.short, VillagerHair.cap, VillagerHair.beanie];
    final hair = girl ? _girlHair : boys;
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

  /// How [id] looked before there were boys and girls (2026-12-30): whoever
  /// lived in a village then keeps this look.
  factory VillagerLook.before(String id, {required int harbor}) {
    if (parentsOf(id) case (final a, final b)) {
      const hair = [VillagerHair.tuft, VillagerHair.short, VillagerHair.bun, VillagerHair.cap, VillagerHair.long, VillagerHair.beanie];
      return _child(id, VillagerLook.before(a, harbor: harbor), VillagerLook.before(b, harbor: harbor), girl: false)
          .copyWith(hair: hair[_hash(id, 1) % hair.length]);
    }
    // The eight styles there were.
    return VillagerLook.born(id, harbor: harbor).copyWith(hair: VillagerHair.values[(_hash(id, 1) + harbor) % 8]);
  }

  VillagerLook copyWith({VillagerHair? hair, Color? hairColor, Color? skin, Color? outfit, Color? pants}) => VillagerLook(
        hair: hair ?? this.hair,
        hairColor: hairColor ?? this.hairColor,
        skin: skin ?? this.skin,
        outfit: outfit ?? this.outfit,
        pants: pants ?? this.pants,
      );

  /// The same person as a [girl] or a boy: only the hair changes, and only
  /// when it is the other's.
  VillagerLook asGirl(bool girl) {
    final own = girl ? _girlHair : _boyHair, other = girl ? _boyHair : _girlHair;
    return other.contains(hair) ? copyWith(hair: own[_hash(key) % own.length]) : this;
  }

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
    case VillagerHair.pigtails:
      for (final side in const [-1.0, 1.0]) {
        final tail = Rect.fromCenter(center: head + Offset(side * (r + 3), 2), width: 7, height: 13);
        canvas.drawOval(tail, fill);
        canvas.drawOval(tail, line);
      }
    case VillagerHair.bow:
      final bob = RRect.fromRectAndRadius(Rect.fromLTWH(head.dx - r - 1.5, head.dy - 3, r * 2 + 3, r + 3), const Radius.circular(6));
      canvas.drawRRect(bob, fill);
      canvas.drawRRect(bob, line);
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
    case VillagerHair.pigtails:
    case VillagerHair.bow:
      final p = crown(r * 0.35);
      canvas.drawPath(p, hair);
      canvas.drawPath(p, line);
      if (look.hair != VillagerHair.bow) break;
      for (final side in const [-1.0, 1.0]) {
        final loop = Rect.fromCenter(center: head + Offset(4 + side * 3.4, -r - 0.5), width: 6.4, height: 5);
        canvas.drawOval(loop, cap);
        canvas.drawOval(loop, line);
      }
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

/// 5 hearts, [filled] of them pink; the next one is [part] full.
class Hearts extends StatelessWidget {
  const Hearts({super.key, required this.filled, this.part = 0, this.size = 20});

  final int filled;
  final double part, size;

  static const pink = Color(0xFFE2557A);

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
              child: Stack(children: [
                if (i == filled && part > 0)
                  ClipRect(
                    clipper: _FromBelow(part),
                    child: Icon(Icons.favorite, size: size, color: pink.withOpacity(.55)),
                  ),
                Icon(
                  i < filled ? Icons.favorite : Icons.favorite_border,
                  size: size,
                  color: i < filled || (i == filled && part > 0) ? pink : WColors.muted,
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

/// The lowest [part] of a heart (which leaves a little room in its box).
class _FromBelow extends CustomClipper<Rect> {
  const _FromBelow(this.part);

  final double part;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, size.height * (.88 - .76 * part), size.width, size.height);

  @override
  bool shouldReclip(_FromBelow old) => old.part != part;
}
