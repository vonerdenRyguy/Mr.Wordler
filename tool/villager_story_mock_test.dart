import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/letterra/town_layer.dart';
import 'package:namer_app/letterra/town_life.dart';
import 'package:namer_app/screens/news_painter.dart';
import 'package:namer_app/screens/say_bubble.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/village_book.dart';

import '../test/widget_test.dart' show loadAppFonts;
import 'me_map_shots_test.dart' show loadIcons;

// A mock-up, not part of the game: every villager lost something in the Hush,
// and your words help them get it back (spec-50, waiting for Ryan's yes).
// Pictures to build/shots/vm-*.png:
//   flutter test tool/villager_story_mock_test.dart

const _w = 411.0, _h = 891.0, _low = 251.0;

Villager who(String id, String name, bool girl) => Villager(id: id, name: name, cell: 1, hearts: 3, girl: girl);
final nova = who('v2', 'Nova', true), otto = who('v1', 'Otto', false), tilly = who('v4', 'Tilly', true), finn = who('v5', 'Finn', false);

class Page {
  const Page(this.title, this.by, this.text, this.cast, {this.tail = .5, this.hush = 0, this.word, this.pick = false, this.end = false});
  final String title, text;
  final Villager by;
  final NewsCast cast;
  final double tail, hush;
  final String? word;
  final bool pick, end;
}

final pages = [
  Page('Meet Nova', nova, 'Hi! I am Nova. I am a baker. Well... I was.',
      NewsCast(band: Band.meadow, speakerX: .5, actors: [NewsActor(nova, .5, NewsAct.wave)])),
  Page('Meet Nova', nova, 'The Hush took my granny\'s cake recipe. All of it!',
      NewsCast(band: Band.meadow, speakerX: .5, actors: [NewsActor(nova, .5, NewsAct.think)]), hush: .8),
  Page('Meet Nova', nova, 'Spell me things to eat. I will try them ALL.',
      NewsCast(band: Band.meadow, speakerX: .5, item: null, actors: [NewsActor(nova, .5, NewsAct.cheer, held: 'carrot')]), end: true),
  Page('The day you spelled FISH', nova, 'You spelled FISH! I baked a fish cake. With candles.',
      NewsCast(band: Band.meadow, speakerX: .32, actors: [NewsActor(nova, .32, NewsAct.cheer, held: 'fishy'), NewsActor(otto, .74, NewsAct.think, mirror: true)]), tail: .32, word: 'FISH'),
  Page('The day you spelled FISH', nova, 'Who should taste it first?',
      NewsCast(band: Band.meadow, speakerX: .5, actors: [NewsActor(nova, .5, NewsAct.cheer, held: 'fishy')]), pick: true),
  Page('The day you spelled FISH', otto, 'It looked at me. Then it winked.',
      NewsCast(band: Band.meadow, speakerX: .7, item: 'fishy', actors: [NewsActor(nova, .27, NewsAct.listen), NewsActor(otto, .73, NewsAct.think, mirror: true)]), tail: .7, end: true),
  Page('The last piece', nova, 'You spelled PEAR... That is IT! Granny\'s pear cake!',
      NewsCast(band: Band.meadow, speakerX: .5, love: true, actors: [NewsActor(nova, .5, NewsAct.cheer)]), word: 'PEAR'),
  Page('The last piece', nova, 'Everyone, come and eat! You too!',
      NewsCast(band: Band.meadow, speakerX: .36, party: true, notes: true, actors: [
        NewsActor(tilly, .13, NewsAct.dance), NewsActor(nova, .38, NewsAct.cheer), NewsActor(otto, .63, NewsAct.dance), NewsActor(finn, .88, NewsAct.cheer), //
      ]), tail: .36, end: true),
];

ColorFilter _grey(double k) {
  final s = 1 - k * .85, r = .2126 * (1 - s), g = .7152 * (1 - s), b = .0722 * (1 - s), up = 26 * k;
  return ColorFilter.matrix([r + s, g, b, 0, up, r, g + s, b, 0, up, r, g, b + s, 0, up + 4 * k, 0, 0, 0, 1, 0]);
}

Widget pill(String text, {Color color = WColors.card, double size = 18, IconData? icon}) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(24), border: Border.all(color: WColors.ink, width: 2.5)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: size + 6, color: WColors.ink), const SizedBox(width: 6)],
        Text(text, style: WText.button.copyWith(fontSize: size, color: WColors.ink)),
      ]),
    );

Widget movie(Page page, double t) {
  final set = [for (final p in pages) if (p.title == page.title) p], at = set.indexOf(page);
  Widget face(Villager v) => Expanded(
        child: Container(
          height: 128,
          decoration: BoxDecoration(color: WColors.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: WColors.ink, width: 3), boxShadow: wLip(5)),
          child: Column(children: [
            Expanded(child: ClipRect(child: CustomPaint(size: Size.infinite, painter: _Face(v)))),
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(v.name, style: WText.heading.copyWith(fontSize: 21))),
          ]),
        ),
      );
  Widget scene = CustomPaint(size: const Size(_w, _h), painter: NewsPainter(page.cast, AlwaysStoppedAnimation(t / 60), low: _low));
  if (page.hush > 0) scene = ColorFiltered(colorFilter: _grey(page.hush), child: scene);
  return Stack(fit: StackFit.expand, children: [
    scene,
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 34, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          for (var i = 0; i < set.length; i++)
            Expanded(
              child: Container(
                height: 10,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                    color: i <= at ? WColors.sun : Colors.white.withOpacity(.8), borderRadius: BorderRadius.circular(5), border: Border.all(color: WColors.ink, width: 1.5)),
              ),
            ),
          Container(
              width: 34, height: 34, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.close_rounded, size: 28, color: WColors.ink)),
        ]),
        const SizedBox(height: 10),
        if (at == 0) Padding(padding: const EdgeInsets.only(bottom: 10), child: Center(child: pill(page.title, color: WColors.sun, size: 19))),
        SayBubble(by: page.by, text: page.text, tail: page.tail, onSpeak: () {}),
        if (page.word case final word?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final l in word.split('')) Padding(padding: const EdgeInsets.all(2), child: SizedBox(width: 56, height: 56, child: LetterTile(letter: l, isBoard: true))),
            ]),
          ),
      ]),
    ),
    if (page.pick)
      Positioned(left: 16, right: 16, bottom: 34, child: Row(children: [face(otto), const SizedBox(width: 14), face(tilly)]))
    else
      Positioned(left: 0, right: 0, bottom: 40, child: Center(child: pill(page.end ? 'Bye, Nova!' : 'Tap to go on'))),
  ]);
}

class _Face extends CustomPainter {
  const _Face(this.v);
  final Villager v;

  @override
  void paint(Canvas canvas, Size size) => paintTownPerson(canvas, GlobeArt.loaded!.life,
      TownWalker.standing(TownFolk(id: v.id, name: v.name), pose: 'cheer_f2'), Offset(size.width / 2, size.height * 1.42), size.height * 1.42, 1);

  @override
  bool shouldRepaint(_Face old) => old.v != v;
}

/// Their card: who they are at a glance, and their story in five hearts.
Widget card(int hearts, {required bool done}) {
  Widget fact(String pic, String label, {Villager? friend}) => Expanded(
        child: Column(children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: WColors.ink, width: 2.5)),
            child: ClipOval(child: friend == null ? Padding(padding: const EdgeInsets.all(14), child: CustomPaint(painter: NewsThingPainter(pic))) : CustomPaint(painter: _Face(friend))),
          ),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: WText.label.copyWith(fontSize: 16, height: 1.15)),
        ]),
      );
  return Stack(fit: StackFit.expand, children: [
    CustomPaint(
        painter: NewsPainter(
            NewsCast(band: Band.meadow, speakerX: .5, party: done, actors: [NewsActor(nova, .5, done ? NewsAct.cheer : NewsAct.wave, held: done ? 'carrot' : null)]), const AlwaysStoppedAnimation(2.4 / 60),
            low: 540)),
    Positioned(
      left: 10,
      right: 10,
      bottom: 14,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        decoration: BoxDecoration(color: WColors.card, borderRadius: BorderRadius.circular(28), border: Border.all(color: WColors.ink, width: 3)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Nova the baker', textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 30)),
          const SizedBox(height: 4),
          Text(done ? 'You found Granny\'s recipe!' : 'She lost Granny\'s recipe in the Hush.', textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 19)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < 5; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Stack(alignment: Alignment.center, children: [
                  Icon(i < hearts ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 56, color: i < hearts ? WColors.coral : WColors.ink.withOpacity(.35)),
                  if (i < hearts) const Icon(Icons.play_arrow_rounded, size: 28, color: Colors.white),
                ]),
              ),
          ]),
          const SizedBox(height: 2),
          Text('Tap a heart to watch it again', textAlign: TextAlign.center, style: WText.label.copyWith(fontSize: 16)),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            fact('swing', 'Loves\nswinging'),
            fact('', 'Best friend\nOtto', friend: otto),
            fact(done ? 'cherry' : 'carrot', done ? 'Bakes for\neveryone' : 'Wants\na food word'),
          ]),
          const SizedBox(height: 16),
          Container(
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: WColors.sun, borderRadius: BorderRadius.circular(20), border: Border.all(color: WColors.ink, width: 3), boxShadow: wLip(5)),
            child: Text(done ? 'Visit the bakery' : 'Spell something to eat', style: WText.button.copyWith(fontSize: 22, color: WColors.ink)),
          ),
        ]),
      ),
    ),
  ]);
}

void main() {
  setUpAll(() async {
    await loadAppFonts();
    await loadIcons();
    TestWidgetsFlutterBinding.ensureInitialized();
    await GlobeArt.load();
  });
  testWidgets('villager stories', (tester) async {
    tester.view.physicalSize = const Size(_w, _h) * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final key = GlobalKey();
    Future<void> shoot(Widget what, String name, [double ratio = 1.5]) async {
      await tester.pumpWidget(RepaintBoundary(
          key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: Material(child: what))));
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

    for (final (i, page) in pages.indexed) {
      await shoot(movie(page, 2.3), 'vm-${i + 1}');
    }
    await shoot(card(2, done: false), 'vm-card-a');
    await shoot(card(5, done: true), 'vm-card-b');
  });
}
