import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet_data.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/players/player_summary.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/screens/planet_news_painter.dart';
import 'package:namer_app/screens/planet_news_show.dart';
import 'package:namer_app/ui/chunky_button.dart';
import 'package:namer_app/ui/tokens.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;
import 'planet_news_shots_test.dart' show ana, max, me, village;

// Mock-ups, not part of the game: three things a family could do together
// (Ryan, 2026-12-31: "1 or 2 more things that will increase family
// interaction"). To build/shots/fi-*.png:
//   flutter test tool/family_ideas_mock_test.dart

const gran = Player(id: 'gran', name: 'Grandma', colorIndex: 5);

class _P extends CustomPainter {
  _P(this.draw);
  final void Function(Canvas c, Size s) draw;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_P old) => true;
}

Widget pic(void Function(Canvas c, Size s) draw, {double? w, double? h}) => SizedBox(width: w, height: h, child: CustomPaint(size: Size.infinite, painter: _P(draw)));

Widget sky() => const DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFBFE6F7), Color(0xFFEAF6E4)])), child: SizedBox.expand());

Widget card(Widget child, {EdgeInsets pad = const EdgeInsets.all(14), Color color = WColors.card}) => Container(
      padding: pad,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20), border: Border.all(color: WColors.ink, width: WSize.outline), boxShadow: wLip(WSize.lipSmall)),
      child: child,
    );

Widget says(Player p, String text) => card(Row(children: [
      PlayerAvatar(player: p, size: 58),
      const SizedBox(width: 12),
      Expanded(child: Text(text, style: WText.heading.copyWith(fontSize: 21, height: 1.2, color: WColors.ink))),
    ]));

Widget pill(String text, {Color color = WColors.white, double size = 18}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(30), border: Border.all(color: WColors.ink, width: WSize.outlineSmall)),
      child: Text(text, style: WText.button.copyWith(fontSize: size, color: WColors.ink)),
    );

Widget page({required Widget back, required Widget top, Widget? middle, Widget? bottom, List<Widget> over = const []}) => Material(
      child: Stack(fit: StackFit.expand, children: [
        back,
        ...over,
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 36, 16, 26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [top, Expanded(child: middle ?? const SizedBox()), if (bottom != null) bottom]),
        ),
      ]),
    );

void feather(Canvas c, Offset at, double turn) {
  c
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..drawOval(const Rect.fromLTWH(-5, -13, 10, 26), Paint()..color = Colors.white)
    ..drawLine(const Offset(0, -10), const Offset(0, 17), Paint()..color = const Color(0xFFCDB9A6)..strokeWidth = 1.6)
    ..restore();
}

void step(Canvas c, Offset at, double turn) {
  final p = Paint()
    ..color = const Color(0xFF7A4A1E)
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  c
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn);
  for (final a in const [-.6, 0.0, .6]) {
    c.drawLine(Offset.zero, Offset(math.sin(a) * 12, -math.cos(a) * 12), p);
  }
  c.restore();
}

// Somebody's drawing of a snail.
void snail(Canvas c, Size s, {double much = 1}) {
  final k = s.width / 300;
  c
    ..save()
    ..scale(k);
  Paint pen(Color color, [double w = 8]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final body = Path()
    ..moveTo(30, 196)
    ..cubicTo(90, 206, 180, 200, 236, 196)
    ..cubicTo(262, 190, 252, 140, 262, 112);
  final shell = Path()..moveTo(140, 128);
  for (var a = 0.0; a < 15.6 * much; a += .2) {
    final r = 5.2 * a;
    shell.lineTo(140 + r * math.cos(a) * 1.05, 124 + r * math.sin(a) * .92);
  }
  c
    ..drawPath(shell, pen(const Color(0xFFE8703F), 9))
    ..drawPath(body, pen(const Color(0xFF4C9A3F)));
  if (much == 1) {
    c
      ..drawLine(const Offset(262, 112), const Offset(248, 78), pen(const Color(0xFF4C9A3F), 6))
      ..drawLine(const Offset(264, 112), const Offset(284, 80), pen(const Color(0xFF4C9A3F), 6))
      ..drawCircle(const Offset(247, 72), 6, Paint()..color = WColors.ink)
      ..drawCircle(const Offset(286, 74), 6, Paint()..color = WColors.ink)
      ..drawArc(const Rect.fromLTWH(246, 118, 26, 20), .3, 2, false, pen(WColors.ink, 4));
  }
  c.restore();
}

void building(Canvas c, Size s, String name) {
  final b = townThingBox(name)!;
  final px = math.min(s.width * .92 / b.width, s.height * .95 / b.height);
  paintTownBuilding(c, name, Offset(s.width / 2 - b.center.dx * px, s.height - b.bottom * px), px, 2);
}

Widget paper(Widget child) => Container(
      margin: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: WColors.ink, width: WSize.outline), boxShadow: wLip(WSize.lipSmall)),
      child: child,
    );

Widget letters(String word, {double side = 48}) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      for (final l in word.split(''))
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: SizedBox(
            width: side,
            height: side,
            child: l == '_'
                ? DecoratedBox(decoration: BoxDecoration(color: const Color(0x22000000), borderRadius: BorderRadius.circular(10), border: Border.all(color: WColors.ink, width: 1.5)))
                : LetterTile(letter: l),
          ),
        ),
    ]);

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
    await GlobeArt.loadCloseUp();
    PeopleArt.enabled = true;
    await PeopleArt.instance.load([me.person, max.person, ana.person, gran.person]);
  });

  final planet = PlanetData.of(village(me, 0, ['WELL', 'BARN', 'EGG']), [village(max, 1, ['FARM', 'HOUSE', 'FOX'])]);
  Widget town(int slot, String word) {
    final v = planet.villages.firstWhere((v) => v.slot == slot);
    return PlanetFlight(planet: planet, visit: (slot: slot, word: word, cells: v.buildingRuns.firstWhere((r) => r.word == word).cells), folk: const {}, still: true);
  }

  Widget choice(String name, String label, {List<Player> who = const [], bool on = false}) => Expanded(
        child: card(
          color: on ? const Color(0xFFFFE9A8) : WColors.card,
          Column(children: [
            Expanded(child: pic((c, s) => building(c, s, name), w: double.infinity)),
            const SizedBox(height: 8),
            Text(label, style: WText.heading.copyWith(fontSize: 24, color: WColors.ink)),
            if (who.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final p in who) Padding(padding: const EdgeInsets.all(3), child: PlayerAvatar(player: p, size: 52))]),
            ],
          ]),
        ),
      );

  final screens = <String, Widget Function()>{
    // ---- Where is the hen? ----
    'hen-1': () => page(
          back: town(0, 'BARN'),
          top: says(max, 'I hid the hen in your village. Find her!'),
          over: [
            Positioned.fill(child: pic((c, s) {
              for (final (i, (x, y)) in const [(222.0, 640.0), (246.0, 612.0), (266.0, 580.0), (280.0, 546.0)].indexed) {
                step(c, Offset(x, y), .7 - i * .15);
              }
              feather(c, const Offset(292, 512), .8);
              feather(c, const Offset(318, 474), -.5);
              c.drawCircle(const Offset(196, 560), 24, Paint()..color = const Color(0x66FFFFFF));
              c.drawCircle(const Offset(196, 560), 24, Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 4);
            })),
            Positioned(left: 78, top: 594, child: pill('Warmer!', color: const Color(0xFFFFC36B), size: 21)),
          ],
          bottom: card(Row(children: [
            pic((c, s) => paintNewsHen(c, Offset(s.width / 2, s.height - 2), s.height, .2), w: 54, h: 50),
            const SizedBox(width: 12),
            Expanded(child: Text('Tap where you think she is.', style: WText.button.copyWith(fontSize: 19, color: WColors.ink))),
          ])),
        ),
    'hen-2': () => page(
          back: town(0, 'BARN'),
          top: says(me, 'Found her! She was behind the barn.'),
          over: [
            Positioned.fill(child: pic((c, s) {
              c.drawCircle(const Offset(282, 430), 92, Paint()..shader = ui.Gradient.radial(const Offset(282, 430), 92, const [Color(0xCCFFF3B0), Color(0x00FFF3B0)]));
              paintNewsHen(c, const Offset(282, 482), 78, 1.1, busy: true);
              for (final (x, y, a) in const [(210.0, 392.0, .7), (344.0, 380.0, -.6), (232.0, 344.0, -.2), (324.0, 334.0, .4), (366.0, 446.0, 1.1)]) {
                feather(c, Offset(x, y), a);
              }
            })),
          ],
          bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: pill('You: 4 looks. Max took 9.', size: 19)),
            const SizedBox(height: 12),
            ChunkyButton(label: 'My turn to hide her', onPressed: () {}, size: ChunkySize.big, expand: true),
          ]),
        ),
    'hen-3': () => page(
          back: town(1, 'HOUSE'),
          top: says(max, "This is Max's village. Where will you hide her?"),
          over: [
            Positioned.fill(child: pic((c, s) {
              for (final (x, y, on) in const [(92.0, 372.0, false), (308.0, 446.0, true), (108.0, 560.0, false), (322.0, 610.0, false)]) {
                c
                  ..drawCircle(Offset(x, y), 27, Paint()..color = on ? const Color(0xFFFFD45C) : const Color(0xAAFFFFFF))
                  ..drawCircle(Offset(x, y), 27, Paint()..color = WColors.ink..style = PaintingStyle.stroke..strokeWidth = 2.5);
                if (on) paintNewsHen(c, Offset(x, y + 22), 66, .2);
              }
            })),
          ],
          bottom: ChunkyButton(label: 'Hide her here', onPressed: () {}, size: ChunkySize.big, expand: true),
        ),
    // ---- Draw it ----
    'draw-1': () => page(
          back: sky(),
          top: card(Column(children: [
            Text('Draw this for Grandma', style: WText.button.copyWith(fontSize: 19, color: WColors.ink)),
            const SizedBox(height: 8),
            letters('SNAIL', side: 46),
          ])),
          middle: paper(Padding(padding: const EdgeInsets.fromLTRB(26, 60, 20, 10), child: pic((c, s) => snail(c, s)))),
          bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final (i, col) in const [Color(0xFF2E2A33), Color(0xFFE8703F), Color(0xFFF2C230), Color(0xFF4C9A3F), Color(0xFF3F86D8), Color(0xFFB565C9)].indexed)
                Container(
                    width: i == 1 ? 50 : 42,
                    height: i == 1 ? 50 : 42,
                    decoration: BoxDecoration(color: col, shape: BoxShape.circle, border: Border.all(color: i == 1 ? WColors.ink : Colors.white, width: 3.5))),
              const Icon(Icons.undo_rounded, size: 38, color: WColors.ink),
            ]),
            const SizedBox(height: 16),
            ChunkyButton(label: 'Send it', onPressed: () {}, size: ChunkySize.big, expand: true),
          ]),
        ),
    'draw-2': () => page(
          back: sky(),
          top: says(me, 'Guess what I drew!'),
          middle: paper(Padding(padding: const EdgeInsets.fromLTRB(26, 60, 20, 10), child: pic((c, s) => snail(c, s)))),
          bottom: Column(mainAxisSize: MainAxisSize.min, children: [
            letters('SNA__', side: 52),
            const SizedBox(height: 18),
            letters('LOIT', side: 58),
            const SizedBox(height: 10),
            letters('EBRP', side: 58),
          ]),
        ),
    'draw-3': () => page(
          back: sky(),
          top: says(gran, 'A snail! I knew it from the shell.'),
          middle: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 270,
                height: 236,
                padding: const EdgeInsets.fromLTRB(16, 26, 10, 6),
                decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFB9762E), width: 14), borderRadius: BorderRadius.circular(8), boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 14, offset: Offset(0, 8))]),
                child: pic((c, s) => snail(c, s)),
              ),
              const SizedBox(height: 16),
              pill('Snail, by Ryan', size: 20),
              const SizedBox(height: 10),
              Text('It hangs in both your villages now.', textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18, color: WColors.ink)),
            ]),
          ),
          bottom: ChunkyButton(label: "Now it's Grandma's turn", onPressed: () {}, size: ChunkySize.big, expand: true),
        ),
    // ---- This or that ----
    'pick-1': () => page(
          back: sky(),
          top: card(Text('Where would you rather live?', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 26, color: WColors.ink))),
          middle: Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Column(children: [choice('castle', 'A castle'), const SizedBox(height: 16), choice('igloo', 'An igloo')])),
          bottom: Center(child: pill('Everyone gets the same question today')),
        ),
    'pick-2': () => page(
          back: sky(),
          top: card(Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const PlayerAvatar(player: max, size: 74),
            const SizedBox(width: 14),
            Text('What did\nMax pick?', style: WText.heading.copyWith(fontSize: 27, height: 1.15, color: WColors.ink)),
          ])),
          middle: Padding(padding: const EdgeInsets.symmetric(vertical: 18), child: Column(children: [choice('castle', 'A castle'), const SizedBox(height: 16), choice('igloo', 'An igloo', on: true)])),
          bottom: Center(child: pill('Then Grandma, then Ana')),
        ),
    'pick-3': () => page(
          back: sky(),
          top: card(Text('You know Max very well!', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 25, color: WColors.ink))),
          middle: Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Column(children: [choice('castle', 'A castle', who: const [me, ana]), const SizedBox(height: 16), choice('igloo', 'An igloo', who: const [max, gran])])),
          bottom: Center(child: pill('Max and Grandma will need socks.', color: const Color(0xFFFFE9A8), size: 19)),
        ),
  };

  for (final e in screens.entries) {
    testWidgets(e.key, (tester) async {
      tester.view.physicalSize = const Size(411, 891) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: e.value())));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1.6);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/fi-${e.key}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
    });
  }
}
