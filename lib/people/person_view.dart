import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/tokens.dart';
import 'people_sheet.dart';
import 'person_look.dart';

// Draws your character: the parts of a PersonLook on top of each other, each
// tinted as it is drawn. PersonFigure stands, blinks and waves; PersonFace is
// the head alone, for the round pictures.

/// The parts' pictures, read when they are first needed. [small] ones are for
/// faces and thumbnails.
class PeopleArt extends ChangeNotifier {
  PeopleArt._();

  static final instance = PeopleArt._();

  /// Tests leave the pictures out: everyone is a coloured initial there.
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');

  static const _smaller = 0.42;
  final _pics = <(String, bool), ui.Image?>{};
  final _order = <(String, bool)>[];

  /// The picture of part [name], or null while it is on its way (or when
  /// there is no such part: a hat without a plain layer).
  ui.Image? pic(String name, {required bool small}) {
    final part = kPersonParts[name];
    if (part == null || !enabled) return null;
    final key = (part.$1, small);
    if (_pics.containsKey(key)) return _pics[key];
    _read(key, part.$4);
    return null;
  }

  Future<void> _read((String, bool) key, int width) async {
    _pics[key] = null;
    try {
      final data = await rootBundle.load('assets/people/${key.$1}.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(),
          targetWidth: key.$2 ? math.max(1, (width * _smaller).ceil()) : null);
      _pics[key] = (await codec.getNextFrame()).image;
      _order.add(key);
      // Only what was used lately is kept.
      while (_order.length > 420) {
        _pics.remove(_order.removeAt(0));
      }
      notifyListeners();
    } catch (_) {
      _pics.remove(key);
    }
  }

  bool ready(PersonLook look, {required bool small, bool wave = false}) {
    var all = enabled;
    for (final p in partsOf(look, wave: wave)) {
      final part = kPersonParts[p.name];
      if (part != null && pic(p.name, small: small) == null) all = false;
    }
    return all;
  }

  /// Reads everything [looks] need and waits for it (for the tools' pictures).
  Future<void> load(Iterable<PersonLook> looks) async {
    for (final look in looks) {
      for (final small in const [false, true]) {
        for (final wave in const [false, true]) {
          for (final p in partsOf(look, wave: wave)) {
            final part = kPersonParts[p.name];
            if (part != null && _pics[(part.$1, small)] == null) await _read((part.$1, small), part.$4);
          }
        }
      }
    }
  }
}

/// One layer: a part and what colours it. [letter] is where the player's
/// initial goes on top of it, [arm] the raised arm, which turns at the shoulder.
typedef PersonPart = ({String name, Shade? shade, Offset? letter, bool arm});

/// From the back to the front.
List<PersonPart> partsOf(PersonLook look, {bool wave = false, bool blink = false}) {
  final skin = kSkinShades[look.skin], hair = kHairShades[look.hairColor], cloth = kClothShades[look.clothesColor];
  final out = <PersonPart>[];
  void add(String name, [Shade? shade, Offset? letter, bool arm = false]) =>
      out.add((name: name, shade: shade, letter: letter, arm: arm));
  void clothes(String part, {bool arm = false}) {
    final n = 'clothes_${look.clothes}$part';
    add('${n}_plain', null, part.isEmpty && look.clothes == 'tile' ? kPersonTile : null, arm);
    add('${n}_skin', skin, null, arm);
    add('${n}_tint', cloth, null, arm);
  }

  final style = 'hair_${look.hair}${kOpenHats.contains(look.hat) ? '' : '_u'}';
  final hairShows = look.hair != 'bald' && look.hat != 'scarf';
  if (hairShows) {
    add('${style}_back', hair);
    add('${style}_backp');
  }
  clothes('');
  clothes('_l');
  if (!wave) clothes('_r');
  add('head', skin);
  final face = 'face_${look.face}', closed = blink && kPersonParts.containsKey('${face}_shut');
  add(closed ? '${face}_shut' : '${face}_plain');
  if (!closed) add('${face}_iris', kEyeShades[look.eyes]);
  add('${face}_hair', hair);
  if (look.kind == PersonKind.girl) add(closed ? 'lash_shut' : '${face}_lash');
  if (look.beard != 'none') add('beard_${look.beard}', hair);
  if (look.glasses != 'none') add('glasses_${look.glasses}');
  if (hairShows) {
    add(style, hair);
    add('${style}_p');
  }
  if (look.hat != 'none') {
    final tint = kClothShades[look.hatColor];
    // The cap's tile lies on the cap, everything else under its colour.
    if (look.hat == 'cap') {
      add('hat_cap_tint', tint);
      add('hat_cap_plain', null, kPersonCapTile);
    } else {
      add('hat_${look.hat}_plain');
      add('hat_${look.hat}_tint', tint);
    }
  }
  if (wave) clothes('_w', arm: true);
  return out;
}

// The greys the parts were drawn in, from the deepest shadow to the light.
const _g0 = 0.30, _g1 = 0.90;

final _filters = <Shade, ColorFilter>{};

ColorFilter _filterOf(Shade s) => _filters[s] ??= () {
      List<double> row(int dark, int light) {
        final k = (light - dark) / 255 / (_g1 - _g0);
        return [k, 0, 0, 0, dark - k * _g0 * 255];
      }

      return ColorFilter.matrix([
        ...row(s.dark.red, s.light.red),
        ...row(s.dark.green, s.light.green),
        ...row(s.dark.blue, s.light.blue),
        0, 0, 0, 1, 0, //
      ]);
    }();

/// Paints [look] onto the whole picture's own pixels ([kPersonSize]).
void paintPerson(
  Canvas canvas,
  PersonLook look, {
  String letter = '',
  bool small = false,
  bool wave = false,
  bool blink = false,
  double turn = 0,
}) {
  final paint = Paint()..filterQuality = FilterQuality.medium;
  for (final p in partsOf(look, wave: wave, blink: blink)) {
    final part = kPersonParts[p.name];
    final image = part == null ? null : PeopleArt.instance.pic(p.name, small: small);
    if (part == null || image == null) continue;
    final (_, x, y, w, h) = part;
    paint.colorFilter = p.shade == null ? null : _filterOf(p.shade!);
    if (p.arm) {
      final at = Offset(kPersonShoulder.dx * kPersonSize.width, kPersonShoulder.dy * kPersonSize.height);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turn)
        ..translate(-at.dx, -at.dy);
    }
    canvas.drawImageRect(image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()), paint);
    if (p.arm) canvas.restore();
    if (p.letter case final at? when letter.isNotEmpty) _letter(canvas, letter, at, cap: p.name.startsWith('hat'));
  }
}

final _letters = <String, TextPainter>{};

// Your letter on a wooden tile, leaning with it.
void _letter(Canvas canvas, String letter, Offset at, {required bool cap}) {
  final text = _letters[letter] ??= TextPainter(
    text: TextSpan(
        text: letter,
        style: const TextStyle(fontFamily: WFonts.display, fontSize: 50, height: 1, color: Color(0xFF3B2A1E))),
    textDirection: TextDirection.ltr,
  )..layout();
  // The cap's tile leans with the cap (measured on its picture).
  if (cap) at = const Offset(0.4267, 0.248);
  final x = cap
      ? const Offset(35.5, 1.2)
      : Offset((kPersonTileX.dx - kPersonTile.dx) * kPersonSize.width, (kPersonTileX.dy - kPersonTile.dy) * kPersonSize.height);
  final y = cap
      ? const Offset(-5.6, 34.8)
      : Offset((kPersonTile.dx - kPersonTileY.dx) * kPersonSize.width, (kPersonTile.dy - kPersonTileY.dy) * kPersonSize.height);
  // Pixels to a pixel of an upright tile.
  final m = Matrix4.identity()
    ..translate(at.dx * kPersonSize.width, at.dy * kPersonSize.height)
    ..multiply(Matrix4(x.dx / 35.3, x.dy / 35.3, 0, 0, y.dx / 35.3, y.dy / 35.3, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1));
  canvas
    ..save()
    ..transform(m.storage);
  text.paint(canvas, Offset(-text.width / 2, -text.height * 0.52));
  canvas.restore();
}

/// Seconds that one turn of a figure's clock takes.
const kPersonClock = 90.0;

/// Someone standing, [height] tall from their feet to the top of their head
/// (hats and big hair reach higher).
class PersonFigure extends StatelessWidget {
  const PersonFigure({
    super.key,
    required this.look,
    this.letter = '',
    required this.height,
    this.clock,
    this.time,
    this.wave = false,
    this.phase = 0,
    this.small = false,
  });

  final PersonLook look;
  final String letter;
  final double height;

  /// Turns once in [kPersonClock]; null or stopped: they stand still.
  final Animation<double>? clock;

  /// Seconds so far, for a picture that is drawn anew every frame anyway.
  final double? time;

  /// Waving now. Without it they still wave now and then.
  final bool wave;

  /// So a row of them doesn't blink as one.
  final double phase;
  final bool small;

  static double _scale(double height) => height / ((kPersonFoot.dy - kPersonHeadTop.dy) * kPersonSize.height);

  /// The size of the whole picture, and where the feet are in it, for someone
  /// [height] tall.
  static Size sizeFor(double height) => kPersonSize * _scale(height);
  static Offset footFor(double height) {
    final s = sizeFor(height);
    return Offset(kPersonFoot.dx * s.width, kPersonFoot.dy * s.height);
  }

  @override
  Widget build(BuildContext context) => SizedBox.fromSize(
        size: sizeFor(height),
        child: CustomPaint(painter: _FigurePainter(this)),
      );
}

class _FigurePainter extends CustomPainter {
  _FigurePainter(this.who) : super(repaint: Listenable.merge([PeopleArt.instance, who.clock]));

  final PersonFigure who;

  @override
  void paint(Canvas canvas, Size size) {
    final clock = who.clock, moving = who.time != null || (clock != null && clock.isAnimating);
    final t = (who.time ?? (clock?.value ?? 0) * kPersonClock) + who.phase * 7;
    // A blink every few seconds, and a wave now and then.
    final blink = moving && (t % 4.1 < 0.13 || t % 11.3 < 0.12);
    final since = t % 15, waves = who.wave || (moving && since > 11 && since < 13.2);
    final k = size.height / kPersonSize.height;
    final foot = Offset(kPersonFoot.dx * size.width, kPersonFoot.dy * size.height);
    final ready = !waves || PeopleArt.instance.ready(who.look, small: who.small, wave: true);
    final breath = moving ? 0.008 * math.sin(t * 2.1) : 0.0;
    canvas
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(k * (1 - breath * 0.6), k * (1 + breath))
      ..translate(-kPersonFoot.dx * kPersonSize.width, -kPersonFoot.dy * kPersonSize.height);
    paintPerson(canvas, who.look,
        letter: who.letter,
        small: who.small,
        wave: waves && ready,
        blink: blink,
        turn: moving ? 0.2 * math.sin(t * 9) : 0);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.who.look != who.look ||
      old.who.letter != who.letter ||
      old.who.clock != who.clock ||
      old.who.time != who.time ||
      old.who.wave != who.wave ||
      old.who.height != who.height;
}

/// What part of someone a small picture shows.
enum PersonCrop { face, body }

/// A square picture of [look]'s face (or clothes), [size] wide.
class PersonFace extends StatelessWidget {
  const PersonFace({super.key, required this.look, this.letter = '', required this.size, this.crop = PersonCrop.face});

  final PersonLook look;
  final String letter;
  final double size;
  final PersonCrop crop;

  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: size, child: CustomPaint(painter: _FacePainter(look, letter, size, crop)));
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.look, this.letter, this.side, this.crop) : super(repaint: PeopleArt.instance);

  final PersonLook look;
  final String letter;
  final double side;
  final PersonCrop crop;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 655.0, h = 756.0;
    final tall = const {'wizard', 'party', 'beanie', 'crown', 'cap', 'bunny', 'unicorn', 'chef', 'frog', 'mushroom', 'space'}.contains(look.hat);
    final hair = kOpenHats.contains(look.hat) ? kPersonParts['hair_${look.hair}'] : null;
    final wide = tall || (hair != null && (hair.$3 < 112 || hair.$4 > 440)) || const {'straw', 'explorer', 'pirate', 'cat'}.contains(look.hat);
    final (Offset mid, double across) = switch (crop) {
      PersonCrop.body => (const Offset(0.5 * w, 0.745 * h), 330),
      _ => (Offset(kPersonHead.dx * w, kPersonHead.dy * h - (tall ? 48 : wide ? 22 : 6)), tall ? 500 : wide ? 480 : 420),
    };
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / across)
      ..translate(across / 2 - mid.dx, across / 2 - mid.dy);
    paintPerson(canvas, look, letter: letter, small: side <= 72);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.look != look || old.letter != letter || old.side != side || old.crop != crop;
}
