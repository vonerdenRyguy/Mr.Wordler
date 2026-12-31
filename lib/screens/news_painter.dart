import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../letterra/globe_art.dart';
import '../letterra/home_house.dart' show HomeHousePainter;
import '../letterra/planet.dart' show Band;
import '../letterra/town_layer.dart';
import '../letterra/town_life.dart';
import '../ui/tokens.dart';
import '../villagers/catch_up.dart';
import '../village/block_homes.dart' show BlockHome;
import '../villagers/story_movies.dart';
import '../villagers/village_book.dart';
import 'story_scene.dart';

// What the villagers' little movies look like (village_news.dart): the same
// people and buildings as on the planet, in the country the news comes from.

/// What somebody does in the picture.
enum NewsAct { talk, cheer, wave, listen, think, comeIn, give, get, sit, dance }

class NewsActor {
  const NewsActor(this.who, this.x, this.act, {this.mirror = false, this.held});
  final Villager who;

  /// Where they stand, from 0 (left) to 1.
  final double x;
  final NewsAct act;
  final bool mirror;
  final String? held;
}

/// Who and what is in a picture, and who speaks.
class NewsCast {
  const NewsCast({required this.band, required this.actors, required this.speakerX, this.thing, this.item, this.party = false, this.love = false, this.notes = false, this.scene, this.house});

  final Band band;
  final List<NewsActor> actors;
  final double speakerX;

  /// The building behind them, and something small on the grass between them.
  final NewsThing? thing;
  final String? item;

  /// Confetti; hearts; music.
  final bool party, love, notes;

  /// The same with nobody in it, where a card needs their place.
  NewsCast get empty => NewsCast(band: band, actors: const [], speakerX: speakerX, thing: thing, house: house);

  /// A whole little scene of two of them (and their child) instead.
  final ({StoryPlay play, Villager a, Villager b, Villager? kid})? scene;

  /// The home they stand before: its rows of letters.
  final List<String>? house;

  /// A picture of a story: [rowsOf] gives the letters of a home.
  factory NewsCast.story(StoryMovie movie, StoryPage page, List<String> Function(BlockHome home) rowsOf) {
    final a = movie.a, b = movie.b, first = page.by.id == a.id;
    if (page.play case final play?) {
      return NewsCast(
        band: movie.band,
        actors: const [],
        speakerX: first ? .3 : .7,
        scene: (play: play, a: a, b: b, kid: movie.kid),
      );
    }
    final behind = page.place != null || page.home != null, glad = page.party || page.place != null;
    NewsAct act(bool speaks) => glad ? (speaks ? NewsAct.cheer : NewsAct.dance) : (speaks ? NewsAct.talk : NewsAct.listen);
    final side = behind ? .15 : .28;
    return NewsCast(
      band: page.place?.band ?? page.home?.band ?? movie.band,
      actors: [NewsActor(a, side, act(first)), NewsActor(b, 1 - side, act(!first), mirror: true)],
      speakerX: first ? side : 1 - side,
      thing: page.place,
      house: page.home == null ? null : rowsOf(page.home!),
      party: page.party,
      love: glad,
    );
  }

  factory NewsCast.of(VillageNews news, NewsPage page, NewsGift? chosen) {
    final me = news.teller, band = page.thing?.band ?? news.thing?.band ?? Band.meadow;
    // The two of them sit on the rug, or dance.
    NewsCast playing(NewsGift gift, Villager? with_, double speakerX) {
      final act = gift.id == 'picnic' ? NewsAct.sit : NewsAct.dance;
      return NewsCast(
        band: band,
        actors: [
          NewsActor(me, with_ == null ? .5 : .29, act),
          if (with_ != null) NewsActor(with_, .71, act, mirror: true),
        ],
        speakerX: speakerX,
        item: gift.id == 'picnic' ? gift.pic : null,
        notes: gift.id == 'dance',
        love: true,
      );
    }

    if (chosen != null) {
      final to = news.to;
      if (chosen.play || to == null) return playing(chosen, to, to == null ? .5 : .71);
      return NewsCast(
        band: band,
        actors: [
          NewsActor(me, .3, NewsAct.give, held: chosen.pic),
          NewsActor(to, .7, NewsAct.get, mirror: true, held: chosen.pic),
        ],
        speakerX: .7,
        love: true,
      );
    }
    switch (page.shot) {
      case NewsShot.hello:
        return NewsCast(band: band, actors: [NewsActor(me, .5, NewsAct.wave)], speakerX: .5);
      case NewsShot.after:
        final gift = page.gift!, other = page.other!;
        if (gift.play) return playing(gift, other, .29);
        return NewsCast(
          band: band,
          actors: [NewsActor(me, .28, NewsAct.talk), NewsActor(other, .72, NewsAct.cheer, mirror: true, held: gift.pic)],
          speakerX: .28,
          love: true,
        );
      case NewsShot.thing:
        return NewsCast(band: band, actors: [NewsActor(me, .2, NewsAct.cheer)], speakerX: .2, thing: page.thing, party: true);
      case NewsShot.person:
        return NewsCast(
          band: band,
          actors: [NewsActor(me, .27, NewsAct.talk), NewsActor(page.other!, .73, NewsAct.comeIn, mirror: true)],
          speakerX: .27,
        );
      case NewsShot.word:
        return NewsCast(band: band, actors: [NewsActor(me, .5, NewsAct.cheer)], speakerX: .5, party: true);
      case NewsShot.ask:
        return NewsCast(band: band, actors: [NewsActor(me, .5, NewsAct.think)], speakerX: .5);
    }
  }
}

// The colours of a region: the sky from the top, the hills from the back.
class _Country {
  const _Country(this.sky, this.low, this.far, this.mid, this.near, this.trees);
  final Color sky, low, far, mid, near;

  /// Picture, place across, and size.
  final List<(String, double, double)> trees;
}

const _countries = <Band, _Country>{
  Band.sunnyShore: _Country(Color(0xFF7FD0F2), Color(0xFFE9F8FD), Color(0xFF58BFE0), Color(0xFF8ADCEB), Color(0xFFF4DDA6),
      [('palm', .04, 1.0), ('palm', .97, .8)]),
  Band.meadow: _Country(Color(0xFF86CDF1), Color(0xFFE8F7FC), WColors.hillFar, WColors.hillMid, WColors.hillNear,
      [('cherry', .03, .95), ('leafy1', .98, .85)]),
  Band.whisperWoods: _Country(Color(0xFF8CCBD6), Color(0xFFE3F3E6), Color(0xFF86B98B), Color(0xFF6DAE6B), Color(0xFF79BC5C),
      [('pine1', .02, 1.1), ('pine2', .14, .85), ('pine1', .99, 1.0)]),
  Band.ribbonRiver: _Country(Color(0xFF86CDF1), Color(0xFFE8F7FC), Color(0xFFA9D79A), Color(0xFF7CCDEB), Color(0xFF93CF66),
      [('leafy2', .03, .95), ('leafy1', .98, .8)]),
  Band.ruinHills: _Country(Color(0xFF93CDEF), Color(0xFFEAF6F8), Color(0xFFD3CB8A), Color(0xFFBECB74), Color(0xFFA7C763),
      [('oak1', .03, .95), ('leafy2', .98, .75)]),
  Band.echoMountains: _Country(Color(0xFF8DB7E6), Color(0xFFEAF2FB), Color(0xFFA9BCD8), Color(0xFFDCE8F5), Color(0xFFF7FBFF),
      [('pine2', .03, .95), ('pine1', .98, .8)]),
  Band.cloudCap: _Country(Color(0xFFA9B4F0), Color(0xFFFDE7F1), Color(0xFFE3DAFA), Color(0xFFF3ECFF), Color(0xFFFFFFFF), []),
};

class NewsPainter extends CustomPainter {
  NewsPainter(this.cast, this.clock, {required this.low, this.still = false, this.bare = false}) : super(repaint: clock);

  final NewsCast cast;
  final Animation<double> clock;

  /// How far above the bottom of the screen they stand.
  final double low;
  final bool still;

  /// Without its trees, for a picture that moves along.
  final bool bare;

  /// The moment shown when nothing may move, in seconds.
  static const stillAt = 3.0;

  /// How much wider than the screen a scene is drawn, and how high it gets.
  static const sceneWide = 1.12;
  static double sceneHigh(Size size) => math.min(size.width * sceneWide * .72, size.height * .5);

  /// How tall somebody is on a screen of [size].
  static double unitFor(Size size) => math.min(size.width * .53, size.height * .25);

  late Canvas _c;
  late double _w, _h, _u, _g, _t;
  late Path _ground;

  double _wave(double seconds, [double from = 0]) => math.sin((_t / seconds + from) * 2 * math.pi);
  double _part(double from, double lasts) => ((_t - from) / lasts).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    _w = size.width;
    _h = size.height;
    _g = _h - low;
    _u = unitFor(size);
    // (A minute is over: what popped in stays in.)
    _t = clock.value * 60;
    final country = _countries[cast.band] ?? (cast.band == Band.deep ? _countries[Band.sunnyShore]! : _countries[Band.cloudCap]!);
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    // The camera moves in, very slowly.
    final near = still ? 1.0 : 1 + .05 * Curves.easeOutCubic.transform(_part(0, 7));
    canvas
      ..translate(_w / 2, _g)
      ..scale(near)
      ..translate(-_w / 2, -_g);
    if (cast.scene case final s?) {
      _scene(s);
      return canvas.restore();
    }
    _backdrop(country);
    if (cast.thing case final thing?) _building(thing);
    if (cast.house case final rows?) _house(rows);
    if (cast.item case final item?) paintTownThing(_c, item, Offset(_w * .5, _g + _u * .02), _u * 1.05);
    // Whoever speaks stands in front.
    for (final a in [...cast.actors]..sort((a, b) => (a.x == cast.speakerX ? 1 : 0) - (b.x == cast.speakerX ? 1 : 0))) {
      _actor(a);
    }
    if (cast.notes) _notes();
    if (cast.love && _t > 1.3) _hearts();
    if (cast.party) _confetti();
    canvas.restore();
  }

  // The scene as wide as the screen, its sky going on above it and its grass
  // below.
  void _scene(({StoryPlay play, Villager a, Villager b, Villager? kid}) s) {
    // A little closer than on a card: its edges fall off the screen.
    final wide = _w * sceneWide, high = sceneHigh(Size(_w, _h)), top = _g - high * .93;
    final (sky, grass) = StoryScenePainter.coloursOf(s.play);
    _c
      ..drawRect(Rect.fromLTRB(-20, -20, _w + 20, top + 1), Paint()..color = sky)
      ..drawRect(Rect.fromLTRB(-20, top + high * .9, _w + 20, _h + 20), Paint()..color = grass)
      ..save()
      ..translate((_w - wide) / 2, top);
    if (StoryScenePainter.isNight(s.play)) {
      final r = math.Random(8);
      for (var i = 0; i < 40; i++) {
        final star = Offset(r.nextDouble() * wide, -r.nextDouble() * top), beat = 2 + r.nextDouble() * 3;
        _c.drawCircle(star, .9 + r.nextDouble() * 1.4, Paint()..color = Colors.white.withOpacity(.5 + .35 * _wave(beat, r.nextDouble())));
      }
    }
    StoryScenePainter(s.play, still ? const AlwaysStoppedAnimation(StoryScenePainter.stillAt / 60) : clock, a: s.a, b: s.b, kid: s.kid)
        .paint(_c, Size(wide, high));
    _c.restore();
  }

  // Their house, popping up out of the ground like a building.
  void _house(List<String> rows) {
    final grow = still ? 1.0 : Curves.easeOutBack.transform(_part(.15, .65));
    if (grow <= 0) return;
    final box = Size(_w * .8, math.min(_u * 1.35, _w * .68)), foot = Offset(_w * .5, _g - _u * .16);
    _c
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(2 - grow.clamp(0.0, 1.0), grow)
      ..translate(-box.width / 2, -box.height);
    _c.drawOval(Rect.fromCenter(center: Offset(box.width / 2, box.height), width: box.width * .72, height: _u * .16),
        Paint()..color = const Color(0x33000000));
    HomeHousePainter(rows: rows, band: cast.band).paint(_c, box);
    _c.restore();
  }

  void _backdrop(_Country c) {
    final horizon = _g - _u * .5;
    _c.drawRect(
        Rect.fromLTRB(-20, -20, _w + 20, _h + 20),
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.sky, c.low])
              .createShader(Rect.fromLTRB(0, 0, _w, horizon)));
    // Clouds going slowly by.
    for (final (y, from, k) in const [(.4, .12, 1.5), (.52, .6, 1.0), (.3, .85, 1.2)]) {
      final x = ((from + _t / 60) % 1.0) * (_w + 200) - 100, at = Offset(x, _g * y);
      final p = Paint()..color = Colors.white.withOpacity(.8);
      for (final (dx, dy, r) in const [(-22.0, 4.0, 13.0), (0.0, 0.0, 19.0), (22.0, 4.0, 14.0), (8.0, 8.0, 15.0)]) {
        _c.drawCircle(at + Offset(dx, dy) * k, r * k, p);
      }
    }
    if (cast.thing case final thing?) _rays(thing);
    // (The last one is the ground they stand on.)
    void hill(double x, double top, double wide, Color color) {
      final oval = Rect.fromLTWH(_w * x - _w * wide / 2, _g - _u * top, _w * wide, _h * 1.4);
      _c.drawOval(oval, Paint()..color = color);
      _ground = Path()..addOval(oval);
    }

    _ground = Path()..addRect(Rect.fromLTRB(-20, _g - _u * .28, _w + 20, _h + 20));
    switch (cast.band) {
      case Band.sunnyShore || Band.deep:
        // The sea up to the sky, and sand to stand on.
        final top = _g - _u * .95;
        _c.drawRect(
            Rect.fromLTRB(-20, top, _w + 20, _h),
            Paint()
              ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.far, c.mid])
                  .createShader(Rect.fromLTRB(0, top, _w, _g)));
        final glint = Paint()
          ..color = Colors.white.withOpacity(.55)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 9; i++) {
          final x = _w * ((i * .37 + .04) % 1) + 6 * _wave(4, i * .3), y = top + _u * (.1 + .05 * i);
          _c.drawLine(Offset(x, y), Offset(x + 16 + i * 2, y), glint);
        }
        final foam = _u * .52 + 3 * _wave(5);
        _c.drawOval(Rect.fromLTWH(-_w * .5, _g - foam - 6, _w * 2, _h), Paint()..color = Colors.white.withOpacity(.8));
        hill(.5, .5, 2.0, c.near);
      case Band.echoMountains || Band.northPeak when c.trees.isNotEmpty:
        // Peaks with snow on top.
        for (final (x, high, wide) in const [(.12, 2.1, .62), (.5, 1.7, .6), (.88, 2.3, .66)]) {
          final foot = _g - _u * .3, top = Offset(_w * x, foot - _u * high), half = _w * wide / 2;
          final peak = Path()
            ..moveTo(top.dx - half, foot)
            ..lineTo(top.dx, top.dy)
            ..lineTo(top.dx + half, foot)
            ..close();
          _c.drawPath(peak, Paint()..color = c.far);
          _c.drawPath(
              Path()
                ..moveTo(top.dx, top.dy)
                ..lineTo(top.dx + half * .36, top.dy + _u * high * .36)
                ..lineTo(top.dx + half * .12, top.dy + _u * high * .28)
                ..lineTo(top.dx - half * .06, top.dy + _u * high * .4)
                ..lineTo(top.dx - half * .2, top.dy + _u * high * .27)
                ..lineTo(top.dx - half * .36, top.dy + _u * high * .36)
                ..close(),
              Paint()..color = Colors.white);
        }
        hill(.2, .75, 1.7, c.mid);
        hill(.5, .5, 2.6, c.near);
      case Band.cloudCap || Band.northPeak:
        // Up here the ground is cloud.
        for (final (row, top, r, color) in [(0, .85, .34, c.far), (1, .6, .36, c.mid), (2, .3, .42, c.near)]) {
          for (var i = -1; i < 7; i++) {
            _c.drawCircle(Offset(_w * (i / 5 + row * .09) + 3 * _wave(7, i * .2 + row * .4), _g - _u * (top - r)), _u * r * (1 + (i % 3) * .1),
                Paint()..color = color);
          }
          _c.drawRect(Rect.fromLTRB(-20, _g - _u * (top - r), _w + 20, _h + 20), Paint()..color = color);
        }
      default:
        hill(.05, 1.25, 1.3, c.far);
        hill(.95, 1.1, 1.3, c.far);
        if (cast.band == Band.ribbonRiver) {
          _c.drawRect(Rect.fromLTRB(-20, _g - _u * .72, _w + 20, _h), Paint()..color = WColors.hillMid);
          _c.drawRect(Rect.fromLTRB(-20, _g - _u * .66, _w + 20, _h), Paint()..color = c.mid);
          final glint = Paint()
            ..color = Colors.white.withOpacity(.6)
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round;
          for (var i = 0; i < 7; i++) {
            final x = (_w + 60) * ((i * .29 + _t * .03) % 1) - 30;
            _c.drawLine(Offset(x, _g - _u * (.62 - .025 * i)), Offset(x + 20, _g - _u * (.62 - .025 * i)), glint);
          }
        } else {
          hill(.5, .85, 2.4, c.mid);
        }
        hill(.5, .5, 3.0, c.near);
    }
    for (final (pic, x, k) in bare ? const <(String, double, double)>[] : c.trees) {
      final foot = Offset(_w * x, _g - _u * .36);
      paintUnderSky(_c, Rect.fromLTRB(-20, -20, _w + 20, _h + 20), horizon,
          () => paintTownThing(_c, pic, foot, _u * .85 * k, lean: still ? 0 : .012 * _wave(4, x)),
          ground: _ground);
    }
  }

  // Where the building stands, and how big: as big as fits beside whoever tells
  // of it (a tall one goes up).
  (Offset, double, Rect)? _place(NewsThing thing) {
    final box = townThingBox(thing.pic);
    if (box == null) return null;
    final px = math.min(_w * .72 / box.width, math.min(_g * .42, _u * 1.9) / -box.top);
    final x = cast.actors.length > 1 ? .5 : .66;
    return (Offset(_w * x - box.center.dx * px * .55, _g - _u * .2), px, box);
  }

  // Light from behind it, turning slowly and fading out up in the sky.
  void _rays(NewsThing thing) {
    final place = _place(thing);
    if (place == null) return;
    final (foot, px, box) = place;
    final mid = foot.translate(0, box.top * px * .5), far = _w * .95, on = still ? 1.0 : _part(.5, .8);
    final paint = Paint()
      ..shader = RadialGradient(colors: [
        const Color(0xFFFFF3B8).withOpacity(.75 * on),
        const Color(0xFFFFF3B8).withOpacity(.4 * on),
        const Color(0x00FFF3B8),
      ], stops: const [0, .5, 1]).createShader(Rect.fromCircle(center: Offset.zero, radius: far));
    _c
      ..save()
      ..translate(mid.dx, mid.dy)
      ..rotate(_t * .12);
    for (var i = 0; i < 10; i++) {
      _c
        ..rotate(math.pi / 5)
        ..drawPath(
            Path()
              ..moveTo(0, 0)
              ..lineTo(far, -far * .15)
              ..lineTo(far, far * .15)
              ..close(),
            paint);
    }
    _c.restore();
  }

  // It pops up out of the ground, in a cloud of dust.
  void _building(NewsThing thing) {
    final place = _place(thing);
    if (place == null) return;
    final (foot, px, box) = place;
    final grow = still ? 1.0 : Curves.easeOutBack.transform(_part(.15, .65));
    if (grow <= 0) return;
    _c
      ..save()
      ..translate(foot.dx, foot.dy)
      ..scale(2 - grow.clamp(0.0, 1.0), grow)
      ..translate(-foot.dx, -foot.dy);
    paintUnderSky(_c, Rect.fromLTRB(-20, -20, _w + 20, _h + 20), _g - _u * .5, () => paintTownBuilding(_c, thing.pic, foot, px, _t),
        ground: _ground);
    _c.restore();
    final dust = _part(.2, 1.0);
    if (!still && dust > 0 && dust < 1) {
      for (var i = 0; i < 12; i++) {
        final a = math.pi * (i / 11), far = box.width * px * (.3 + .28 * Curves.easeOut.transform(dust));
        _c.drawCircle(foot + Offset(math.cos(a) * far, -math.sin(a) * _u * .16 * dust), _u * (.06 + .09 * dust) * (1 + (i % 3) * .3),
            Paint()..color = Colors.white.withOpacity(.75 * (1 - dust)));
      }
    }
  }

  void _actor(NewsActor a) {
    // Before a house or a building of theirs they are smaller, so it shows.
    final u = _u * (cast.actors.length > 1 && (cast.house != null || cast.thing != null) ? .8 : 1);
    final speaking = a.x == cast.speakerX;
    var x = a.x, hop = 0.0, pose = 'idle_f', mirror = a.mirror;
    String? held;
    String frame(String name, int n, double every) => '$name${((_t / every) % 1 * n).floor()}';
    // They bounce as they start to talk.
    final chatter = speaking && _t < 1.5 && !still ? .07 * math.sin(_t * 9).abs() : 0.0;
    // Walks [from] off the picture to their place.
    bool walking(double from, double until) {
      if (still || _t >= until) return false;
      final way = (a.x - from) * _w / _u, k = _t / until;
      x = from + (a.x - from) * k;
      mirror = way < 0;
      pose = 'walk_s${((way.abs() * k) / TownLife.cycle * 12).floor() % 12}';
      return true;
    }

    switch (a.act) {
      case NewsAct.talk:
        pose = _t % 6 < 1.7 ? frame('wave_f', 4, .8) : 'idle_f';
        hop = chatter;
      case NewsAct.listen:
        break;
      case NewsAct.think:
        pose = _t % 5 < 3 ? 'ear_f${1 + (_t * 2).floor() % 3}' : 'idle_f';
        hop = chatter;
      case NewsAct.wave:
        pose = _t % 5 < 3.4 ? frame('wave_f', 4, .8) : 'idle_f';
        hop = chatter;
      case NewsAct.cheer:
        final glad = _t % 5 < 2.6 && _t > .3;
        pose = a.held != null ? 'hold_q' : glad ? 'cheer_f${1 + (_t * 5).floor() % 3}' : 'idle_f';
        hop = glad && !still ? .12 * math.sin(_t * 7).abs() : 0;
        held = a.held;
      case NewsAct.comeIn:
        if (!walking(1.25, 1.5)) {
          pose = _t % 5 < 3.6 ? frame('wave_f', 4, .8) : 'idle_f';
        }
      case NewsAct.give:
        held = _t < 1.15 && !still ? a.held : null;
        if (!walking(-.22, 1.0)) pose = _t < 1.15 ? 'hold_q' : _t % 5 < 3 ? 'cheer_f${1 + (_t * 4).floor() % 3}' : 'idle_f';
        if (pose == 'hold_q' || pose.startsWith('walk')) break;
        hop = still ? 0 : .06 * math.sin(_t * 6).abs();
      case NewsAct.get:
        final has = still || _t > 1.15;
        held = has ? a.held : null;
        pose = has ? 'hold_q' : 'idle_f';
        hop = has && _t < 4 && !still ? .13 * math.sin(_t * 7).abs() : 0;
      case NewsAct.sit:
        pose = frame('rest_f', 3, 1.4);
      case NewsAct.dance:
        pose = 'dance_f${((_t * 4 + (a.mirror ? 4 : 0))).floor() % 8}';
        hop = still ? 0 : .09 * math.sin(_t * 2 * math.pi).abs();
        x += .02 * _wave(3);
    }
    final v = a.who;
    final w = TownWalker.standing(TownFolk(id: v.id, name: v.name, best: v.bestFriend), pose: pose, hop: hop)
      ..mirror = mirror
      ..held = held;
    // On the rug they cast no shadow of their own.
    if (a.act == NewsAct.sit) w.perch = (thing: 0, x: 0, y: 0, z: 0);
    paintTownPerson(_c, GlobeArt.loaded!.life, w, Offset(_w * x, _g + (a.act == NewsAct.sit ? _u * .06 : 0)), u, _t);
  }

  void _heart(Offset at, double r, double opacity) {
    final p = Path()
      ..moveTo(at.dx, at.dy + r)
      ..cubicTo(at.dx - r * 1.7, at.dy - r * .1, at.dx - r * .9, at.dy - r * 1.25, at.dx, at.dy - r * .4)
      ..cubicTo(at.dx + r * .9, at.dy - r * 1.25, at.dx + r * 1.7, at.dy - r * .1, at.dx, at.dy + r)
      ..close();
    _c.drawPath(p, Paint()..color = const Color(0xFFE2557A).withOpacity(opacity));
    _c.drawCircle(at.translate(-r * .45, -r * .4), r * .17, Paint()..color = Colors.white.withOpacity(.75 * opacity));
  }

  // Up from between them.
  void _hearts() {
    final from = Offset(_w * .5, _g - _u * (cast.actors.length > 1 ? .55 : 1.0));
    for (var i = 0; i < 4; i++) {
      final k = (_t / 3 + i / 4) % 1.0;
      _heart(from + Offset(math.sin(k * 5 + i * 2) * _u * .16, -k * _u * .95), _u * (.05 + k * .05),
          k < .15 ? k / .15 : 1 - ((k - .55) / .45).clamp(0.0, 1.0));
    }
  }

  void _notes() {
    for (var i = 0; i < 5; i++) {
      final k = (_t / 3.4 + i / 5) % 1.0, side = i.isEven ? -1.0 : 1.0, r = _u * .075;
      final at = Offset(_w * .5 + side * _w * (.05 + k * .22), _g - _u * (.95 + k * .7) + math.sin(k * 9) * 5);
      final p = Paint()..color = WColors.ink.withOpacity(k < .15 ? k / .15 : 1 - ((k - .6) / .4).clamp(0.0, 1.0));
      _c
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(.18 * math.sin(_t * 2 + i))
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
  }

  // Bits of coloured paper, thrown up once and floating down.
  void _confetti() {
    final t = _t - .55;
    if (still || t < 0 || t > 5) return;
    final r = math.Random(12);
    const colors = [WColors.sun, WColors.coral, WColors.sky, WColors.lilac, Color(0xFFE2557A), WColors.leaf];
    for (var i = 0; i < 46; i++) {
      final side = r.nextBool() ? 1.0 : -1.0, vx = side * r.nextDouble() * _w * .5, up = _u * (2.2 + r.nextDouble() * 2.4);
      final slow = math.min(t, .8 + (t - .8) * .28 + 0);
      final y = _g - _u * .6 - up * math.sin(math.min(slow, .8) / .8 * math.pi / 2) + (t > .8 ? _u * (.5 + r.nextDouble() * .4) * (t - .8) : 0);
      final x = _w * .55 + vx * (1 - math.exp(-2.2 * t)) + 8 * math.sin(t * 3 + i);
      if (y > _g + 10) continue;
      _c
        ..save()
        ..translate(x, y)
        ..rotate(t * (2 + r.nextDouble() * 4) + i)
        ..scale(1, .35 + .65 * math.cos(t * 6 + i).abs())
        ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -3.5, 10, 7), const Radius.circular(1.5)),
            Paint()..color = colors[i % colors.length].withOpacity((1 - (t - 3.6) / 1.4).clamp(0.0, 1.0)))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(NewsPainter oldDelegate) => oldDelegate.cast != cast || oldDelegate.low != low || oldDelegate.still != still;
}

/// Whether there is a picture called [pic].
bool hasNewsPicture(String pic) => townThingBox(pic) != null;

/// One of the town's pictures, as big as fits.
class NewsThingPainter extends CustomPainter {
  const NewsThingPainter(this.pic, {this.building = false});
  final String pic;

  /// With what moves on it: the mill's wheel.
  final bool building;

  @override
  void paint(Canvas canvas, Size size) {
    final box = townThingBox(pic);
    if (box == null) return;
    var px = math.min(size.width / box.width, size.height / box.height);
    var foot = size.center(Offset.zero) - box.center * px;
    // (The kite and the balloon fly high above their ground.)
    if (building && (pic == 'kite' || pic == 'balloon')) {
      px *= .46;
      foot = Offset(size.width * (pic == 'kite' ? .4 : .5), size.height - box.bottom * px);
    }
    building ? paintTownBuilding(canvas, pic, foot, px, 0) : paintTownThing(canvas, pic, foot, px);
  }

  @override
  bool shouldRepaint(NewsThingPainter oldDelegate) => oldDelegate.pic != pic;
}
