import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/screens/news_painter.dart';
import 'package:namer_app/screens/say_bubble.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/village_book.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// A mock-up, not part of the game: "Big News", a funny news show the villagers
// put on once a week (spec-46, waiting for Ryan's yes). Pictures to
// build/shots/bn-*.png, and the frames of a clip to build/shots/bnf-*.png:
//   flutter test tool/big_news_mock_test.dart

enum Shot { desk, live, witness, weather, chase, vote, mayor }

class Page {
  const Page(this.shot, this.by, this.text, {this.word, this.strip = '', this.seconds = 3.4});
  final Shot shot;
  final Villager by;
  final String text, strip;
  final String? word;
  final double seconds;
}

Villager who(String id, String name, bool girl) => Villager(id: id, name: name, cell: 1, hearts: 3, girl: girl);
final otto = who('v1', 'Otto', false), nova = who('v2', 'Nova', true), tilly = who('v4', 'Tilly', true);
final finn = who('v5', 'Finn', false), max = who('v7', 'Max', false);

final pages = [
  Page(Shot.desk, otto, 'Good evening. This is Big News. I combed my hair.', strip: 'THIS WEEK IN YOUR VILLAGE'),
  Page(Shot.desk, otto, 'Somebody spelled EGG. Stay calm, everyone.', word: 'EGG', strip: 'EGG SPELLED. HEN SHOCKED.'),
  Page(Shot.live, nova, 'I am here with the egg, Otto. It is still an egg.', strip: 'NOVA IS WITH THE EGG'),
  Page(Shot.witness, tilly, 'I saw everything. Then I got hungry.', strip: 'TILLY SAW EVERYTHING'),
  Page(Shot.chase, nova, 'The egg is getting away!', strip: 'EVERYONE IS RUNNING', seconds: 4.2),
  Page(Shot.weather, finn, 'Now the weather. Grey. Grey. And one sunny bit. You did that!', strip: 'YOU CLEARED 42 SQUARES OF HUSH'),
  Page(Shot.vote, otto, 'You decide! What do we do with the egg?', strip: 'YOU DECIDE', seconds: 3),
  Page(Shot.mayor, otto, 'The egg is mayor now. Good night.', strip: 'MAYOR EGG: NO COMMENT'),
];

const _w = 411.0, _h = 891.0;

class _Set extends CustomPainter {
  _Set(this.page, this.t);
  final Page page;
  final double t;
  static const g = 640.0, u = 215.0;

  void person(Canvas c, Villager v, double x, double y, double size, String pose, {double hop = 0, bool mirror = false, String? held}) {
    final w = TownWalker.standing(TownFolk(id: v.id, name: v.name), pose: pose, hop: hop)
      ..mirror = mirror
      ..held = held;
    paintTownPerson(c, GlobeArt.loaded!.life, w, Offset(x, y), size, t);
  }

  @override
  void paint(Canvas c, Size size) {
    switch (page.shot) {
      case Shot.desk || Shot.vote || Shot.mayor:
        _studio(c);
      case Shot.weather:
        _weather(c);
      default:
        _outside(c, size);
    }
    _strip(c);
  }

  void _wall(Canvas c) {
    c.drawRect(
        const Rect.fromLTWH(0, 0, _w, _h),
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B5B8C), Color(0xFF4C8FBF)])
              .createShader(const Rect.fromLTWH(0, 0, _w, _h)));
    // Beams going slowly round behind the desk.
    c
      ..save()
      ..translate(_w / 2, 450)
      ..rotate(t * .05);
    for (var i = 0; i < 12; i++) {
      c
        ..rotate(math.pi / 6)
        ..drawPath(
            Path()
              ..moveTo(0, 0)
              ..lineTo(900, -110)
              ..lineTo(900, 110)
              ..close(),
            Paint()..color = const Color(0x14FFFFFF));
    }
    c.restore();
  }

  void _studio(Canvas c) {
    _wall(c);
    // The planet, on a round screen behind them.
    const mid = Offset(_w / 2, 452);
    c
      ..drawCircle(mid, 150, Paint()..color = WColors.ink)
      ..drawCircle(mid, 144, Paint()..color = const Color(0xFF8FD3F4));
    c
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: mid, radius: 144)))
      ..drawCircle(mid.translate(0, 96), 150, Paint()..color = const Color(0xFF7BC653))
      ..drawCircle(mid.translate(-70, 150), 120, Paint()..color = const Color(0xFF93CF66))
      ..restore();
    final glad = page.shot == Shot.mayor;
    // Taking it very seriously: a small bow, then stock still.
    final nod = t < 1.2 ? .03 * math.sin(t * 8).abs() : 0.0;
    person(c, otto, _w * .42, g - 22, 265, 'idle_f', hop: nod);
    _desk(c);
    // His colleague, who has no comment.
    final beat = (t * 1.3) % 1;
    if (glad) {
      paintTownThing(c, 'egg', const Offset(_w * .74, g - 92), 330);
      _crown(c, const Offset(_w * .74, g - 78 - 64));
      paintTownThing(c, beat < .5 ? 'hen0' : 'hen1', const Offset(_w * .14, g - 78), 200);
    } else {
      paintTownThing(c, beat < .72 ? 'hen0' : 'hen1', const Offset(_w * .8, g - 78), 230, mirror: true);
    }
  }

  void _crown(Canvas c, Offset at) {
    final p = Path()
      ..moveTo(at.dx - 24, at.dy + 16)
      ..lineTo(at.dx - 28, at.dy - 12)
      ..lineTo(at.dx - 12, at.dy)
      ..lineTo(at.dx, at.dy - 20)
      ..lineTo(at.dx + 12, at.dy)
      ..lineTo(at.dx + 28, at.dy - 12)
      ..lineTo(at.dx + 24, at.dy + 16)
      ..close();
    c
      ..drawPath(p, Paint()..color = WColors.sun)
      ..drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 3
            ..color = WColors.ink);
  }

  void _desk(Canvas c) {
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = WColors.ink;
    final front = RRect.fromRectAndRadius(const Rect.fromLTWH(26, g - 74, _w - 52, 132), const Radius.circular(14));
    c
      ..drawOval(const Rect.fromLTWH(10, g + 40, _w - 20, 40), Paint()..color = const Color(0x33000000))
      ..drawRRect(
          front,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB9743F), Color(0xFF8D5229)])
                .createShader(front.outerRect))
      ..drawRRect(front, ink);
    final top = RRect.fromRectAndRadius(const Rect.fromLTWH(12, g - 88, _w - 24, 26), const Radius.circular(10));
    c
      ..drawRRect(top, Paint()..color = const Color(0xFFD9975C))
      ..drawRRect(top, ink);
    // His papers (all blank) and a mug.
    c
      ..save()
      ..translate(_w * .36, g - 82)
      ..rotate(-.05);
    for (var i = 0; i < 3; i++) {
      final sheet = RRect.fromRectAndRadius(Rect.fromLTWH(-34.0 + i * 3, -6.0 - i * 3, 74, 12), const Radius.circular(3));
      c
        ..drawRRect(sheet, Paint()..color = const Color(0xFFFFFDF5))
        ..drawRRect(sheet, ink..strokeWidth = 1.5);
    }
    c.restore();
    ink.strokeWidth = 2.5;
    final mug = RRect.fromRectAndRadius(const Rect.fromLTWH(44, g - 116, 28, 32), const Radius.circular(6));
    c
      ..drawArc(const Rect.fromLTWH(64, g - 110, 18, 18), -1.4, 2.8, false, ink..strokeWidth = 5)
      ..drawRRect(mug, Paint()..color = WColors.coral)
      ..drawRRect(mug, ink..strokeWidth = 2.5);
  }

  void _weather(Canvas c) {
    _wall(c);
    final board = RRect.fromRectAndRadius(const Rect.fromLTWH(140, 330, 250, 270), const Radius.circular(18));
    c
      ..drawRRect(board, Paint()..color = const Color(0xFFBFE6F7))
      ..save()
      ..clipRRect(board)
      ..drawOval(const Rect.fromLTWH(110, 440, 310, 300), Paint()..color = const Color(0xFF86C95A));
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = WColors.ink;
    // The Hush, with one hole in it.
    final grey = Paint()..color = const Color(0xFFC9CEDD);
    for (final (x, y, r) in const [(165.0, 390.0, 34.0), (200.0, 372.0, 40.0), (242.0, 392.0, 34.0), (170.0, 470.0, 32.0), (208.0, 458.0, 38.0), (175.0, 550.0, 36.0), (214.0, 542.0, 36.0), (370.0, 384.0, 32.0), (372.0, 560.0, 34.0)]) {
      c.drawCircle(Offset(x + 4 * math.sin(t + y), y), r, grey);
    }
    c.restore();
    c.drawRRect(
        board,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = WColors.ink);
    const sun = Offset(300, 455);
    final ray = Paint()
      ..color = WColors.sun
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5 + t * .4, d = Offset(math.cos(a), math.sin(a));
      c.drawLine(sun + d * 42, sun + d * (54 + 3 * math.sin(t * 4)), ray);
    }
    c
      ..drawCircle(sun, 31, Paint()..color = WColors.sun)
      ..drawArc(Rect.fromCircle(center: sun, radius: 14), .4, 2.3, false, ink)
      ..drawCircle(sun.translate(-9, -6), 3, Paint()..color = WColors.ink)
      ..drawCircle(sun.translate(9, -6), 3, Paint()..color = WColors.ink);
    person(c, finn, 82, g + 20, 225, t % 3 < 1.8 ? 'wave_f${(t * 4).floor() % 4}' : 'idle_f');
  }

  void _outside(Canvas c, Size size) {
    NewsPainter(const NewsCast(band: Band.meadow, actors: [], speakerX: .5), AlwaysStoppedAnimation(t / 60), low: _h - g).paint(c, size);
    switch (page.shot) {
      case Shot.live:
        paintTownThing(c, 'egg', const Offset(_w * .7, g + 4), 430);
        person(c, nova, _w * .3, g, u, t % 4 < 1.6 ? 'wave_f${(t * 5).floor() % 4}' : 'idle_f', hop: t < 1.2 ? .06 * math.sin(t * 9).abs() : 0);
      case Shot.witness:
        person(c, nova, _w * .27, g, u, 'ear_f${1 + (t * 2).floor() % 3}');
        person(c, tilly, _w * .7, g, u, t < 1.6 ? 'cheer_f${1 + (t * 5).floor() % 3}' : 'idle_f', hop: t < 1.6 ? .06 * math.sin(t * 9).abs() : 0);
        // (Crumbs.)
        for (final (x, y, r) in const [(.5, 4.0, 4.0), (.53, 10.0, 3.0), (.47, 12.0, 3.5), (.55, 2.0, 2.5)]) {
          c.drawCircle(Offset(_w * x, g + y), r, Paint()..color = const Color(0xFFB9743F));
        }
      case Shot.chase:
        final x = t * 150 - 40;
        String step(double from) => 'walk_s${((t * 15 + from) % 12).floor()}';
        for (final (i, v) in [max, tilly, finn, otto].indexed) {
          final at = x - i * 92, y = g + (i.isEven ? 0 : 16);
          person(c, v, at, y, 170, step(i * 3), held: i == 0 ? 'egg' : null, hop: .05 * math.sin(t * 14 + i).abs());
        }
        paintTownThing(c, (t * 6).floor().isEven ? 'hen0' : 'hen1', Offset(x - 4 * 92 + 8, g + 10 - 14 * math.sin(t * 12).abs()), 260, mirror: false);
      default:
    }
  }

  // The strip under the picture, with its words going by.
  void _strip(Canvas c) {
    const y = g + 74;
    c
      ..drawRect(const Rect.fromLTWH(0, y, _w, 44), Paint()..color = WColors.ink)
      ..drawRect(const Rect.fromLTWH(0, y + 3, _w, 38), Paint()..color = const Color(0xFFFFF4DE));
    final words = TextPainter(
        text: TextSpan(text: page.strip, style: WText.button.copyWith(fontSize: 19, color: WColors.ink)), textDirection: TextDirection.ltr)
      ..layout();
    words.paint(c, Offset(math.max(110, 330 - t * 190), y + 22 - words.height / 2));
    const tag = Rect.fromLTWH(0, y, 98, 44);
    c.drawRect(tag, Paint()..color = const Color(0xFFC8372D));
    final name = TextPainter(text: TextSpan(text: 'BIG NEWS', style: WText.button.copyWith(fontSize: 17, color: Colors.white)), textDirection: TextDirection.ltr)
      ..layout();
    name.paint(c, Offset(49 - name.width / 2, y + 22 - name.height / 2));
  }

  @override
  bool shouldRepaint(_Set old) => true;
}

Widget screen(int at, double t) {
  final page = pages[at], live = const {Shot.live, Shot.witness, Shot.chase}.contains(page.shot);
  Widget tiles(String word, double side) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, l) in word.split('').indexed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Transform.translate(
              offset: Offset(0, -80 * (1 - Curves.bounceOut.transform(((t - .4 - i * .1) / .5).clamp(0.0, 1.0)))),
              child: Opacity(
                  opacity: ((t - .4 - i * .1) * 8).clamp(0.0, 1.0), child: SizedBox(width: side, height: side, child: LetterTile(letter: l, isBoard: true))),
            ),
          ),
      ]);
  Widget pick(String label, String pic) => Expanded(
        child: Container(
          height: 118,
          decoration: BoxDecoration(
              color: WColors.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: WColors.ink, width: 3), boxShadow: wLip(5)),
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Column(children: [
            Expanded(child: CustomPaint(size: Size.infinite, painter: NewsThingPainter(pic))),
            FittedBox(child: Text(label, style: WText.heading.copyWith(fontSize: 20))),
          ]),
        ),
      );
  final speakX = switch (page.shot) { Shot.live || Shot.chase => .3, Shot.witness => .7, Shot.weather => .2, _ => .42 };
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildWordlerTheme(),
    home: Material(
      child: Stack(fit: StackFit.expand, children: [
        CustomPaint(painter: _Set(page, t)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 34, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              for (var i = 0; i < pages.length; i++)
                Expanded(
                  child: Container(
                    height: 10,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                        color: i <= at ? WColors.sun : Colors.white.withOpacity(.8),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: WColors.ink, width: 1.5)),
                  ),
                ),
              Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.close_rounded, size: 28, color: WColors.ink)),
            ]),
            const SizedBox(height: 12),
            Transform.scale(
              scale: .6 + .4 * Curves.easeOutBack.transform((t / .4).clamp(0.0, 1.0)),
              alignment: Alignment(speakX * 2 - 1, 1),
              child: SayBubble(by: page.by, text: page.text, tail: speakX, onSpeak: () {}),
            ),
            if (page.word != null) ...[const SizedBox(height: 4), Center(child: tiles(page.word!, 50))],
          ]),
        ),
        // The name of the show on the front of the desk.
        if (const {Shot.desk, Shot.vote, Shot.mayor}.contains(page.shot))
          Positioned(
            left: 0,
            right: 0,
            top: _Set.g - 42,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (i, word) in ['BIG', 'NEWS'].indexed) ...[
                if (i > 0) const SizedBox(width: 22),
                for (final l in word.split('')) Padding(padding: const EdgeInsets.all(1.5), child: SizedBox(width: 38, height: 38, child: LetterTile(letter: l, isBoard: true))),
              ],
            ]),
          ),
        if (live)
          Positioned(
            left: 16,
            top: _Set.g + 40,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFFC8372D), borderRadius: BorderRadius.circular(8)),
              child: Text('● LIVE', style: WText.button.copyWith(fontSize: 16, color: Colors.white)),
            ),
          ),
        if (page.shot == Shot.vote)
          Positioned(
              left: 16, right: 16, bottom: 14, child: Row(children: [pick('Make it mayor', 'egg'), const SizedBox(width: 14), pick('Give it to the hen', 'hen0')]))
        else
          Positioned(
            left: 0,
            right: 0,
            bottom: 46,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
                decoration: BoxDecoration(color: WColors.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: WColors.ink, width: 2)),
                child: Text(at == pages.length - 1 ? 'Good night, Otto!' : 'Tap to go on', style: WText.button.copyWith(color: WColors.ink)),
              ),
            ),
          ),
      ]),
    ),
  );
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    PeopleArt.enabled = true;
  });
  testWidgets('big news', (tester) async {
    tester.view.physicalSize = const Size(_w, _h) * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final key = GlobalKey();
    Future<void> shoot(int at, double t, String name, double ratio) async {
      await tester.pumpWidget(RepaintBoundary(key: key, child: screen(at, t)));
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    for (var i = 0; i < pages.length; i++) {
      await shoot(i, pages[i].shot == Shot.chase ? 2.6 : 2.3, 'bn-$i', 1.5);
    }
    if (!const bool.fromEnvironment('CLIP')) return;
    var n = 0;
    for (var i = 0; i < pages.length; i++) {
      for (var t = 0.0; t < pages[i].seconds; t += 1 / 12) {
        await shoot(i, t, 'bnf-${'${n++}'.padLeft(4, '0')}', .8);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 9)));
}
