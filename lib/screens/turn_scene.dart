import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../game/letter_tile.dart';
import '../fair/turn_news.dart';
import '../fair/tug_of_words.dart' show kTugGoal;
import '../letterra/globe_art.dart';
import '../letterra/globe_painter.dart';
import '../letterra/globe_view.dart';
import '../letterra/planet.dart';
import '../letterra/planet_data.dart';
import '../letterra/port.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../play/hung_drawings.dart' show DrawPicture;
import '../play/play_turn.dart' show PlayKind, PlayTurn;
import '../play/play_widgets.dart' show HenPicture;
import '../play/round_game.dart' show PassRound;
import '../play/round_widgets.dart' show PassPicture, WhoPicture;
import '../ui/tokens.dart';

// Someone took their turn in a game with you (Ryan, 2026-12-21; boards
// GC1-GC5): Home's planet turns to the sea between your two villages and their
// turn comes over from their pier (a rope they heave on, a postcard, planks
// for your bridge), then a card asks: now, or later? Later sends it into the
// Today bar and turns back Home. Nothing stays on the planet afterwards.

class TurnScene extends StatefulWidget {
  const TurnScene({
    super.key,
    required this.news,
    required this.data,
    required this.theirSlot,
    required this.me,
    required this.skyHeight,
    required this.turning,
    required this.reduceMotion,
    required this.alive,
    required this.badge,
    required this.onCover,
    required this.onPull,
    required this.onHome,
    required this.onDone,
  });

  final TurnNews news;
  final PlanetData data;
  final int theirSlot;
  final Player me;

  /// How tall Home's planet picture is, so the scene starts and ends on it.
  final double skyHeight;

  /// Home's planet turns by itself: the camera leaves from and comes back to
  /// wherever that is.
  final bool turning;
  final bool reduceMotion;

  /// The rope and flag sway while the card waits (off in tests).
  final bool alive;

  /// Where the Today bar is on the screen.
  final Offset? Function() badge;

  /// True while nothing of Home shows through, so Home needn't be drawn.
  final ValueChanged<bool> onCover;

  /// Now (the scene stays until the round has opened over it).
  final VoidCallback onPull;

  /// Later: Home's bars may come back.
  final VoidCallback onHome;

  /// Later: all wound up.
  final VoidCallback onDone;

  @override
  State<TurnScene> createState() => _TurnSceneState();
}

class _TurnSceneState extends State<TurnScene> with TickerProviderStateMixin {
  static const _heaveMs = 420;
  static const _outMs = 2300;

  /// When each heave, or plank, lands (ms).
  late final List<int> _beats = switch (widget.news) {
    TugNews(theirPull: > 0) => const [3300, 3950, 4600],
    BridgeNews n => [for (var i = 0; i < n.laid; i++) 3300 + i * (n.laid > 3 ? 1950 ~/ n.laid : 650)],
    _ => const [],
  };

  /// Something flies over: a postcard, or the word they made.
  late final bool _flies = widget.news is PostNews || widget.news is SlideNews || widget.news is PlayNews || widget.news is RoundNews;

  /// The card comes up after the last beat (the postcard has none).
  late final int _cardAt = _flies ? 3300 : (_beats.isEmpty ? 3300 : _beats.last + 500);
  late final int _inMs = _cardAt + 500;

  late final AnimationController _in = AnimationController(vsync: this, duration: Duration(milliseconds: _inMs))
    ..addListener(() {
      _sounds();
      _cover();
    });
  late final AnimationController _out = AnimationController(vsync: this, duration: const Duration(milliseconds: _outMs))
    ..addListener(() {
      _cover();
      if (!_home && _out.value > 0.5) {
        _home = true;
        widget.onHome();
      }
    });
  late final AnimationController _sway = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  // The planet is one picture while the camera stands still.
  final _still = SnapshotController();
  bool _covering = false;
  bool _home = false, _leaving = false, _pulling = false;
  int _heard = 0;

  late final Set<int> _empty = kAllHarbors.difference(widget.data.takenSlots);
  late final Offset _mine = _pier(widget.data.mySlot), _theirs = _pier(widget.theirSlot);

  // (lon, lat) of a village's pier.
  Offset _pier(int slot) {
    final v = widget.data.villages.where((v) => v.slot == slot).firstOrNull;
    final cell = portFor(slot, v?.letters.keys ?? const []).pier[2];
    final s = boardToSphere(cell ~/ kPlanetBoard + 0.5, cell % kPlanetBoard + 0.5);
    return Offset(s.lon, s.lat);
  }

  @override
  void initState() {
    super.initState();
    if (widget.reduceMotion) {
      _heard = 99;
      _in.value = 1;
    } else {
      _in.forward();
      if (widget.alive) _sway.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _out.dispose();
    _sway.dispose();
    _still.dispose();
    super.dispose();
  }

  void _cover() {
    if (widget.reduceMotion) return;
    final now = _in.value * _inMs >= 250 && _out.value * _outMs < 1850;
    if (now == _covering) return;
    _covering = now;
    widget.onCover(now);
  }

  void _sounds() {
    final ms = _in.value * _inMs;
    final cues = [
      (500.0, Sfx.whoosh),
      (2150.0, Sfx.whoosh),
      if (_flies) (2900.0, Sfx.tap),
      for (final h in _beats) (h + 120.0, Sfx.clack),
    ];
    while (_heard < cues.length && ms >= cues[_heard].$1) {
      playSfx(context, cues[_heard].$2);
      _heard++;
    }
  }

  // A tap goes straight to the card.
  void _skip() {
    if (_in.isCompleted || _leaving) return;
    _heard = 99;
    _in.value = 1;
  }

  void _pull() {
    if (_pulling || _leaving) return;
    setState(() => _pulling = true);
    widget.onPull();
  }

  void _later() {
    if (_leaving || _pulling) return;
    setState(() => _leaving = true);
    if (widget.reduceMotion) {
      widget.onDone();
      return;
    }
    playSfx(context, Sfx.whoosh);
    _out.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  static double _part(double ms, double from, double to, Curve curve) =>
      curve.transform(((ms - from) / (to - from)).clamp(0.0, 1.0).toDouble());

  // How far through [from]..[to] (ms) the way in, or the way out, is.
  double _t(double from, double to, [Curve curve = Curves.linear]) => _part(_in.value * _inMs, from, to, curve);
  double _o(double from, double to, [Curve curve = Curves.linear]) => _part(_out.value * _outMs, from, to, curve);

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) _in.isCompleted ? _later() : _skip();
      },
      child: GestureDetector(
        key: const ValueKey('turn-scene'),
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        // (No swiping to the other pages meanwhile.)
        onHorizontalDragStart: (_) {},
        child: LayoutBuilder(
          builder: (context, box) => AnimatedBuilder(
            animation: Listenable.merge([_in, _out, _sway]),
            builder: (context, _) => _picture(context, box.biggest),
          ),
        ),
      ),
    );
  }

  Widget _picture(BuildContext context, Size size) {
    final d = widget.data;
    final turn = lonDelta(slotAngle(d.mySlot), slotAngle(widget.theirSlot));
    final apart = turn.abs();
    final cam = _t(300, 1700, Curves.easeInOutCubic) * (1 - _o(450, 1500, Curves.easeInOutCubic));
    final home = GlobeView.homeLon(d.mySlot, turning: widget.turning && !widget.reduceMotion);
    final mid = slotAngle(d.mySlot) + turn / 2;
    // Neighbours are seen from close by, far ends of the planet from further.
    final near = apart < 1 ? 1.45 : apart < 2 ? 1.12 : 1.0;
    final lon = wrapLon(home + lonDelta(home, mid) * cam);
    final lat = kGlobeHomeLat + (0.16 - kGlobeHomeLat) * cam;
    final zoom = 1 + (near - 1) * cam;
    final globe = Size(size.width, widget.skyHeight + (size.height - widget.skyHeight) * cam);
    _still.allowSnapshotting = cam == 1 && !widget.reduceMotion;
    final proj = GlobeProjection(size: globe, centerLon: lon, centerLat: lat, zoom: zoom);
    // Round the back of the planet: the rope ends at the edge you can see.
    Offset at(Offset pier) => proj.project(pier.dy, mid + lonDelta(mid, pier.dx).clamp(-1.05, 1.05)).p;
    final mine = at(_mine), theirs = at(_theirs);

    // Three heaves, each a third of the way, with a little give after it; or
    // a plank laid at each beat.
    final news = widget.news;
    var pulled = 0.0, strain = 0.0;
    final laid = <double>[];
    for (final h in _beats) {
      final k = _t(h.toDouble(), (h + _heaveMs).toDouble());
      pulled += Curves.easeOutBack.transform(k) / _beats.length;
      laid.add(k);
      if (k > 0 && k < 1) strain = math.sin(k * math.pi);
    }
    if (news is! TugNews) strain = 0;
    final squares = news is TugNews ? news.before + (news.after - news.before) * pulled : 0.0;
    final wind = _o(0, 700, Curves.easeInCubic);
    final swayAt = _sway.value * 2 * math.pi;
    final badge = widget.badge() ?? Offset(size.width - 46, size.height - 190);
    final rope = _Rope(
      from: Offset.lerp(theirs, badge, wind)!,
      to: Offset.lerp(mine, badge, wind)!,
      thrown: _t(2150, 2900, Curves.easeInOut),
      tight: _t(2900, 3200) * 0.35 + pulled.clamp(0.0, 1.0) * 0.45 + strain * 0.2,
      flag: 0.5 + squares / kTugGoal * 0.3,
      flagShown: _t(2850, 3150, Curves.easeOutBack) * (1 - wind),
      size: 1 - wind * 0.85,
      sway: math.sin(swayAt * 2),
    );

    Widget marker(Player p, Offset pier, double shown, double lean, String key) {
      final s = shown * (1 - _o(0, 350, Curves.easeIn));
      if (s <= 0) return const SizedBox.shrink();
      const w = 66.0, h = 84.0;
      final x = pier.dx.clamp(w / 2 + 8, size.width - w / 2 - 8).toDouble();
      return Positioned(
        left: x - w / 2,
        top: pier.dy - h - 6,
        width: w,
        height: h,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..scale(s, s)
            ..rotateZ(lean),
          child: _Marker(key: ValueKey(key), player: p),
        ),
      );
    }

    // They lean away as they heave, and you are tugged after them.
    final side = theirs.dx < mine.dx ? -1.0 : 1.0;
    final saved = _o(700, 1000) * (1 - _o(2000, 2300));
    return Opacity(
      opacity: widget.reduceMotion ? 1 : _t(0, 250) * (1 - _o(1900, 2300)),
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: kGlobeSkyLow)),
          Positioned(
            left: 0,
            top: 0,
            width: globe.width,
            height: globe.height,
            child: SnapshotWidget(
              controller: _still,
              child: CustomPaint(
                painter: GlobePainter(
                  centerLon: lon,
                  centerLat: lat,
                  zoom: zoom,
                  villages: d.villages,
                  takenSlots: kAllHarbors,
                  emptyHarbors: _empty,
                  isHushed: d.isHushed,
                  showTags: false,
                  art: GlobeArt.loaded,
                  detail: cam < 1 ? GlobeDetail.coarse : GlobeDetail.fine,
                ),
              ),
            ),
          ),
          if (news is TugNews && rope.thrown > 0 && wind < 1)
            Positioned.fill(child: CustomPaint(painter: _RopePainter(rope))),
          if (news is BridgeNews && wind < 1)
            Positioned.fill(
              child: CustomPaint(
                painter: _PlanksPainter(_Planks(
                  from: Offset.lerp(mine.dx < theirs.dx ? mine : theirs, badge, wind)!,
                  to: Offset.lerp(mine.dx < theirs.dx ? theirs : mine, badge, wind)!,
                  length: news.bridge.length,
                  before: news.bridge.planks.length - news.laid,
                  laid: laid,
                  shown: _t(2150, 2700, Curves.easeOut),
                  size: 1 - wind * 0.85,
                )),
              ),
            ),
          if (_flies && wind < 1 && _t(2150, 2160) > 0)
            _postcard(news, theirs, mine, Offset.lerp(Offset((mine.dx + side * 88).clamp(56.0, size.width - 56), mine.dy - 64), badge, wind)!, 1 - wind * 0.8,
                swayAt, _t(2150, 2900)),
          marker(news.partner, theirs, _t(1600, 2000, Curves.easeOutBack),
              side * (strain * 0.3 + math.sin(swayAt) * 0.02), 'turn-scene-them'),
          marker(widget.me, mine, _t(2750, 3150, Curves.easeOutBack), side * strain * 0.16 - math.sin(swayAt) * 0.02,
              'turn-scene-me'),
          if (news is TugNews && strain > 0.05 && !_leaving)
            Positioned(
              left: (theirs.dx - 60).clamp(8.0, size.width - 128).toDouble(),
              top: math.max(24, theirs.dy - 142),
              width: 120,
              child: Transform.scale(scale: 0.8 + 0.3 * strain, child: const _Heave()),
            ),
          if (saved > 0)
            Positioned(right: 16, top: badge.dy - 78, child: Opacity(opacity: saved, child: const _Saved())),
          if (_in.value * _inMs >= _cardAt && _o(0, 350) < 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FractionalTranslation(
                translation: Offset(
                    0, 1 - _t(_cardAt.toDouble(), _inMs.toDouble(), Curves.easeOutCubic) + _o(0, 350, Curves.easeInCubic)),
                child: _Card(news: news, onPull: _pull, onLater: _later),
              ),
            ),
        ],
      ),
    );
  }
}

extension on _TurnSceneState {
  /// The postcard flies over in an arc, [flight] 0..1, and lands at [rest].
  Widget _postcard(TurnNews news, Offset from, Offset to, Offset rest, double size, double swayAt, double flight) {
    final k = Curves.easeInOut.transform(flight);
    final span = (rest - from).distance;
    final at = Offset.lerp(from, rest, k)! - Offset(0, span * 0.6 * 4 * k * (1 - k)) - Offset(0, 40 * (1 - k));
    final tilt = flight < 1 ? (1 - k) * 2.4 + math.sin(k * 9) * 0.2 : math.sin(swayAt) * 0.06 - 0.08;
    final s = (0.55 + 0.45 * k) * size;
    return Positioned(
      left: at.dx - 46,
      top: at.dy - 34,
      width: 92,
      height: 68,
      child: Transform.rotate(angle: tilt, child: Transform.scale(scale: s, child: switch (news) {
          SlideNews n => _WordCard(n.slide.lastWord),
          PlayNews(turn: PlayTurn(kind: PlayKind.hen)) => const HenPicture(size: 68),
          PlayNews _ => const DrawPicture(size: 68),
          RoundNews(round: PassRound()) => const FittedBox(child: PassPicture()),
          RoundNews _ => const FittedBox(child: WhoPicture()),
          _ => const _Postcard(),
        })),
    );
  }
}

/// The word they slid down to, in tiles.
class _WordCard extends StatelessWidget {
  const _WordCard(this.word);
  final String word;

  @override
  Widget build(BuildContext context) => FittedBox(
        key: const ValueKey('turn-scene-word'),
        child: Row(children: [
          for (final l in word.split(''))
            Padding(padding: const EdgeInsets.all(1), child: SizedBox.square(dimension: 34, child: LetterTile(letter: l))),
        ]),
      );
}

/// A postcard: a picture on the front, a stamp in the corner.
class _Postcard extends StatelessWidget {
  const _Postcard();

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('turn-scene-postcard'),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: WColors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          boxShadow: const [BoxShadow(color: Color(0x553B2A1E), blurRadius: 8, offset: Offset(0, 5))],
        ),
        child: Stack(children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [WColors.skyTint, WColors.sky, WColors.leaf],
                  stops: [0, 0.55, 0.56],
                ),
              ),
              child: const Icon(Icons.wb_sunny_rounded, color: WColors.sun, size: 24),
            ),
          ),
          Positioned(
            right: 2,
            top: 2,
            child: Container(
              width: 16,
              height: 19,
              decoration: BoxDecoration(
                color: WColors.coral,
                border: Border.all(color: WColors.white, width: 2),
              ),
            ),
          ),
        ]),
      );
}

/// How the bridge stands just now, from the left pier to the right.
@immutable
class _Planks {
  const _Planks({
    required this.from,
    required this.to,
    required this.length,
    required this.before,
    required this.laid,
    required this.shown,
    required this.size,
  });

  final Offset from, to;
  final int length;

  /// Planks already there, and how far each new one has dropped in (0..1).
  final int before;
  final List<double> laid;

  /// The empty bridge appearing, 0..1.
  final double shown;
  final double size;

  Offset at(double k) {
    final span = (to - from).distance;
    return Offset.lerp(from, to, k)! - Offset(0, span * 0.16 * 4 * k * (1 - k) * size);
  }

  bool same(_Planks o) =>
      o.from == from &&
      o.to == to &&
      o.before == before &&
      listEquals(o.laid, laid) &&
      o.shown == shown &&
      o.size == size;
}

class _PlanksPainter extends CustomPainter {
  const _PlanksPainter(this.b);
  final _Planks b;

  @override
  void paint(Canvas canvas, Size size) {
    if (b.shown <= 0) return;
    final s = math.max(0.35, b.size);
    final edge = Paint()
      ..color = WColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 * s;
    // The two ropes it hangs from.
    final rails = Path()..addPolygon([for (var i = 0; i <= 30; i++) b.at(i / 30 * b.shown)], false);
    canvas.drawPath(
        rails.shift(Offset(0, -14 * s)),
        Paint()
          ..color = const Color(0xFF9A6630)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 4 * s);
    final step = 1 / b.length;
    final w = (b.to - b.from).distance * step * 0.86;
    for (var i = 0; i < b.length; i++) {
      final k = (i + 0.5) * step;
      if (k > b.shown) break;
      final c = b.at(k), dir = b.at(k + 0.01) - b.at(k - 0.01);
      final fresh = i - b.before;
      final drop = fresh < 0 ? 1.0 : (fresh < b.laid.length ? b.laid[fresh] : 0.0);
      canvas
        ..save()
        ..translate(c.dx, c.dy - (drop > 0 ? (1 - Curves.easeOutBack.transform(drop)) * 60 * s : 0))
        ..rotate(math.atan2(dir.dy, dir.dx));
      final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: 22 * s), Radius.circular(4 * s));
      if (drop > 0) {
        final face = Paint()..color = Color.lerp(const Color(0xFFE9B872), const Color(0xFFC98B47), (i % 3) / 2)!;
        canvas
          ..drawRRect(r.shift(Offset(0, 4 * s)), Paint()..color = const Color(0x402B1A0E))
          ..drawRRect(r, face)
          ..drawRRect(r, edge)
          ..drawLine(Offset(-w * 0.3, -3 * s), Offset(w * 0.25, -3 * s),
              Paint()
                ..color = const Color(0x55FFFFFF)
                ..strokeWidth = 2 * s);
      } else {
        canvas.drawRRect(
            r,
            Paint()
              ..color = const Color(0x88FFFFFF)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2 * s);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PlanksPainter oldDelegate) => !b.same(oldDelegate.b);
}

/// A person's round badge on a pin over their pier.
class _Marker extends StatelessWidget {
  const _Marker({super.key, required this.player});
  final Player player;

  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.topCenter, children: [
        const Positioned(bottom: 0, child: CustomPaint(size: Size(26, 24), painter: _PinPainter())),
        Container(
          width: 66,
          height: 66,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: WColors.white,
            shape: BoxShape.circle,
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            boxShadow: const [BoxShadow(color: Color(0x403B2A1E), blurRadius: 8, offset: Offset(0, 4))],
          ),
          child: PlayerAvatar(player: player, size: 54),
        ),
      ]);
}

class _PinPainter extends CustomPainter {
  const _PinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas
      ..drawPath(p, Paint()..color = WColors.white)
      ..drawPath(
          p,
          Paint()
            ..color = WColors.ink
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = WSize.outlineSmall);
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) => false;
}

class _Heave extends StatelessWidget {
  const _Heave();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: WColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: WColors.ink, width: WSize.outline),
            boxShadow: wLip(WSize.lipSmall),
          ),
          child: Text('Heave!',
              textScaler: TextScaler.noScaling, style: WText.button.copyWith(color: WColors.ink)),
        ),
      );
}

class _Saved extends StatelessWidget {
  const _Saved();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: WColors.ink, borderRadius: BorderRadius.circular(WSize.radiusChip)),
        child: Text('Saved for later',
            textScaler: TextScaler.noScaling, style: WText.buttonSmall.copyWith(color: WColors.white)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.news, required this.onPull, required this.onLater});
  final TurnNews news;
  final VoidCallback onPull, onLater;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('turn-scene-card'),
      padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + MediaQuery.viewPaddingOf(context).bottom),
      decoration: const BoxDecoration(
        color: WColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [BoxShadow(color: Color(0x443B2A1E), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            PlayerAvatar(player: news.partner, size: 54),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(news.headline, style: WText.heading.copyWith(fontSize: 24)),
                ),
                Text(news.game, style: WText.label),
              ]),
            ),
          ]),
          const SizedBox(height: WSize.gap3),
          Text(news.line, style: WText.body),
          const SizedBox(height: WSize.gap4),
          Row(children: [
            Expanded(
              child: ChunkyButton(
                key: const ValueKey('turn-scene-later'),
                label: 'Later',
                kind: ChunkyKind.secondary,
                expand: true,
                onPressed: onLater,
              ),
            ),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: ChunkyButton(
                key: const ValueKey('turn-scene-now'),
                label: news.now,
                expand: true,
                onPressed: onPull,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// How the rope hangs just now, from their pier to yours.
@immutable
class _Rope {
  const _Rope({
    required this.from,
    required this.to,
    required this.thrown,
    required this.tight,
    required this.flag,
    required this.flagShown,
    required this.size,
    required this.sway,
  });

  final Offset from, to;

  /// 0 still in their hands, 1 it has reached you.
  final double thrown;

  /// 0 hanging loose, 1 pulled straight.
  final double tight;

  /// Where the flag is on it: 0 at their end, 1 at yours.
  final double flag, flagShown;
  final double size, sway;

  Offset at(double k) {
    final span = (to - from).distance;
    // It flies over in an arc, then drops and hangs.
    final arc = -span * 0.5;
    final hang = span * (0.17 - 0.15 * tight) + sway * 2 * (1 - tight);
    final settle = Curves.easeInOut.transform(((thrown - 0.55) / 0.45).clamp(0.0, 1.0).toDouble());
    return Offset.lerp(from, to, k)! + Offset(0, (arc + (hang - arc) * settle) * 4 * k * (1 - k) * size);
  }

  bool same(_Rope o) =>
      o.from == from &&
      o.to == to &&
      o.thrown == thrown &&
      o.tight == tight &&
      o.flag == flag &&
      o.flagShown == flagShown &&
      o.size == size &&
      o.sway == sway;
}

class _RopePainter extends CustomPainter {
  const _RopePainter(this.rope);
  final _Rope rope;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 44;
    final pts = [for (var i = 0; i <= n; i++) rope.at(i / n * rope.thrown)];
    final path = Path()..addPolygon(pts, false);
    final s = math.max(0.35, rope.size);
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(path.shift(Offset(0, 9 * s)), line(const Color(0x2E1B3A4A), 11 * s))
      ..drawPath(path, line(WColors.ink, 14 * s))
      ..drawPath(path, line(const Color(0xFFD9A25F), 9 * s))
      ..drawPath(path.shift(Offset(0, -1.8 * s)), line(const Color(0xFFF1CB8E), 3 * s));
    // The twist of the strands.
    final strand = line(const Color(0xFF9A6630), 1.8 * s);
    for (final m in path.computeMetrics()) {
      for (var at = 6.0; at < m.length; at += 11 * s) {
        final t = m.getTangentForOffset(at);
        if (t == null) continue;
        final along = t.vector * 2.4 * s, across = Offset(-t.vector.dy, t.vector.dx) * 3.6 * s;
        canvas.drawLine(t.position - across - along, t.position + across + along, strand);
      }
    }
    if (rope.flagShown <= 0) return;
    final at = rope.at(rope.flag.clamp(0.04, 0.96).toDouble()), wave = rope.sway * 3, edge = line(WColors.ink, 3);
    final flag = Path()
      ..moveTo(-15, 2)
      ..lineTo(15, 2)
      ..quadraticBezierTo(12 + wave, 22, 13 + wave, 42)
      ..lineTo(wave, 33)
      ..lineTo(-13 + wave, 42)
      ..quadraticBezierTo(-12 + wave, 22, -15, 2)
      ..close();
    final knot =
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 34, height: 17), const Radius.circular(7));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(rope.flagShown)
      ..drawPath(flag, Paint()..color = WColors.brick)
      ..drawPath(flag, edge)
      ..drawRRect(knot, Paint()..color = const Color(0xFFE0604A))
      ..drawRRect(knot, edge)
      ..restore();
  }

  @override
  bool shouldRepaint(_RopePainter oldDelegate) => !rope.same(oldDelegate.rope);
}
