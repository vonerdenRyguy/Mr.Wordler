import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../fair/carnival.dart';
import '../ui/tokens.dart';
import '../village/decorations.dart' show Placed;
import 'globe_art.dart';
import 'globe_painter.dart';
import 'planet.dart';
import 'planet_data.dart';
import 'region_particles.dart';
import 'street.dart';
import 'tiny_town.dart';
import 'town_layer.dart';
import 'town_life.dart';
import '../villagers/villager_scenes.dart' show TownNews;

/// The sky behind the planet.
const kGlobeSky = Color(0xFFBFE6F5);

/// The painted sky's lowest colour, to carry on below the picture.
const kGlobeSkyLow = Color(0xFFFFDDB8);

/// The turning, zooming globe (spec-18): draws the planet, spins freely with a
/// drag to see the other villages, zooms with a pinch or the + / - buttons
/// (still on the curved surface, down to the village's own tiles), turns to
/// [focusSlot] with a short ease (instantly when [reduceMotion]), and gives
/// every village a tap area of at least 48 x 48 (with a label for screen
/// readers).
class GlobeView extends StatefulWidget {
  const GlobeView({
    super.key,
    required this.villages,
    required this.takenSlots,
    required this.focusSlot,
    required this.isHushed,
    this.onVillageTap,
    this.onTurn,
    this.reduceMotion = false,
    this.showTags = true,
    this.initialZoom = 1.0,
    this.showZoomButtons = true,
    this.carnival,
    this.zoomButtonsBottom = 8,
    this.alwaysPan = false,
    this.turning = false,
    this.onTap,
    this.glowCells = const [],
    this.onGlowTap,
    this.closeUp = false,
    this.initialCell,
    this.marks = const [],
    this.highlight = const {},
    this.starCell,
    this.starQuiet = false,
    this.drop,
    this.onStreetTap,
    this.folk = const {},
    this.news,
    this.overlay,
    this.zoomButtonsBottomFor,
    this.onEmptyHarborTap,
    this.needs = const [],
    this.needMarks = 1,
    this.teller,
    this.gifts = const [],
    this.helper,
    this.placing,
    this.onGroundTap,
  });

  /// The decoration you are finding a place for, and where the ground was
  /// tapped (column and row): while it is set nothing else can be tapped.
  final Placed? placing;
  final ValueChanged<Offset>? onGroundTap;

  /// Presents and keepsakes standing by buildings of your own village.
  final List<TownGift> gifts;

  /// The buildings of your own village where someone needs you.
  final List<TownNeed> needs;

  /// How many of [needs] get a ! over them at most. The others only have
  /// their villager standing there.
  final int needMarks;

  /// Whoever has news for you (screens/village_news.dart).
  final TownTeller? teller;

  /// Only this villager is about in your village, by the building they need a
  /// hand at.
  final TownHelper? helper;

  /// A tap on a harbor nobody lives at yet (a waiting shore).
  final void Function(int slot)? onEmptyHarborTap;

  /// The board square to start on.
  final int? initialCell;

  /// See [GlobePainter].
  final List<GroundMark> marks;
  final Set<int> highlight;
  final int? starCell;
  final bool starQuiet;
  final ({List<int> cells, double t})? drop;

  /// A tap down in the streets (from [kStreetZoom] up).
  final void Function(StreetHit hit)? onStreetTap;

  /// Who lives in each village (by its harbor). They walk about its town once
  /// you are near enough to see them.
  final Map<int, List<TownFolk>> folk;

  /// What the people of the harbor facing you have to talk about.
  final TownNews? news;

  /// What stands over the planet, rebuilt as the camera moves: the zoom and
  /// the board square in the middle of the view.
  final List<Widget> Function(GlobeProjection proj, int cell)? overlay;

  /// Where the zoom buttons go at each zoom (else [zoomButtonsBottom]).
  final double Function(double zoom)? zoomButtonsBottomFor;

  /// Zoom on down to the streets (spec-22 C).
  final bool closeUp;

  /// Board squares that glow with a star (spec-18b), through any fog.
  final List<int> glowCells;
  final ValueChanged<int>? onGlowTap;

  /// With [onTap] the planet is only looked at (spec-18b, Home): no drag,
  /// pinch, zoom or village taps, just one tap for the whole planet.
  final VoidCallback? onTap;

  /// Turns by itself at one steady speed (see [HomeTurn]). Still with
  /// Reduce motion.
  final bool turning;

  /// Lets a lone village's planet be spun too (planet mode).
  final bool alwaysPan;
  final double zoomButtonsBottom;

  final List<GlobeVillage> villages;
  final Set<int> takenSlots;

  /// The harbor facing you.
  final int focusSlot;
  final bool Function(int row, int col, double lon) isHushed;
  final void Function(int slot)? onVillageTap;

  /// Called when a spin settles nearest another village.
  final void Function(int slot)? onTurn;
  final bool reduceMotion;
  final bool showTags;
  final double initialZoom;
  final bool showZoomButtons;

  /// The carnival, floating at the South Pole: how many games wait there, and
  /// what a tap does. Null: there is none here, and nothing to go south for.
  final ({int waiting, VoidCallback onTap})? carnival;

  /// Where Home's planet faces just now, for a scene that starts and ends on it.
  static double homeLon(int mySlot, {required bool turning}) {
    if (!turning) return slotAngle(mySlot);
    return HomeTurn(mySlot).lonAt(_homeTurnClock.elapsedMicroseconds / 1e6);
  }

  @override
  State<GlobeView> createState() => GlobeViewState();
}

/// Someone needs you at a building of your own village ([run] is its place
/// among its building words): a ! over it (see [GlobeView.needMarks]), a button
/// when [onTap] is there.
/// Villager [who] stands by it, waiting.
typedef TownNeed = ({int run, String label, String? who, VoidCallback? onTap});

/// Villager [who] has news: they wait by building [run] or the home whose
/// first square is [home], and [bubble] stands over it.
typedef TownTeller = ({int? run, int? home, String who, String label, Widget bubble, VoidCallback onTap});

/// Something small standing by a building of your own village ([run], as in
/// [TownNeed]) or by a home (its first square, [home]): a present to open, or a keepsake. [spot] 0 is just right of
/// the building, 1 just left, 2 further right... [build] makes it at a size,
/// [big] times that of a present.
typedef TownGift = ({int? run, int? home, int spot, double big, String label, Widget Function(double size) build, VoidCallback? onTap});

/// Where a [TownGift] at [spot] stands beside thing [i] of [town], or null
/// when it is off screen or too small to see.
Rect? giftRect(GlobeProjection proj, Size size, TinyTown town, int i, int spot, {double big = 1}) {
  final k = town.spread(proj);
  final s = standSpot(proj, size, town.place(town.standing(i, proj), k));
  if (s == null) return null;
  final grow = 1 + (TinyTown.farBig - 1) * town.far(proj);
  final tall = s.cell * k * town.things[i].size * grow;
  final side = math.min(72.0 + 40 * (big - 1), s.cell * k * 1.1 * grow * big);
  if (side < 16) return null;
  final dir = spot.isEven ? 1 : -1, step = spot ~/ 2;
  // On the ground in front, off to one side, clear of the building's front.
  final x = s.at.dx + dir * (tall * 0.8 + side * (0.45 + 0.95 * step));
  final rect = Rect.fromLTWH(x - side / 2, s.at.dy - side * 0.55 + tall * 0.12, side, side);
  return (Offset.zero & size).inflate(side).overlaps(rect) ? rect : null;
}

/// The tilt of Home's planet, all of it in view.
const kGlobeHomeLat = 0.46;

/// From here down to [kCarnivalLat] the carnival is what you are looking at,
/// and this is as near as you can come to it.
const kCarnivalNear = -0.5, kCarnivalZoom = 1.6;

/// The camera latitude that suits a zoom: tilted to show the Lantern when the
/// whole planet is in view, nearly level when zoomed into a village.
double _latForZoom(double zoom) {
  final t = ((zoom - 1.25) / 3.0).clamp(0.0, 1.0);
  return kGlobeHomeLat + (0.04 - kGlobeHomeLat) * t;
}

/// One clock for the Home planet's turn (see [GlobeViewState._planTurn]).
final Stopwatch _homeTurnClock = Stopwatch()..start();

class GlobeViewState extends State<GlobeView> with TickerProviderStateMixin {
  AnimationController? _turn;
  late HomeTurn _turnPlan;
  Curve _curve = Curves.easeOutCubic;

  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  /// spec-22 D: the mist lifting from a harbor someone just moved into.
  final _lifts = <int, AnimationController>{};

  void _liftMist(int slot) {
    final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    _lifts[slot]?.dispose();
    _lifts[slot] = c;
    c.addListener(() => setState(() {}));
    c.forward().whenComplete(() {
      if (!mounted || _lifts[slot] != c) return;
      setState(() => _lifts.remove(slot));
      c.dispose();
    });
  }
  late double _lon = _startAt?.lon ?? slotAngle(widget.focusSlot);
  late double _zoom = widget.initialZoom;
  late double _lat = _startAt?.lat ?? _latForZoom(widget.initialZoom);

  ({double lat, double lon})? get _startAt {
    final cell = widget.initialCell;
    return cell == null ? null : boardToSphere(cell ~/ kPlanetBoard + 0.5, cell % kPlanetBoard + 0.5);
  }

  /// How far north the camera may go (close up, right to the Lantern).
  double get _maxLat => widget.closeUp ? 1.57 : 1.45;

  /// How far south the camera goes: down to the carnival where there is one,
  /// from far out.
  double _minLatAt(double zoom) => widget.carnival == null || zoom > 3 ? -0.25 : kCarnivalLat + (-0.25 - kCarnivalLat) * ((zoom - kCarnivalZoom) / 1.4).clamp(0.0, 1.0);
  double get _minLat => _minLatAt(_zoom);

  /// The board square in the middle of the view.
  int get centerCell {
    final b = sphereToBoard(_lat, _lon);
    return b.row.floor().clamp(0, kPlanetBoard - 1) * kPlanetBoard + b.col.floor().clamp(0, kPlanetBoard - 1);
  }

  double get zoom => _zoom;
  double _fromLon = 0, _fromLat = 0, _fromZoom = 1;
  double _toLon = 0, _toLat = 0, _toZoom = 1;
  Size _size = const Size(400, 400);
  int _reported = -1;
  double _pinchStartZoom = 1;
  final Map<int, Offset> _pointers = {};
  double _pinchStartDistance = 0;
  bool _dragging = false;
  bool _gliding = false;

  @override
  void initState() {
    super.initState();
    GlobeArt.whenLoaded(() {
      if (mounted) setState(() {});
    });
    _anim.addListener(() {
      final t = _curve.transform(_anim.value);
      setState(() {
        _lon = wrapLon(_fromLon + lonDelta(_fromLon, _toLon) * t);
        _lat = _fromLat + (_toLat - _fromLat) * t;
        // By ratio, so the ground comes closer at an even pace.
        _zoom = _fromZoom * math.pow(_toZoom / _fromZoom, t);
      });
    });
    _anim.addStatusListener((status) {
      // Back to full detail once a fly-to settles.
      if (status == AnimationStatus.completed && mounted) setState(() {});
    });
    _planTurn();
  }

  void _planTurn() {
    if (!widget.turning || widget.reduceMotion || widget.villages.isEmpty) {
      _turn?.dispose();
      _turn = null;
      return;
    }
    _turnPlan = HomeTurn(widget.focusSlot);
    if (_turn != null) return;
    // The turn follows one app-wide clock, so a planet rebuilt after you
    // swipe to another tab carries on from where it would have been instead
    // of starting again from its resting pose.
    const whole = Duration(seconds: 40);
    final phase = (_homeTurnClock.elapsedMicroseconds / 1e6 / HomeTurn.seconds) % 1;
    _turn = AnimationController(vsync: this, duration: whole, value: phase)
      ..addListener(() {
        final lon = _turnPlan.lonAt(_turn!.value * HomeTurn.seconds);
        if (lon != _lon) setState(() => _lon = lon);
      })
      ..repeat();
    _lon = _turnPlan.lonAt(phase * HomeTurn.seconds);
  }

  /// Flies down to the village at [slot]; done when the camera is there.
  Future<void> diveTo(int slot, {int? cell, double? zoom, int milliseconds = 1000}) async {
    var lat = 0.04, lon = slotAngle(slot);
    for (final v in widget.villages) {
      if (v.slot != slot) continue;
      final town = TinyTown.of(v);
      final mid = town.middle;
      final s = boardToSphere(mid.dy, mid.dx);
      lat = s.lat;
      lon = s.lon;
    }
    if (cell != null) {
      final s = boardToSphere(cell ~/ kPlanetBoard + 0.5, cell % kPlanetBoard + 0.5);
      lat = s.lat;
      lon = s.lon;
    }
    await _flyTo(lon: lon, zoom: zoom ?? (widget.closeUp ? kStreetZoom : kGlobeMaxZoom), lat: lat, milliseconds: milliseconds, curve: Curves.easeInOutCubic);
  }

  /// Over to wherever villager [id] of your own town is just now.
  void goToVillager(String id) {
    for (final w in _lives[widget.focusSlot]?.$3.walkers ?? const <TownWalker>[]) {
      if (w.folk.id != id) continue;
      final s = boardToSphere(w.at.dy, w.at.dx);
      _flyTo(lon: s.lon, zoom: kTownZoom * 0.8, lat: s.lat, milliseconds: 900, curve: Curves.easeInOutCubic);
    }
  }

  /// How much of what is marked on the land shows: down at the carnival the
  /// land is only its backdrop, so the glows and the ! fade away.
  double get _landMarks => ((_lat - kCarnivalNear) / 0.17).clamp(0.0, 1.0).toDouble();

  Widget? _glow(Size size, GlobeProjection proj, int cell) {
    if (_landMarks == 0) return null;
    final s = standSpot(proj, size, Offset(cell % kPlanetBoard + 0.5, cell ~/ kPlanetBoard + 0.5));
    if (s == null) return null;
    final find = widget.marks.where((m) => m.cell == cell).firstOrNull?.find;
    // As big as it is up close, and never too small to see or to tap.
    final px = math.max(find?.who != null ? 40.0 : 30.0, s.cell * 1.2) * (find?.size ?? 1);
    final box = math.max(92.0, px * (find?.wide ?? 1) * 1.7);
    return Positioned.fromRect(
      rect: Rect.fromCenter(center: s.at, width: box, height: box),
      child: Semantics(
        button: widget.onGlowTap != null,
        label: 'Something to find${find == null ? '' : ': ${find.label}'}',
        child: GestureDetector(
          key: ValueKey(cell == widget.glowCells.first ? 'globe-glow' : 'globe-glow-$cell'),
          onTap: widget.onGlowTap == null ? null : () => widget.onGlowTap!(cell),
          child: Opacity(opacity: _landMarks, child: FindGlow(find: find, px: px, still: widget.reduceMotion)),
        ),
      ),
    );
  }

  /// Down to the carnival at the South Pole.
  Future<void> goToCarnival() =>
      _flyTo(lon: _lon, zoom: 1.25, lat: kCarnivalLat, milliseconds: 1500, curve: Curves.easeInOutCubic);

  /// Back up from there, to the whole planet with [slot] facing you.
  Future<void> backUpTo(int slot) =>
      _flyTo(lon: slotAngle(slot), zoom: 1, lat: _latForZoom(1), milliseconds: 1500, curve: Curves.easeInOutCubic);

  /// The whole planet again, turned to [slot].
  void showWhole(int slot) {
    _anim.stop();
    setState(() {
      _lon = slotAngle(slot);
      _zoom = 1;
      _lat = _latForZoom(1);
    });
  }

  @override
  void didUpdateWidget(GlobeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.villages != widget.villages || oldWidget.turning != widget.turning || oldWidget.reduceMotion != widget.reduceMotion) {
      _planTurn();
      if (widget.turning && widget.reduceMotion) _lon = slotAngle(widget.focusSlot);
    }
    if (!widget.reduceMotion) {
      widget.takenSlots.difference(oldWidget.takenSlots).forEach(_liftMist);
    }
    if (oldWidget.focusSlot != widget.focusSlot && widget.focusSlot != _reported) {
      _flyTo(lon: slotAngle(widget.focusSlot), zoom: _zoom, lat: _latForZoom(_zoom));
    }
  }

  double get _closest => widget.closeUp ? kTownZoom : kGlobeMaxZoom;

  /// How far zooming in goes from where you are.
  double get _maxZoom => _atCarnival && _zoom <= kCarnivalZoom ? kCarnivalZoom : _closest;

  bool get _atCarnival => widget.carnival != null && _lat < kCarnivalNear;

  /// Down at the streets, where the land is always drawn fine.
  bool get _steadyCloseUp => widget.closeUp && _zoom >= kStreetZoom;

  /// Walks the camera to board spot [at] (col, row), nearer than you can pinch
  /// to when [closer].
  Future<void> walkToSpot(Offset at, double zoom, {bool closer = false, int milliseconds = 900}) {
    final s = boardToSphere(at.dy, at.dx);
    return _flyTo(
        lon: s.lon, zoom: zoom, lat: s.lat, milliseconds: milliseconds, curve: Curves.easeInOutCubic, closer: closer);
  }

  /// Walks the camera to board square [cell] (the phone test's tour).
  Future<void> walkTo(int cell, double zoom, {int milliseconds = 1500}) {
    final s = boardToSphere(cell ~/ kPlanetBoard + 0.5, cell % kPlanetBoard + 0.5);
    return _flyTo(lon: s.lon, zoom: zoom, lat: s.lat, milliseconds: milliseconds, curve: Curves.easeInOutCubic);
  }

  Future<void> _flyTo({
    required double lon,
    required double zoom,
    required double lat,
    bool glide = false,
    int milliseconds = 450,
    Curve curve = Curves.easeOutCubic,
    bool closer = false,
  }) async {
    zoom = zoom.clamp(kGlobeMinZoom, closer ? _closest * 1.5 : _closest).toDouble();
    if (widget.reduceMotion) {
      _anim.stop();
      setState(() {
        _lon = wrapLon(lon);
        _lat = lat;
        _zoom = zoom;
      });
      _settleRoll();
      return;
    }
    _fromLon = _lon;
    _fromLat = _lat;
    _fromZoom = _zoom;
    _toLon = lon;
    _toLat = lat;
    _toZoom = zoom;
    _gliding = glide;
    _curve = curve;
    _anim.duration = Duration(milliseconds: glide ? 900 : milliseconds);
    await _anim.forward(from: 0).orCancel.catchError((_) {});
    _settleRoll();
  }

  @override
  void dispose() {
    for (final c in _lifts.values) {
      c.dispose();
    }
    _turn?.dispose();
    _anim.dispose();
    _rollAnim.dispose();
    super.dispose();
  }

  // Close up, the camera turns to the harbor you are looking at, so that
  // village's words read straight across, the same on every phone. It holds
  // still while you drag or pinch and eases round once the planet comes to
  // rest by another harbor ([_settleRoll]).
  double get _rollBase => widget.closeUp ? _roll : 0.0;
  late double _roll = _harborAngleNear(_lon);
  double _rollFrom = 0, _rollTo = 0;
  late final AnimationController _rollAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
    ..addListener(() {
      final t = Curves.easeInOutCubic.transform(_rollAnim.value);
      setState(() => _roll = wrapLon(_rollFrom + lonDelta(_rollFrom, _rollTo) * t));
    });

  /// The camera's turn for the harbor nearest [lon]: its angle (so the board's
  /// rows run straight across), less the harbor's own quarter turns (spec-41),
  /// so that harbor's Peak is up and its turned words read straight. Harbors 0,
  /// 1 and 7 have no quarter turns: exactly as before.
  static double _harborAngleNear(double lon) => harborRollNear(lon);

  void _settleRoll() {
    if (!mounted || !widget.closeUp || _pointers.isNotEmpty || _dragging || _anim.isAnimating) return;
    final to = _harborAngleNear(_lon);
    if (lonDelta(_roll, to).abs() < 1e-6 || (_rollAnim.isAnimating && _rollTo == to)) return;
    if (widget.reduceMotion) {
      _rollAnim.stop();
      setState(() => _roll = to);
      return;
    }
    _rollFrom = _roll;
    _rollTo = to;
    _rollAnim.forward(from: 0);
  }

  // What everybody is up to, kept while their village and the people in it stay
  // the same, so nobody starts over because the screen was drawn again.
  final _lives = <int, (TinyTown, List<TownFolk>, TownLife)>{};

  // The one villager who asks for a hand.
  (TinyTown, TownHelper, TownLife)? _posing;

  TownLife? _helperIn(GlobeVillage v) {
    final who = widget.helper;
    if (who == null || v.slot != widget.focusSlot) return null;
    final town = TinyTown.of(v), had = _posing;
    if (had != null && identical(had.$1, town) && had.$2 == who) return had.$3;
    final best = widget.folk[v.slot]?.any((f) => f.id == who.id && f.best) ?? false;
    final life = TownLife.posing(town, who, best: best);
    _posing = (town, who, life);
    return life;
  }

  Widget? _carnivalSpot(GlobeProjection proj, Size size) {
    final carnival = widget.carnival, pole = proj.southPole;
    if (carnival == null || pole == null) return null;
    final wide = pole.wide;
    final high = CarnivalRaft.heightFor(wide);
    // All of its ring on the water, never hanging over the planet's edge.
    final sea = proj.silhouette().getBounds(), r = sea.width / 2;
    final low = sea.center.dy + math.sqrt(math.max(0, r * r - wide * wide / 4)) - high * 0.22;
    return Positioned(
      left: pole.at.dx - wide / 2,
      top: math.min(pole.at.dy, low) - high * 0.6,
      child: CarnivalRaft(waiting: carnival.waiting, width: wide, onTap: carnival.onTap),
    );
  }

  /// The news bubble, and a ! over the first [GlobeView.needMarks] buildings
  /// of [GlobeView.needs] in sight, never one over the other.
  List<Widget> _needBadges(GlobeProjection proj, Size size) {
    final out = <Widget>[], at = <Offset>[];
    if (_landMarks == 0) return out;
    if (widget.teller case final teller?) {
      if (_overThing(proj, size, (t) => _isTellersThing(t, teller)) case final top?) {
        final rect = Rect.fromCenter(center: top.translate(0, -38), width: 76, height: 76);
        at.add(rect.center);
        out.add(Positioned.fromRect(
          rect: rect,
          child: Opacity(
            opacity: _landMarks,
            child: Semantics(
              button: true,
              label: teller.label,
              child: GestureDetector(
                key: const ValueKey('globe-teller'),
                behavior: HitTestBehavior.opaque,
                onTap: teller.onTap,
                child: ExcludeSemantics(child: teller.bubble),
              ),
            ),
          ),
        ));
      }
    }
    var left = widget.needMarks;
    for (final (n, need) in widget.needs.indexed) {
      if (left <= 0) break;
      final badge = _needBadge(proj, size, need, n);
      if (badge == null || at.any((p) => (p - badge.rect.center).distance < 44)) continue;
      at.add(badge.rect.center);
      out.add(Positioned.fromRect(rect: badge.rect, child: Opacity(opacity: _landMarks, child: badge.child)));
      left--;
    }
    return out;
  }

  /// Whether the bubble of [GlobeView.teller] can be seen as [proj] sees it,
  /// clear of the zoom buttons on the right.
  bool seesTeller(GlobeProjection proj, TownTeller teller) {
    final top = _overThing(proj, proj.size, (t) => _isTellersThing(t, teller));
    return top != null && Rect.fromLTRB(30, 150, proj.size.width - 100, proj.size.height - 110).contains(top);
  }

  static bool _isTellersThing(TinyThing t, TownTeller who) =>
      who.run != null ? t.run == who.run : who.home != null && t.block?.cell == who.home;

  // Just above that one of your village's things, on the screen.
  Offset? _overThing(GlobeProjection proj, Size size, bool Function(TinyThing) which) {
    for (final v in widget.villages) {
      if (v.slot != widget.focusSlot) continue;
      final town = TinyTown.of(v), i = town.things.indexWhere(which);
      if (i < 0) return null;
      final k = town.spread(proj), s = standSpot(proj, size, town.place(town.standing(i, proj), k));
      if (s == null) return null;
      final tall = s.cell * k * town.things[i].size * (1 + (TinyTown.farBig - 1) * town.far(proj));
      return s.at.translate(0, -tall * 1.1);
    }
    return null;
  }

  /// Each of [GlobeView.gifts] on the ground beside its building, once you
  /// are near enough to see it.
  List<Widget> _giftSpots(GlobeProjection proj, Size size) {
    final out = <Widget>[];
    for (final v in widget.villages) {
      if (v.slot != widget.focusSlot) continue;
      final town = TinyTown.of(v);
      for (final (n, g) in widget.gifts.indexed) {
        final i = town.things.indexWhere((t) => g.run != null ? t.run == g.run : t.block?.cell == g.home);
        if (i < 0) continue;
        final rect = giftRect(proj, size, town, i, g.spot, big: g.big);
        if (rect == null) continue;
        final side = rect.width;
        final child = g.build(side);
        out.add(Positioned.fromRect(
          rect: rect,
          child: g.onTap == null
              ? IgnorePointer(child: ExcludeSemantics(child: child))
              : Semantics(
                  button: true,
                  label: g.label,
                  child: GestureDetector(
                    key: ValueKey('globe-gift-$n'),
                    behavior: HitTestBehavior.opaque,
                    onTap: g.onTap,
                    child: ExcludeSemantics(child: child),
                  ),
                ),
        ));
      }
    }
    return out;
  }

  ({Rect rect, Widget child})? _needBadge(GlobeProjection proj, Size size, TownNeed need, int n) {
    if (_overThing(proj, size, (t) => t.run == need.run) case final top?) {
      final badge = Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: WColors.sun,
          shape: BoxShape.circle,
          border: Border.all(color: WColors.ink, width: WSize.outline),
          boxShadow: wLip(WSize.lipSmall),
        ),
        child: Text('!', textScaler: TextScaler.noScaling, style: WText.number.copyWith(fontSize: 26)),
      );
      return (
        rect: Rect.fromCenter(center: top.translate(0, -26), width: 48, height: 48),
        child: need.onTap == null
            ? IgnorePointer(child: ExcludeSemantics(child: Padding(padding: const EdgeInsets.all(4), child: badge)))
            : Semantics(
                button: true,
                label: need.label,
                child: GestureDetector(
                  key: ValueKey(n == 0 ? 'globe-need' : 'globe-need-$n'),
                  behavior: HitTestBehavior.opaque,
                  onTap: need.onTap,
                  child: ExcludeSemantics(child: Padding(padding: const EdgeInsets.all(2), child: badge)),
                ),
              ),
      );
    }
    return null;
  }

  Map<int, TownLife> _livesNow() => {
        for (final v in widget.villages)
          if (_helperIn(v) case final life?)
            v.slot: life
          else if (widget.folk[v.slot] case final who? when who.isNotEmpty)
            v.slot: _lifeOf(v, who)
              ..waitAt(v.slot == widget.focusSlot ? _waiting(v) : const {})
              // One bubble at a time: nobody chats while the news waits.
              ..talks = v.slot != widget.focusSlot || widget.teller == null,
      };

  // Who stands by which of the town's things until you have helped them.
  Map<String, int> _waiting(GlobeVillage v) {
    final things = TinyTown.of(v).things;
    return {
      for (final n in widget.needs)
        if (n.who case final who?)
          if (things.indexWhere((t) => t.run == n.run) case final i when i >= 0) who: i,
      if (widget.teller case final teller?)
        if (things.indexWhere((t) => _isTellersThing(t, teller)) case final i when i >= 0) teller.who: i,
    };
  }

  TownLife _lifeOf(GlobeVillage v, List<TownFolk> who) {
    final town = TinyTown.of(v), had = _lives[v.slot];
    if (had != null && identical(had.$1, town) && listEquals(had.$2, who)) return had.$3;
    final life = TownLife(town, who);
    if (v.slot == widget.focusSlot) life.news = widget.news ?? life.news;
    _lives[v.slot] = (town, who, life);
    return life;
  }

  void _tapTown(Offset at, Size size, GlobeProjection proj) {
    if (widget.onGroundTap case final tapped?) {
      final spot = proj.boardUnder(at);
      if (spot != null) tapped(spot);
      return;
    }
    for (final v in widget.villages) {
      if (v.slot != widget.focusSlot) continue;
      final hit = townHit(at, size, proj, v, _lives[v.slot]?.$3);
      if (hit != null) widget.onStreetTap!(hit);
      return;
    }
  }

  GlobeProjection _projAt(Size size) =>
      GlobeProjection(size: size, centerLon: _lon, centerLat: _lat, zoom: _zoom, rollBase: _rollBase, closeUp: widget.closeUp);

  double get _pxPerRad => _projAt(_size).pixelsPerRadian;

  // With one village alone there is nothing to spin to, so swipes go to the
  // page behind (Home's Me | Play | Family) until you have zoomed in.
  bool get _canPan => widget.alwaysPan || widget.villages.length > 1 || _zoom > widget.initialZoom * 1.05;

  /// The village nearest to the middle of the screen, if one shows: what the
  /// plus button heads for from high up.
  Offset? _villageInView() {
    final proj = _projAt(_size), mid = _size.center(Offset.zero);
    Offset? best;
    var nearest = _size.shortestSide * 0.75;
    for (final v in widget.villages) {
      if (v.letters.isEmpty) continue;
      final at = TinyTown.of(v).middle, s = standSpot(proj, _size, at);
      if (s == null || (s.at - mid).distance >= nearest) continue;
      nearest = (s.at - mid).distance;
      best = at;
    }
    return best;
  }

  void _zoomBy(double factor) {
    final zoom = (_zoom * factor).clamp(kGlobeMinZoom, _maxZoom).toDouble();
    // From high up nobody wants a closer look at an empty meadow.
    if (factor > 1 && widget.closeUp && _zoom < kBuildZoom && !_atCarnival) {
      if (_villageInView() case final at?) {
        final s = boardToSphere(at.dy, at.dx), part = zoom >= kBuildZoom ? 1.0 : 0.7;
        _flyTo(lon: _lon + lonDelta(_lon, s.lon) * part, zoom: zoom, lat: _lat + (s.lat - _lat) * part);
        return;
      }
    }
    // Close up, keep where you were looking; only the tilt follows the zoom.
    final lat = _atCarnival && zoom <= kCarnivalZoom
        ? _lat
        : widget.closeUp
        ? (_lat + _latForZoom(zoom) - _latForZoom(_zoom)).clamp(_minLatAt(zoom), _maxLat).toDouble()
        : _latForZoom(zoom);
    _flyTo(lon: _lon, zoom: zoom, lat: lat);
  }

  int? _nearestVillage() {
    int? best;
    var bestDelta = double.infinity;
    for (final v in widget.villages) {
      final d = lonDelta(_lon, slotAngle(v.slot)).abs();
      if (d < bestDelta) {
        bestDelta = d;
        best = v.slot;
      }
    }
    return best;
  }

  // Close up the camera is turned (GlobeProjection.roll): a drag is turned
  // the same way, so the ground follows the finger. (east, north) in pixels.
  (double, double) _unroll(Offset d) {
    final th = _projAt(_size).roll;
    final ex = -d.dx, nu = d.dy;
    return (ex * math.cos(th) + nu * math.sin(th), nu * math.cos(th) - ex * math.sin(th));
  }

  void _panBy(Offset delta) {
    final r = _pxPerRad;
    final cosLat = math.max(0.25, math.cos(_lat));
    final (east, north) = _unroll(delta);
    setState(() {
      _lon = wrapLon(_lon + east / (r * cosLat));
      _lat = (_lat + north / r).clamp(_minLat, _maxLat).toDouble();
    });
  }

  // Let go while moving and the planet glides on, easing to a stop. The glide
  // starts at the finger's own speed (easeOutCubic starts at 3 / duration).
  void _glide(Offset velocity) {
    if (widget.reduceMotion || velocity.distance < 120) return;
    final r = _pxPerRad;
    final (east, north) = _unroll(velocity);
    final turn = (east * 0.3 / (r * math.max(0.25, math.cos(_lat)))).clamp(-2.4, 2.4).toDouble();
    final lat = (_lat + north * 0.3 / r).clamp(_minLat, _maxLat).toDouble();
    _flyTo(lon: _lon + turn, zoom: _zoom, lat: lat, glide: true);
  }

  void _pointerMoved(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2 && _pinchStartDistance > 0) {
      final pts = _pointers.values.toList();
      final dist = (pts[0] - pts[1]).distance;
      setState(() {
        final before = _latForZoom(_zoom);
        _zoom = (_pinchStartZoom * dist / _pinchStartDistance).clamp(kGlobeMinZoom, _maxZoom).toDouble();
        // Keep where you were looking; only the tilt follows the zoom.
        if (!_atCarnival || _zoom > kCarnivalZoom) _lat = (_lat + _latForZoom(_zoom) - before).clamp(_minLat, _maxLat).toDouble();
      });
    }
  }

  void _pointerDown(PointerDownEvent e) {
    if (widget.onTap != null) return;
    _pointers[e.pointer] = e.position;
    if (_gliding) {
      _gliding = false;
      _anim.stop();
    }
    if (_pointers.length == 2) {
      _anim.stop();
      final pts = _pointers.values.toList();
      _pinchStartDistance = (pts[0] - pts[1]).distance;
      _pinchStartZoom = _zoom;
    }
  }

  void _pointerUp(PointerEvent e) {
    _pointers.remove(e.pointer);
    _pinchStartDistance = 0;
    if (mounted) setState(() {});
    // After the drag has ended (and any glide begun), settle the camera's turn.
    if (_pointers.isEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _settleRoll());
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      _size = size;
      final proj = _projAt(size);
      final look = widget.onTap != null;
      final alive = proj.cellPixels >= kTownAlive && GlobeArt.loaded != null;
      final canPan = !look && _canPan;
      return Listener(
        onPointerDown: _pointerDown,
        onPointerMove: _pointerMoved,
        onPointerUp: _pointerUp,
        onPointerCancel: _pointerUp,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapUp: widget.onStreetTap == null || _zoom < kStreetZoom
              ? null
              : (d) => _tapTown(d.localPosition, size, proj),
          onPanStart: canPan
              ? (_) {
                  _anim.stop();
                  setState(() => _dragging = true);
                }
              : null,
          onPanUpdate: canPan
              ? (d) {
                  if (_pointers.length < 2) _panBy(d.delta);
                }
              : null,
          onPanEnd: canPan
              ? (d) {
                  setState(() => _dragging = false);
                  _glide(d.velocity.pixelsPerSecond);
                  final near = _nearestVillage();
                  if (near != null && near != _reported && widget.villages.length > 1) {
                    _reported = near;
                    widget.onTurn?.call(near);
                  }
                }
              : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: Semantics(
                  button: look,
                  label: '${look ? 'Open the planet. ' : ''}$kPlanetName, ${widget.villages.length} '
                      '${widget.villages.length == 1 ? 'village' : 'villages'}',
                  // On its own, so what bobs over it doesn't paint it again.
                  child: RepaintBoundary(
                    child: CustomPaint(
                      isComplex: true,
                      painter: GlobePainter(
                        rollBase: _rollBase,
                        centerLon: _lon,
                        centerLat: _lat,
                        zoom: _zoom,
                        villages: widget.villages,
                        // Land all the way round; empty harbors wait for family.
                        takenSlots: kAllHarbors,
                        emptyHarbors: kAllHarbors.difference(widget.takenSlots),
                        liftingMist: {
                          for (final e in _lifts.entries) e.key: 1 - Curves.easeOut.transform(e.value.value),
                        },
                        isHushed: widget.isHushed,
                        showTags: widget.showTags,
                        tagsAvoid: !widget.showZoomButtons || look
                            ? null
                            : Rect.fromLTWH(size.width - 56, size.height - 105 - (widget.zoomButtonsBottomFor?.call(_zoom) ?? widget.zoomButtonsBottom), 48, 105),
                        art: GlobeArt.loaded,
                        closeUp: widget.closeUp,
                        marks: widget.marks,
                        highlight: widget.highlight,
                        starCell: widget.starCell,
                        starQuiet: widget.starQuiet,
                        drop: widget.drop,
                        liveTowns: alive,
                        // Coarser while moving, for speed far out. Down at the
                        // streets the view is small enough to stay fine: there
                        // the switch re-cut the painted ground every time you
                        // started or stopped, so the coast by the harbor jumped
                        // (Sprint 1, the harbor shake).
                        detail: !_steadyCloseUp &&
                                (_turn != null || _anim.isAnimating || _dragging || _pointers.length > 1)
                            ? GlobeDetail.coarse
                            : GlobeDetail.fine,
                      ),
                  ),
                  ),
                ),
              ),
              if (alive)
                Positioned.fill(
                  child: TownLayer(
                    proj: proj,
                    villages: widget.villages,
                    lives: _livesNow(),
                    sheet: GlobeArt.loaded!.life,
                    still: widget.reduceMotion,
                    highlight: widget.highlight,
                    drop: widget.drop,
                    placing: widget.placing,
                    finds: [
                      for (final m in widget.marks)
                        if (m.find != null &&
                            !widget.glowCells.contains(m.cell) &&
                            !widget.villages.any((v) => v.letters.containsKey(m.cell)))
                          m,
                    ],
                  ),
                ),
              if (widget.closeUp && !widget.reduceMotion && _zoom >= kBuildZoom)
                Positioned.fill(child: RegionParticles(band: bandAt(centerCell ~/ kPlanetBoard, centerCell % kPlanetBoard))),
              if (!look)
                for (final cell in widget.glowCells)
                  if (_glow(size, proj, cell) case final glow?) glow,
              for (final v in look ? const <GlobeVillage>[] : widget.villages)
                if (widget.onStreetTap == null || v.slot != widget.focusSlot || _zoom < kStreetZoom)
                  if (TinyTown.hit(proj, v) case final rect?)
                  Positioned.fromRect(
                    rect: rect,
                    child: Semantics(
                      button: true,
                      label: "Open ${v.name}'s village",
                      child: GestureDetector(
                        key: ValueKey('globe-village-${v.slot}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onVillageTap?.call(v.slot),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
              if (!look && widget.onEmptyHarborTap != null)
                for (final slot in kAllHarbors.difference(widget.takenSlots))
                  if (proj.villageHit(slot) case final rect?)
                    Positioned.fromRect(
                      rect: rect,
                      child: Semantics(
                        button: true,
                        label: 'Room for family',
                        child: GestureDetector(
                          key: ValueKey('globe-harbor-$slot'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onEmptyHarborTap!(slot),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
              if (_carnivalSpot(proj, size) case final spot?) spot,
              ..._giftSpots(proj, size),
              ..._needBadges(proj, size),
              if (widget.showZoomButtons && !look)
                Positioned(
                  right: 8,
                  bottom: widget.zoomButtonsBottomFor?.call(_zoom) ?? widget.zoomButtonsBottom,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ZoomButton(
                        key: const ValueKey('globe-zoom-in'),
                        icon: Icons.add,
                        label: 'Zoom in',
                        enabled: _zoom < _maxZoom - 0.01,
                        onTap: () => _zoomBy(1.7),
                      ),
                      const SizedBox(height: 6),
                      _ZoomButton(
                        key: const ValueKey('globe-zoom-out'),
                        icon: Icons.remove,
                        label: 'Zoom out',
                        enabled: _zoom > kGlobeMinZoom + 0.01,
                        onTap: () => _zoomBy(1 / 1.7),
                      ),
                    ],
                  ),
                ),
              ...?widget.overlay?.call(proj, centerCell),
            ],
          ),
        ),
      );
    });
  }
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({super.key, required this.icon, required this.label, required this.enabled, required this.onTap});

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        // (A press that can do nothing still stops here, not on the town behind.)
        onTap: () {
          if (enabled) onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: enabled ? WColors.card : WColors.boardCell,
            shape: BoxShape.circle,
            border: Border.all(color: WColors.ink, width: 2.5),
            boxShadow: wLip(3),
          ),
          child: Icon(icon, color: enabled ? WColors.ink : WColors.muted, size: 28),
        ),
      ),
    );
  }
}
