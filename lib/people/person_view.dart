import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/tokens.dart';
import 'people_sheet.dart';
import 'person_look.dart';
import 'person_moves.dart';

// Draws your character: the parts of a PersonLook on top of each other, each
// tinted as it is drawn. PersonFigure stands, blinks, waves and dances (the
// moves are in person_moves.dart); PersonFace is the head alone, for the round
// pictures.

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

  /// Whether every picture of [look] standing still is here.
  bool ready(PersonLook look, {required bool small}) {
    var all = enabled;
    for (final p in partsOf(look)) {
      if (kPersonParts.containsKey(p.name) && pic(p.name, small: small) == null) all = false;
    }
    return all;
  }

  // An arm held straight out in the look's own colours, ready to be bent.
  final _arms = <_ArmKey, ui.Image?>{};

  /// Where that picture was cut from, on the whole picture.
  static const armCut = Rect.fromLTRB(280, 396, 532, 496);

  /// The arm of [look], or null while it is being made.
  ui.Image? arm(PersonLook look, {required bool open, required bool small}) {
    if (!enabled) return null;
    final key = (look.clothes, look.skin, look.clothesColor, open, small);
    if (_arms.containsKey(key)) return _arms[key];
    final layers = _armLayers(look, open);
    var all = true;
    for (final (name, _) in layers) {
      if (pic(name, small: small) == null) all = false;
    }
    if (all) _makeArm(key, layers);
    return null;
  }

  static List<(String, Shade?)> _armLayers(PersonLook look, bool open) => [
        for (final (tag, shade) in [
          ('plain', null),
          ('skin', kSkinShades[look.skin]),
          ('tint', kClothShades[look.clothesColor]),
        ])
          if (kPersonParts.containsKey('arm_${look.clothes}_${open ? 'open' : 'shut'}_$tag'))
            ('arm_${look.clothes}_${open ? 'open' : 'shut'}_$tag', shade),
      ];

  Future<void> _makeArm(_ArmKey key, List<(String, Shade?)> layers) async {
    _arms[key] = null;
    final small = key.$5, k = small ? .5 : 1.0;
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder)..scale(k);
    canvas.translate(-armCut.left, -armCut.top);
    for (final (name, shade) in layers) {
      _layer(canvas, name, shade, small);
    }
    final picture = recorder.endRecording();
    _arms[key] = await picture.toImage((armCut.width * k).round(), (armCut.height * k).round());
    picture.dispose();
    while (_arms.length > 48) {
      _arms.remove(_arms.keys.first);
    }
    notifyListeners();
  }

  /// Reads everything [looks] need and waits for it (for the tools' pictures).
  Future<void> load(Iterable<PersonLook> looks) async {
    for (final look in looks) {
      for (final small in const [false, true]) {
        for (final open in const [false, true]) {
          for (final name in [
            for (final p in partsOf(look)) p.name,
            'face_${look.face}_shut',
            'lash_shut',
            for (final (name, _) in _armLayers(look, open)) name,
          ]) {
            final part = kPersonParts[name];
            if (part != null && _pics[(part.$1, small)] == null) await _read((part.$1, small), part.$4);
          }
          final key = (look.clothes, look.skin, look.clothesColor, open, small);
          if (_arms[key] == null) await _makeArm(key, _armLayers(look, open));
        }
      }
    }
  }
}

typedef _ArmKey = (String clothes, int skin, int color, bool open, bool small);

/// One layer: a part and what colours it. [letter] is where the player's
/// initial goes on top of it, [head] what tilts along with the head.
typedef PersonPart = ({String name, Shade? shade, Offset? letter, bool head});

// Whether that picture can be drawn. The eyes stay open until it can.
bool _drawn(String name, bool small) =>
    !PeopleArt.enabled || PeopleArt.instance.pic(name, small: small) != null;

/// From the back to the front. An arm that is doing something is left out:
/// [_paintArm] draws it.
List<PersonPart> partsOf(PersonLook look,
    {bool leftArm = true, bool rightArm = true, bool blink = false, bool small = false}) {
  final skin = kSkinShades[look.skin], hair = kHairShades[look.hairColor], cloth = kClothShades[look.clothesColor];
  final out = <PersonPart>[];
  void add(String name, [Shade? shade, Offset? letter, bool head = true]) =>
      out.add((name: name, shade: shade, letter: letter, head: head));
  void clothes(String part) {
    final n = 'clothes_${look.clothes}$part';
    add('${n}_plain', null, part.isEmpty && look.clothes == 'tile' ? kPersonTile : null, false);
    add('${n}_skin', skin, null, false);
    add('${n}_tint', cloth, null, false);
  }

  final style = 'hair_${look.hair}${kOpenHats.contains(look.hat) ? '' : '_u'}';
  final hairShows = look.hair != 'bald' && look.hat != 'scarf';
  if (hairShows) {
    add('${style}_back', hair);
    add('${style}_backp');
  }
  clothes('');
  if (leftArm) clothes('_l');
  if (rightArm) clothes('_r');
  add('head', skin);
  final face = 'face_${look.face}', closed = blink && kPersonParts.containsKey('${face}_shut') && _drawn('${face}_shut', small);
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

void _layer(Canvas canvas, String name, Shade? shade, bool small) {
  final part = kPersonParts[name];
  final image = part == null ? null : PeopleArt.instance.pic(name, small: small);
  if (part == null || image == null) return;
  final (_, x, y, w, h) = part;
  canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = shade == null ? null : _filterOf(shade));
}

// A pose's measure: this many pixels of the whole picture, from the feet.
const _unit = 167.0;
final _feet = Offset(kPersonFoot.dx * kPersonSize.width, kPersonFoot.dy * kPersonSize.height);

/// Paints [look] onto the whole picture's own pixels ([kPersonSize]).
void paintPerson(
  Canvas canvas,
  PersonLook look, {
  String letter = '',
  bool small = false,
  bool blink = false,
  PersonPose pose = PersonPose.still,
}) {
  ui.Image? armOf(ArmPose? a) => a == null ? null : PeopleArt.instance.arm(look, open: a.open, small: small);
  // An arm moves only once both of its hands are here, so it never flickers.
  if (pose.left != null || pose.right != null) {
    PeopleArt.instance
      ..arm(look, open: true, small: small)
      ..arm(look, open: false, small: small);
  }
  final left = armOf(pose.left), right = armOf(pose.right);
  void arms(double from, double Function(ArmPose) strength) {
    if (left != null) _paintArm(canvas, left, pose.left!, -1, from, strength(pose.left!));
    if (right != null) _paintArm(canvas, right, pose.right!, 1, from, strength(pose.right!));
  }

  final neck = _feet - const Offset(0, 1.42 * _unit);
  void tilted(VoidCallback paint) {
    if (pose.head == 0) return paint();
    canvas
      ..save()
      ..translate(neck.dx, neck.dy)
      ..rotate(pose.head)
      ..translate(-neck.dx, -neck.dy);
    paint();
    canvas.restore();
  }

  var body = false, head = false;
  for (final p in partsOf(look, leftArm: left == null, rightArm: right == null, blink: blink || pose.shut, small: small)) {
    // The arms go behind the body, so they come out of its sides. One that is
    // still nearly down lies on it, as in the standing picture (and the bee's
    // always do, or its wings would cover them).
    if (!body && !p.head) {
      body = true;
      arms(0, (a) => a.front ? 0 : 1);
    }
    if (body && !head && p.head) {
      head = true;
      arms(0, (a) => a.front || look.clothes == 'bee' ? 1 : (1 - a.lift / .6).clamp(0.0, 1.0));
    }
    void paint() {
      _layer(canvas, p.name, p.shade, small);
      if (p.letter case final at? when letter.isNotEmpty) _letter(canvas, letter, at, cap: p.name.startsWith('hat'));
    }

    p.head ? tilted(paint) : paint();
  }
  // From the elbow on they are in front of everything.
  arms(.42, (a) => a.front ? 0 : (a.lift / .6).clamp(0.0, 1.0));
  arms(.62, (a) => a.front ? (a.lift / .6).clamp(0.0, 1.0) : 0);
}

const _columns = 76;

/// Bends the straight arm in [image] along [pose]: [side] 1 is the arm on the
/// right of the picture, -1 the one on the left. Only what is past [from] (0 at
/// the shoulder, 1 at the hand) shows, [strength] strong.
void _paintArm(Canvas canvas, ui.Image image, ArmPose pose, double side, double from, double strength) {
  if (strength <= 0) return;
  final cut = PeopleArt.armCut, k = image.width / cut.width;
  final root = Offset(kPersonArm.dx * kPersonSize.width, kPersonArm.dy * kPersonSize.height);
  final length = (kPersonHand.dx - kPersonArm.dx) * kPersonSize.width;
  Offset px(Offset at) => Offset(_feet.dx + at.dx * side * _unit, _feet.dy - at.dy * _unit);

  // One smooth curve from the shoulder past the elbow to the hand.
  final a = px(kShoulderSpot), e = px(pose.elbow), c = px(pose.hand), b = e * 2 - (a + c) / 2;
  Offset on(double t) => a * ((1 - t) * (1 - t)) + b * (2 * t * (1 - t)) + c * (t * t);
  Offset way(double t) {
    final d = (b - a) * (1 - t) + (c - b) * t;
    return d / math.max(d.distance, .001);
  }

  // Its length at every step, so the sleeve is not stretched in one place.
  const steps = 40;
  final far = List.filled(steps + 1, 0.0);
  for (var i = 1; i <= steps; i++) {
    far[i] = far[i - 1] + (on(i / steps) - on((i - 1) / steps)).distance;
  }
  double timeAt(double part) {
    final want = part * far[steps];
    var i = 1;
    while (i < steps && far[i] < want) {
      i++;
    }
    return (i - 1 + (want - far[i - 1]) / math.max(far[i] - far[i - 1], .001)) / steps;
  }

  final spots = Float32List(_columns * 6), on2 = Float32List(_columns * 6), colors = Int32List(_columns * 3);
  final corners = Uint16List((_columns - 1) * 12);
  for (var i = 0; i < _columns; i++) {
    final x = cut.left + cut.width * i / (_columns - 1), part = (x - root.dx) / length;
    final t = part <= 0 ? 0.0 : (part >= 1 ? 1.0 : timeAt(part)), dir = way(t);
    var mid = on(t);
    if (part < 0) mid += dir * (part * length);
    if (part > 1) mid += dir * ((part - 1) * length);
    // Inside a sharp bend there is no room for the whole sleeve: what does
    // not fit is left out, as in a fold.
    final d1 = ((b - a) * (1 - t) + (c - b) * t) * 2, d2 = (a - b * 2 + c) * 2;
    final turn = part <= 0 || part >= 1 ? 0.0 : (d1.dx * d2.dy - d1.dy * d2.dx) / math.pow(math.max(d1.distance, 1), 3);
    // Up in the picture is to the left of the way the arm points (and the
    // other way round for the other arm).
    final up = Offset(dir.dy, -dir.dx) * side;
    final show = strength * (from == 0 ? 1.0 : ((part - from) / .16).clamp(0.0, 1.0));
    for (var row = 0; row < 3; row++) {
      final y = cut.top + cut.height * row / 2, n = i * 3 + row;
      var out = root.dy - y;
      if (turn * side * out < 0) out = out.sign * math.min(out.abs(), .92 / turn.abs());
      final at = mid + up * out;
      spots[n * 2] = at.dx;
      spots[n * 2 + 1] = at.dy;
      on2[n * 2] = (x - cut.left) * k;
      on2[n * 2 + 1] = (root.dy - out - cut.top) * k;
      colors[n] = ((show * 255).round() << 24 | 0xFFFFFF).toSigned(32);
    }
    if (i == 0) continue;
    for (var row = 0; row < 2; row++) {
      final p = (i - 1) * 3 + row, q = i * 3 + row, at = (i - 1) * 12 + row * 6;
      corners.setAll(at, [p, q, p + 1, p + 1, q, q + 1]);
    }
  }
  canvas.drawVertices(
      ui.Vertices.raw(VertexMode.triangles, spots, textureCoordinates: on2, colors: colors, indices: corners),
      BlendMode.modulate,
      Paint()
        ..shader = ui.ImageShader(image, TileMode.decal, TileMode.decal, Matrix4.identity().storage,
            filterQuality: FilterQuality.medium));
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

/// One thing to do once, begun [at] seconds on a figure's clock.
typedef MoveCue = ({PersonMove move, double at});

/// Keeps a figure's [MoveCue]: what they do when something new is put on them,
/// and when they are tapped.
class MoveCues {
  MoveCues(this.clock);

  final Animation<double> clock;
  MoveCue? now;
  var _shown = 0, _played = 0;

  static const _dressed = [PersonMove.tada, PersonMove.hips, PersonMove.wave];
  static const _tapped = [
    PersonMove.cheer,
    PersonMove.dance,
    PersonMove.wave,
    PersonMove.giggle,
    PersonMove.clap,
    PersonMove.stretch,
    PersonMove.think,
  ];

  /// Shows off what they wear.
  void dressed() => start(_dressed[_shown], then: () => _shown = (_shown + 1) % _dressed.length);

  /// Something different at every tap.
  void tapped() => start(_tapped[_played], then: () => _played = (_played + 1) % _tapped.length);

  /// Starts [move], unless they are still busy with the last one.
  void start(PersonMove move, {void Function()? then}) {
    final at = clock.value * kPersonClock;
    if (now case final busy? when (at - busy.at) % kPersonClock < busy.move.seconds) return;
    now = (move: move, at: at);
    then?.call();
  }
}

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
    this.doing,
    this.cue,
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

  /// What they keep doing, over and over. Without it they do a little
  /// something now and then.
  final PersonMove? doing;

  /// Something to do once, and when on the [clock] it began.
  final MoveCue? cue;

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

/// Paints [look] in [pose] into the picture of [size] at [at].
void paintPosed(Canvas canvas, PersonLook look, PersonPose pose, Offset at, Size size,
    {String letter = '', bool small = false, bool blink = false, double breath = 0}) {
  final k = size.height / kPersonSize.height, tall = pose.squash + breath;
  canvas
    ..save()
    ..translate(at.dx + kPersonFoot.dx * size.width, at.dy + kPersonFoot.dy * size.height - pose.hop * _unit * k)
    // The feet stay where they are; the rest leans over.
    ..skew(-pose.lean, 0)
    ..scale(k * (1.6 - tall * 0.6), k * tall)
    ..translate(-_feet.dx, -_feet.dy);
  paintPerson(canvas, look, letter: letter, small: small, blink: blink, pose: pose);
  canvas.restore();
}

class _FigurePainter extends CustomPainter {
  _FigurePainter(this.who) : super(repaint: Listenable.merge([PeopleArt.instance, who.clock]));

  final PersonFigure who;

  @override
  void paint(Canvas canvas, Size size) {
    final clock = who.clock, moving = who.time != null || (clock != null && clock.isAnimating);
    final seconds = who.time ?? (clock?.value ?? 0) * kPersonClock, t = seconds + who.phase * 7;
    // A blink every few seconds.
    final blink = moving && (t % 4.1 < 0.13 || t % 11.3 < 0.12);
    final pose = !moving ? PersonPose.still : _poseAt(seconds, t);
    final breath = moving ? 0.008 * math.sin(t * math.pi * 2 / 3) : 0.0;
    paintPosed(canvas, who.look, pose, Offset.zero, size,
        letter: who.letter, small: who.small, blink: blink, breath: breath);
  }

  PersonPose _poseAt(double seconds, double t) {
    if (who.cue case final cue?) {
      final since = (seconds - cue.at) % kPersonClock;
      if (since < cue.move.seconds) return poseOf(cue.move, since);
      // Then a moment's rest before anything else.
      if (since < cue.move.seconds + 4) return PersonPose.still;
    }
    if (who.doing case final move?) return poseOf(move, t % (move.seconds + .3));
    return idlePose(t, offset: (who.phase * 10).round());
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.who.look != who.look ||
      old.who.letter != who.letter ||
      old.who.clock != who.clock ||
      old.who.time != who.time ||
      old.who.doing != who.doing ||
      old.who.cue != who.cue ||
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
    final tall = const {'wizard', 'party', 'beanie', 'crown', 'cap', 'bunny', 'unicorn', 'chef', 'frog', 'mushroom', 'space', 'duck', 'propeller', 'viking'}.contains(look.hat);
    final hair = kOpenHats.contains(look.hat) ? kPersonParts['hair_${look.hair}'] : null;
    final wide = tall || (hair != null && (hair.$3 < 112 || hair.$4 > 440)) || const {'straw', 'explorer', 'pirate', 'cat'}.contains(look.hat);
    final (Offset mid, double across) = switch (crop) {
      // (All of them: a picture cut off at the chin looks wrong.)
      PersonCrop.body => (Offset(0.5 * w, (tall ? 0.53 : 0.57) * h), tall ? 690 : 620),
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
