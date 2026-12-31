import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/globe_art.dart' show CloseUpArt;
import '../letterra/globe_painter.dart' show GlobeProjection;
import '../letterra/street.dart' show kHouseZoom;
import '../players/players.dart';
import '../screens/planet_news_show.dart' show PlanetFlight;
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import 'play_screens.dart';
import 'play_turn.dart';
import 'play_widgets.dart';
import 'plays.dart';

// Hide the hen: one person hides her in the other's village, the other looks
// for her there, tapping the ground. Each look says warmer or colder and shows
// one more of her footprints, so everybody finds her.

/// A village from close by, with [over] on its ground once the camera is down.
class _Ground extends StatelessWidget {
  const _Ground({required this.village, required this.place, required this.still, required this.onThere, required this.over});

  final PlayVillage village;
  final String place;
  final bool still;
  final VoidCallback onThere;

  /// Gets where a spot of the picture is, and how big a hundredth is.
  final List<Widget> Function(Offset Function(num x, num y) at, double unit) over;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        // (The camera looks straight at its place, a little under the middle.)
        final eye = GlobeProjection(size: size, centerLon: 0, zoom: kHouseZoom, closeUp: true);
        final unit = size.shortestSide / 100;
        return Stack(fit: StackFit.expand, children: [
          RepaintBoundary(
            child: PlanetFlight(
              planet: village.planet,
              visit: (slot: village.slot, word: place, cells: [village.cellOf(place)]),
              folk: const {},
              still: still,
              onThere: onThere,
            ),
          ),
          ...over((x, y) => Offset(eye.cx + x * unit, eye.cy + y * unit), unit),
        ]);
      });
}

/// Where she was: "behind the barn".
String henWas(PlayTurn hen, String? building) {
  if (building == null) return 'in the grass';
  if (hen.y < -20) return 'behind $building';
  return hen.y > 20 ? 'in front of $building' : 'beside $building';
}

String _looks(int n) => '$n ${n == 1 ? 'look' : 'looks'}';

/// Looks for the hen somebody hid; and afterwards, for both, where she was.
class FindHenScreen extends ConsumerStatefulWidget {
  const FindHenScreen({super.key, required this.turn});
  final PlayTurn turn;

  @override
  ConsumerState<FindHenScreen> createState() => _FindHenScreenState();
}

class _FindHenScreenState extends ConsumerState<FindHenScreen> with SingleTickerProviderStateMixin, CloseUpArt {
  late final AnimationController _clock;
  late final Player _me = ref.read(playTableProvider).me;
  late final Player _partner = ref.read(playTableProvider).who(widget.turn.partnerOf(_me.id));

  PlayVillage? _village;
  bool _there = false, _missing = false;
  late bool _found = widget.turn.done;
  final List<Offset> _tried = [];
  double? _last;
  Warmth? _says;
  int _coins = 0;

  PlayTurn get _hen => widget.turn;
  bool get _mine => _hen.from == _me.id;
  int get _count => _hen.done ? _hen.tries : _tried.length;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60), upperBound: 60);
    _load();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final village = await ref.read(playActionsProvider).villageOf(_hen.to);
    if (!mounted) return;
    setState(() {
      _village = village;
      _missing = village == null;
    });
    if (_missing) await _collect();
  }

  void _arrived() {
    if (_there) return;
    setState(() => _there = true);
    if (_found) _cheer();
  }

  Future<void> _collect() async {
    final coins = await ref.read(playActionsProvider).collect(_hen);
    if (mounted) setState(() => _coins = coins);
  }

  void _cheer() {
    playSfx(context, Sfx.reward);
    if (!ref.read(settingsProvider).reduceMotion) _clock.forward(from: 0);
    if (_hen.done) unawaited(_collect());
  }

  void _look(double x, double y) {
    if (!_there || _found) return;
    final distance = henDistance(_hen, x, y), says = warmthOf(distance, before: _last);
    setState(() {
      _tried.add(Offset(x, y));
      _last = distance;
      _says = says;
      _found = says == Warmth.found;
    });
    if (!_found) return playSfx(context, Sfx.tap);
    _cheer();
    unawaited(ref.read(playActionsProvider).finish(_hen, _tried.length).then((coins) {
      if (mounted) setState(() => _coins = coins);
    }));
  }

  @override
  Widget build(BuildContext context) {
    final still = ref.watch(settingsProvider.select((s) => s.reduceMotion));
    final village = _village, table = ref.watch(playTableProvider);
    final was = henWas(_hen, village?.nameOf(_hen.place));
    final lastTime = lastPlay(table.turns, PlayKind.hen, from: _me.id, to: _partner.id, but: _hen.id)?.tries;
    final next = openPlay(table.turns.where((t) => t.id != _hen.id), PlayKind.hen, _me.id, _partner.id) == null;
    return PlayPage(
      back: village == null
          ? const ColoredBox(color: Color(0xFFBFE6F7))
          : _Ground(
              village: village,
              place: _hen.place,
              still: still,
              onThere: _arrived,
              over: (at, unit) => [
                if (_there && !_found)
                  Positioned.fill(
                    child: GestureDetector(
                      key: const ValueKey('hen-ground'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (d) {
                        final o = at(0, 0);
                        _look((d.localPosition.dx - o.dx) / unit, (d.localPosition.dy - o.dy) / unit);
                      },
                      child: CustomPaint(painter: _CluesPainter(_hen, _tried, at, unit)),
                    ),
                  ),
                if (_there && !_found && _says != null)
                  _WarmthPill(at: at(_tried.last.dx, _tried.last.dy), warmth: _says!, unit: unit, n: _tried.length),
                if (_there && _found) ...[
                  Positioned.fill(
                    child: IgnorePointer(child: CustomPaint(painter: _FoundPainter(at(_hen.x, _hen.y), unit, _clock))),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: HenPainter((_) => (at: at(_hen.x, _hen.y + 7), high: unit * 19), clock: _clock, busy: true),
                      ),
                    ),
                  ),
                ],
              ],
            ),
      top: _missing
          ? Says(_partner, _found ? 'The hen was found!' : "The hen ran home. There is no village to look in yet!")
          : !_found
              ? Says(_partner, 'I hid the hen in your village. Find her!')
              : _mine
                  ? Says(_partner, 'I found her! She was $was.')
                  : Says(_me, 'Found her! She was $was.'),
      bottom: !_found
          ? (_missing
              ? null
              : PlayCard(
                  child: Row(children: [
                    const HenPicture(size: 50),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _tried.length < 2 ? 'Tap where you think she is.' : 'Her footprints show the way.',
                        style: WText.button.copyWith(fontSize: 19, color: WColors.ink),
                      ),
                    ),
                  ]),
                ))
          : PlayEnd(
              line: _mine
                  ? 'It took ${_partner.name} ${_looks(_count)}.'
                  : 'You: ${_looks(_count)}.${lastTime == null ? '' : ' ${_partner.name} took $lastTime.'}',
              coins: _coins,
              buttons: [
                if (!_mine && next)
                  ChunkyButton(
                    key: const ValueKey('hen-my-turn'),
                    label: 'My turn to hide her',
                    size: ChunkySize.big,
                    expand: true,
                    onPressed: () => Navigator.of(context)
                        .pushReplacement(MaterialPageRoute<void>(builder: (_) => HideHenScreen(to: _partner))),
                  ),
                ChunkyButton(
                  key: const ValueKey('play-done'),
                  label: _mine || !next ? 'Done' : 'Later',
                  kind: _mine || !next ? ChunkyKind.primary : ChunkyKind.secondary,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
    );
  }
}

/// What the last look said, by where it was.
class _WarmthPill extends StatelessWidget {
  const _WarmthPill({required this.at, required this.warmth, required this.unit, required this.n});
  final Offset at;
  final Warmth warmth;
  final double unit;
  final int n;

  static const _colors = {
    Warmth.hot: Color(0xFFFF9B7A),
    Warmth.warm: Color(0xFFFFE0A3),
    Warmth.warmer: Color(0xFFFFC36B),
    Warmth.colder: Color(0xFFBFDDF5),
    Warmth.cold: Color(0xFFCFEAFA),
  };

  @override
  Widget build(BuildContext context) => Positioned(
        left: (at.dx - 80).clamp(8.0, math.max(8.0, MediaQuery.sizeOf(context).width - 168)),
        top: at.dy + unit * 7,
        width: 160,
        child: IgnorePointer(
          child: Center(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(n),
              tween: Tween(begin: .6, end: 1),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              builder: (_, k, child) => Transform.scale(scale: k, child: child),
              child: Semantics(liveRegion: true, child: FittedBox(child: PlayPill(warmth.says, color: _colors[warmth]!, size: 21))),
            ),
          ),
        ),
      );
}

class _CluesPainter extends CustomPainter {
  _CluesPainter(this.hen, List<Offset> tried, this.at, this.unit) : tried = List.of(tried);
  final PlayTurn hen;
  final List<Offset> tried;
  final Offset Function(num x, num y) at;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    final tracks = henTracks(hen, tried.length);
    for (final s in tracks) {
      paintHenStep(canvas, at(s.x, s.y), s.turn, unit * 2.8);
    }
    // She lost a feather where the footprints stop, and more as you look on.
    final end = tracks.last;
    paintFeather(canvas, at(end.x + 4, end.y - 3), .8, size: unit / 4.5);
    if (tried.length > 3) paintFeather(canvas, at(hen.x + 7, hen.y + 5), -.5, size: unit / 4.5);
    for (final (i, t) in tried.indexed) {
      final last = i == tried.length - 1, p = at(t.dx, t.dy);
      canvas
        ..drawCircle(p, unit * (last ? 5.8 : 2.4), Paint()..color = Color(last ? 0x66FFFFFF : 0x44FFFFFF))
        ..drawCircle(
            p,
            unit * (last ? 5.8 : 2.4),
            Paint()
              ..color = Color(last ? 0xFFFFFFFF : 0x99FFFFFF)
              ..style = PaintingStyle.stroke
              ..strokeWidth = last ? 4 : 2);
    }
  }

  @override
  bool shouldRepaint(_CluesPainter old) => old.tried.length != tried.length || old.unit != unit;
}

/// Light round her, and her feathers in the air.
class _FoundPainter extends CustomPainter {
  _FoundPainter(this.at, this.unit, this.clock) : super(repaint: clock);
  final Offset at;
  final double unit;
  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final r = unit * 24, t = clock.value;
    canvas.drawCircle(at, r, Paint()..shader = ui.Gradient.radial(at, r, const [Color(0xCCFFF3B0), Color(0x00FFF3B0)]));
    for (final (i, (x, y, a)) in const [(-17.0, -11.0, .7), (15.0, -14.0, -.6), (-11.0, -23.0, -.2), (10.0, -25.0, .4), (21.0, 2.0, 1.1)].indexed) {
      // They fly up, then sway where they are.
      final up = t == 0 ? 1.0 : Curves.easeOutCubic.transform((t * 1.6).clamp(0.0, 1.0));
      final sway = math.sin(t * 1.7 + i) * 2;
      paintFeather(canvas, at + Offset(x * up + sway, y * up + math.cos(t * 1.3 + i)) * unit, a + sway * .12, size: unit / 4.2);
    }
  }

  @override
  bool shouldRepaint(_FoundPainter old) => old.at != at || old.unit != unit;
}

/// Picks where to hide her in [to]'s village.
class HideHenScreen extends ConsumerStatefulWidget {
  const HideHenScreen({super.key, required this.to});
  final Player to;

  @override
  ConsumerState<HideHenScreen> createState() => _HideHenScreenState();
}

class _HideHenScreenState extends ConsumerState<HideHenScreen> with CloseUpArt {
  final _seed = math.Random().nextInt(1 << 20);
  PlayVillage? _village;
  bool _there = false, _missing = false, _busy = false, _sent = false;
  int _place = 0;
  int? _spot;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final village = await ref.read(playActionsProvider).villageOf(widget.to.id);
    if (!mounted) return;
    setState(() {
      _village = village;
      _missing = village == null;
      // Not always by the same building.
      if (village != null) _place = _seed % village.places.length;
    });
  }

  List<(int, int)> get _spots => henSpots(_seed + _place);

  void _elsewhere() => setState(() {
        _place = (_place + 1) % _village!.places.length;
        _spot = null;
        _there = false;
      });

  Future<void> _hide() async {
    final (x, y) = _spots[_spot!];
    setState(() => _busy = true);
    final ok = await ref.read(playActionsProvider).hideHen(widget.to.id, place: _village!.places[_place], x: x, y: y);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sent = ok;
    });
    if (!ok) return playNotSent(context);
    playSfx(context, Sfx.whoosh);
  }

  @override
  Widget build(BuildContext context) {
    final still = ref.watch(settingsProvider.select((s) => s.reduceMotion));
    final village = _village, name = widget.to.name;
    return PlayPage(
      back: village == null
          ? const ColoredBox(color: Color(0xFFBFE6F7))
          : _Ground(
              village: village,
              place: village.places[_place],
              still: still,
              onThere: () => setState(() => _there = true),
              over: (at, unit) => [
                if (_there && !_sent)
                  for (final (i, (x, y)) in _spots.indexed)
                    _Spot(
                      key: ValueKey('hen-spot-$i'),
                      at: at(x, y),
                      on: _spot == i,
                      label: 'Hiding place ${i + 1}',
                      onTap: () {
                        playSfx(context, Sfx.tap);
                        setState(() => _spot = i);
                      },
                    ),
              ],
            ),
      top: _missing
          ? Says(widget.to, "There is nothing in my village yet. Hide her another day!")
          : _sent
              ? Says(ref.read(playTableProvider).me, 'Hidden! Now $name has to find her.')
              : Says(widget.to, "This is $name's village. Where will you hide her?"),
      bottom: _missing || village == null
          ? null
          : _sent
              ? PlayEnd(buttons: sentButtons(context, ref, widget.to))
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (village.places.length > 1) ...[
                    ChunkyButton(
                      key: const ValueKey('hen-elsewhere'),
                      label: 'Somewhere else',
                      kind: ChunkyKind.secondary,
                      expand: true,
                      onPressed: _there && !_busy ? _elsewhere : null,
                    ),
                    const SizedBox(height: 8),
                  ],
                  ChunkyButton(
                    key: const ValueKey('hen-hide'),
                    label: 'Hide her here',
                    size: ChunkySize.big,
                    expand: true,
                    onPressed: _spot == null || _busy ? null : _hide,
                  ),
                ]),
    );
  }
}

/// A round place to hide her in; the one picked is gold and has the hen on it.
class _Spot extends StatelessWidget {
  const _Spot({super.key, required this.at, required this.on, required this.label, required this.onTap});
  final Offset at;
  final bool on;
  final String label;
  final VoidCallback onTap;

  static const _side = 56.0, _high = 66.0;

  @override
  Widget build(BuildContext context) => Positioned(
        left: at.dx - _side / 2,
        top: at.dy - _side / 2,
        width: _side,
        height: _side,
        child: Semantics(
          button: true,
          selected: on,
          label: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: on ? const Color(0xFFFFD45C) : const Color(0xBBFFFFFF),
                  shape: BoxShape.circle,
                  border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                ),
              ),
              if (on)
                CustomPaint(painter: HenPainter((s) => (at: Offset(s.width / 2, s.height * .86), high: _high))),
            ]),
          ),
        ),
      );
}
