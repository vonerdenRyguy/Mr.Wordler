import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../letterra/globe_art.dart';
import '../letterra/town_layer.dart' show paintTownPerson, paintTownThing;
import '../letterra/town_life.dart';
import '../ui/tokens.dart';
import '../villagers/town_story.dart';
import '../villagers/village_book.dart';
import 'villager_figure.dart' show VillagerFace;

// Little moving scenes of your villagers (2026-12-28): what they do on a date,
// how they get a house ready, moving in, a new heart. The same people and
// things as on the planet, a few steps each, round and round.

enum StoryPlay {
  // The five dates, in the order of the story.
  picnic,
  dance,
  stars,
  umbrella,
  carve,
  // Getting the house ready.
  sweep,
  paint,
  bed,
  swing,
  curtains,
  plant,
  song,
  bake,
  // Around them.
  secret,
  idea,
  together,
  little,
  heart,
  packing;

  /// What the two did on the latest step of [story].
  static StoryPlay of(TownStory story) {
    const dates = [picnic, dance, stars, umbrella, carve];
    const nest = [sweep, paint, bed, swing, curtains, plant, song, bed, swing, bake];
    final list = story.kid ? nest : dates;
    return list[(story.steps - 1).clamp(0, list.length - 1)];
  }

  bool get _night => this == stars || this == song;
  bool get _dusk => this == dance;
  bool get _wet => this == umbrella;
}

class StoryScene extends StatefulWidget {
  const StoryScene(this.play, this.a, {super.key, this.b, this.kid, this.height = 170});

  final StoryPlay play;
  final Villager a;
  final Villager? b, kid;
  final double height;

  @override
  State<StoryScene> createState() => _StorySceneState();
}

class _StorySceneState extends State<StoryScene> with SingleTickerProviderStateMixin {
  // A minute, then round again; every scene repeats well within it.
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still || Platform.environment.containsKey('FLUTTER_TEST')) {
      _clock.value = StoryScenePainter.stillAt / 60;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The planet's pictures aren't there yet: just the faces.
    if (GlobeArt.loaded?.life == null) {
      return SizedBox(
        height: widget.height,
        child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final v in [widget.a, if (widget.b != null) widget.b!, if (widget.kid != null) widget.kid!])
            VillagerFace(id: v.id, name: v.name, size: 92, happy: v.bestFriend),
        ]),
      );
    }
    return ExcludeSemantics(
      child: Container(
        height: widget.height,
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18)),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: StoryScenePainter(widget.play, _clock, a: widget.a, b: widget.b, kid: widget.kid),
          ),
        ),
      ),
    );
  }
}

class StoryScenePainter extends CustomPainter {
  StoryScenePainter(this.play, this.clock, {required this.a, this.b, this.kid}) : super(repaint: clock);

  final StoryPlay play;
  final Animation<double> clock;
  final Villager a;
  final Villager? b, kid;

  /// The moment shown when nothing may move, in seconds.
  static const stillAt = 2.2;

  late Canvas _c;
  late ui.Image _sheet;
  late double _w, _h, _u, _t;

  bool get _still => (_t - stillAt).abs() < .0001;

  static double _wave(double t, double seconds, [double from = 0]) => math.sin((t / seconds + from) * 2 * math.pi);

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _sheet = GlobeArt.loaded!.life;
    _w = size.width;
    _h = size.height;
    _u = math.min(_h * .54, _w * .36);
    _t = clock.value * 60;
    _backdrop();
    switch (play) {
      case StoryPlay.picnic:
        _picnic();
      case StoryPlay.dance:
        _dance();
      case StoryPlay.stars:
        _stars();
      case StoryPlay.umbrella:
        _umbrella();
      case StoryPlay.carve:
        _carve();
      case StoryPlay.secret || StoryPlay.idea:
        _dream();
      case StoryPlay.together:
        _together();
      case StoryPlay.little:
        _little();
      case StoryPlay.heart:
        _bigHeart();
      case StoryPlay.packing:
        _packing();
      default:
        _nest();
    }
  }

  // ── What everything is made of ───────────────────────────────────────────

  void _backdrop() {
    final all = Offset.zero & Size(_w, _h);
    final sky = play._night
        ? const [Color(0xFF27305F), Color(0xFF6A6FB0)]
        : play._dusk
            ? const [Color(0xFF7D6BB5), Color(0xFFF7B58A)]
            : play._wet
                ? const [Color(0xFF8FA9BF), Color(0xFFC7D6DF)]
                : const [Color(0xFF8FD3F4), Color(0xFFE6F6FC)];
    _c.drawRect(
        all,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky)
              .createShader(all));
    if (play._night) {
      final r = math.Random(4);
      for (var i = 0; i < 34; i++) {
        final at = Offset(r.nextDouble() * _w, r.nextDouble() * _h * .5), big = .8 + r.nextDouble() * 1.3;
        _c.drawCircle(at, big, Paint()..color = Colors.white.withOpacity(.55 + .4 * _wave(_t, 2 + r.nextDouble() * 3, r.nextDouble())));
      }
      final moon = Offset(_w * .84, _h * .2);
      _c.drawPath(
          Path.combine(
              PathOperation.difference,
              Path()..addOval(Rect.fromCircle(center: moon, radius: _h * .1)),
              Path()..addOval(Rect.fromCircle(center: moon.translate(-_h * .045, -_h * .02), radius: _h * .085))),
          Paint()..color = const Color(0xFFFFF1C2));
    } else if (!play._wet) {
      // Two clouds going slowly by.
      for (final (y, from, k) in const [(.17, .1, 1.0), (.3, .65, .7)]) {
        final x = ((from + _t / 60) % 1.0) * (_w + 120) - 60;
        final p = Paint()..color = Colors.white.withOpacity(play._dusk ? .35 : .85);
        for (final (dx, dy, r) in const [(-16.0, 3.0, 9.0), (0.0, 0.0, 13.0), (15.0, 3.0, 9.0)]) {
          _c.drawCircle(Offset(x + dx * k, _h * y + dy * k), r * k, p);
        }
      }
    }
    final (far, near, front) = play._night
        ? (const Color(0xFF4A5F8C), const Color(0xFF3F6E62), const Color(0xFF356052))
        : play._dusk
            ? (const Color(0xFFA9B27E), const Color(0xFF87B262), const Color(0xFF74A356))
            : play._wet
                ? (const Color(0xFFA3C09A), const Color(0xFF86B36F), const Color(0xFF74A562))
                : (WColors.hillFar, WColors.hillMid, WColors.hillNear);
    void hill(double x, double top, double wide, Color color) => _c.drawOval(
        Rect.fromLTWH(_w * x - _w * wide / 2, _h * top, _w * wide, _h * 1.4), Paint()..color = color);
    hill(.12, .5, .9, far);
    hill(.9, .54, .9, far);
    hill(.5, .62, 1.9, near);
    hill(.5, .72, 2.4, front);
  }

  void _thing(String pic, double x, double y, double size, {Color tint = Colors.white, bool mirror = false}) =>
      paintTownThing(_c, pic, Offset(_w * x, _h * y), _u * size, tint: tint, mirror: mirror);

  // A tree or a house behind them. The long shadow in its picture may lie on
  // the grass, but not on the sky: up there only what is solid is drawn.
  static final _solid = Paint()
    ..colorFilter = const ColorFilter.matrix([1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 3.4, -612]);

  void _tall(String pic, double x, double y, double size, {Color tint = Colors.white}) {
    final sky = Rect.fromLTRB(0, 0, _w, _h * .76);
    _c
      ..save()
      ..clipRect(Rect.fromLTRB(0, sky.bottom, _w, _h));
    _thing(pic, x, y, size, tint: tint);
    _c
      ..restore()
      ..save()
      ..clipRect(sky)
      ..saveLayer(sky, _solid);
    _thing(pic, x, y, size, tint: tint);
    _c
      ..restore()
      ..restore();
  }

  void _person(Villager v, double x, double y, String pose, {bool mirror = false, double hop = 0, String? held, bool shadow = true}) {
    final w = TownWalker.standing(TownFolk(id: v.id, name: v.name, best: v.bestFriend), pose: pose, hop: hop)
      ..mirror = mirror
      ..held = held;
    if (!shadow) w.perch = (thing: 0, x: 0, y: 0, z: 0);
    paintTownPerson(_c, _sheet, w, Offset(_w * x, _h * y), _u, _t);
  }

  void _heart(Offset at, double r, {Color color = const Color(0xFFE2557A), double opacity = 1}) {
    final p = Path()
      ..moveTo(at.dx, at.dy + r)
      ..cubicTo(at.dx - r * 1.7, at.dy - r * .1, at.dx - r * .9, at.dy - r * 1.25, at.dx, at.dy - r * .4)
      ..cubicTo(at.dx + r * .9, at.dy - r * 1.25, at.dx + r * 1.7, at.dy - r * .1, at.dx, at.dy + r)
      ..close();
    _c.drawPath(p, Paint()..color = color.withOpacity(opacity));
    _c.drawCircle(at.translate(-r * .45, -r * .4), r * .17, Paint()..color = Colors.white.withOpacity(.75 * opacity));
  }

  // Hearts going up from [at], one after the other.
  void _hearts(Offset at, {int n = 3, double every = 2.6, double r = 6, double wide = 14}) {
    for (var i = 0; i < n; i++) {
      final k = (_t / every + i / n) % 1.0;
      _heart(at + Offset(math.sin(k * 5 + i * 2) * wide, -k * _h * .34), r * (.6 + k * .6),
          opacity: k < .15 ? k / .15 : (1 - (k - .55).clamp(0, .45) / .45));
    }
  }

  void _note(Offset at, double r, double opacity) {
    final p = Paint()..color = (play._night || play._dusk ? Colors.white : WColors.ink).withOpacity(opacity);
    _c
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(.18 * math.sin(_t * 2 + at.dx))
      ..drawOval(Rect.fromCenter(center: Offset(-r * .2, r * .8), width: r * 1.1, height: r * .8), p)
      ..drawRect(Rect.fromLTWH(r * .14, -r, r * .22, r * 1.8), p)
      ..drawPath(
          Path()
            ..moveTo(r * .14, -r)
            ..quadraticBezierTo(r * .9, -r * .8, r * .95, 0)
            ..quadraticBezierTo(r * .6, -r * .4, r * .14, -r * .35)
            ..close(),
          p)
      ..restore();
  }

  void _notes(Offset at, {int n = 4}) {
    for (var i = 0; i < n; i++) {
      final k = (_t / 3.4 + i / n) % 1.0, side = i.isEven ? -1.0 : 1.0;
      _note(at + Offset(side * (_w * .06 + k * _w * .2), -k * _h * .36 + math.sin(k * 9) * 5), 7,
          k < .15 ? k / .15 : 1 - (k - .6).clamp(0, .4) / .4);
    }
  }

  // Sitting or standing, they look at each other now and then.
  String _frames(String pose, int n, double every, [double from = 0]) => '$pose${((_t / every + from) % 1 * n).floor()}';

  // ── Dates ────────────────────────────────────────────────────────────────

  void _picnic() {
    _tall('cherry', .1, .8, .9);
    _tall('oak1', .93, .78, .85);
    _thing('d_picnic', .5, .87, 1.1);
    final talk = _t % 5 < 2.5;
    _person(a, .33, .9, talk ? _frames('rest_f', 3, 1.2) : 'rest_f0', shadow: false);
    _person(b!, .68, .9, talk ? 'rest_f0' : _frames('rest_f', 3, 1.2), shadow: false, mirror: true);
    _hearts(Offset(_w * .5, _h * .52), n: 2, every: 4);
    // A butterfly that would like a biscuit.
    final fx = .5 + .3 * _wave(_t, 12), fy = .36 + .1 * _wave(_t, 5);
    _thing('fly${(_t * 9).floor() % 3}', fx, fy, .9);
  }

  void _dance() {
    for (final x in const [.1, .9]) {
      final light = Offset(_w * x, _h * .86 - _u * 1.28);
      _thing('d_lamp', x, .86, .95, mirror: x > .5);
      _c.drawCircle(
          light,
          _u * .75,
          Paint()
            ..shader = RadialGradient(colors: [const Color(0xFFFFE9A8).withOpacity(.65 + .06 * _wave(_t, 2)), const Color(0x00FFE9A8)])
                .createShader(Rect.fromCircle(center: light, radius: _u * .75)));
    }
    // A string of lights from lamp to lamp.
    final line = Path()
      ..moveTo(_w * .12, _h * .2)
      ..quadraticBezierTo(_w * .5, _h * .42, _w * .88, _h * .2);
    _c.drawPath(line, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = const Color(0xAA3B2A1E));
    for (var i = 1; i < 9; i++) {
      final k = i / 9, at = Offset(_w * (.12 + .76 * k), _h * (.2 + .22 * 2 * k * (1 - k)) + 3);
      const colors = [Color(0xFFFFD966), Color(0xFFF59C86), Color(0xFF9FE0F5), Color(0xFFD6C2F7)];
      _c.drawCircle(at, 7, Paint()..color = colors[i % 4].withOpacity(.28));
      _c.drawCircle(at, 3.4, Paint()..color = Color.lerp(colors[i % 4], Colors.white, .3 + .3 * _wave(_t, 1.6, i / 4))!);
    }
    // Round each other, a turn every eight beats.
    final beat = _t * 2, turn = _wave(_t, 6), hop = .07 * (math.sin(beat * math.pi)).abs();
    void one(Villager v, double side, int from) => _person(
        v, .5 + side * (.125 + .025 * turn), .9 + side * .02 * turn, 'dance_f${(beat * 2).floor() % 8}',
        mirror: from == 1, hop: hop);
    one(a, -1, 0);
    one(b!, 1, 1);
    _notes(Offset(_w * .5, _h * .5));
  }

  void _stars() {
    // One falls now and then.
    final k = (_t % 4.4) / .9;
    if (k < 1) {
      final at = Offset(_w * (.18 + .42 * k), _h * (.08 + .22 * k));
      _c.drawLine(
          at.translate(-34, -16),
          at,
          Paint()
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..shader = ui.Gradient.linear(at.translate(-34, -16), at, [const Color(0x00FFFFFF), Colors.white.withOpacity(1 - k * .4)]));
      _c.drawCircle(at, 2.6, Paint()..color = Colors.white);
    }
    _tall('pine1', .1, .84, .95, tint: const Color(0xFF8FA5D8));
    _tall('pine2', .93, .82, .8, tint: const Color(0xFF8FA5D8));
    _person(a, .4, .92, 'rest_b0', shadow: false);
    _person(b!, .6, .92, 'rest_b0', shadow: false, mirror: true);
    _hearts(Offset(_w * .5, _h * .46), n: 2, every: 5, r: 5);
  }

  void _umbrella() {
    _tall('oak1', .1, .8, .8, tint: const Color(0xFFD5E0E6));
    _tall('leafy1', .92, .8, .8, tint: const Color(0xFFD5E0E6));
    void rain(double from, double to, double opacity) {
      final p = Paint()
        ..color = const Color(0xFFE9F6FF).withOpacity(opacity)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      final r = math.Random(9);
      for (var i = 0; i < 60; i++) {
        final x = r.nextDouble(), k = (r.nextDouble() + _t * (.9 + r.nextDouble() * .3)) % 1.0;
        final under = (x - .5).abs() < .3 && k > .2;
        if (under || k < from || k > to) continue;
        _c.drawLine(Offset(x * _w, k * _h), Offset(x * _w - 2, k * _h + 10), p);
      }
    }

    // Puddles, with rings where the drops fall.
    for (final (i, (x, y)) in const [(.14, .93), (.86, .95), (.77, .85)].indexed) {
      final at = Offset(_w * x, _h * y);
      _c.drawOval(Rect.fromCenter(center: at, width: 44, height: 11), Paint()..color = const Color(0xFF9CC3DC));
      final k = (_t * .9 + i * .37) % 1.0;
      _c.drawOval(
          Rect.fromCenter(center: at, width: 38 * k, height: 9 * k),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.white.withOpacity(.9 * (1 - k)));
    }
    rain(0, .92, .55);
    final sway = _wave(_t, 3.6), step = math.sin(_t * 4).abs() * .025, mid = _w * (.5 + .008 * sway);
    final grip = Offset(mid, _h * .66), top = Offset(mid + 3 * sway, _h * .1);
    _c.drawLine(grip, top, Paint()..color = WColors.wood..strokeWidth = 3.4..strokeCap = StrokeCap.round);
    _person(a, .4 + .008 * sway, .92, _t % 7 > 5.6 ? 'cheer_f1' : 'idle_f', hop: step);
    _person(b!, .6 + .008 * sway, .92, _t % 7 > 2 && _t % 7 < 3.4 ? _frames('wave_f', 4, .8) : 'idle_f', hop: step, mirror: true);
    // One big umbrella over both.
    final r = _w * .25, y = _h * .3;
    _c
      ..save()
      ..translate(top.dx, y)
      ..rotate(.03 * sway);
    final dome = Path()
      ..moveTo(-r, 0)
      ..cubicTo(-r * .9, -_h * .3, r * .9, -_h * .3, r, 0);
    for (var i = 4; i >= 0; i--) {
      dome.quadraticBezierTo(-r + r * .4 * (i + .5), -9, -r + r * .4 * i, 0);
    }
    dome.close();
    _c
      ..save()
      ..clipPath(dome)
      ..drawPaint(Paint()..color = const Color(0xFFE8604C));
    for (final i in const [1, 3]) {
      final l = -r + r * .4 * i, rr = l + r * .4;
      _c.drawPath(
          Path()
            ..moveTo(l, 2)
            ..quadraticBezierTo(l * .8, -_h * .16, 0, -_h * .24)
            ..quadraticBezierTo(rr * .8, -_h * .16, rr, 2)
            ..close(),
          Paint()..color = const Color(0xFFFFF3DC));
    }
    _c
      ..restore()
      ..drawPath(dome, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = WColors.ink)
      ..drawCircle(Offset(0, -_h * .225), 3.5, Paint()..color = WColors.ink)
      ..restore();
    rain(.92, 1, .55);
    _hearts(Offset(_w * .5, _h * .6), n: 1, every: 3.2, r: 5, wide: 4);
  }

  void _carve() {
    _tall('oak1', .08, .8, .85);
    _thing('d_flowers', .93, .86, .7);
    // The letter: a big block with their two initials and a heart.
    final side = _h * .56, box = Rect.fromCenter(center: Offset(_w * .5, _h * .52), width: side, height: side);
    final face = RRect.fromRectAndRadius(box, const Radius.circular(14));
    _c
      ..drawRRect(face.shift(const Offset(0, 7)), Paint()..color = const Color(0xFFB98F55))
      ..drawRRect(face, Paint()..color = const Color(0xFFF7E7C4))
      ..drawRRect(face, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFFCDA468));
    // Carved bit by bit, then there for a while.
    final k = _t % 8;
    void cut(String text, Offset at, double from) {
      final p = ((k - from) / 1.2).clamp(0.0, 1.0);
      if (p == 0) return;
      final letter = TextPainter(
          text: TextSpan(
              text: text, style: TextStyle(fontFamily: WFonts.display, fontSize: side * .42, color: const Color(0xFF8A5A30))),
          textDirection: TextDirection.ltr)
        ..layout();
      final o = at - Offset(letter.width / 2, letter.height / 2);
      _c
        ..save()
        ..clipRect(Rect.fromLTWH(o.dx, o.dy, letter.width, letter.height * p));
      letter.paint(_c, o);
      _c.restore();
      if (p < 1) {
        for (var i = 0; i < 4; i++) {
          final f = (_t * 2.4 + i / 4) % 1.0;
          _c.drawCircle(o + Offset(letter.width * .5 + (i - 1.5) * 16 * f, letter.height * p + 24 * f * f), 2.2,
              Paint()..color = const Color(0xFFD9B27A).withOpacity(1 - f));
        }
      }
    }

    cut(a.name.isEmpty ? '?' : a.name[0].toUpperCase(), box.center.translate(-side * .24, -side * .1), 0);
    cut(b!.name.isEmpty ? '?' : b!.name[0].toUpperCase(), box.center.translate(side * .24, -side * .1), 1.4);
    if (k > 2.8 || _still) {
      final pop = _still ? 1.0 : Curves.elasticOut.transform(((k - 2.8) / 1).clamp(0.0, 1.0));
      _heart(box.center.translate(0, side * .27), side * .11 * pop);
    }
    final glad = k > 3.2;
    _person(a, .23, .92, glad ? _frames('cheer_f', 3, .9).replaceFirst('0', '3') : 'idle_q', hop: glad ? .08 * math.sin(_t * 7).abs() : 0);
    _person(b!, .77, .92, glad ? _frames('cheer_f', 3, .9, .5).replaceFirst('0', '3') : 'idle_q',
        mirror: true, hop: glad ? .08 * math.sin(_t * 7 + 1).abs() : 0);
    if (glad) _hearts(Offset(_w * .5, _h * .3), n: 3);
  }

  // ── Getting the house ready ──────────────────────────────────────────────

  void _nest() {
    final done = (_t % 7) / 7;
    final night = play == StoryPlay.song ? const Color(0xFFA9B5E6) : Colors.white;
    _tall('house', .5, .8, .5,
        tint: play == StoryPlay.paint ? Color.lerp(night, const Color(0xFFFFE27A), Curves.easeInOut.transform((done * 1.4).clamp(0, 1)))! : night);
    String bend(double from) => 'bend_q${1 + ((math.sin(_t * 3.4 + from) + 1) * 1.99).floor()}';
    String hands(double from) => _frames('wave_f', 4, .7, from);
    switch (play) {
      case StoryPlay.sweep:
        // Dust, and more dust.
        for (var i = 0; i < 9; i++) {
          final k = (_t * .7 + i / 9) % 1.0, side = i.isEven ? -1 : 1;
          _c.drawCircle(Offset(_w * (.5 + side * (.1 + .16 * k)), _h * (.9 - .1 * math.sin(k * math.pi))), 3 + 8 * k,
              Paint()..color = const Color(0xFFE9DCC0).withOpacity(.85 * (1 - k)));
        }
        _broomed(a, .27, false, bend(0));
        _broomed(b!, .73, true, bend(2));
      case StoryPlay.paint:
        _pot(.36, const Color(0xFFFFD34D));
        _pot(.64, const Color(0xFFFFD34D));
        _person(a, .25, .93, hands(0));
        _person(b!, .75, .93, hands(.4), mirror: true);
        for (var i = 0; i < 4; i++) {
          final k = (_t * 1.1 + i / 4) % 1.0;
          _c.drawCircle(Offset(_w * (i.isEven ? .33 : .67), _h * (.55 + .35 * k * k)), 2.6,
              Paint()..color = const Color(0xFFFFD34D).withOpacity(1 - k));
        }
      case StoryPlay.bed:
        _smallBed(Offset(_w * .5, _h * .93), hit: math.sin(_t * 6) > .8);
        _person(a, .24, .93, bend(0));
        _person(b!, .76, .93, bend(1.6), mirror: true);
      case StoryPlay.swing:
        _swing(.5, .95);
        _person(a, .2, .93, hands(0));
        _person(b!, .82, .93, _t % 5 < 2.5 ? 'cheer_f2' : 'idle_f', mirror: true);
      case StoryPlay.curtains:
        _curtains();
        _person(a, .16, .93, hands(0));
        _person(b!, .84, .93, hands(.5), mirror: true);
      case StoryPlay.plant:
        final grow = Curves.easeOutBack.transform((done * 1.8).clamp(0.0, 1.0));
        for (final (i, x) in const [.42, .58].indexed) {
          _thing('d_flowers', x, .93, math.max(.05, (i == 0 ? .75 : .65) * grow));
        }
        _person(a, .2, .93, done < .55 ? bend(0) : 'cheer_f2');
        _person(b!, .8, .93, done < .55 ? bend(1.5) : 'cheer_f2', mirror: true);
      case StoryPlay.song:
        // A warm window, and a song for later.
        final light = Offset(_w * .5, _h * .68);
        _c.drawCircle(
            light,
            _h * .34,
            Paint()
              ..shader = const RadialGradient(colors: [Color(0x99FFE08A), Color(0x00FFE08A)])
                  .createShader(Rect.fromCircle(center: light, radius: _h * .34)));
        _person(a, .25, .93, _frames('dance_f', 8, 4));
        _person(b!, .75, .93, _frames('dance_f', 8, 4, .5), mirror: true);
        _notes(Offset(_w * .5, _h * .56), n: 5);
      default:
        // Far too many biscuits: the pile grows and grows.
        _biscuits(Offset(_w * .5, _h * .95), (done * 1.3).clamp(0.0, 1.0));
        _person(a, .24, .93, done < .8 ? hands(0) : 'ear_f${1 + (_t * 3).floor() % 3}');
        _person(b!, .76, .93, done < .8 ? hands(.5) : 'cheer_f2', mirror: true);
    }
  }

  void _broomed(Villager v, double x, bool mirror, String pose) {
    _person(v, x, .93, pose, mirror: mirror);
    final side = mirror ? -1.0 : 1.0, swing = math.sin(_t * 3.4 + (mirror ? 2 : 0)) * 7;
    final hand = Offset(_w * x + side * _u * .22, _h * .93 - _u * .38);
    final foot = Offset(_w * x + side * (_u * .46 + swing), _h * .95);
    _c.drawLine(hand.translate(-side * 5, -_u * .2), foot, Paint()..color = const Color(0xFF9A6B3C)..strokeWidth = 3.2..strokeCap = StrokeCap.round);
    _c.drawPath(
        Path()
          ..moveTo(foot.dx - 4, foot.dy - 9)
          ..lineTo(foot.dx + 4, foot.dy - 9)
          ..lineTo(foot.dx + 10, foot.dy + 3)
          ..lineTo(foot.dx - 10, foot.dy + 3)
          ..close(),
        Paint()..color = const Color(0xFFE7B95A));
  }

  void _pot(double x, Color paint) {
    final at = Offset(_w * x, _h * .95);
    _c
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at.translate(0, -8), width: 20, height: 17), const Radius.circular(3)),
          Paint()..color = const Color(0xFFDDE3E8))
      ..drawOval(Rect.fromCenter(center: at.translate(0, -16), width: 20, height: 7), Paint()..color = paint)
      ..drawOval(Rect.fromCenter(center: at.translate(0, -16), width: 20, height: 7),
          Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = const Color(0xFF9AA7B2));
  }

  void _smallBed(Offset at, {required bool hit}) {
    final wood = Paint()..color = const Color(0xFFB97B43), dark = Paint()..color = const Color(0xFF94602F);
    RRect box(double l, double t, double w, double h, [double r = 4]) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(at.dx + l, at.dy + t, w, h), Radius.circular(r));
    _c
      ..drawOval(Rect.fromCenter(center: at.translate(0, 1), width: 96, height: 12), Paint()..color = const Color(0x33000000))
      ..drawRRect(box(-44, -40, 9, 40), dark)
      ..drawRRect(box(35, -28, 9, 28), dark)
      ..drawRRect(box(-40, -20, 80, 12), wood)
      ..drawRRect(box(-38, -29, 76, 13, 6), Paint()..color = const Color(0xFFFFFBF0))
      ..drawRRect(box(-12, -30, 50, 16, 6), Paint()..color = const Color(0xFF8EC9EE))
      ..drawRRect(box(-36, -35, 22, 11, 5), Paint()..color = Colors.white);
    _heart(at.translate(14, -23), 4, color: Colors.white);
    if (hit) {
      final p = Paint()..color = const Color(0xFFFFE27A)..strokeWidth = 2.4..strokeCap = StrokeCap.round;
      for (var i = 0; i < 5; i++) {
        final d = Offset(math.cos(-.4 - i * .55), math.sin(-.4 - i * .55));
        _c.drawLine(at.translate(-40, -42) + d * 5, at.translate(-40, -42) + d * 12, p);
      }
    }
  }

  void _swing(double x, double y) {
    final foot = Offset(_w * x, _h * y), high = _h * .52, lean = .42 * math.sin(_t * 2.2);
    final post = Paint()..color = const Color(0xFFA8703C)..strokeWidth = 5..strokeCap = StrokeCap.round;
    for (final side in const [-1.0, 1.0]) {
      _c
        ..drawLine(foot.translate(side * 38, 0), foot.translate(side * 27, -high), post)
        ..drawLine(foot.translate(side * 20, -4), foot.translate(side * 27, -high), post);
    }
    _c.drawLine(foot.translate(-32, -high), foot.translate(32, -high), post);
    // Towards you and away: the seat comes and goes.
    final long = high * (.72 + .05 * lean), up = high * .1 * lean.abs(), rope = Paint()..color = const Color(0xFFF1E3C4)..strokeWidth = 2;
    final l = foot.translate(-11 - 2 * lean, -high + long - up), r = foot.translate(11 + 2 * lean, -high + long - up);
    _c
      ..drawLine(foot.translate(-11, -high), l, rope)
      ..drawLine(foot.translate(11, -high), r, rope)
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(l.dx - 4, l.dy - 2, r.dx + 4, r.dy + 5), const Radius.circular(3)),
          Paint()..color = const Color(0xFFE8604C));
  }

  void _curtains() {
    final y = _h * .5;
    _c.drawLine(Offset(_w * .27, y), Offset(_w * .73, y), Paint()..color = WColors.wood..strokeWidth = 3..strokeCap = StrokeCap.round);
    for (final side in const [-1.0, 1.0]) {
      final l = side < 0 ? _w * .29 : _w * .51, wide = _w * .2, tall = _h * .36;
      final blow = 4 * math.sin(_t * 2 + side);
      final cloth = Path()
        ..moveTo(l, y)
        ..lineTo(l + wide, y)
        ..quadraticBezierTo(l + wide + blow, y + tall * .5, l + wide + blow, y + tall);
      for (var i = 3; i >= 0; i--) {
        cloth.quadraticBezierTo(l + blow + wide * (i + .5) / 4, y + tall + 6, l + blow + wide * i / 4, y + tall);
      }
      cloth
        ..quadraticBezierTo(l + blow, y + tall * .5, l, y)
        ..close();
      _c.drawPath(cloth, Paint()..color = const Color(0xFFBFE8F4));
      _c.drawPath(cloth, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = const Color(0xFF6FB3CC));
      for (final (dx, dy) in const [(.3, .26), (.7, .52), (.3, .78)]) {
        _crab(Offset(l + wide * dx + blow * dy, y + tall * dy), 5.4);
      }
    }
  }

  void _crab(Offset at, double r) {
    final p = Paint()..color = const Color(0xFFE8604C), leg = Paint()..color = const Color(0xFFE8604C)..strokeWidth = 1.5;
    _c.drawOval(Rect.fromCenter(center: at, width: r * 2, height: r * 1.3), p);
    for (final s in const [-1.0, 1.0]) {
      _c
        ..drawCircle(at.translate(s * r * 1.25, -r * .8), r * .42, p)
        ..drawLine(at.translate(s * r * .8, -r * .2), at.translate(s * r * 1.25, -r * .8), leg)
        ..drawLine(at.translate(s * r * .6, r * .4), at.translate(s * r * 1.1, r * .95), leg)
        ..drawCircle(at.translate(s * r * .32, -r * .3), r * .2, Paint()..color = Colors.white);
    }
  }

  void _biscuits(Offset at, double k) {
    _c.drawOval(Rect.fromCenter(center: at.translate(0, -2), width: 92, height: 14), Paint()..color = Colors.white);
    _c.drawOval(Rect.fromCenter(center: at.translate(0, -2), width: 92, height: 14),
        Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = const Color(0xFF9CC3DC));
    const rows = [5, 4, 4, 3, 2, 1];
    var n = 0;
    final many = (k * 19).ceil();
    for (final (row, count) in rows.indexed) {
      for (var i = 0; i < count; i++) {
        if (n++ >= many) return;
        final c = at.translate((i - (count - 1) / 2) * 16 + (row.isOdd ? 2 : -1), -9 - row * 8.5);
        _c
          ..drawOval(Rect.fromCenter(center: c.translate(0, 2), width: 19, height: 10), Paint()..color = const Color(0xFFB57433))
          ..drawOval(Rect.fromCenter(center: c, width: 19, height: 10), Paint()..color = const Color(0xFFE2A655));
        for (final (dx, dy) in const [(-4.0, 0.0), (1.0, -2.0), (4.0, 1.0)]) {
          _c.drawCircle(c.translate(dx, dy), 1.3, Paint()..color = const Color(0xFF6B4A2B));
        }
      }
    }
  }

  // ── Around them ──────────────────────────────────────────────────────────

  // Someone thinks of someone, or both think of a little one.
  void _dream() {
    final idea = play == StoryPlay.idea;
    _tall('cherry', .92, .8, .85);
    if (idea) {
      _tall('house', .5, .8, .42);
    } else {
      _thing('d_flowers', .72, .92, .7);
    }
    final bob = 2 * math.sin(_t * 1.6);
    _person(a, .25, .93, idea ? 'idle_f' : 'idle_q');
    _person(b!, .75, .93, idea ? 'idle_f' : 'bend_q${1 + ((math.sin(_t * 2) + 1) * 1.99).floor()}', mirror: true);
    final at = Offset(_w * (idea ? .5 : .45), _h * .24 + bob), white = Paint()..color = Colors.white;
    final rx = _h * .24, ry = _h * .17;
    for (final (dx, dy, k) in const [(-.62, .1, .62), (.62, .1, .62), (-.3, -.3, .66), (.32, -.3, .66), (0.0, .25, .8)]) {
      _c.drawOval(Rect.fromCenter(center: at.translate(dx * rx, dy * ry), width: rx * 1.5 * k, height: ry * 2 * k), white);
    }
    for (final (k, r) in const [(.35, 5.0), (.7, 3.2)]) {
      _c.drawCircle(Offset.lerp(at.translate(-rx * .6, ry * .9), Offset(_w * .29, _h * .5), k)!, r, white);
      if (idea) _c.drawCircle(Offset.lerp(at.translate(rx * .6, ry * .9), Offset(_w * .71, _h * .5), k)!, r, white);
    }
    final beat = 1 + .12 * math.pow(math.sin(_t * 2.6).abs(), 6);
    if (idea) {
      // A very small someone.
      _c.drawCircle(at.translate(0, 0), 9.0 * beat, Paint()..color = const Color(0xFFF2BE93));
      _c.drawArc(Rect.fromCircle(center: at, radius: 9.0 * beat), math.pi, math.pi, true, Paint()..color = const Color(0xFF8A5A30));
      for (final s in const [-1.0, 1.0]) {
        _c.drawCircle(at.translate(s * 3.4, 2.5), 1.4, Paint()..color = WColors.ink);
      }
      _heart(at.translate(17, -4), 5 * beat);
      _heart(at.translate(-17, -4), 5 * beat);
    } else {
      _heart(at.translate(0, 1), 12 * beat);
    }
  }

  void _bits(int n) {
    const colors = [WColors.sun, WColors.coral, WColors.lilac, WColors.sky, Colors.white];
    final r = math.Random(3);
    for (var i = 0; i < n; i++) {
      final x = r.nextDouble(), k = (r.nextDouble() + _t * (.16 + r.nextDouble() * .1)) % 1.0, spin = r.nextDouble() * 6;
      _c
        ..save()
        ..translate(_w * x + 8 * math.sin(_t + spin), _h * (k * 1.1 - .05))
        ..rotate(spin + _t * 2)
        ..drawRect(const Rect.fromLTWH(-3.5, -2.2, 7, 4.4), Paint()..color = colors[i % 5])
        ..restore();
    }
  }

  void _together() {
    _tall('cherry', .09, .82, .85);
    _tall('house', .55, .82, .58);
    final hop = .1 * math.sin(_t * 5).abs(), other = .1 * math.sin(_t * 5 + 1.4).abs();
    _person(a, .36, .94, _t % 4 < 2 ? 'cheer_f2' : 'cheer_f3', hop: hop);
    _person(b!, .66, .94, _t % 4 < 2 ? 'cheer_f3' : 'cheer_f2', hop: other, mirror: true);
    _hearts(Offset(_w * .51, _h * .5), n: 4, r: 7);
    _bits(20);
  }

  void _little() {
    _tall('house', .5, .8, .5);
    // Out of the fog, straight to them, and then no standing still.
    final k = _still ? 1.0 : (_t / 1.9).clamp(0.0, 1.0);
    final x = 1.05 - .55 * Curves.easeOut.transform(k);
    _person(a, .24, .93, k < 1 ? _frames('wave_f', 4, .7) : 'cheer_f2', hop: k < 1 ? 0 : .06 * math.sin(_t * 5).abs());
    _person(b!, .77, .93, k < 1 ? _frames('wave_f', 4, .7, .5) : 'cheer_f3', mirror: true, hop: k < 1 ? 0 : .06 * math.sin(_t * 5 + 1).abs());
    if (kid case final small?) {
      k < 1
          ? _person(small, x, .96, 'walk_s${(_t * 14).floor() % 12}', mirror: true)
          : _person(small, .5, .96, 'cheer_f${1 + (_t * 3).floor() % 3}', hop: .28 * math.sin(_t * 6).abs());
    }
    if (k == 1) {
      _hearts(Offset(_w * .5, _h * .46), n: 3);
      _bits(16);
    }
  }

  void _bigHeart() {
    _tall('oak1', .1, .82, .85);
    _thing('d_flowers', .88, .9, .75);
    final beat = 1 + .1 * math.pow(math.sin(_t * 2.4).abs(), 8);
    // The heart fills from the bottom up, once, and then just beats.
    final at = Offset(_w * .66, _h * .34), r = _h * .17 * beat;
    final full = _still ? 1.0 : Curves.easeInOut.transform((_t / 1.6).clamp(0.0, 1.0));
    final glow = Rect.fromCircle(center: at, radius: r * 2.1);
    _c.drawCircle(at, r * 2.1,
        Paint()..shader = RadialGradient(colors: [const Color(0xFFFFF3B0).withOpacity(.9 * full), const Color(0x00FFF3B0)]).createShader(glow));
    _heart(at, r, color: const Color(0xFFFFE3EA));
    _c
      ..save()
      ..clipRect(Rect.fromLTRB(0, at.dy + r - 2.1 * r * full, _w, _h));
    _heart(at, r);
    _c.restore();
    _person(a, .38, .93, full < 1 ? 'ear_f${1 + (_t * 4).floor() % 3}' : (_t % 3 < 1.5 ? 'cheer_f2' : _frames('wave_f', 4, .7)),
        hop: full < 1 ? 0 : .09 * math.sin(_t * 5).abs());
    _hearts(at.translate(0, -r * .4), n: 3, r: 5, wide: 34);
  }

  void _packing() {
    _tall('pine1', .1, .82, .9);
    _tall('leafy1', .92, .82, .85);
    // What goes into the bag, one thing after the other.
    final at = Offset(_w * .66, _h * .93);
    final k = (_t % 1.7) / 1.7, what = (_t / 1.7).floor() % 4;
    if (k < .75) {
      final f = k / .75, p = Offset.lerp(Offset(_w * .47, _h * .55), at.translate(0, -28), f)!.translate(0, -34 * math.sin(f * math.pi));
      paintTownThing(_c, const ['carrot', 'gem', 'egg', 'bunch'][what], p.translate(0, 12), _u * 1.1);
    }
    final squash = k > .75 ? 1 + .1 * math.sin((k - .75) * 4 * math.pi) : 1.0;
    _c
      ..drawOval(Rect.fromCenter(center: at.translate(0, 1), width: 70, height: 10), Paint()..color = const Color(0x33000000))
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(squash, 2 - squash);
    final box = RRect.fromRectAndRadius(const Rect.fromLTWH(-29, -36, 58, 36), const Radius.circular(7));
    _c
      ..drawArc(const Rect.fromLTWH(-11, -46, 22, 20), math.pi, math.pi, false,
          Paint()..style = PaintingStyle.stroke..strokeWidth = 4..color = const Color(0xFF6B4A2B))
      ..drawRRect(box, Paint()..color = const Color(0xFFC98246))
      ..drawRect(const Rect.fromLTWH(-19, -36, 6, 36), Paint()..color = const Color(0xFF94602F))
      ..drawRect(const Rect.fromLTWH(13, -36, 6, 36), Paint()..color = const Color(0xFF94602F))
      ..drawRRect(box, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFF6B4A2B))
      ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -24, 10, 8), const Radius.circular(2)), Paint()..color = WColors.sun)
      ..restore();
    _person(a, .38, .93, k < .3 ? 'cheer_f2' : (what == 3 && k > .5 ? 'cheer_f3' : 'idle_q'), hop: k > .8 ? .05 : 0);
  }

  @override
  bool shouldRepaint(StoryScenePainter oldDelegate) =>
      oldDelegate.play != play || oldDelegate.a != a || oldDelegate.b != b || oldDelegate.kid != kid;
}
