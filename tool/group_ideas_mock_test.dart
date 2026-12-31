import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_homes.dart';
import 'package:namer_app/fair/fair_island.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/people/person_view.dart' show PeopleArt;
import 'package:namer_app/play/hung_drawings.dart' show DrawPicture;
import 'package:namer_app/play/play_widgets.dart' show HenPicture, kInks;
import 'package:namer_app/players/player_summary.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/ui/chunky_button.dart';
import 'package:namer_app/ui/tokens.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'family_ideas_mock_test.dart' show card, letters, page, paper, pic, pill, says, sky;
import 'me_map_shots_test.dart' show loadIcons;
import 'planet_news_shots_test.dart' show ana, max, me;

const gran = Player(id: 'gran', name: 'Grandma', colorIndex: 5, look: '1,bun,5,happy,none,cardigan,6,none,0,round,g,3');

// Mock-ups, not part of the game (Ryan, 2026-12-31): a texting window for the
// family, and two games for three or more people. To build/shots/gi-*.png:
//   flutter test tool/group_ideas_mock_test.dart

Paint _pen(Color color, double w) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Runs [draw] on a 100 x 100 sheet in the middle of the picture.
void _sheet(Canvas c, Size s, void Function(Canvas c) draw) {
  final k = math.min(s.width, s.height) / 100;
  c
    ..save()
    ..translate((s.width - 100 * k) / 2, (s.height - 100 * k) / 2)
    ..scale(k);
  draw(c);
  c.restore();
}

Path _line(List<double> p, {bool shut = false}) {
  final path = Path()..moveTo(p[0], p[1]);
  for (var i = 2; i < p.length; i += 2) {
    final x = p[i], y = p[i + 1], px = p[i - 2], py = p[i - 1];
    // A slightly unsteady hand.
    path.quadraticBezierTo((px + x) / 2 + (y - py) * .05, (py + y) / 2 - (x - px) * .05, x, y);
  }
  if (shut) path.close();
  return path;
}

// A rocket, badly: it could be a carrot.
void rocket(Canvas c, Size s) => _sheet(c, s, (c) {
      c
        ..drawPath(_line([50, 88, 36, 58, 33, 36, 50, 27, 67, 36, 64, 58, 50, 88]), _pen(kInks[1].color, 3.4))
        ..drawPath(_line([42, 27, 34, 10]), _pen(kInks[3].color, 3.4))
        ..drawPath(_line([50, 25, 50, 6]), _pen(kInks[3].color, 3.4))
        ..drawPath(_line([58, 27, 67, 11]), _pen(kInks[3].color, 3.4))
        ..drawPath(_line([38, 47, 48, 48]), _pen(kInks[1].color, 2.4))
        ..drawPath(_line([54, 60, 61, 59]), _pen(kInks[1].color, 2.4));
    });

// A carrot, badly: it could be a torch.
void carrot(Canvas c, Size s) => _sheet(c, s, (c) {
      c
        ..drawPath(_line([38, 44, 46, 92, 54, 92, 62, 44, 38, 44]), _pen(kInks[1].color, 3.4))
        ..drawPath(_line([40, 42, 32, 26, 42, 30, 44, 10, 52, 26, 60, 8, 60, 28, 69, 24, 61, 42]), _pen(kInks[3].color, 3.4))
        ..drawPath(_line([42, 60, 50, 61]), _pen(kInks[1].color, 2.4))
        ..drawPath(_line([51, 74, 56, 73]), _pen(kInks[1].color, 2.4));
    });

/// Paper passed from hand to hand, and a bubble with a question, for tiles.
Widget passArt() => pic(w: 128, h: 84, (c, s) {
      for (final (i, x) in const [24.0, 64.0, 104.0].indexed) {
        c
          ..save()
          ..translate(x, 42)
          ..rotate((i - 1) * .12);
        final r = RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -26, 34, 52), const Radius.circular(5));
        c
          ..drawRRect(r, Paint()..color = Colors.white)
          ..drawRRect(r, _pen(WColors.ink, 2.4));
        if (i == 1) {
          final t = TextPainter(text: TextSpan(text: '?', style: WText.heading.copyWith(fontSize: 34, color: WColors.ink)), textDirection: TextDirection.ltr)..layout();
          t.paint(c, Offset(-t.width / 2, -t.height / 2));
        } else {
          c.translate(-15, -15);
          (i == 0 ? rocket : carrot)(c, const Size(30, 30));
        }
        c.restore();
        if (i < 2) c.drawPath(Path()..moveTo(x + 21, 38)..lineTo(x + 25, 42)..lineTo(x + 21, 46), _pen(WColors.ink, 2.6));
      }
    });

Widget whoArt() => SizedBox(
      width: 128,
      height: 84,
      child: Stack(children: [
        const Positioned(left: 4, bottom: 2, child: PlayerAvatar(player: max, size: 40)),
        const Positioned(right: 4, bottom: 2, child: PlayerAvatar(player: gran, size: 40)),
        Positioned(
          left: 34,
          top: 0,
          child: Container(
            width: 60,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: WColors.ink, width: 2.4)),
            child: Text('?', style: WText.heading.copyWith(fontSize: 30, height: 1.1)),
          ),
        ),
      ]),
    );

Widget _btn(String label, {ChunkyKind kind = ChunkyKind.primary}) => ChunkyButton(label: label, kind: kind, expand: true, onPressed: () {});

/// Something somebody texted, as a big easy bubble.
Widget _text(Player p, String text, {bool mine = false}) => Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start, crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (!mine) ...[PlayerAvatar(player: p, size: 42), const SizedBox(width: 7)],
        Flexible(
          child: Container(
            margin: EdgeInsets.only(left: mine ? 60 : 0, right: mine ? 0 : 34),
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
            decoration: BoxDecoration(
              color: mine ? const Color(0xFFCFEFB6) : WColors.white,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 4),
                bottomRight: Radius.circular(mine ? 4 : 18),
              ),
              border: Border.all(color: WColors.ink, width: 1.5),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!mine) Text(p.name, style: WText.label.copyWith(fontSize: 14, color: WColors.muted)),
              Text(text, style: WText.body.copyWith(fontSize: 18, height: 1.25)),
            ]),
          ),
        ),
      ]),
    );

/// A game's own line in the talk, with its button.
Widget _gameLine(Widget art, String text, String button) => Padding(
      padding: const EdgeInsets.only(top: 11),
      child: card(
        pad: const EdgeInsets.all(9),
        color: const Color(0xFFFFF0C2),
        Row(children: [
          SizedBox(width: 74, height: 50, child: FittedBox(child: art)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: WText.bodyBold.copyWith(fontSize: 17, height: 1.2))),
          const SizedBox(width: 8),
          ChunkyButton(label: button, size: ChunkySize.small, onPressed: () {}),
        ]),
      ),
    );

Widget _bar(String title, [String? under]) => Row(children: [
      ChunkyIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () {}),
      Expanded(
        child: Column(children: [
          Text(title, style: WText.heading.copyWith(fontSize: 25)),
          if (under != null) Text(under, textAlign: TextAlign.center, style: WText.label),
        ]),
      ),
      const SizedBox(width: 48),
    ]);

Widget _box(String text, {bool empty = false}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: WColors.ink, width: WSize.outlineSmall)),
      child: Text(text, style: WText.body.copyWith(fontSize: 19, color: empty ? WColors.muted : WColors.ink)),
    );

Widget _chip(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(color: WColors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: WColors.ink, width: WSize.outlineSmall), boxShadow: wLip(3)),
      child: Text(text, style: WText.bodyBold.copyWith(fontSize: 18)),
    );

Widget _question(String text) => card(
      color: const Color(0xFFFFE9A8),
      Text(text, textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 25, height: 1.2)),
    );

Widget _switchRow(Player p, String what, bool on) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: card(
        pad: const EdgeInsets.fromLTRB(12, 9, 8, 9),
        Row(children: [
          PlayerAvatar(player: p, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.name, style: WText.heading.copyWith(fontSize: 20)),
              Text(what, style: WText.body.copyWith(fontSize: 16)),
            ]),
          ),
          Switch(value: on, activeColor: Colors.white, activeTrackColor: WColors.grass, onChanged: (_) {}),
        ]),
      ),
    );

/// One step of the paper's trip.
Widget _step(Player p, String label, Widget what) => Expanded(
      child: Row(children: [
        SizedBox(
          width: 78,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            PlayerAvatar(player: p, size: 46),
            Text(p.name, maxLines: 1, style: WText.bodyBold.copyWith(fontSize: 15)),
          ]),
        ),
        const SizedBox(width: 8),
        Expanded(child: what),
        const SizedBox(width: 8),
        SizedBox(width: 64, child: Text(label, style: WText.body.copyWith(fontSize: 15, height: 1.15))),
      ]),
    );

Widget _drawn(void Function(Canvas, Size) d) => Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFB9762E), width: 6), borderRadius: BorderRadius.circular(6)),
      child: pic(d, w: double.infinity, h: double.infinity),
    );

Widget _said(String word, Color color) => Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18), border: Border.all(color: WColors.ink, width: WSize.outlineSmall)),
        child: Text(word, style: WText.heading.copyWith(fontSize: 25)),
      ),
    );

Widget _answer(Player p, String text, String who) => Padding(
      padding: const EdgeInsets.only(top: 11),
      child: card(
        pad: const EdgeInsets.all(11),
        Row(children: [
          Column(children: [PlayerAvatar(player: p, size: 50), Text(p.name, style: WText.bodyBold.copyWith(fontSize: 15))]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: WText.bodyBold.copyWith(fontSize: 19, height: 1.2)),
              Text(who, style: WText.body.copyWith(fontSize: 15.5)),
            ]),
          ),
        ]),
      ),
    );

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

  const paperBack = ColoredBox(color: Color(0xFFE9F3E2), child: SizedBox.expand());
  FairCard tile(String id, String title, String line, Color color, {FairGame? game, Widget? art, int waiting = 0}) =>
      FairCard(id: id, title: title, line: line, color: color, picture: game?.art ?? '', art: art, waiting: waiting, onPlay: () {}, onTap: () {});

  final screens = <String, Widget Function()>{
    // ---- Family talk ----
    'talk-1': () => page(
          back: paperBack,
          top: _bar('Family talk', 'The last 10 messages stay here'),
          middle: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _text(max, 'Who built a castle in my forest?'),
            _text(gran, 'That was me, dear.'),
            _text(me, "It's bigger than my whole village!", mine: true),
            _gameLine(passArt(), 'Ana passed you a drawing.', 'Guess'),
            _text(gran, 'I have seen it. Good luck.'),
            _text(ana, "It's very good, stop laughing"),
            const SizedBox(height: 14),
          ]),
          bottom: Row(children: [
            ChunkyIconButton(icon: Icons.emoji_emotions_rounded, tooltip: 'Stickers', onPressed: () {}),
            const SizedBox(width: 8),
            Expanded(child: _box('Say something', empty: true)),
            const SizedBox(width: 8),
            ChunkyIconButton(icon: Icons.send_rounded, tooltip: 'Send', onPressed: () {}),
          ]),
        ),
    'talk-2': () => page(
          back: paperBack,
          top: _bar('Family talk'),
          middle: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _text(gran, 'Who wants to play before supper?'),
            _text(max, 'Me!', mine: true),
            _text(ana, 'Me too. Max, you start.'),
            const SizedBox(height: 18),
          ]),
          bottom: card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Tap what you want to say', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 21)),
            const SizedBox(height: 12),
            Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 12, children: [
              for (final t in ["Let's play!", 'Your turn!', 'Look at my village!', 'That was funny!', 'Good job!', 'Thank you!', 'Good night!']) _chip(t),
            ]),
          ])),
        ),
    'talk-3': () => page(
          back: paperBack,
          top: _bar('Who can type?'),
          middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 14),
            Text('Only your family can read the messages. A grown-up decides for the kids.', textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18, height: 1.3)),
            const SizedBox(height: 6),
            _switchRow(max, 'Under 13: ready-made words', false),
            _switchRow(ana, 'Under 13: can type', true),
            const SizedBox(height: 26),
            Text('Hold a message to:', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 20)),
            const SizedBox(height: 12),
            Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 12, children: [_chip('Take it away'), _chip('Tell a grown-up')]),
          ]),
          bottom: _btn('Done'),
        ),
    // ---- Pass it on ----
    'pass-1': () => page(
          back: sky(),
          top: says(max, 'What did I draw?'),
          middle: paper(pic(rocket, w: double.infinity, h: double.infinity)),
          bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _box('carrot'),
            const SizedBox(height: 12),
            _btn('Pass it to Ana'),
          ]),
        ),
    'pass-2': () => page(
          back: sky(),
          top: card(Column(children: [
            Text('Draw this for Grandma', style: WText.heading.copyWith(fontSize: 20)),
            const SizedBox(height: 8),
            letters('CARROT', side: 42),
          ])),
          middle: paper(pic(carrot, w: double.infinity, h: double.infinity)),
          bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final (i, c) in kInks.indexed)
                Container(width: i == 1 ? 46 : 38, height: i == 1 ? 46 : 38, decoration: BoxDecoration(color: c.color, shape: BoxShape.circle, border: Border.all(color: i == 1 ? WColors.ink : Colors.white, width: 3))),
              const Icon(Icons.undo_rounded, size: 32),
            ]),
            const SizedBox(height: 12),
            _btn('Pass it to Grandma'),
          ]),
        ),
    'pass-3': () => page(
          back: sky(),
          top: Text('How it went round!', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 28)),
          middle: Column(children: [
            const SizedBox(height: 6),
            _step(max, 'the word', _said('ROCKET', const Color(0xFFCFEFB6))),
            _step(max, 'drew it', _drawn(rocket)),
            _step(me, 'guessed', _said('CARROT', Colors.white)),
            _step(ana, 'drew that', _drawn(carrot)),
            _step(gran, 'guessed', _said('TORCH', const Color(0xFFFFE0D2))),
            const SizedBox(height: 6),
          ]),
          bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: pill('+10 coins each', color: WColors.sun)),
            const SizedBox(height: 10),
            _btn('Again!'),
          ]),
        ),
    // ---- Who said it? ----
    'who-1': () => page(
          back: sky(),
          top: _bar('Who said it?'),
          middle: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _question('What would you do with a pet dragon?'),
            const SizedBox(height: 22),
            _box('Teach it to knit.'),
            const SizedBox(height: 26),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final p in [max, gran]) Padding(padding: const EdgeInsets.all(4), child: PlayerAvatar(player: p, size: 46)),
              const SizedBox(width: 8),
              Flexible(child: Text('Max and Grandma have answered.', style: WText.body.copyWith(fontSize: 17))),
            ]),
          ]),
          bottom: _btn('Send my answer'),
        ),
    'who-2': () => page(
          back: sky(),
          top: _bar('Who said it?', '1 of 3'),
          middle: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('What would you do with a pet dragon?', textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18)),
            const SizedBox(height: 14),
            _question('"Toast marshmallows until bedtime."'),
          ]),
          bottom: Row(children: [
            for (final p in [max, ana, gran])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: card(
                    pad: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                    Column(children: [PlayerAvatar(player: p, size: 76), const SizedBox(height: 6), Text(p.name, style: WText.heading.copyWith(fontSize: 18))]),
                  ),
                ),
              ),
          ]),
        ),
    'who-3': () => page(
          back: sky(),
          top: Text('Here is who said it!', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 28)),
          middle: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 4),
            _answer(gran, 'Toast marshmallows until bedtime.', 'Nobody guessed Grandma!'),
            _answer(max, 'Ride it to school.', '3 of 3 knew.'),
            _answer(me, 'Teach it to knit.', '2 of 3 thought it was Grandma.'),
            _answer(ana, 'Hide it from Mom.', '1 of 3 knew.'),
          ]),
          bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: pill('Grandma fooled the most people!', color: WColors.sun)),
            const SizedBox(height: 10),
            _btn('Next question'),
          ]),
        ),
    // ---- The Carnival with both ----
    'carnival': () => MediaQuery(
          data: const MediaQueryData(size: Size(411, 891), padding: EdgeInsets.only(top: 24)),
          child: FairIsland(prizesUsed: 0, prizesPerDay: 3, onGame: (_) {}, cards: [
            tile('pass', 'Pass it on', 'Draw, guess, draw, guess...', WColors.sunTint, art: passArt(), waiting: 1),
            tile('who', 'Who said it?', 'Guess who gave which answer.', WColors.lilacTint, art: whoArt()),
            tile('hen', 'Hide the hen', 'Hide her for someone to find.', WColors.leafTint, art: const HenPicture(size: 84)),
            tile('draw', 'Draw it', 'Draw a word. They guess it.', WColors.skyTint, art: const DrawPicture(size: 84)),
            tile('tug', 'Tug of Words', 'Spell words to pull the rope.', WColors.coralTint, game: FairGame.tug),
            tile('skelter', 'Helter Skelter', 'Change one letter at a time.', WColors.lilacTint, game: FairGame.slide),
          ]),
        ),
  };

  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(411, 891);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: Material(child: build()))),
      ));
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/gi-$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(data!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
    });
  }
}
