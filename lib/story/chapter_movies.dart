import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/letter_tile.dart';
import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/town_layer.dart';
import '../people/person_look.dart';
import '../people/person_moves.dart';
import '../people/person_view.dart';
import '../screens/news_painter.dart';
import '../screens/planet_news_painter.dart' show PlanetNewsPainter;
import '../screens/village_news.dart';
import '../ui/tokens.dart';
import '../villagers/village_book.dart';
import 'story_cast.dart';

// "Where is Miss M?" (spec-49): a little movie each time you reach a new part
// of Letterra. Mr. W's teacher went up to light the Great Lantern all alone and
// never came back; everyone who lives on the way met her. Change the words
// here; the pictures are painted below.

/// The movie at the end, once the Lantern shines.
const kEndingChapter = 8;

/// A person's window in the Great Lantern.
typedef StoryPane = ({String name, bool lit, bool mine});

class _Shot {
  const _Shot(this.by, this.text, this.scene, {this.girl = false, this.x = .5, this.hush = 0, this.tiles = const []});

  /// Who says it, and where they are, from 0 (left) to 1.
  final String by, text;
  final bool girl;
  final double x;
  final _Scene scene;

  /// How much of the Hush still lies here at the end of it.
  final double hush;

  /// Words in the game's own tiles, under the bubble.
  final List<String> tiles;
}

enum _Scene {
  photo,
  help, //
  cows,
  lamp,
  warm, //
  oak,
  asked,
  told, //
  rowed,
  map,
  ruinsNext, //
  library,
  reading,
  secret, //
  echo,
  voice,
  hurry, //
  unsaid,
  asleep,
  awake, //
  mistake,
  windows,
  yours, //
  home,
  together
}

class StoryChapter {
  const StoryChapter._(this.number, this.place, this.name, this.band, this.cast, this._shots);

  /// 1 to 8, and 9 for the end.
  final int number;
  final String place;

  /// What the Lore Book calls it.
  final String name;

  /// Null at night on the North Peak.
  final Band? band;
  final List<String> cast;
  final List<_Shot> _shots;

  String get title => number > 8 ? 'The end' : 'Chapter $number: $place';
  Iterable<String> get lines => _shots.map((s) => s.text);
}

const kStoryChapters = <StoryChapter>[
  StoryChapter._(1, 'Sunny Shore', 'Where is Miss M?', Band.sunnyShore, [
    'mrw',
    'missm'
  ], [
    _Shot('Mr. W', 'My teacher, Miss M, went up to light the Lantern again.', _Scene.photo, x: .27, hush: .3),
    _Shot('Mr. W', 'She never came back. Will you help me find her?', _Scene.help),
  ]),
  StoryChapter._(2, 'The Meadow', 'The warm lamp', Band.meadow, [
    'cow',
    'lamp',
    'mrw'
  ], [
    _Shot('Bess', 'When the Hush came, even the cows went quiet.', _Scene.cows, girl: true, x: .24, hush: .8),
    _Shot('Bess', 'Miss M slept here that night. She left her lamp!', _Scene.lamp, girl: true, x: .27, hush: .35),
    _Shot('Mr. W', 'It is still warm! She went into the woods.', _Scene.warm, x: .27),
  ]),
  StoryChapter._(3, 'Whisper Woods', 'The old oak', Band.whisperWoods, [
    'oak',
    'missm',
    'mrw'
  ], [
    _Shot('Hollow Oak', 'I am very old. I remember every word said under me.', _Scene.oak, hush: .8),
    _Shot('Hollow Oak', 'Miss M asked me, "Why did it go so quiet?"', _Scene.asked, x: .64, hush: .4),
    _Shot('Hollow Oak', 'I told her. People stopped talking to each other.', _Scene.told, x: .64, hush: .1),
  ]),
  StoryChapter._(4, 'Ribbon River', 'A map made of words', Band.ribbonRiver, [
    'mrw'
  ], [
    _Shot('Wren', 'I rowed Miss M over the river. She was in a hurry!', _Scene.rowed, girl: true, x: .25, hush: .75),
    _Shot('Wren', 'She dropped her map. Look, it is made of words!', _Scene.map, girl: true, x: .2, hush: .3),
    _Shot('Mr. W', 'It goes up to the old ruins. Come on!', _Scene.ruinsNext, x: .27),
  ]),
  StoryChapter._(5, 'Ruin Hills', 'The secret in the stones', Band.ruinHills, [
    'mossback',
    'ruins',
    'missm'
  ], [
    _Shot('Mossback', 'This was a library. Everyone ran away. I am slow, so I stayed.', _Scene.library, x: .5, hush: .8),
    _Shot('Mossback', 'Miss M read every stone. Then she found the secret.', _Scene.reading, x: .8, hush: .35),
    _Shot('Mossback', 'The Lantern burns on the words we say to', _Scene.secret, x: .62, tiles: ['EACH', 'OTHER']),
  ]),
  StoryChapter._(6, 'Echo Mountains', 'A voice in the mountain', Band.echoMountains, [
    'echo',
    'mrw'
  ], [
    _Shot('Echo', 'Hello! Hello! I keep every voice. Want to hear hers?', _Scene.echo, hush: .75),
    _Shot("Miss M's voice", "I can't light it alone.", _Scene.voice, girl: true, hush: .35),
    _Shot('Mr. W', 'That is her! She is still up there. Hurry!', _Scene.hurry, x: .24),
  ]),
  StoryChapter._(7, 'Cloud Cap', 'All the words nobody said', Band.cloudCap, [
    'nimbus',
    'missm',
    'mrw'
  ], [
    _Shot('Nimbus', 'Words that nobody says float up to me. I have so many.', _Scene.unsaid, hush: .6),
    _Shot('Nimbus', 'Miss M is here. She talked all alone until she had no words left.', _Scene.asleep, x: .7, hush: .7),
    _Shot('Miss M', 'Hello, W! You took your time.', _Scene.awake, girl: true, x: .68),
  ]),
  StoryChapter._(8, 'North Peak', 'Everyone has a window', null, [
    'peak',
    'lantern',
    'missm',
    'mrw'
  ], [
    _Shot('Miss M', 'I tried to light it all alone. That was my mistake.', _Scene.mistake, girl: true, x: .24),
    _Shot('Miss M', 'It needs a word from each of us. Everyone has a window!', _Scene.windows, girl: true, x: .17),
    _Shot('Mr. W', 'Light yours. Then we light up all the others.', _Scene.yours, x: .83),
  ]),
  StoryChapter._(9, 'The end', 'The words come home', null, [
    'peak',
    'missm',
    'mrw',
    'cow',
    'mossback',
    'nimbus'
  ], [
    _Shot('Miss M', 'Look! The words are coming home.', _Scene.home, girl: true, x: .68),
    _Shot('Miss M', 'The Hush is gone. Now keep talking to each other!', _Scene.together, girl: true, x: .62),
  ]),
];

/// Mr. W and Miss M have a window too when nobody plays with you.
const kPanesAlone = <StoryPane>[
  (name: 'You', lit: false, mine: true),
  (name: 'W', lit: false, mine: false),
  (name: 'M', lit: false, mine: false),
];

/// Movie number [chapter] of [kStoryChapters], opening like an eye at [from].
Future<void> playChapter(BuildContext context, int chapter, {Offset? from, List<StoryPane> panes = kPanesAlone}) async {
  final story = kStoryChapters[chapter];
  // (Nothing holds the story up for long: what isn't here is left out.)
  await Future.wait([StoryCast.load(story.cast), if (chapter == 1 || chapter == 3) PeopleArt.instance.load(kStoryPeople), GlobeArt.load().then<void>((_) {}, onError: (_) {})])
      .timeout(const Duration(seconds: 4), onTimeout: () => const []);
  if (!context.mounted) return;
  await showMovie(context, chapterShow(story, panes: panes), from: from);
  // (Its last picture is still closing.)
  Timer(const Duration(milliseconds: 900), StoryCast.clear);
}

@visibleForTesting
MovieShow chapterShow(StoryChapter story, {List<StoryPane> panes = kPanesAlone}) => MovieShow(
      title: story.title,
      skip: true,
      bye: story.number > 8 ? 'The end' : "Let's go!",
      frames: [
        for (final (i, s) in story._shots.indexed)
          MovieFrame(
            Villager(id: 'story', name: s.by, cell: 0, girl: s.girl),
            s.text + (s.tiles.isEmpty ? '' : '...'),
            NewsCast(band: story.band ?? Band.cloudCap, actors: const [], speakerX: s.x),
            aloud: [s.text, ...s.tiles.map((w) => w.toLowerCase())].join(' '),
            under: s.tiles.isEmpty ? null : _Tiles(s.tiles),
            picture: (clock, low, still) => _ChapterPicture(
              story: story,
              shot: s,
              from: i == 0 ? math.min(1, s.hush * 1.2) : story._shots[i - 1].hush,
              panes: panes,
              clock: clock,
              low: low,
              still: still,
            ),
          ),
      ],
    );

/// One picture of a movie standing still, for the small pictures in the Lore
/// Book (tool/chapter_movies_shots_test.dart saves them to assets/story/).
@visibleForTesting
class ChapterStill extends StatelessWidget {
  const ChapterStill(this.chapter, this.shot, {super.key});
  final int chapter, shot;

  @override
  Widget build(BuildContext context) {
    final story = kStoryChapters[chapter], s = story._shots[shot];
    return _ChapterPicture(
      story: story,
      shot: _Shot(s.by, s.text, s.scene),
      from: 0,
      panes: kPanesAlone,
      clock: const AlwaysStoppedAnimation(NewsPainter.stillAt / 60),
      low: MediaQuery.sizeOf(context).height - 640,
      still: true,
    );
  }
}

// Two short words, their tiles popping in one after the other.
class _Tiles extends StatelessWidget {
  const _Tiles(this.words);
  final List<String> words;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    var n = 0;
    return ExcludeSemantics(
      child: LayoutBuilder(builder: (context, box) {
        final side = math.min(MediaQuery.sizeOf(context).height < 720 ? 38.0 : 56.0, box.maxWidth / 5 - 5);
        return Column(children: [
          for (final word in words)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final l in word.split(''))
                Padding(
                  padding: const EdgeInsets.all(2),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: Duration(milliseconds: still ? 0 : 900 + 110 * n),
                    curve: Interval(still ? 0 : (600 + 110 * n) / (900 + 110 * n++), 1, curve: Curves.easeOutBack),
                    builder: (_, k, child) => Transform.scale(scale: math.max(k, 0), child: child),
                    child: SizedBox(width: side, height: side, child: LetterTile(letter: l, isBoard: true)),
                  ),
                ),
            ]),
        ]);
      }),
    );
  }
}

class _ChapterPicture extends StatelessWidget {
  const _ChapterPicture(
      {required this.story, required this.shot, required this.from, required this.panes, required this.clock, required this.low, required this.still});

  final StoryChapter story;
  final _Shot shot;

  /// The Hush as this picture opens.
  final double from;
  final List<StoryPane> panes;
  final Animation<double> clock;
  final double low;
  final bool still;

  @override
  Widget build(BuildContext context) {
    final band = shot.scene == _Scene.together ? Band.meadow : story.band;
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: band == null
            ? const CustomPaint(painter: _Night())
            : CustomPaint(painter: NewsPainter(NewsCast(band: band, actors: const [], speakerX: .5), clock, low: low, still: still)),
      ),
      RepaintBoundary(child: CustomPaint(painter: _ScenePainter(this))),
    ]);
  }
}

class _Night extends CustomPainter {
  const _Night();

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF16204D), Color(0xFF34458C), Color(0xFF7C7FC0), Color(0xFFDDE4F8)],
              stops: [0, .45, .7, .72]).createShader(Offset.zero & s));
    final r = math.Random(7);
    for (var i = 0; i < 90; i++) {
      final at = Offset(r.nextDouble() * s.width, math.pow(r.nextDouble(), 1.3) * s.height * .6);
      c.drawCircle(at, .8 + r.nextDouble() * 1.5, Paint()..color = (i % 4 == 0 ? const Color(0xFFFFE9B0) : Colors.white).withOpacity(.4 + r.nextDouble() * .5));
    }
  }

  @override
  bool shouldRepaint(_Night old) => false;
}

final _bess = PersonLook.parse('1,sidebraid,5,kind,none,overalls,0,straw,2,none,g,2')!;
final _wren = PersonLook.parse('4,curls,0,grin,none,captain,5,cap,5,none,g,0')!;

/// The Keepers who are people, drawn like everyone else.
final kStoryPeople = [_bess, _wren];

/// Whoever is in it. Laid out on a screen of 411 by 891 whose ground is at 640.
class _ScenePainter extends CustomPainter {
  _ScenePainter(this.of) : super(repaint: Listenable.merge([of.clock, PeopleArt.instance]));
  final _ChapterPicture of;

  late Canvas _c;
  late double _t, _sx, _says;
  static const _g = 640.0, _tile = 66.0, _lower = 34.0;

  double _wave(double seconds, [double off = 0]) => math.sin((_t / seconds + off) * 2 * math.pi);
  double _part(double from, double lasts) => ((_t - from) / lasts).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final k = PlanetNewsPainter.scaleFor(size), shot = of.shot;
    _c = canvas;
    _t = of.still ? NewsPainter.stillAt : of.clock.value * 60;
    // (A wide screen spreads them out.)
    _sx = size.width / k / 411;
    _says = of.still ? 0 : .5 + shot.text.length * .058;
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(0, size.height - of.low)
      ..scale(k)
      ..translate(0, -_g);
    // (A little below the horizon, clear of the bubble.)
    canvas
      ..save()
      ..translate(0, _lower);
    _paint(shot.scene);
    canvas.restore();
    _hush(size, k);
    canvas.restore();
  }

  // ── Everybody ─────────────────────────────────────────────────────────────

  void _shadow(double x, double y, double wide, [double dark = .2]) =>
      _c.drawOval(Rect.fromCenter(center: Offset(x, y), width: wide, height: wide * .2), Paint()..color = Color.fromRGBO(40, 30, 50, dark));

  void _tileFolk(String who, double x,
      {double y = _g,
      double unit = _tile,
      bool talks = false,
      bool waves = false,
      bool asleep = false,
      double alpha = 1,
      bool mirror = false,
      double off = 0}) {
    x *= _sx;
    final hop = asleep || of.still ? 0.0 : (talks && _t < _says ? 4 * math.sin(_t * 7 + off).abs() : 1.5 * (1 + _wave(2.6, off)));
    if (alpha == 1) _shadow(x, y, unit * 2.3);
    paintStoryPic(
      _c, who, Offset(x, y - hop * unit / _tile), unit,
      face: asleep || storyBlink(_t, off) ? 'blink' : (talks && storyTalks(_t, _says) ? 'talk' : 'rest'),
      // Up in the air, or down by the side.
      arm: waves ? .06 + .22 * math.sin(_t * 8) : 1.95 + .05 * _wave(2.6, off),
      alpha: alpha,
      grey: asleep,
      mirror: mirror,
      tall: 1 + .012 * _wave(asleep ? 4 : 2.6, off),
    );
    if (asleep) {
      for (var i = 0; i < 3; i++) {
        final k = (_t * .28 + i / 3) % 1;
        _word('z', Offset(x + unit * (1 + .5 * k), y - unit * (2.9 + 1.1 * k)), 20 + 16 * k, const Color(0xFF6F6A9C).withOpacity(1 - k));
      }
    }
  }

  void _keeper(String who, double x, double unit,
      {double y = _g,
      String? talk = 'talk',
      bool talks = false,
      String rest = 'rest',
      bool mirror = false,
      double wide = 3.4,
      bool floats = false,
      double off = 0}) {
    x *= _sx;
    final up = floats ? 7 * _wave(4.2, off) : 0.0;
    if (!floats && wide > 0) _shadow(x, y, unit * wide);
    paintStoryPic(_c, who, Offset(x, y + up), unit,
        face: storyBlink(_t, off) ? 'blink' : (talks && talk != null && storyTalks(_t, _says) ? talk : rest), mirror: mirror, tall: 1 + .01 * _wave(3.4, off));
  }

  void _person(PersonLook look, double x, {PersonMove? doing}) {
    const high = 232.0;
    final pose = of.still || doing == null || _t > doing.seconds ? (of.still ? PersonPose.still : idlePose(_t)) : poseOf(doing, _t);
    _shadow(x * _sx, _g, 104);
    paintPosed(_c, look, pose, Offset(x * _sx, _g) - PersonFigure.footFor(high), PersonFigure.sizeFor(high),
        blink: storyBlink(_t), breath: of.still ? 0 : .008 * _wave(3));
  }

  void _word(String s, Offset at, double size, Color color) {
    final p = TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: WFonts.display, fontSize: size, height: 1, color: color)), textDirection: TextDirection.ltr)
      ..layout();
    p.paint(_c, at - Offset(p.width / 2, p.height / 2));
    p.dispose();
  }

  void _glow(Offset at, double r, [double a = .7]) => _c.drawCircle(
      at,
      r,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFFE9A0).withOpacity(a.clamp(0, 1)), const Color(0x00FFE9A0)])
            .createShader(Rect.fromCircle(center: at, radius: r)));

  void _lamp(double x, double y, double unit) {
    x *= _sx;
    _glow(Offset(x, y - unit), unit * (3.1 + .15 * _wave(1.7)), .75);
    paintStoryPic(_c, 'lamp', Offset(x, y), unit);
  }

  // An old sheet of paper, with something on it.
  void _paper(Offset middle, Size size, double tilt, void Function() draw) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8));
    _c
      ..save()
      ..translate(middle.dx * _sx, middle.dy)
      ..rotate(tilt)
      ..translate(-size.width / 2, -size.height / 2)
      ..drawRRect(r.shift(const Offset(3, 8)), Paint()..color = const Color(0x40281E32))
      ..drawRRect(
          r,
          Paint()
            ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF6DF), Color(0xFFF1DDB2)])
                .createShader(Offset.zero & size));
    draw();
    _c.restore();
  }

  void _map(Offset middle, double k, double tilt, {double seen = 1}) {
    const size = Size(208, 236);
    _paper(middle, size * k, tilt, () {
      _c.scale(k);
      final way = Path()
        ..moveTo(34, 206)
        ..quadraticBezierTo(188, 188, 116, 132)
        ..quadraticBezierTo(20, 98, 126, 48);
      final red = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFD9473B);
      // Miss M's way, drawn as you look.
      for (final m in way.computeMetrics()) {
        for (var d = 0.0; d < m.length * seen; d += 16) {
          _c.drawPath(m.extractPath(d, d + 7), red);
        }
      }
      _c.drawCircle(const Offset(34, 206), 8, Paint()..color = const Color(0xFFD9473B));
      _word('MEADOW', const Offset(86, 178), 21, const Color(0xFF4E8A3E));
      _word('WOODS', const Offset(158, 150), 21, const Color(0xFF2F6B43));
      _word('RIVER', const Offset(52, 116), 21, const Color(0xFF23669E));
      _word('RUINS', const Offset(136, 26), 26, const Color(0xFFB3402F));
    });
  }

  void _bits() {
    if (of.still) return;
    const colors = [WColors.coral, WColors.sun, Color(0xFF6FB8F0), Color(0xFF8BD66A)];
    for (var i = 0; i < 30; i++) {
      final x = (i * 71 % 411).toDouble() * _sx + 12 * _wave(2, i * .3), y = (i * 97 + _t * 110) % 620 + 60;
      _c
        ..save()
        ..translate(x, y)
        ..rotate(_t * 2 + i)
        ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -3, 10, 7), const Radius.circular(2)), Paint()..color = colors[i % 4])
        ..restore();
    }
  }

  // The Great Lantern close up, a window for everyone.
  void _lantern(Offset foot, double unit, {double lit = 0}) {
    final x = foot.dx * _sx, y = foot.dy, panes = of.panes, box = Rect.fromLTRB(x - 1.6 * unit, y - 3.2 * unit, x + 1.6 * unit, y - .5 * unit);
    final any = panes.any((p) => p.lit) || lit > 0;
    if (any) _glow(box.center, unit * 3.6, .35 + .5 * (panes.where((p) => p.lit).length + lit) / panes.length);
    final wide = box.width / panes.length;
    for (final (i, p) in panes.indexed) {
      final r = Rect.fromLTWH(box.left + i * wide, box.top, wide, box.height), on = p.lit ? 1.0 : (p.mine ? lit : 0.0);
      _c.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
              Color.lerp(const Color(0xFF4A578C), const Color(0xFFFFF3BF), on)!,
              Color.lerp(const Color(0xFF2B3563), const Color(0xFFFFC94F), on)!,
            ]).createShader(r));
      if (i > 0) _c.drawRect(Rect.fromLTWH(r.left - unit * .05, r.top, unit * .1, r.height), Paint()..color = const Color(0xFF7A4722));
    }
    paintStoryPic(_c, 'lantern', Offset(x, y), unit);
    const colors = [
      Color(0xFFE8604C),
      Color(0xFF3F7FB8),
      Color(0xFF5FA74C),
      Color(0xFF8A63C9),
      Color(0xFFE08A2E),
      Color(0xFF2E9C95),
      Color(0xFFC7538F),
      Color(0xFF6F7C3A)
    ];
    for (final (i, p) in panes.indexed) {
      final at = Offset(box.left + (i + .5) * wide, box.top + box.height * .3), r = math.min(unit * .36, wide * .4);
      _c
        ..drawCircle(at.translate(0, 2), r, Paint()..color = const Color(0x40201830))
        ..drawCircle(at, r, Paint()..color = Colors.white)
        ..drawCircle(at, r * .87, Paint()..color = colors[i % colors.length]);
      final letter = p.name.isEmpty ? '?' : p.name.characters.first.toUpperCase();
      _word(letter, at, r * 1.15, Colors.white);
    }
  }

  void _peak(Offset foot, double unit, {double lit = 0}) {
    final at = Offset(foot.dx * _sx, foot.dy), light = storyPoint('peak', at, unit);
    if (lit > 0) {
      for (var i = 0; i < 12; i++) {
        final a = i * math.pi / 6 + (of.still ? 0 : _t * .1);
        _c.drawPath(
            Path()
              ..moveTo(light.dx, light.dy)
              ..lineTo(light.dx + 900 * math.cos(a - .08), light.dy + 900 * math.sin(a - .08))
              ..lineTo(light.dx + 900 * math.cos(a + .08), light.dy + 900 * math.sin(a + .08))
              ..close(),
            Paint()..color = const Color(0xFFFFE9A0).withOpacity(.17 * lit));
      }
      _glow(light, 330 * lit, .85 * lit);
    }
    paintStoryPic(_c, 'peak', at, unit);
    _glow(light, lit > 0 ? 70 * lit + 10 : 26, lit > 0 ? 1 : .3 + .1 * _wave(3));
  }

  // The snow of the North Peak in front.
  void _snow([double y = _g - 40]) => _c
    ..drawOval(Rect.fromLTWH(-200, y, 1000 * _sx, 900), Paint()..color = const Color(0xFFC9D3F2))
    ..drawOval(Rect.fromLTWH(-420 * _sx, y + 34, 1100 * _sx, 900), Paint()..color = const Color(0xFFE6ECFB));

  // ── The pictures ──────────────────────────────────────────────────────────

  void _paint(_Scene scene) {
    switch (scene) {
      case _Scene.photo:
        _tileFolk('mrw', 108, talks: true, unit: 74);
        // Her picture swings in from his hand.
        final k = of.still ? 1.0 : Curves.easeOutBack.transform(_part(.5, .6));
        if (k <= 0) return;
        _paper(const Offset(286, 492), Size(188 * k, 226 * k), .07 + .015 * _wave(3), () {
          _c.scale(k);
          const sky = Rect.fromLTWH(12, 12, 164, 164);
          _c
            ..save()
            ..clipRect(sky)
            ..drawRect(
                sky,
                Paint()
                  ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9BD8F2), Color(0xFFE8F7FC)])
                      .createShader(sky))
            ..drawOval(const Rect.fromLTWH(-40, 142, 260, 120), Paint()..color = WColors.hillNear);
          paintStoryPic(_c, 'missm', const Offset(90, 168), 42, face: storyBlink(_t) ? 'blink' : 'rest', arm: .08);
          _c.restore();
          _word('Miss M', const Offset(94, 200), 26, WColors.ink);
        });
      case _Scene.help:
        _tileFolk('mrw', 205, unit: 108, y: _g + 26, talks: true, waves: true);
      case _Scene.cows:
        _keeper('cow', 306, 66, mirror: true, wide: 3.2, off: 1);
        _person(_bess, 102);
      case _Scene.lamp:
        _person(_bess, 112, doing: PersonMove.tada);
        _shadow(290 * _sx, _g, 130);
        _lamp(290, _g + 4, 82);
      case _Scene.warm:
        _keeper('cow', 318, 56, wide: 3.2, off: 1);
        _tileFolk('mrw', 118, talks: true);
        _shadow(218 * _sx, _g + 34, 70);
        _lamp(218, _g + 36, 44);
      case _Scene.oak:
        _keeper('oak', 205, 70, talks: true, y: _g + 8);
      case _Scene.asked:
        _keeper('oak', 268, 66, talks: true, y: _g + 4);
        _tileFolk('missm', 82, unit: 56, y: _g + 26, alpha: .62 + .08 * _wave(2.4));
      case _Scene.told:
        _keeper('oak', 268, 66, talks: true, rest: 'sad', y: _g + 4);
        _tileFolk('mrw', 80, unit: 56, y: _g + 26);
      case _Scene.rowed:
        final x = of.still ? 0.0 : 3 * _wave(3.4);
        paintTownThing(_c, 'canoe', Offset(292 * _sx + x, _g - 6 + 2 * _wave(2.2)), 128);
        _person(_wren, 107, doing: PersonMove.wave);
      case _Scene.map:
        _map(const Offset(284, 510), 1, .05 + .015 * _wave(3), seen: of.still ? 1 : _part(.6, 2.2));
        _person(_wren, 82);
      case _Scene.ruinsNext:
        _map(const Offset(288, 540), .74, .1 + .02 * _wave(2.6));
        _tileFolk('mrw', 116, talks: true, waves: true);
      case _Scene.library:
        _shadow(266 * _sx, _g - 62, 250);
        paintStoryPic(_c, 'ruins', Offset(266 * _sx, _g - 68), 64);
        _keeper('mossback', 150, 60, talks: true, wide: 3.6, y: _g + 40);
      case _Scene.reading:
        _shadow(196 * _sx, _g - 72, 270);
        paintStoryPic(_c, 'ruins', Offset(196 * _sx, _g - 78), 70);
        _tileFolk('missm', 82, unit: 50, y: _g + 44, alpha: .7 + .08 * _wave(2.4), waves: true);
        _keeper('mossback', 268, 52, talks: true, wide: 3.6, y: _g + 48);
      case _Scene.secret:
        _keeper('mossback', 192, 80, talks: true, wide: 3.6, y: _g + 14);
      case _Scene.echo:
        _keeper('echo', 205, 80, talks: true, y: _g + 12, wide: 4.4);
      case _Scene.voice:
        _keeper('echo', 205, 80, talks: true, y: _g + 12, wide: 4.4);
        for (final (i, (x, y, z)) in const [(316.0, 318.0, 38.0), (84.0, 356.0, 31.0), (346.0, 398.0, 25.0), (66.0, 424.0, 20.0)].indexed) {
          final k = of.still ? 1.0 : Curves.easeOut.transform(_part(.7 + i * .45, .4));
          if (k > 0) _word('alone', Offset(x * _sx, y + 5 * _wave(3, i * .2)), z * k, Color.lerp(const Color(0xFF34406B), const Color(0xFF8B9AC6), i / 4)!);
        }
      case _Scene.hurry:
        _keeper('echo', 268, 68, y: _g + 4, wide: 4.4);
        _tileFolk('mrw', 88, unit: 58, y: _g + 28, talks: true, waves: true);
      case _Scene.unsaid:
        _keeper('nimbus', 205, 84, y: 606, talks: true, floats: true);
        for (final (i, (s, x, y)) in const [('SORRY', 74.0, 402.0), ('THANKS', 336.0, 398.0), ('HELLO', 82.0, 652.0), ('I MISS YOU', 300.0, 664.0)].indexed) {
          final rise = of.still ? 0.0 : 26 * (1 - Curves.easeOut.transform(_part(i * .3, 1.6)));
          _word(s, Offset(x * _sx, y + rise + 6 * _wave(4, i * .27)), 25, const Color(0xFF6A629B));
        }
      case _Scene.asleep:
        _keeper('nimbus', 292, 58, y: 520, talks: true, floats: true);
        _tileFolk('missm', 142, unit: 80, asleep: true, y: _g + 14);
      case _Scene.awake:
        _glow(Offset(280 * _sx, 540), 210, .8);
        _tileFolk('missm', 284, unit: 80, y: _g + 10, talks: true, waves: true);
        _tileFolk('mrw', 108, unit: 60, y: _g + 16, waves: true, off: .7);
        _bits();
      case _Scene.mistake:
        _peak(const Offset(205, _g + 6), 74);
        _snow();
        _tileFolk('missm', 96, unit: 58, y: _g + 76, talks: true);
        _tileFolk('mrw', 316, unit: 54, y: _g + 76, off: .7);
      case _Scene.windows:
        _snow();
        _shadow(205 * _sx, _g + 4, 280);
        _lantern(const Offset(205, _g + 6), 68);
        _tileFolk('missm', 68, unit: 48, y: _g + 78, talks: true, waves: true);
        _tileFolk('mrw', 340, unit: 45, y: _g + 78, off: .7);
      case _Scene.yours:
        _snow();
        _shadow(205 * _sx, _g + 4, 280);
        _lantern(const Offset(205, _g + 6), 68, lit: of.still ? 1 : Curves.easeInOut.transform(_part(.9, .8)));
        _tileFolk('missm', 68, unit: 48, y: _g + 78, off: .7);
        _tileFolk('mrw', 340, unit: 45, y: _g + 78, talks: true, waves: true);
      case _Scene.home:
        final lit = of.still ? 1.0 : Curves.easeOut.transform(_part(.2, 1.4));
        _peak(const Offset(205, _g + 6), 74, lit: lit);
        _snow();
        // Two strings of letters fly to the light.
        for (final (i, l) in 'HELLOTHANKS'.split('').indexed) {
          final left = i < 5, k = left ? i : i - 5, y = 6 * _wave(3, k * .13);
          final at = left ? Offset(40 + k * 28, 512 - k * 30 + y) : Offset(232 + k * 29, 376 + k * 28 + y);
          final come = of.still ? 1.0 : Curves.easeOutCubic.transform(_part(.5 + k * .12, .9));
          if (come > 0) _word(l, Offset((at.dx + (left ? -200 : 200) * (1 - come)) * _sx, at.dy), 34, const Color(0xFFFFE9A0).withOpacity(come));
        }
        _tileFolk('mrw', 118, unit: 56, y: _g + 76, waves: true, off: .7);
        _tileFolk('missm', 284, unit: 58, y: _g + 76, talks: true);
      case _Scene.together:
        _keeper('nimbus', 312, 40, y: 424, floats: true, off: 2);
        _keeper('cow', 348, 38, mirror: true, wide: 3.2, off: 1);
        _keeper('mossback', 64, 36, wide: 3.6, off: .5);
        _tileFolk('mrw', 150, unit: 58, y: _g + 58, waves: true, off: .7);
        _tileFolk('missm', 262, unit: 58, y: _g + 58, talks: true, waves: true);
        _bits();
    }
  }

  // Grey air over everything, and mist along the ground; both lift as you
  // listen.
  void _hush(Size size, double k) {
    final h = of.from + (of.shot.hush - of.from) * (of.still ? 1 : Curves.easeInOut.transform(_part(.4, 2.6)));
    if (h <= .01) return;
    final w = size.width / k;
    _c.drawRect(Rect.fromLTRB(-10, -size.height / k, w + 10, size.height / k + _g), Paint()..color = const Color(0xFFC3C7D9).withOpacity((.5 * h).clamp(0, 1)));
    for (final (i, (x, y, r)) in const [
      (-10.0, 690.0, 120.0),
      (90.0, 730.0, 110.0),
      (200.0, 712.0, 116.0),
      (310.0, 736.0, 112.0),
      (410.0, 690.0, 124.0),
      (-20.0, 470.0, 84.0),
      (430.0, 420.0, 92.0)
    ].indexed) {
      final at = Offset((x + 12 * _wave(9, i * .16)) * _sx, y + 90 * (1 - h));
      _c.drawCircle(
          at,
          r,
          Paint()
            ..shader = RadialGradient(colors: [const Color(0xFFE4E6F0).withOpacity((.95 * h).clamp(0, 1)), const Color(0x00E4E6F0)], stops: const [.2, 1])
                .createShader(Rect.fromCircle(center: at, radius: r)));
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.of != of;
}
