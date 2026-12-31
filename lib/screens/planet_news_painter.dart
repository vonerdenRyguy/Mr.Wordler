import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/tiny_town.dart' show TinyTown;
import '../letterra/town_layer.dart';
import '../letterra/town_life.dart';
import '../people/person_moves.dart';
import '../people/person_view.dart';
import '../players/players.dart';
import '../ui/tokens.dart';
import '../villagers/planet_news.dart';
import '../villagers/planet_news_stories.dart';
import '../village/magic_word.dart';
import 'news_painter.dart';

// Draws Planet News (spec-46): the desk with the planet behind it, whoever is
// out there with the story, everybody getting carried away, and the weather.
// The word of the week is its picture, or its own letters with eyes on.

const _ink = WColors.ink;

Paint _line(double wide) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = wide
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..color = _ink;

void _outlined(Canvas c, Path path, Color fill, [double wide = 3]) => c
  ..drawPath(path, Paint()..color = fill)
  ..drawPath(path, _line(wide));

final _letters = <String, TextPainter>{};

/// One letter tile, as the board shows it.
void _tile(Canvas c, String letter, Rect box) {
  final s = box.width, r = Radius.circular(s * .18);
  c
    ..drawRRect(RRect.fromRectAndRadius(box.translate(0, s * .07), r), Paint()..color = const Color(0xFFB89A6A))
    ..drawRRect(RRect.fromRectAndRadius(box, r), Paint()..color = const Color(0xFFF3E3C3))
    ..drawRRect(RRect.fromRectAndRadius(box, r), _line(math.max(1.2, s * .04)));
  final text = _letters[letter] ??= TextPainter(
      text: TextSpan(text: letter, style: const TextStyle(fontFamily: WFonts.display, fontSize: 40, height: 1, color: _ink)),
      textDirection: TextDirection.ltr)
    ..layout();
  final k = s * .68 / 40;
  c
    ..save()
    ..translate(box.center.dx - text.width * k / 2, box.center.dy - text.height * k / 2)
    ..scale(k);
  text.paint(c, Offset.zero);
  c.restore();
}

/// The picture of the word of the week, or null: then it is its letters.
String? newsPictureOf(String word) => kNewsPictures[word] ?? (magicWordFor(word) == null ? null : TinyTown.picFor(word));

/// Draws the word of the week standing at [foot], [high] tall (and never wider
/// than [wide]). With [legs] it is running. Gives the top of its head.
Offset paintNewsStar(Canvas c, String word, Offset foot, double high, double wide, double t, {bool legs = false}) {
  if (word.isEmpty) return foot;
  final pic = newsPictureOf(word);
  final step = legs ? (math.sin(t * 16)).abs() * high * .1 : 0.0, up = legs ? high * .2 : 0.0;
  if (legs) {
    for (final (i, x) in const [-.13, .13].indexed) {
      final swing = math.sin(t * 16 + i * math.pi) * high * .16;
      final hip = foot.translate(x * high, -up - step), shoe = foot.translate(x * high + swing, -math.max(0, math.cos(t * 16 + i * math.pi)) * high * .08);
      c
        ..drawLine(hip.translate(0, -high * .12), shoe, _line(high * .055))
        ..drawOval(Rect.fromCenter(center: shoe.translate(high * .05, -high * .02), width: high * .2, height: high * .1), Paint()..color = WColors.coral)
        ..drawOval(Rect.fromCenter(center: shoe.translate(high * .05, -high * .02), width: high * .2, height: high * .1), _line(2));
    }
  }
  final at = foot.translate(0, -up - step);
  if (pic == 'egg') return _egg(c, at, math.min(high - up, wide * 1.25), legs ? .1 * math.sin(t * 8) : 0);
  if (pic != null) {
    final box = townThingBox(pic);
    if (box == null) return at;
    if (magicWordFor(word) != null) {
      final px = math.min((high - up) / -box.top, wide / box.width);
      paintTownBuilding(c, pic, at, px, t);
      return at.translate(box.center.dx * px, box.top * px * .97);
    }
    // What fits in a hand is held in its middle; what stands has a long shadow
    // at its side.
    final small = !pic.startsWith('d_') && box.bottom > .06;
    final px = small ? math.min((high - up) / box.height, wide / box.width) : (high - up) / -box.top;
    final foot = small ? at.translate(-box.center.dx * px, -box.bottom * px) : at;
    paintTownThing(c, pic, foot, px, lean: legs ? .12 * math.sin(t * 8) : 0);
    return foot.translate(small ? box.center.dx * px : 0, box.top * px * .97);
  }
  // Its letters, side by side, with two eyes looking about.
  final side = math.min(high * .62, wide / (word.length * 1.06)), all = word.length * side * 1.06;
  for (final (i, l) in word.split('').indexed) {
    final hop = math.sin(t * (legs ? 16 : 2.4) + i * .9) * side * (legs ? .07 : .02);
    _tile(c, l, Rect.fromLTWH(at.dx - all / 2 + i * side * 1.06 + side * .03, at.dy - side * 1.07 + hop, side, side));
  }
  final eye = math.min(side * .3, high * .13), top = at.dy - side * 1.07;
  final look = Offset(math.sin(t * .9) * eye * .35, legs ? 0 : math.cos(t * 1.3) * eye * .2);
  final shut = t % 3.7 < .12;
  for (final x in const [-1.0, 1.0]) {
    final mid = Offset(at.dx + x * eye * 1.02, top - eye * .6);
    c.drawCircle(mid, eye, Paint()..color = shut ? const Color(0xFFF3E3C3) : Colors.white);
    if (!shut) c.drawCircle(mid + look, eye * .45, Paint()..color = _ink);
    c.drawCircle(mid, eye, _line(math.max(1.5, eye * .16)));
  }
  return Offset(at.dx, top - eye * 1.5);
}

// A good, clean egg (the little one of the town is too small for television).
Offset _egg(Canvas c, Offset foot, double high, double lean) {
  final w = high * .39;
  final shape = Path()
    ..moveTo(0, -high)
    ..cubicTo(w * .78, -high, w, -high * .56, w, -high * .37)
    ..cubicTo(w, -high * .1, w * .55, 0, 0, 0)
    ..cubicTo(-w * .55, 0, -w, -high * .1, -w, -high * .37)
    ..cubicTo(-w, -high * .56, -w * .78, -high, 0, -high)
    ..close();
  c
    ..save()
    ..translate(foot.dx, foot.dy)
    ..drawOval(Rect.fromCenter(center: Offset(high * .06, 0), width: w * 1.9, height: high * .13), Paint()..color = const Color(0x33000000))
    ..rotate(lean)
    ..drawPath(
        shape,
        Paint()
          ..shader = const RadialGradient(center: Alignment(-.35, -.35), radius: .95, colors: [Color(0xFFFFFBF2), Color(0xFFF7E6CF), Color(0xFFD9B793)], stops: [0, .55, 1])
              .createShader(Rect.fromLTRB(-w, -high, w, 0)))
    ..drawOval(Rect.fromCenter(center: Offset(-w * .36, -high * .7), width: w * .34, height: high * .17), Paint()..color = const Color(0x88FFFFFF))
    ..restore();
  return foot.translate(-math.sin(-lean) * high, -high * .98);
}

/// The hen, who has no comment.
Offset paintNewsHen(Canvas c, Offset foot, double high, double t, {bool mirror = false, bool busy = false}) {
  final pic = busy ? ((t * 6).floor().isEven ? 'hen0' : 'hen1') : ((t * 1.3) % 1 < .72 ? 'hen0' : 'hen1');
  final box = townThingBox('hen0');
  if (box == null) return foot;
  final px = high / -box.top;
  paintTownThing(c, pic, foot, px, mirror: mirror);
  // (Her head is at one side of her.)
  return foot.translate(box.width * px * (mirror ? .2 : -.2) * _henFaces, -high * .96);
}

// The hen in the picture looks to the right.
const _henFaces = -1.0;

/// What it wears, on a head whose top is at [at]; [s] is about as wide as a hat.
void paintNewsProp(Canvas c, NewsProp prop, Offset at, double s, double t) {
  c
    ..save()
    ..translate(at.dx, at.dy);
  final line = math.max(1.6, s * .055);
  switch (prop) {
    case NewsProp.none || NewsProp.glass:
      break;
    case NewsProp.crown:
      _outlined(
          c,
          Path()
            ..moveTo(-.42 * s, .12 * s)
            ..lineTo(-.5 * s, -.38 * s)
            ..lineTo(-.22 * s, -.16 * s)
            ..lineTo(0, -.54 * s)
            ..lineTo(.22 * s, -.16 * s)
            ..lineTo(.5 * s, -.38 * s)
            ..lineTo(.42 * s, .12 * s)
            ..close(),
          WColors.sun,
          line);
      for (final (x, color) in const [(-.24, WColors.coral), (0.0, WColors.sky), (.24, WColors.coral)]) {
        c.drawCircle(Offset(x * s, -.02 * s), .06 * s, Paint()..color = color);
      }
    case NewsProp.gradCap:
      _outlined(
          c,
          Path()
            ..moveTo(-.3 * s, -.18 * s)
            ..lineTo(.3 * s, -.18 * s)
            ..lineTo(.27 * s, .1 * s)
            ..quadraticBezierTo(0, .2 * s, -.27 * s, .1 * s)
            ..close(),
          const Color(0xFF3F4C78),
          line);
      _outlined(
          c,
          Path()
            ..moveTo(0, -.46 * s)
            ..lineTo(.64 * s, -.24 * s)
            ..lineTo(0, -.04 * s)
            ..lineTo(-.64 * s, -.24 * s)
            ..close(),
          const Color(0xFF55659B),
          line);
      final sway = math.sin(t * 2) * .05 * s;
      c
        ..drawPath(
            Path()
              ..moveTo(0, -.25 * s)
              ..quadraticBezierTo(.44 * s, -.22 * s, .46 * s + sway * .4, -.04 * s)
              ..lineTo(.46 * s + sway, .12 * s),
            _line(line)..color = const Color(0xFFE8A93A))
        ..drawCircle(Offset(.46 * s + sway, .16 * s), .07 * s, Paint()..color = const Color(0xFFE8A93A));
    case NewsProp.topHat:
      _outlined(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-.32 * s, -.66 * s, .32 * s, .06 * s), Radius.circular(.07 * s))),
          const Color(0xFF3D3548), line);
      c.drawRect(Rect.fromLTRB(-.3 * s, -.16 * s, .3 * s, -.02 * s), Paint()..color = WColors.coral);
      _outlined(c, Path()..addOval(Rect.fromLTRB(-.56 * s, -.04 * s, .56 * s, .15 * s)), const Color(0xFF3D3548), line);
    case NewsProp.nightcap:
      final sway = math.sin(t * 1.4) * .03 * s;
      _outlined(
          c,
          Path()
            ..moveTo(-.36 * s, .06 * s)
            ..quadraticBezierTo(-.22 * s, -.66 * s, .34 * s, -.42 * s)
            ..quadraticBezierTo(.62 * s, -.3 * s, .6 * s + sway, .1 * s)
            ..quadraticBezierTo(.44 * s, -.2 * s, .32 * s, .06 * s)
            ..close(),
          const Color(0xFF7FA7DB),
          line);
      _outlined(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(-.44 * s, 0, .4 * s, .18 * s), Radius.circular(.09 * s))), WColors.white, line);
      _outlined(c, Path()..addOval(Rect.fromCircle(center: Offset(.6 * s + sway, .16 * s), radius: .11 * s)), WColors.white, line);
    case NewsProp.medal:
      // (Round the neck: below the head.)
      c.translate(0, .72 * s);
      _outlined(
          c,
          Path()
            ..moveTo(-.3 * s, -.42 * s)
            ..lineTo(-.1 * s, -.42 * s)
            ..lineTo(.03 * s, 0)
            ..lineTo(-.08 * s, .06 * s)
            ..close(),
          WColors.sky,
          line);
      _outlined(
          c,
          Path()
            ..moveTo(.3 * s, -.42 * s)
            ..lineTo(.1 * s, -.42 * s)
            ..lineTo(-.03 * s, 0)
            ..lineTo(.08 * s, .06 * s)
            ..close(),
          WColors.sky,
          line);
      _outlined(c, Path()..addOval(Rect.fromCircle(center: Offset(0, .18 * s), radius: .23 * s)), WColors.sun, line);
      final star = Path();
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5, r = (i.isEven ? .14 : .065) * s;
        final p = Offset(math.cos(a) * r, .18 * s + math.sin(a) * r);
        i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      c.drawPath(star..close(), Paint()..color = const Color(0xFFFFF2C0));
    case NewsProp.umbrella:
      paintNewsUmbrella(c, Offset(.1 * s, .5 * s), s * 1.5, WColors.coral, t);
  }
  c.restore();
}

/// An open umbrella, its handle's end at [hand], [wide] across.
void paintNewsUmbrella(Canvas c, Offset hand, double wide, Color color, double t) {
  final r = wide / 2, line = math.max(1.6, wide * .035);
  c
    ..save()
    ..translate(hand.dx, hand.dy)
    ..rotate(.07 * math.sin(t * 1.8));
  final top = Offset(0, -wide * .82);
  c.drawLine(Offset.zero, top, _line(line * 1.3));
  final roof = Path()
    ..moveTo(-r, top.dy + r * .72)
    ..arcToPoint(Offset(r, top.dy + r * .72), radius: Radius.elliptical(r, r * .86));
  for (var i = 2; i >= -1; i--) {
    roof.quadraticBezierTo((i - .5) * r * .5 + 0, top.dy + r * .52, (i - 1) * r * .5, top.dy + r * .72);
  }
  _outlined(c, roof..close(), color, line);
  c
    ..drawPath(
        Path()
          ..moveTo(0, top.dy - r * .12)
          ..quadraticBezierTo(-r * .55, top.dy + r * .1, -r * .5, top.dy + r * .7)
          ..moveTo(0, top.dy - r * .12)
          ..quadraticBezierTo(r * .55, top.dy + r * .1, r * .5, top.dy + r * .7),
        _line(line * .6)..color = const Color(0x553B2A1E))
    ..restore();
}

void _moon(Canvas c, Offset at, double r, double t, {bool shh = true}) {
  c
    ..drawCircle(at, r * 1.35, Paint()..color = const Color(0x33FFF3C4))
    ..drawCircle(at, r, Paint()..color = const Color(0xFFFFEDB0))
    ..drawCircle(at, r, _line(math.max(1.6, r * .07)));
  for (final (x, y, s) in const [(-.5, .42, .15), (.55, -.45, .12), (.3, .66, .09)]) {
    c.drawCircle(at + Offset(x * r, y * r), s * r, Paint()..color = const Color(0xFFF0D88C));
  }
  final wink = t % 4 < .15;
  for (final x in const [-.32, .32]) {
    final eye = at + Offset(x * r, -.16 * r);
    wink ? c.drawLine(eye.translate(-r * .1, 0), eye.translate(r * .1, 0), _line(r * .07)) : c.drawCircle(eye, r * .1, Paint()..color = _ink);
  }
  shh
      ? c.drawCircle(at.translate(0, r * .3), r * .11, _line(r * .07))
      : c.drawArc(Rect.fromCircle(center: at.translate(0, r * .1), radius: r * .3), .3, 2.5, false, _line(r * .07));
}

/// What came of a show, inside [box]: on its button, on the desk, by a
/// building in the village.
void paintNewsStay(Canvas c, NewsStay stay, Rect box, double t) {
  final end = stay.ending, w = box.width, h = box.height, foot = Offset(box.center.dx, box.bottom - h * .04);
  final hat = const {NewsProp.crown, NewsProp.gradCap, NewsProp.topHat, NewsProp.nightcap}.contains(end.prop);
  final room = hat ? .66 : (end.prop == NewsProp.umbrella ? .58 : .9);
  switch (end.sitter) {
    case NewsSitter.word:
      if (end.prop == NewsProp.medal) {
        // Hanging under the word.
        paintNewsProp(c, end.prop, Offset(foot.dx, foot.dy - h * .56), h * .46, t);
        paintNewsStar(c, stay.word, foot.translate(0, -h * .42), h * .46, w * .96, t);
        return;
      }
      if (end.prop == NewsProp.glass) {
        final dome = Path()
          ..moveTo(foot.dx - h * .4, foot.dy - h * .1)
          ..lineTo(foot.dx - h * .4, foot.dy - h * .5)
          ..arcToPoint(Offset(foot.dx + h * .4, foot.dy - h * .5), radius: Radius.circular(h * .4))
          ..lineTo(foot.dx + h * .4, foot.dy - h * .1)
          ..close();
        c.drawPath(dome, Paint()..color = const Color(0x66D7F0FF));
        paintNewsStar(c, stay.word, foot.translate(0, -h * .13), h * .5, h * .7, t);
        c
          ..drawPath(dome, _line(math.max(1.6, h * .022)))
          ..drawPath(
              Path()
                ..moveTo(foot.dx - h * .3, foot.dy - h * .32)
                ..lineTo(foot.dx - h * .3, foot.dy - h * .52)
                ..quadraticBezierTo(foot.dx - h * .28, foot.dy - h * .68, foot.dx - h * .16, foot.dy - h * .74),
              _line(h * .035)..color = const Color(0xCCFFFFFF));
        _outlined(c, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(foot.dx - h * .46, foot.dy - h * .12, foot.dx + h * .46, foot.dy), Radius.circular(h * .04))),
            const Color(0xFFB9743F), math.max(1.6, h * .022));
        return;
      }
      final x = end.hen ? foot.dx + w * .17 : foot.dx;
      if (end.hen) paintNewsHen(c, Offset(foot.dx - w * .2, foot.dy), math.min(h * .84, w * .6), t);
      final top = paintNewsStar(c, stay.word, Offset(x, foot.dy + (end.hen ? h * .03 : 0)), h * (end.hen ? .42 : room), w * (end.hen ? .5 : .92), t);
      paintNewsProp(c, end.prop, top, h * .36, t);
    case NewsSitter.hen:
      final high = math.min(w * .82, h * (end.prop == NewsProp.umbrella ? .55 : hat ? .74 : .9));
      final top = paintNewsHen(c, foot, high, t);
      if (end.prop == NewsProp.umbrella) {
        paintNewsUmbrella(c, foot.translate(-high * .1, -high * .42), h * .72, WColors.coral, t);
      } else if (end.prop == NewsProp.medal) {
        paintNewsProp(c, end.prop, Offset(foot.dx + high * .12, foot.dy - high * .74), h * .36, t);
      } else {
        paintNewsProp(c, end.prop, top.translate(0, high * .06), h * .3, t);
      }
    case NewsSitter.moon:
      _moon(c, box.center, math.min(w, h) * .36, t);
    case NewsSitter.balloons:
      for (final (i, (x, y, color)) in const [(-.24, .34, WColors.sky), (.24, .3, WColors.sun), (0.0, .22, WColors.coral)].indexed) {
        final at = Offset(foot.dx + x * h + math.sin(t * 1.3 + i) * h * .02, box.top + y * h), r = h * .17;
        c.drawPath(
            Path()
              ..moveTo(at.dx, at.dy + r * 1.25)
              ..quadraticBezierTo(foot.dx + x * h * .7, foot.dy - h * .3, foot.dx, foot.dy - h * .05),
            _line(math.max(1.2, h * .012)));
        _outlined(c, Path()..addOval(Rect.fromCenter(center: at, width: r * 2, height: r * 2.4)), color, math.max(1.6, h * .022));
        c.drawOval(Rect.fromCenter(center: at.translate(-r * .35, -r * .5), width: r * .4, height: r * .6), Paint()..color = const Color(0x99FFFFFF));
      }
      _outlined(c, Path()..addOval(Rect.fromCenter(center: foot.translate(0, -h * .03), width: h * .2, height: h * .1)), const Color(0xFFB9743F),
          math.max(1.6, h * .02));
    case NewsSitter.song:
      final wet = end.prop == NewsProp.umbrella;
      if (wet) {
        paintNewsUmbrella(c, foot.translate(-h * .12, 0), h * .82, WColors.sky, t * 1.6);
        paintNewsUmbrella(c, foot.translate(h * .24, 0), h * .62, WColors.sun, t * 1.6 + 2);
      }
      for (final (i, (x, y, s)) in (wet ? const [(-.52, .2, .22), (.58, .24, .2)] : const [(-.26, .5, .42), (.22, .34, .5)]).indexed) {
        final at = Offset(foot.dx + x * h, box.top + y * h + math.sin(t * 2.2 + i * 2) * h * .04), k = s * h;
        c
          ..save()
          ..translate(at.dx, at.dy)
          ..rotate(.12 * math.sin(t * 2.2 + i));
        final note = _line(math.max(2, k * .11))..color = i == 0 ? WColors.coral : const Color(0xFF7A5FC9);
        c
          ..drawLine(Offset(k * .16, k * .4), Offset(k * .16, -k * .45), note)
          ..drawPath(
              Path()
                ..moveTo(k * .16, -k * .45)
                ..quadraticBezierTo(k * .5, -k * .3, k * .4, k * .02),
              note)
          ..drawOval(Rect.fromCenter(center: Offset(0, k * .42), width: k * .42, height: k * .3), Paint()..color = note.color)
          ..restore();
      }
    case NewsSitter.gnome || NewsSitter.chair:
      final pic = end.sitter == NewsSitter.gnome ? 'd_gnome' : 'd_bench', b = townThingBox(pic);
      if (b == null) return;
      paintTownThing(c, pic, foot, h * (end.sitter == NewsSitter.gnome ? .92 : .66) / -b.top);
  }
}

/// [stay] as a picture of its own.
class NewsStayPainter extends CustomPainter {
  NewsStayPainter(this.stay, [this.clock]) : super(repaint: clock);
  final NewsStay stay;
  final Animation<double>? clock;

  @override
  void paint(Canvas canvas, Size size) => paintNewsStay(canvas, stay, Offset.zero & size, (clock?.value ?? .03) * 60);

  @override
  bool shouldRepaint(NewsStayPainter oldDelegate) => oldDelegate.stay != stay || oldDelegate.clock != clock;
}

/// One picture of the show. [clock] turns once a minute.
class PlanetNewsPainter extends CustomPainter {
  PlanetNewsPainter(this.news, this.page, this.clock,
      {required this.low, this.family = const [], this.stays = const [], this.lastStay, this.still = false})
      : super(repaint: Listenable.merge([clock, PeopleArt.instance]));

  final PlanetNews news;
  final PlanetPage page;
  final Animation<double> clock;

  /// How far above the bottom everybody stands.
  final double low;

  /// The people whose planet it is: they join in.
  final List<Player> family;

  /// What the vote came to, on the desk of the last picture; and what is there
  /// from last week.
  final List<NewsStay> stays;
  final NewsStay? lastStay;
  final bool still;

  /// How much bigger than on a phone 411 wide and 891 high.
  static double scaleFor(Size size) => math.min(size.width / 411, size.height / 891).clamp(.5, 1.6);

  /// How far from the left whoever speaks stands, from 0 to 1.
  static double speakerX(PlanetShot shot) => switch (shot) {
        PlanetShot.live || PlanetShot.silly => .3,
        PlanetShot.visit => .22,
        PlanetShot.saw => .7,
        PlanetShot.weather => .2,
        _ => .42,
      };

  static const _u = 215.0;
  late Canvas _c;
  late double _w, _h, _g, _t;

  NewsStaff get _desk => news.staff[0];
  NewsStaff get _live => news.staff[1];
  NewsStaff get _saw => news.staff[2];
  NewsStory get _story => news.story;

  @override
  void paint(Canvas canvas, Size size) {
    final k = scaleFor(size);
    _c = canvas;
    _w = size.width / k;
    _h = size.height / k;
    _g = _h - low / k;
    _t = still ? 2.4 : clock.value * 60;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(k);
    switch (page.shot) {
      case PlanetShot.hello || PlanetShot.head || PlanetShot.vote || PlanetShot.bye:
        _studio();
      case PlanetShot.weather:
        _weather();
      case PlanetShot.visit:
        _overThere();
      case PlanetShot.live || PlanetShot.saw || PlanetShot.silly:
        _outside(size / k);
    }
    _strip();
    canvas.restore();
  }

  // ---- People ----

  void _person(NewsStaff s, double x, double y, double size, String pose, {double hop = 0, bool mirror = false}) {
    final w = TownWalker.standing(TownFolk(id: s.who.id, name: s.who.name, harbor: s.harbor, look: s.who.look), pose: pose, hop: hop)..mirror = mirror;
    paintTownPerson(_c, GlobeArt.loaded!.life, w, Offset(x, y), size, _t);
  }

  void _member(Player p, double x, double y, double size, PersonPose pose) {
    // As tall as the villagers beside them.
    final high = size * .9, box = PersonFigure.sizeFor(high), foot = PersonFigure.footFor(high);
    paintPosed(_c, p.person, pose, Offset(x, y) - foot, box, letter: p.initial, blink: _t % 4.3 < .13);
  }

  static String _step(double t, double from) => 'walk_s${((t * 15 + from) % 12).floor()}';

  /// Everybody who joins in, staff first.
  List<Object> get _crowd => [_live, _saw, ...family.take(3), if (news.staff.length > 3) news.staff[3], _desk].take(5).toList();

  void _anyone(Object who, double x, double y, double size, {required String pose, PersonPose family = PersonPose.still, double hop = 0, bool mirror = false}) =>
      who is NewsStaff ? _person(who, x, y, size, pose, hop: hop, mirror: mirror) : _member(who as Player, x, y, size, family);

  // ---- The desk ----

  void _wall() {
    final all = Rect.fromLTWH(0, 0, _w, _h);
    _c
      ..drawRect(
          all,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B5B8C), Color(0xFF4C8FBF)])
                .createShader(all))
      ..save()
      // Beams going slowly round behind it all.
      ..translate(_w / 2, _g - 190)
      ..rotate(_t * .05);
    final beam = Path()
      ..moveTo(0, 0)
      ..lineTo(1100, -135)
      ..lineTo(1100, 135)
      ..close();
    for (var i = 0; i < 12; i++) {
      _c
        ..rotate(math.pi / 6)
        ..drawPath(beam, Paint()..color = const Color(0x14FFFFFF));
    }
    _c.restore();
  }

  void _studio() {
    _wall();
    // The planet, on a round screen behind them.
    final mid = Offset(_w / 2, _g - 188), round = Path()..addOval(Rect.fromCircle(center: mid, radius: 144));
    _c
      ..drawCircle(mid, 150, Paint()..color = _ink)
      ..drawCircle(mid, 144, Paint()..color = const Color(0xFF8FD3F4))
      ..save()
      ..clipPath(round)
      ..drawCircle(mid.translate(0, 96), 150, Paint()..color = const Color(0xFF7BC653))
      ..drawCircle(mid.translate(-70 + 8 * math.sin(_t * .2), 150), 120, Paint()..color = const Color(0xFF93CF66))
      ..restore();
    final bye = page.shot == PlanetShot.bye;
    // Taking it very seriously: a small bow, then stock still.
    _person(_desk, _w * .42, _g - 22, 265, 'idle_f', hop: _t < 1.2 ? .03 * math.sin(_t * 8).abs() : 0);
    _bench();
    // What came of it. The hen has no comment.
    if (bye && stays.isNotEmpty) {
      final hen = stays.any((s) => s.ending.hen || s.ending.sitter == NewsSitter.hen);
      if (!hen) paintNewsHen(_c, Offset(_w * .14, _g - 78), 92, _t);
      if (stays.length == 1) {
        paintNewsStay(_c, stays.first, Rect.fromLTRB(_w * .56, _g - 218, _w * .99, _g - 76), _t);
      } else {
        paintNewsStay(_c, stays[1], Rect.fromLTRB(_w * .01, _g - 176, _w * .3, _g - 76), _t);
        paintNewsStay(_c, stays[0], Rect.fromLTRB(_w * .66, _g - 192, _w * .99, _g - 76), _t);
      }
    } else {
      paintNewsHen(_c, Offset(_w * .81, _g - 78), 108, _t, mirror: true);
    }
  }

  void _bench() {
    final front = RRect.fromRectAndRadius(Rect.fromLTWH(26, _g - 74, _w - 52, 132), const Radius.circular(14));
    _c
      ..drawOval(Rect.fromLTWH(10, _g + 40, _w - 20, 40), Paint()..color = const Color(0x33000000))
      ..drawRRect(
          front,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB9743F), Color(0xFF8D5229)])
                .createShader(front.outerRect))
      ..drawRRect(front, _line(3));
    final top = RRect.fromRectAndRadius(Rect.fromLTWH(12, _g - 88, _w - 24, 26), const Radius.circular(10));
    _c
      ..drawRRect(top, Paint()..color = const Color(0xFFD9975C))
      ..drawRRect(top, _line(3))
      // The papers (all blank) and a mug.
      ..save()
      ..translate(_w * .36, _g - 82)
      ..rotate(-.05);
    for (var i = 0; i < 3; i++) {
      final sheet = RRect.fromRectAndRadius(Rect.fromLTWH(-34.0 + i * 3, -6.0 - i * 3, 74, 12), const Radius.circular(3));
      _c
        ..drawRRect(sheet, Paint()..color = const Color(0xFFFFFDF5))
        ..drawRRect(sheet, _line(1.5));
    }
    _c.restore();
    if (page.shot != PlanetShot.bye) {
      final mug = RRect.fromRectAndRadius(Rect.fromLTWH(44, _g - 116, 28, 32), const Radius.circular(6));
      _c
        ..drawArc(Rect.fromLTWH(64, _g - 110, 18, 18), -1.4, 2.8, false, _line(5))
        ..drawRRect(mug, Paint()..color = WColors.coral)
        ..drawRRect(mug, _line(2.5));
    }
    // Its name, in tiles.
    final side = math.min(32.0, (_w - 86) / 11.2);
    var x = (_w - side * 11.2) / 2;
    for (final l in 'PLANET NEWS'.split('')) {
      if (l == ' ') {
        x += side * .55;
        continue;
      }
      _tile(_c, l, Rect.fromLTWH(x, _g - 32, side * .98, side * .98));
      x += side * 1.065;
    }
  }

  // ---- The weather ----

  void _weather() {
    _wall();
    final box = Rect.fromLTRB(140, _g - 320, _w - 20, _g - 44), board = RRect.fromRectAndRadius(box, const Radius.circular(18));
    _c
      ..drawRRect(board, Paint()..color = const Color(0xFFBFE6F7))
      ..save()
      ..clipRRect(board)
      ..drawOval(Rect.fromLTWH(box.left - 30, box.top + 110, box.width + 60, 300), Paint()..color = const Color(0xFF86C95A));
    // The Hush, with one hole in it where somebody cleared it.
    final gray = Paint()..color = const Color(0xFFC9CEDD);
    for (final (x, y, r, always) in const [
      (.10, .22, 34.0, true), (.24, .15, 40.0, true), (.41, .22, 34.0, true), (.12, .52, 32.0, true), (.27, .47, 38.0, true), //
      (.14, .81, 36.0, true), (.30, .78, 36.0, true), (.92, .20, 32.0, true), (.93, .85, 34.0, true), //
      (.55, .20, 40.0, false), (.72, .16, 38.0, false), (.47, .5, 40.0, false), (.65, .45, 46.0, false), (.84, .5, 40.0, false), (.5, .8, 40.0, false), (.72, .8, 42.0, false),
    ]) {
      if (!always && news.sunny) continue;
      _c.drawCircle(Offset(box.left + x * box.width + 4 * math.sin(_t + y * 90), box.top + y * box.height), r, gray);
    }
    _c.restore();
    _c.drawRRect(board, _line(5));
    if (news.sunny) _sun(Offset(box.left + box.width * .65, box.top + box.height * .46), 31);
    final wave = _t % 3 < 1.8;
    _person(news.staff[news.staff.length > 3 ? 3 : 2], 82, _g + 20, 225, wave ? 'wave_f${(_t * 4).floor() % 4}' : 'idle_f');
  }

  void _sun(Offset at, double r) {
    final ray = Paint()
      ..color = WColors.sun
      ..strokeWidth = r * .23
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5 + _t * .4, d = Offset(math.cos(a), math.sin(a));
      _c.drawLine(at + d * r * 1.35, at + d * r * (1.74 + .1 * math.sin(_t * 4)), ray);
    }
    _c
      ..drawCircle(at, r, Paint()..color = WColors.sun)
      ..drawArc(Rect.fromCircle(center: at, radius: r * .45), .4, 2.3, false, _line(r * .1))
      ..drawCircle(at.translate(-r * .29, -r * .19), r * .1, Paint()..color = _ink)
      ..drawCircle(at.translate(r * .29, -r * .19), r * .1, Paint()..color = _ink);
  }

  // ---- Out there ----

  // The planet itself is behind this one (planet_news_show.dart): whoever tells
  // it stands in front.
  void _overThere() {
    final wave = _t < 1.8;
    _person(page.by, _w * .22, _g + 96, 230, wave ? 'wave_f${(_t * 5).floor() % 4}' : 'idle_f', hop: _t < 1 ? .05 * math.sin(_t * 9).abs() : 0);
    _liveTag();
  }

  void _liveTag() {
    final text = _text('LIVE', 16, Colors.white), box = Rect.fromLTWH(_w - text.width - 50, _g + 34, text.width + 34, 28);
    _c
      ..drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = const Color(0xFFC8372D))
      ..drawCircle(box.centerLeft.translate(14, 0), 5, Paint()..color = Colors.white.withOpacity(still || _t % 1.2 < .7 ? 1 : .35));
    text.paint(_c, Offset(box.left + 25, box.center.dy - text.height / 2));
  }

  void _outside(Size size) {
    final band = _story.id == 'building' ? magicWordFor(news.word)?.band ?? Band.meadow : Band.meadow;
    final running = page.shot == PlanetShot.silly && (_story.stunt == NewsStunt.chase || _story.stunt == NewsStunt.race);
    NewsPainter(NewsCast(band: band, actors: const [], speakerX: .5), AlwaysStoppedAnimation(_t / 60), low: _h - _g, still: still || running, bare: running).paint(_c, size);
    if (running) {
      // The trees go by.
      for (final (i, (pic, from, high)) in const [('cherry', .0, 150.0), ('leafy1', .42, 112.0), ('leafy2', .8, 170.0), ('cherry', 1.2, 118.0)].indexed) {
        final far = high < 130, long = _w * 1.7, box = townThingBox(pic);
        if (box == null) continue;
        final x = (from * _w - (still ? 0 : _t) * (far ? 120 : 190)) % long - _w * .3;
        paintTownThing(_c, pic, Offset(x, _g - (far ? 62 : 34) - i % 2 * 6), high * 1.5 / -box.top);
      }
    }
    if (_story.night) {
      _c.drawRect(Offset.zero & size, Paint()..color = const Color(0xB31D2B57));
      final r = math.Random(5);
      for (var i = 0; i < 34; i++) {
        _c.drawCircle(Offset(r.nextDouble() * _w, r.nextDouble() * (_g - 230)), 1 + r.nextDouble() * 1.4,
            Paint()..color = Colors.white.withOpacity(.55 + .35 * math.sin(_t * 2 + i)));
      }
      _moon(_c, Offset(_w * .8, _g - 262), 36, _t, shh: page.shot == PlanetShot.silly);
    }
    if (_story.umbrella) _sun(Offset(_w * .62, _g - 268), 30);
    switch (page.shot) {
      case PlanetShot.live:
        _liveShot();
      case PlanetShot.saw:
        _sawShot();
      default:
        _stunt();
    }
    _liveTag();
  }

  double _jump([double from = 0, double most = .06]) => _t > from && _t < from + 1.2 ? most * math.sin((_t - from) * 9).abs() : 0;

  void _liveShot() {
    final building = _story.id == 'building';
    if (_story.gone) {
      // Only the place where it was.
      if (_story.id == 'lost') {
        final spot = Rect.fromCenter(center: Offset(_w * .7, _g + 2), width: 118, height: 34);
        final dash = _line(4)..color = Colors.white;
        for (var i = 0; i < 12; i++) {
          _c.drawArc(spot, i * math.pi / 6 + _t * .15, .3, false, dash);
        }
        for (final (i, x) in const [.62, .7, .78].indexed) {
          _text('?', 34, Colors.white).paint(_c, Offset(_w * x - 8, _g - 96 + 8 * math.sin(_t * 3 + i)));
        }
      }
    } else if (_story.night) {
      // What they heard, going by up there.
      final all = news.word.length * 30.0, from = _w * .66 - all / 2;
      for (final (i, l) in news.word.split('').indexed) {
        final seen = _t % 3.6 - .3 - i * .16;
        if (!still && (seen < 0 || seen > 2.4)) continue;
        final side = 28.0 * (still ? 1 : Curves.easeOutBack.transform((seen / .3).clamp(0.0, 1.0)));
        _tile(_c, l, Rect.fromCenter(center: Offset(from + i * 30 + 15, _g - 150 + 9 * math.sin(_t * 4 - i)), width: side, height: side));
      }
    } else {
      // Whoever did it is there too, very proud. (Unless the word is so long
      // that it needs the room.)
      final star = news.star, long = news.word.length > 5 && newsPictureOf(news.word) == null;
      final proud = star == null || (long && !_story.umbrella) ? null : family.where((p) => p.id == star.id).firstOrNull;
      if (building) {
        paintNewsStar(_c, news.word, Offset(_w * .64, _g - 26), 300, _w * .8, _t);
        if (proud != null) _member(proud, _w * .87, _g + 14, 140, poseOf(PersonMove.tada, _t % 3));
      } else {
        // (There is no snow. That is the news.)
        if (!_story.umbrella) {
          paintNewsStar(_c, news.word, Offset(_w * (proud == null ? .7 : .58), _g + 6), 100, _w * (proud == null ? .54 : .34), _t);
        }
        if (proud != null) _member(proud, _w * (_story.umbrella ? .74 : .85), _g + 4, 172, poseOf(PersonMove.cheer, _t % 3.2));
      }
    }
    final pose = _story.night ? 'ear_f${1 + (_t * 2).floor() % 3}' : (_t % 4 < 1.6 ? 'wave_f${(_t * 5).floor() % 4}' : 'idle_f');
    _person(_live, _w * (building ? .2 : .27), _g, _u, pose, hop: _jump());
    if (_story.umbrella) paintNewsUmbrella(_c, Offset(_w * .27 + 34, _g - 74), 176, WColors.coral, _t);
  }

  void _sawShot() {
    _person(_live, _w * .27, _g, _u, 'ear_f${1 + (_t * 2).floor() % 3}');
    _person(_saw, _w * .7, _g, _u, _t < 1.6 ? 'cheer_f${1 + (_t * 5).floor() % 3}' : 'idle_f', hop: _jump());
    if (_story.id == 'food') {
      for (final (x, y, r) in const [(.50, 4.0, 4.0), (.53, 10.0, 3.0), (.47, 12.0, 3.5), (.55, 2.0, 2.5)]) {
        _c.drawCircle(Offset(_w * x, _g + y), r, Paint()..color = const Color(0xFFB9743F));
      }
    }
    if (_story.night) paintNewsProp(_c, NewsProp.nightcap, Offset(_w * .7, _g - _u * .82), 74, _t);
    if (_story.umbrella) paintNewsUmbrella(_c, Offset(_w * .27 + 34, _g - 74), 176, WColors.coral, _t);
  }

  void _stunt() {
    final crowd = _crowd, n = crowd.length;
    const small = 165.0;
    switch (_story.stunt) {
      case NewsStunt.chase || NewsStunt.race:
        // The camera runs along (see _outside).
        final race = _story.stunt == NewsStunt.race, run = crowd.take(race ? 3 : 4).toList();
        void hen(double at) => paintNewsHen(_c, Offset(at + 10 * math.sin(_t * 1.7), _g + 14 - 14 * math.sin(_t * 12).abs()), race ? 100 : 84, _t, busy: true);
        final star = race ? _w * .6 : _w * .83 + 12 * math.sin(_t * 1.3);
        for (var i = run.length - 1; i >= 0; i--) {
          final at = star - _w * (race ? .3 : .2) - i * _w * .15 + 6 * math.sin(_t * 1.6 + i * 2);
          _anyone(run[i], at, _g + (i.isEven ? 0 : 16), small,
              pose: _step(_t, i * 3),
              family: PersonPose(hop: .16 * math.sin(_t * 12 + i).abs(), lean: .1, left: _runArm(_t, i, 0), right: _runArm(_t, i, 1)),
              hop: .05 * math.sin(_t * 14 + i).abs());
        }
        paintNewsStar(_c, news.word, Offset(star, _g + 8), 104, _w * (race ? .4 : .32), _t, legs: true);
        hen(race ? _w * .9 : _w * .07);
      case NewsStunt.line:
        paintNewsStar(_c, news.word, Offset(_w * .17, _g + 6), 112, _w * .3, _t);
        for (var i = n - 1; i >= 0; i--) {
          final first = i == 0;
          _anyone(crowd[i], _w * .4 + i * (_w * .5 / n), _g + (i.isEven ? 4 : -8), small,
              pose: first ? 'wave_f${(_t * 5).floor() % 4}' : 'idle_f',
              mirror: true,
              family: first ? poseOf(PersonMove.wave, _t % 3) : PersonPose(hop: .05 * math.max(0, math.sin(_t * 5 + i))),
              hop: first ? 0 : .03 * math.max(0, math.sin(_t * 5 + i)));
        }
        paintNewsHen(_c, Offset(_w * .95, _g + 22), 78, _t, mirror: true);
      case NewsStunt.search:
        // Behind them all.
        paintNewsStar(_c, news.word, Offset(_w * .84, _g - 4 - 8 * math.sin(_t * 5).abs()), 108, _w * .28, _t);
        for (final (i, who) in crowd.take(4).indexed) {
          final look = (_t * 1.2 + i).floor() % 3;
          _anyone(who, _w * .13 + i * _w * .16, _g + (i.isEven ? 6 : -8), small,
              pose: look == 0 ? 'bend_q${2 + i % 2}' : 'ear_f${1 + look}', mirror: true, family: poseOf(PersonMove.think, .8 + (_t + i) % 2));
        }
      case NewsStunt.stare:
        paintNewsStar(_c, news.word, Offset(_w * .5, _g - 44), 290, _w * .74, 0);
        for (final (i, who) in crowd.take(5).indexed) {
          final left = i.isEven, at = left ? _w * (.12 + .1 * (i ~/ 2)) : _w * (.88 - .1 * (i ~/ 2));
          _anyone(who, at, _g + 6 + (i ~/ 2) * 16, 132, pose: 'idle_f', mirror: !left, family: PersonPose(lean: left ? .04 : -.04));
        }
        paintNewsHen(_c, Offset(_w * .5, _g + 34), 78, _t);
      case NewsStunt.tiptoe:
        for (final (i, who) in crowd.take(4).indexed) {
          final slow = _t * .32 + i * .1, at = _w * .8 - i * _w * .2 + 10 * math.sin(slow * 4);
          _anyone(who, at, _g + (i.isEven ? 0 : 10), small,
              pose: 'walk_s${((_t * 4 + i * 3) % 12).floor()}', family: PersonPose(lean: .09, hop: .04 * math.sin(_t * 4 + i).abs()));
        }
        paintNewsHen(_c, Offset(_w * .08, _g + 26), 84, _t);
      case NewsStunt.umbrellas:
        const colors = [WColors.coral, WColors.sun, WColors.lilac, WColors.leaf, WColors.sky];
        for (final (i, who) in crowd.take(4).indexed) {
          final at = _w * .14 + i * _w * .24, y = _g + (i.isEven ? 0 : 14);
          _anyone(who, at, y, small, pose: 'idle_f', hop: .04 * math.max(0, math.sin(_t * 4 + i)), family: PersonPose(lean: .04 * math.sin(_t * 2 + i)));
          paintNewsUmbrella(_c, Offset(at + 26, y - 58), 118, colors[i], _t + i);
        }
        paintNewsHen(_c, Offset(_w * .5, _g + 34), 72, _t);
      case NewsStunt.party:
        for (final (i, who) in crowd.take(4).indexed) {
          _anyone(who, _w * .13 + i * _w * .245, _g + (i.isEven ? 0 : 14), small,
              pose: 'dance_f${((_t * 7 + i * 2) % 8).floor()}', family: poseOf(PersonMove.dance, (_t + i) % 4.4), hop: .04 * math.sin(_t * 7 + i).abs());
        }
        paintNewsHen(_c, Offset(_w * .5, _g + 36 - 10 * math.sin(_t * 7).abs()), 76, _t, busy: true);
        _confetti();
    }
  }

  static ArmPose _runArm(double t, int i, int side) {
    final a = math.sin(t * 12 + i + side * math.pi) * .3;
    return ArmPose(const Offset(.62, .98), Offset(.74, 1.18 + a * .5), open: false, lift: .5);
  }

  void _confetti() {
    final r = math.Random(3);
    const colors = [WColors.coral, WColors.sun, WColors.sky, WColors.lilac, WColors.leaf];
    for (var i = 0; i < 46; i++) {
      final speed = 60 + r.nextDouble() * 70, x = r.nextDouble() * _w, y = (r.nextDouble() * 700 + _t * speed) % (_g + 40);
      _c
        ..save()
        ..translate(x + 12 * math.sin(_t * 2 + i), y)
        ..rotate(_t * 3 + i)
        ..drawRect(const Rect.fromLTWH(-5, -3, 10, 6), Paint()..color = colors[i % colors.length])
        ..restore();
    }
  }

  // ---- The strip ----

  static final _texts = <(String, double, Color), TextPainter>{};
  static TextPainter _text(String text, double size, Color color) {
    if (_texts.length > 40) _texts.clear();
    return _texts[(text, size, color)] ??=
        TextPainter(text: TextSpan(text: text, style: WText.button.copyWith(fontSize: size, color: color)), textDirection: TextDirection.ltr)..layout();
  }

  // Its words come in from the right and stop where they can be read.
  void _strip() {
    final y = _g + 74;
    _c
      ..drawRect(Rect.fromLTWH(0, y, _w, 44), Paint()..color = _ink)
      ..drawRect(Rect.fromLTWH(0, y + 3, _w, 38), Paint()..color = const Color(0xFFFFF4DE));
    final words = _text(page.strip, 19, _ink), room = _w - 84 - 26;
    final small = math.min(1.0, room / words.width), at = still ? 84 + 13.0 : math.max(97.0, _w * .8 - _t * 260);
    _c
      ..save()
      ..translate(at, y + 22 - words.height * small / 2)
      ..scale(small);
    words.paint(_c, Offset.zero);
    _c
      ..restore()
      ..drawRect(Rect.fromLTWH(0, y, 84, 44), Paint()..color = const Color(0xFFC8372D));
    final name = _text('NEWS', 21, Colors.white);
    name.paint(_c, Offset(42 - name.width / 2, y + 22 - name.height / 2));
  }

  @override
  bool shouldRepaint(PlanetNewsPainter oldDelegate) =>
      oldDelegate.page != page || oldDelegate.news != news || oldDelegate.low != low || oldDelegate.stays != stays || oldDelegate.still != still;
}
