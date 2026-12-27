import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../people/person_look.dart';
import '../people/person_view.dart';
import '../explore/island_map.dart';
import '../journey/journey.dart';
import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band;
import '../online/family_online_controller.dart';
import '../online/planet_state.dart' show kCloudsTestOpen;
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/tokens.dart';
import '../village/village_save.dart';
import '../villagers/village_book.dart';
import 'island_sheet.dart';
import 'island_spots.dart';
import 'journey_screen.dart' show stopsFromSave;
import 'villager_figure.dart';

// Your climb (Ryan, 2026-12-24): the Me tab, and the Journey in the village.
// Every region is a floating island, from the Sunny Shore up to the Lantern,
// with what you have built standing on it and your villagers where they live.
// Steps of letter tiles spell the way up. It opens on the island you have
// reached; what is further up waits in the clouds. Tap an island for its list,
// pinch out for the whole climb. The pictures are made by
// tool/me_climb_art/make_islands.py.

/// The islands' pictures, bottom to top; the last one is the Lantern.
const _pictures = ['shore', 'meadow', 'woods', 'river', 'hills', 'mtn', 'cloud', 'peak'];

/// The letter steps up to each island.
const _steps = ['', 'MEADOW', 'WOODS', 'RIVER', 'HILLS', 'ECHO', 'CLOUD', 'PEAK'];

/// Where each island's middle is across a screen 390 wide.
const _across = [132.0, 258.0, 132.0, 258.0, 132.0, 258.0, 136.0, 205.0];

/// Where feet may stand on each island, as parts of its picture: yours first.
const _feet = <List<Offset>>[
  [Offset(.24, .60), Offset(.47, .665), Offset(.36, .655)],
  [Offset(.52, .66), Offset(.67, .62), Offset(.36, .65)],
  [Offset(.52, .675), Offset(.72, .60), Offset(.36, .665)],
  [Offset(.44, .655), Offset(.63, .665), Offset(.27, .625)],
  [Offset(.49, .665), Offset(.73, .64), Offset(.29, .64)],
  [Offset(.50, .67), Offset(.72, .645), Offset(.27, .64)],
  [Offset(.52, .605), Offset(.74, .57), Offset(.32, .605)],
  [Offset(.50, .65), Offset(.67, .62), Offset(.33, .62)],
];

const _peak = 7;

/// The ground's middle, as a part of the picture's height.
const _ground = .53;

/// Which island you stand on: the Shore until something is built, then the
/// furthest region in a row you have reached.
int climbHere(List<RegionStop> stops) {
  if (stops.every((s) => s.built.isEmpty)) return 0;
  var at = 0;
  while (at + 1 < stops.length && _open(stops[at + 1])) {
    at++;
  }
  return at;
}

bool _open(RegionStop s) => s.state == StopState.here || s.state == StopState.done;

/// The bar at the bottom: what comes next. It never names a hidden word.
String climbNextLine(List<RegionStop> stops) {
  if (stops.every((s) => s.built.isEmpty)) return 'Next: your first building';
  final here = stops[climbHere(stops)];
  final left = here.buildings.length - here.built.length;
  if (left > 0) return 'Next: $left more to build here';
  final next = stops.where((s) => s.state == StopState.next).firstOrNull;
  if (next != null) return 'Next: ${next.band.displayName}';
  final more = stops.fold(0, (n, s) => n + s.buildings.length - s.built.length);
  return more > 0 ? 'Next: $more more to build' : 'You built everything!';
}

/// Where everything goes, for a screen [width] wide and the climb [scale] big.
class _Layout {
  _Layout(this.width, this.scale, this.top, this.bottom, {double spread = 1})
      : _k = math.min(width, 480) / 390,
        _spread = spread;

  final double width, scale, top, bottom, _k, _spread;

  double get island => 286 * _k * scale;
  double get _gap => 292 * _k * scale;
  double get height => top + bottom + _peak * _gap;
  Offset at(int i) => Offset(width / 2 + (_across[i] - 195) * _k * _spread, height - bottom - i * _gap);
  Rect picture(int i) {
    final h = island * kIslandAspect;
    return Rect.fromLTWH(at(i).dx - island / 2, at(i).dy - h * _ground, island, h);
  }

  double tile(int letters) => (letters < 6 ? 35 : 32) * _k * scale;

  /// The middles of the steps from island [i] - 1 up to island [i].
  List<Offset> steps(int i) {
    final a = at(i - 1), b = at(i), n = _steps[i].length;
    final side = i == _peak || b.dx < a.dx ? 1.0 : -1.0;
    final from = a + Offset(side * island * .40, -island * .10), to = b + Offset(side * island * .43, island * .02);
    final mid = (from + to) / 2 + Offset(side * island * .13, 0);
    final half = tile(n) / 2 + 2;
    return [
      for (var j = 0; j < n; j++)
        () {
          final u = (j + .6) / (n + .2);
          final p = from * ((1 - u) * (1 - u)) + mid * (2 * u * (1 - u)) + to * (u * u);
          return Offset(p.dx.clamp(half, width - half), p.dy);
        }(),
    ];
  }
}

/// Every swipe comes to rest on an island: a flick goes to the next one, a hard
/// one further.
class _IslandPhysics extends ScrollPhysics {
  const _IslandPhysics(this.stops, {super.parent});

  /// Where the islands are, top to bottom.
  final List<double> Function() stops;

  @override
  _IslandPhysics applyTo(ScrollPhysics? ancestor) => _IslandPhysics(stops, parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 1, stiffness: 130, ratio: 1.05);

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if (position.outOfRange) return super.createBallisticSimulation(position, velocity);
    final tolerance = toleranceFor(position), at = position.pixels;
    final all = stops();
    double nearest(double p) => all.reduce((a, b) => (a - p).abs() <= (b - p).abs() ? a : b);
    var to = nearest(at + velocity * .16);
    if (velocity.abs() > 250) {
      // Never back to where the flick came from.
      final onward = [for (final s in all) if (velocity > 0 ? s > at + 1 : s < at - 1) s];
      if (onward.isNotEmpty && (velocity > 0 ? to <= at : to >= at)) to = velocity > 0 ? onward.first : onward.last;
    }
    if ((to - at).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, at, to, velocity, tolerance: tolerance);
  }

  @override
  bool get allowImplicitScrolling => false;
}

class MeClimb extends ConsumerStatefulWidget {
  const MeClimb({
    super.key,
    required this.save,
    required this.clock,
    this.playerName,
    this.look = const PersonLook(),
    this.letter = '',
    this.lanternLighter = false,
    this.waiting = 0,
    this.onRename,
    this.dressKey,
    this.nextKey,
    this.onVillagers,
    required this.onBuild,
  });

  /// The village (null: none yet).
  final VillageSaveData? save;

  /// Turns once in [kFigureClock] seconds; stopped with Reduce motion.
  final Animation<double> clock;

  /// Yours; tapping yourself changes it, and how you look.
  final String? playerName;

  /// How you look, and the letter on your shirt.
  final PersonLook look;
  final String letter;
  final VoidCallback? onRename;

  /// Where you with your hanger and the Next bar are, for the first tour.
  final GlobalKey? dressKey, nextKey;

  /// spec-19: you have lit the Great Lantern.
  final bool lanternLighter;

  /// The Villagers badge, and how many wait for a hand (no badge when null).
  final VoidCallback? onVillagers;
  final int waiting;

  /// Off to the village, to build in a region.
  final void Function(Band band) onBuild;

  @override
  ConsumerState<MeClimb> createState() => _MeClimbState();
}

class _MeClimbState extends ConsumerState<MeClimb> {
  ScrollController? _scroll;
  _Layout? _lay;
  double _view = 0;
  bool _whole = false;

  // Scrolled away from your own island.
  final _away = ValueNotifier(false);

  // The islands near the screen: only those are drawn.
  final _near = ValueNotifier<(int, int)>((0, _peak));

  List<RegionStop> _stops = const [];

  // Whose land each villager lives on. Making the island map takes a fifth of
  // a second, so it is made once, never while you scroll.
  final _folk = <Band, List<Villager>>{};
  Object? _stopsFor;
  int _here = 0;

  // The fingers down, and how far apart two of them began.
  final _fingers = <int, Offset>{};
  double? _pinch;

  @override
  void initState() {
    super.initState();
    GlobeArt.whenLoaded(() {
      if (mounted) setState(() {});
    });
  }

  // Every picture is ready before its island comes into view.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final p in [
      for (final p in _pictures) ...[p, for (final b in kIslandBuildings[p] ?? const []) (b.$1 as String).toLowerCase()],
      for (final l in {for (final w in _steps) ...w.split('')}) 'step_${l.toLowerCase()}',
      'puff',
      'you',
    ]) {
      precacheImage(AssetImage('assets/islands/$p.webp'), context, onError: (_, __) {});
    }
  }

  @override
  void dispose() {
    _scroll?.dispose();
    _away.dispose();
    _near.dispose();
    super.dispose();
  }

  void _work() {
    final save = widget.save;
    final level = ref.watch(settingsProvider.select((s) => s.wordLevel));
    final wall = ref.watch(familyOnlineProvider.select((s) => s.planet?.wallOpen ?? false));
    final clouds = save != null && (save.wallSeen || kCloudsTestOpen || wall);
    final now = (save, level, clouds);
    if (now == _stopsFor) return;
    _stopsFor = now;
    _folk.clear();
    if (save != null && save.villagers.villagers.isNotEmpty) {
      final map = IslandMap.letterra(seed: save.mapSeed, slot: save.planetSlot ?? 0);
      for (final v in save.villagers.villagers) {
        (_folk[map.bandAtIndex(v.cell)] ??= []).add(v);
      }
    }
    _stops = save != null
        ? stopsFromSave(save, cloudsOpen: clouds, level: level)
        : journeyStops(
            map: IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed),
            discoveredWords: const {},
            foundSpecials: const {},
            metVillagers: const {},
            reach: 1,
            cloudsOpen: false,
            level: level,
          );
    final here = climbHere(_stops);
    if (here != _here && _scroll != null && !_away.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll!.hasClients) _scroll!.jumpTo(_offsetOf(here));
      });
    }
    _here = here;
  }

  double _offsetOf(int i) {
    final lay = _lay!;
    return (lay.at(i).dy - _view * .47).clamp(0.0, math.max(0.0, lay.height - _view));
  }

  // The island in the middle of the screen, in between ones as fractions.
  double get _camera {
    final lay = _lay!, scroll = _scroll!;
    final offset = scroll.hasClients ? scroll.offset : scroll.initialScrollOffset;
    return (lay.at(0).dy - offset - _view * .47) / (lay.at(0).dy - lay.at(1).dy);
  }

  void _moved() {
    final lay = _lay!, scroll = _scroll!;
    if (scroll.hasClients) _away.value = (scroll.offset - _offsetOf(_here)).abs() > lay.island * .8;
    final c = _camera, reach = _view / (lay.at(0).dy - lay.at(1).dy) / 2 + 1;
    _near.value = ((c - reach).floor().clamp(0, _peak), (c + reach).ceil().clamp(0, _peak));
  }

  // [up]: a little higher, clear of its card.
  void _goTo(int i, {bool up = false}) {
    final scroll = _scroll!;
    if (!scroll.hasClients) return;
    final to = math.min(_offsetOf(i) + (up ? _view * .13 : 0), scroll.position.maxScrollExtent);
    if (ref.read(settingsProvider).reduceMotion) {
      scroll.jumpTo(to);
    } else {
      scroll.animateTo(to, duration: Duration(milliseconds: up ? 350 : 600), curve: Curves.easeInOutCubic);
    }
  }

  void _setWhole(bool whole, [int? at]) {
    if (whole == _whole) return;
    playSfx(context, Sfx.whoosh);
    setState(() => _whole = whole);
    if (!whole) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll!.hasClients) return;
        _scroll!.jumpTo(_offsetOf(at ?? _here));
        _moved();
      });
    }
  }

  void _finger(PointerEvent e) {
    if (e is PointerDownEvent || (e is PointerMoveEvent && _fingers.containsKey(e.pointer))) {
      _fingers[e.pointer] = e.localPosition;
    } else {
      _fingers.remove(e.pointer);
    }
    if (_fingers.length != 2) {
      _pinch = null;
      return;
    }
    final [a, b] = _fingers.values.toList();
    final apart = (a - b).distance, began = _pinch ??= apart;
    if (!_whole && apart < began * .8) {
      _setWhole(true);
      _pinch = apart;
    } else if (_whole && apart > began * 1.25) {
      _setWhole(false);
      _pinch = apart;
    }
  }

  Future<void> _tapped(int i) async {
    playSfx(context, Sfx.tap);
    if (_whole) {
      _setWhole(false, i);
      return;
    }
    _goTo(i, up: true);
    await showIslandCard(
      context,
      i == _peak
          ? const LanternSheet()
          : IslandSheet(
              stop: _stops[i],
              stops: _stops,
              found: widget.save?.foundSpecials ?? const {},
              onBuild: (band) {
                Navigator.of(context).pop();
                widget.onBuild(band);
              },
            ),
    );
    if (mounted && !_whole) _goTo(i);
  }

  @override
  Widget build(BuildContext context) {
    _work();
    final pad = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, box) {
      final size = box.biggest;
      final probe = _Layout(size.width, 1, 0, 0);
      final lay = _Layout(size.width, 1, pad.top + probe.island * .62, pad.bottom + 118 + probe.island * .36);
      _view = size.height;
      _lay = lay;
      _scroll ??= ScrollController(initialScrollOffset: _offsetOf(_here))..addListener(_moved);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _moved();
      });
      final free = size.height - pad.vertical - 24;
      final small = free / (_peak * 292 + 1.14 * 286) / (math.min(size.width, 480) / 390);
      final whole = _Layout(size.width, small, pad.top + 12 + 286 * small * .62, pad.bottom + 12 + 286 * small * .52, spread: .9);
      final reduce = ref.watch(settingsProvider.select((s) => s.reduceMotion));
      return Listener(
        onPointerDown: _finger,
        onPointerMove: _finger,
        onPointerUp: _finger,
        onPointerCancel: _finger,
        child: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(
            child: CustomPaint(painter: _SkyPainter(_scroll!, whole: _whole, camera: () => _camera)),
          ),
          AnimatedSwitcher(
            duration: Duration(milliseconds: reduce ? 0 : 350),
            transitionBuilder: (child, t) => FadeTransition(
              opacity: t,
              child: ScaleTransition(
                scale: Tween(begin: child.key == const ValueKey('climb-whole') ? 1.8 : .6, end: 1.0).animate(t),
                child: child,
              ),
            ),
            child: _whole
                ? Stack(key: const ValueKey('climb-whole'), children: _everything(whole, 0, _peak, small: true))
                : SingleChildScrollView(
                    key: const ValueKey('climb'),
                    controller: _scroll,
                    physics: _IslandPhysics(() => [for (var i = _peak; i >= 0; i--) _offsetOf(i)]),
                    child: SizedBox(
                      height: lay.height,
                      child: ValueListenableBuilder(
                        valueListenable: _near,
                        builder: (_, near, __) => Stack(children: _everything(lay, near.$1, near.$2)),
                      ),
                    ),
                  ),
          ),
          if (!_whole)
            Positioned(
              left: WSize.screenPadding,
              right: WSize.screenPadding,
              bottom: pad.bottom + 10,
              // One row: your villagers, and what comes next (or the way back).
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                if (widget.onVillagers case final open?) ...[
                  _VillagersButton(
                      waiting: widget.waiting, id: widget.save?.villagers.villagers.firstOrNull?.id ?? 'v0', onTap: open),
                  const SizedBox(width: WSize.gap2),
                ],
                Expanded(
                  child: ValueListenableBuilder(
                    valueListenable: _away,
                    builder: (_, away, __) => away
                        ? _BackBar(onTap: () => _goTo(_here), look: widget.look, letter: widget.letter)
                        : _NextBar(key: widget.nextKey, text: climbNextLine(_stops), onTap: () => _tapped(_here)),
                  ),
                ),
              ]),
            ),
        ]),
      );
    });
  }

  // From the top down, so the steps of one island lie over the island above.
  List<Widget> _everything(_Layout lay, int from, int to, {bool small = false}) {
    final tapsAt = <Widget>[], names = <Widget>[];
    Widget? you, hanger, spot;
    final out = <Widget>[];
    for (var i = to; i >= from; i--) {
      final stop = i < _peak ? _stops[i] : null;
      final ahead = i == _peak ? !widget.lanternLighter : !_open(stop!);
      final next = ahead && i == climbHere(_stops) + 1;
      final pic = lay.picture(i), at = lay.at(i), wide = lay.island;
      Widget still = _Island(picture: _pictures[i], built: stop?.built ?? const {});
      if (ahead) still = ColorFiltered(colorFilter: ColorFilter.matrix(i == 6 ? _cloudHaze : (next ? _hazy : _farHaze)), child: still);
      if (i == _peak) {
        out.add(Positioned.fromRect(
          rect: Rect.fromCenter(center: at.translate(0, -wide * .5), width: wide * .95, height: wide * .85),
          child: const DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x99FFE08A), Color(0x00FFE08A)]))),
        ));
      }
      final folk = small || ahead ? const <Villager>[] : _folk[stop?.band] ?? const <Villager>[];
      final spots = [for (final f in _feet[i]) Offset(f.dx * pic.width, f.dy * pic.height)];
      if (i != _here && folk.length > 2) spots.setRange(0, 3, [spots[1], spots[2], spots[0]]);
      out.add(Positioned.fromRect(
        rect: pic,
        child: ExcludeSemantics(
          child: _Bobbing(
            clock: widget.clock,
            phase: i * .14,
            by: small ? 1.5 : 4,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: RepaintBoundary(child: still)),
              for (final (j, v) in folk.take(2).indexed)
                () {
                  final tall = wide * .19, foot = i == _here ? spots[j + 1] : spots[j];
                  return Positioned(
                    left: foot.dx - tall * .55,
                    top: foot.dy - tall * 1.19,
                    child: VillagerFigure(id: v.id, best: v.bestFriend, height: tall, clock: widget.clock),
                  );
                }(),
            ]),
          ),
        ),
      ));
      if (i < _peak) out.addAll(_letters(lay, i + 1, faint: _aheadAt(i + 1)));
      // You, in front of the letters that start at your island.
      if (i == _here) {
        final tall = wide * (small ? .42 : kYouTall), foot = PersonFigure.footFor(tall), ring = tall * .62;
        final on = pic.topLeft + spots[0] - foot;
        out.add(Positioned(
          left: on.dx,
          top: on.dy,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: _Bobbing(
                clock: widget.clock,
                phase: i * .14,
                by: small ? 1.5 : 4,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                    left: foot.dx - ring / 2,
                    top: foot.dy - ring * .19,
                    width: ring,
                    height: ring * .38,
                    child: const CustomPaint(painter: _YourSpot()),
                  ),
                  PersonFigure(look: widget.look, letter: widget.letter, height: tall, clock: widget.clock),
                ]),
              ),
            ),
          ),
        ));
      }
      if (ahead) {
        final fog = next
            ? const [(-.36, .12, .62), (.34, .15, .66), (.0, .24, .7)]
            : i > 5
                ? const [(-.4, .2, .5), (.4, .22, .5)]
                : const [(-.36, .1, .6), (.36, .12, .62), (.0, .2, .7)];
        for (final (j, (x, y, w)) in fog.indexed) {
          out.add(Positioned(
            left: at.dx + (x - w / 2) * wide,
            top: at.dy + (y - w * .36) * wide,
            width: w * wide,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: _Bobbing(
                  clock: widget.clock,
                  phase: i * .2 + j * .37,
                  by: small ? 3 : 9,
                  sideways: true,
                  child: Opacity(opacity: .92, child: Image.asset('assets/islands/puff.webp')),
                ),
              ),
            ),
          ));
        }
      }
      final name = stop?.band.displayName ?? 'The Lantern';
      final count = stop != null && !ahead ? '${stop.built.length}/${stop.buildings.length}' : null;
      if (!small) {
        names.add(Positioned(
          left: math.max(0, at.dx - 200),
          right: math.max(0, lay.width - at.dx - 200),
          top: at.dy + wide * .30,
          child: IgnorePointer(
            child: ExcludeSemantics(child: Center(child: _Label(name: name, count: count, done: stop?.state == StopState.done))),
          ),
        ));
      }
      tapsAt.add(Positioned(
        left: at.dx - wide * .45,
        top: at.dy - wide * .38,
        width: wide * .9,
        height: wide * .82,
        child: Semantics(
          button: true,
          label: count == null
              ? '$name, further up'
              : '$name, ${stop!.built.length} of ${stop.buildings.length} built${i == _here ? '. You are here' : ''}',
          child: GestureDetector(
            key: ValueKey('island-${stop?.band.name ?? 'peak'}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _tapped(i),
          ),
        ),
      ));
      if (i == _here && !small && widget.onRename != null) {
        final foot = pic.topLeft + spots[0], tall = wide * kYouTall;
        // Only the piece itself, so its island can still be tapped around it.
        you = Positioned(
          left: foot.dx - tall * .36,
          top: foot.dy - tall,
          width: tall * .72,
          height: tall * 1.06,
          child: _YouTap(name: widget.playerName ?? '', lanternLighter: widget.lanternLighter, onTap: widget.onRename!),
        );
        hanger = Positioned(
          left: foot.dx + tall * .36,
          top: foot.dy - tall * .86,
          child: _Hanger(onTap: widget.onRename!),
        );
        spot = Positioned(
          key: widget.dressKey,
          left: foot.dx - tall * .36,
          top: foot.dy - tall,
          width: tall * .72 + 52,
          height: tall * 1.06,
          child: const IgnorePointer(child: SizedBox.expand()),
        );
      }
    }
    // Taps last: they lie over every picture.
    return [...out, ...names, ...tapsAt, if (you != null) you, if (hanger != null) hanger, if (spot != null) spot];
  }

  bool _aheadAt(int i) => i == _peak ? !widget.lanternLighter : !_open(_stops[i]);

  Iterable<Widget> _letters(_Layout lay, int i, {required bool faint}) {
    final word = _steps[i], side = lay.tile(word.length), at = lay.steps(i);
    return [
      for (var j = 0; j < word.length; j++)
        Positioned(
          left: at[j].dx - side / 2,
          top: at[j].dy - side / 2,
          width: side,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Image.asset('assets/islands/step_${word[j].toLowerCase()}.webp',
                  opacity: AlwaysStoppedAnimation(faint ? .62 : 1)),
            ),
          ),
        ),
    ];
  }
}

// Paler and lighter: an island in the haze (saturation, then a little white).
List<double> _haze(double s, double lift) {
  final r = .213 * (1 - s), g = .715 * (1 - s), b = .072 * (1 - s);
  return [r + s, g, b, 0, lift, r, g + s, b, 0, lift, r, g, b + s, 0, lift, 0, 0, 0, 1, 0];
}

final _hazy = _haze(.75, 18), _farHaze = _haze(.55, 28), _cloudHaze = _haze(.8, -10);

// Still to build: a pale shape of the building, see-through.
const _ghost = <double>[
  .105, .207, .039, 0, 168, //
  .105, .207, .039, 0, 168, //
  .105, .207, .039, 0, 172, //
  0, 0, 0, .55, 0,
];

/// An island and its buildings, those still to build as ghosts.
class _Island extends StatelessWidget {
  const _Island({required this.picture, required this.built});

  final String picture;
  final Set<String> built;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(children: [
          Positioned.fill(child: Image.asset('assets/islands/$picture.webp', fit: BoxFit.fill, gaplessPlayback: true)),
          for (final (word, l, t, bw, bh) in kIslandBuildings[picture]!)
            Positioned(
              left: l * w,
              top: t * h,
              width: bw * w,
              height: bh * h,
              child: () {
                final image =
                    Image.asset('assets/islands/${word.toLowerCase()}.webp', fit: BoxFit.fill, gaplessPlayback: true);
                return built.contains(word)
                    ? image
                    : ColorFiltered(colorFilter: const ColorFilter.matrix(_ghost), child: image);
              }(),
            ),
        ]);
      });
}

/// Moves [child] slowly up and down (or from side to side) with [clock].
class _Bobbing extends StatelessWidget {
  const _Bobbing({required this.clock, required this.phase, required this.by, this.sideways = false, required this.child});

  final Animation<double> clock;
  final double phase, by;
  final bool sideways;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: clock,
        child: child,
        builder: (_, child) {
          // Whole turns in one turn of the clock, so it never jumps.
          final v = by * math.sin(2 * math.pi * (clock.value * (sideways ? 7 : 18) + phase));
          return Transform.translate(offset: sideways ? Offset(v, 0) : Offset(0, v), child: child);
        },
      );
}

/// Your gold piece: your name under it, and a tap changes it.
class _YouTap extends StatelessWidget {
  const _YouTap({required this.name, required this.lanternLighter, required this.onTap});

  final String name;
  final bool lanternLighter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'You, $name.${lanternLighter ? ' Lantern lighter.' : ''} Change how you look',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('me-rename'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            playSfx(context, Sfx.tap);
            onTap();
          },
          child: Stack(clipBehavior: Clip.none, children: [
            if (lanternLighter)
              Positioned(
                right: -4,
                top: 0,
                child: Container(
                  key: const ValueKey('lantern-badge'),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: WColors.sun,
                    shape: BoxShape.circle,
                    border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                  ),
                  child: const Icon(Icons.wb_incandescent, color: WColors.ink, size: 18),
                ),
              ),
          ]),
        ),
      );
}

/// A clothes hanger beside you: change how you look.
class _Hanger extends StatelessWidget {
  const _Hanger({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        // (Tapping yourself says the same out loud.)
        child: GestureDetector(
          key: const ValueKey('me-hanger'),
          onTap: () {
            playSfx(context, Sfx.tap);
            onTap();
          },
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: WColors.sun,
              shape: BoxShape.circle,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              boxShadow: wLip(WSize.lipSmall),
            ),
            child: const Icon(Icons.checkroom, size: 30, color: WColors.ink),
          ),
        ),
      );
}

/// How tall you stand, against your island's width.
const kYouTall = .285;

/// A soft shadow and a gold ring: this one is you.
class _YourSpot extends CustomPainter {
  const _YourSpot();

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas
      ..drawOval(all, Paint()..color = WColors.sun.withOpacity(.35))
      ..drawOval(
          all.deflate(1.5),
          Paint()
            ..color = WColors.sun
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.5, size.width * .055))
      ..drawOval(
          Rect.fromCenter(center: all.center, width: size.width * .6, height: size.height * .55),
          Paint()
            ..color = WColors.ink.withOpacity(.35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * .05));
  }

  @override
  bool shouldRepaint(_YourSpot old) => false;
}

class _Label extends StatelessWidget {
  const _Label({required this.name, this.count, this.done = false});

  final String name;
  final String? count;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: WColors.card,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(name, maxLines: 1, style: WText.buttonSmall.copyWith(color: WColors.ink)),
          if (count case final c?) ...[
            const SizedBox(width: 7),
            Text(c, style: WText.buttonSmall.copyWith(color: done ? WColors.grass : WColors.muted)),
          ],
        ]),
      );
}

/// The cream bar: what comes next. A tap opens your island's list.
class _NextBar extends StatelessWidget {
  const _NextBar({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: text,
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('climb-next'),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            margin: const EdgeInsets.only(bottom: WSize.lip),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: WColors.card,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              borderRadius: BorderRadius.circular(WSize.radiusCard),
              boxShadow: wLip(WSize.lip),
            ),
            child: Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(text, maxLines: 1, style: WText.button.copyWith(fontSize: 20, color: WColors.ink)),
                ),
              ),
              const Icon(Icons.keyboard_arrow_up_rounded, color: WColors.ink, size: 28),
            ]),
          ),
        ),
      );
}

class _BackBar extends StatelessWidget {
  const _BackBar({required this.onTap, required this.look, required this.letter});

  final PersonLook look;
  final String letter;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Back to me',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('climb-back'),
          onTap: () {
            playSfx(context, Sfx.tap);
            onTap();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            margin: const EdgeInsets.only(bottom: WSize.lip),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: WColors.card,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              borderRadius: BorderRadius.circular(WSize.radiusCard),
              boxShadow: wLip(WSize.lip),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              PersonFace(look: look, letter: letter, size: 44),
              const SizedBox(width: 6),
              Flexible(child: Text('Back to me', maxLines: 1, style: WText.button.copyWith(fontSize: 20, color: WColors.ink))),
            ]),
          ),
        ),
      );
}

/// Your villagers: a face in a square as tall as the bar beside it.
class _VillagersButton extends StatelessWidget {
  const _VillagersButton({required this.waiting, required this.id, required this.onTap});

  final int waiting;
  final String id;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: waiting == 0 ? 'Villagers' : 'Villagers, $waiting waiting for you',
        excludeSemantics: true,
        child: GestureDetector(
          key: const ValueKey('me-villagers'),
          onTap: () {
            playSfx(context, Sfx.tap);
            onTap();
          },
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 80,
              height: 70,
              margin: const EdgeInsets.only(bottom: WSize.lip),
              decoration: BoxDecoration(
                color: WColors.grass,
                borderRadius: BorderRadius.circular(WSize.radiusCard),
                boxShadow: wLip(WSize.lip),
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(WSize.radiusCard),
                border: Border.all(color: WColors.ink, width: WSize.outline),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                Expanded(
                  child: ClipRect(
                    child: OverflowBox(
                      maxWidth: 120,
                      maxHeight: 120,
                      alignment: const Alignment(0, .1),
                      child: VillagerFigure(id: id, height: 62),
                    ),
                  ),
                ),
                Container(
                  color: WColors.card,
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(5, 1, 5, 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Villagers',
                        textScaler: TextScaler.noScaling,
                        style: WText.buttonSmall.copyWith(fontSize: 15, height: 1.1, color: WColors.ink)),
                  ),
                ),
              ]),
            ),
            if (waiting > 0)
              Positioned(
                right: -6,
                top: -8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: WColors.brick,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: WColors.white, width: 2),
                  ),
                  child: Text('$waiting',
                      textScaler: TextScaler.noScaling,
                      style: WText.buttonSmall.copyWith(fontSize: 14, color: WColors.white)),
                ),
              ),
          ]),
        ),
      );
}

/// The sky behind the islands: day down at the Shore, evening blue with stars
/// up by the Lantern.
class _SkyPainter extends CustomPainter {
  _SkyPainter(Listenable scroll, {required this.whole, required this.camera}) : super(repaint: scroll);

  final bool whole;
  final double Function() camera;

  static const _low = [Color(0xFF4FA9E8), Color(0xFFA9DCF6), Color(0xFFFDECCF)];
  static const _high = [Color(0xFF223A78), Color(0xFF4B86CC), Color(0xFFB7DEF5)];

  @override
  void paint(Canvas canvas, Size size) {
    final up = whole ? 1.0 : ((camera() - 3.2) / 2.2).clamp(0.0, 1.0);
    final rect = Offset.zero & size;
    final gradient = whole
        ? const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF2C4A90), Color(0xFF5AAEE8), Color(0xFFBFE6F7), Color(0xFFFDECCF)],
            stops: [0, .42, .72, 1])
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (var i = 0; i < 3; i++) Color.lerp(_low[i], _high[i], up)!],
            stops: const [0, .5, 1]);
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
    if (up <= 0) return;
    final star = Paint()..color = Color.fromRGBO(255, 255, 255, .8 * up);
    for (var j = 0; j < 22; j++) {
      canvas.drawCircle(
          Offset((j * 137 % 380) / 380 * size.width, (j * 61 % 330) / 844 * size.height * (whole ? .6 : 1)), 1 + j % 3 * .5, star);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.whole != whole;
}
