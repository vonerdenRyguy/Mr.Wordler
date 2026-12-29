import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../explore/island_map.dart';
import '../game/letter_tile.dart';
import '../journey/journey.dart';
import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/town_layer.dart' show BuildingPicture;
import '../online/family_online_controller.dart';
import '../online/planet_state.dart' show kCloudsTestOpen;
import '../people/person_look.dart';
import '../people/person_view.dart';
import '../players/players.dart' show PlayerKeys;
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/next_card.dart';
import '../ui/picture_tile.dart';
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import '../village/village_save.dart';
import 'island_sheet.dart';
import 'island_spots.dart';
import 'journey_screen.dart' show stopsFromSave;
import 'villager_figure.dart';

// Your map (Ryan, 2026-12-28, after New Super Mario Bros. Wii's Select a
// World; made calmer the same day, laid out like the Family tab): every area is
// a little island on a ring. You see the one at the front and, small behind it,
// the one before and the one after. Tap an arrow or an island to turn the ring;
// a swipe changes tabs, as everywhere on Home. Under it: the one building to
// make next with one big button, then how you look and your villagers.
// The islands' pictures are made by tool/me_climb_art/make_islands.py.

/// The areas' pictures, in the order you reach them; the last is the Lantern.
const _pictures = ['shore', 'meadow', 'woods', 'river', 'hills', 'mtn', 'cloud', 'peak'];
const _lantern = 7, _count = 8;

/// Which area you are in: the furthest one in a row you have reached. The
/// Meadow is open from the start, so you stay on the Shore until it is all
/// built, or something stands in the Meadow.
int areaYouAreIn(List<RegionStop> stops) {
  var at = 0;
  while (at + 1 < stops.length && _open(stops[at + 1])) {
    at++;
  }
  return at == 1 && stops[0].state != StopState.done && stops[1].built.isEmpty ? 0 : at;
}

bool _open(RegionStop s) => s.state == StopState.here || s.state == StopState.done;

/// The building to make next in an area: one that does something first. Null
/// when they all stand.
MagicWordDef? nextBuilding(RegionStop stop) {
  final left = stop.buildings.where((d) => !stop.isBuilt(d));
  return left.where((d) => d.hasAbility).firstOrNull ?? left.firstOrNull;
}

class MeMap extends ConsumerStatefulWidget {
  const MeMap({
    super.key,
    required this.save,
    required this.clock,
    this.playerName,
    this.look = const PersonLook(),
    this.letter = '',
    this.lanternLighter = false,
    this.waiting = 0,
    this.onDress,
    this.dressKey,
    this.nextKey,
    this.onVillagers,
    required this.onBuild,
  });

  /// The village (null: none yet).
  final VillageSaveData? save;

  /// Turns once in [kFigureClock] seconds; stopped with Reduce motion.
  final Animation<double> clock;

  final String? playerName;

  /// How you look, and the letter on your shirt.
  final PersonLook look;
  final String letter;

  /// Changes how you look (no button when null).
  final VoidCallback? onDress;

  /// Where My look and the card are, for the first tour.
  final GlobalKey? dressKey, nextKey;

  /// spec-19: you have lit the Great Lantern.
  final bool lanternLighter;

  /// The Villagers button, and how many wait for a hand (no button when null).
  final VoidCallback? onVillagers;
  final int waiting;

  /// Off to the village, to build in a region.
  final void Function(Band band) onBuild;

  @override
  ConsumerState<MeMap> createState() => _MeMapState();
}

class _MeMapState extends ConsumerState<MeMap> with TickerProviderStateMixin {
  /// How far round the ring is: a whole number brings that area to the front,
  /// and it goes on past the last one to the first.
  late final _ring = AnimationController.unbounded(vsync: this)..addListener(_turned);
  bool _placed = false;

  /// Where it is turning to.
  double _aim = 0;

  /// The area at the front, and yours.
  int _focus = 0, _here = 0;

  List<RegionStop> _stops = const [];
  Object? _stopsFor;

  Timer? _soon;

  /// The area each player was in when they last saw their map.
  static final _seen = <String, int>{};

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
      for (final p in _pictures) ...[
        p,
        for (final b in kIslandBuildings[p] ?? const []) (b.$1 as String).toLowerCase()
      ],
      'puff',
    ]) {
      precacheImage(AssetImage('assets/islands/$p.webp'), context, onError: (_, __) {});
    }
  }

  @override
  void dispose() {
    _soon?.cancel();
    _ring.dispose();
    super.dispose();
  }

  bool get _still => ref.read(settingsProvider).reduceMotion;

  void _work() {
    final save = widget.save;
    final level = ref.watch(settingsProvider.select((s) => s.wordLevel));
    final wall = ref.watch(familyOnlineProvider.select((s) => s.planet?.wallOpen ?? false));
    final clouds = save != null && (save.wallSeen || kCloudsTestOpen || wall);
    final now = (save, level, clouds);
    if (now == _stopsFor) return;
    _stopsFor = now;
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
    _here = areaYouAreIn(_stops);
    _moveOn();
  }

  /// A new area reached since you last looked: the ring starts at the old one
  /// and turns to it.
  void _moveOn() {
    final who = PlayerKeys.of('map'), was = _seen[who];
    _seen[who] = _here;
    if (!_placed) {
      _placed = true;
      _focus = was != null && was < _here && !_still ? was : _here;
      _ring.value = _focus.toDouble();
    }
    if (_focus == _here) return;
    _soon?.cancel();
    _soon = Timer(Duration(milliseconds: _still ? 0 : 450), () {
      if (mounted) _goTo(_here);
    });
  }

  void _turned() {
    final now = _ring.value.round() % _count;
    if (now != _focus) setState(() => _focus = now);
  }

  /// Turns the ring the short way round.
  void _goTo(int area) {
    final at = _ring.value;
    _settle((at + (area - at + _count / 2) % _count - _count / 2).roundToDouble());
  }

  /// One area on or back from where the ring is heading, so quick taps on an
  /// arrow all count.
  void _step(int by) {
    _soon?.cancel();
    _settle((_ring.isAnimating ? _aim : _ring.value.roundToDouble()) + by);
  }

  void _settle(double to) {
    _aim = to;
    if (_still) {
      _ring.value = to;
      return;
    }
    _ring.animateWith(SpringSimulation(
        SpringDescription.withDampingRatio(mass: 1, stiffness: 90, ratio: 1), _ring.value, to, _ring.velocity,
        tolerance: const Tolerance(distance: .001, velocity: .01)));
  }

  Future<void> _tapped(int i) async {
    playSfx(context, Sfx.tap);
    if (i != _focus) return _goTo(i);
    await showIslandCard(
      context,
      i == _lantern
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
  }

  @override
  Widget build(BuildContext context) {
    _work();
    ref.watch(settingsProvider.select((s) => s.reduceMotion));
    final pad = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, box) {
      final free = box.maxHeight - pad.vertical;
      return Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: _SkyPainter(_ring))),
        Padding(
          padding: EdgeInsets.only(top: pad.top + 4, bottom: pad.bottom + 8),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding),
              child: _header(),
            ),
            Expanded(child: _map()),
            ConstrainedBox(
              // With very large text this part scrolls, so the island stays.
              constraints: BoxConstraints(maxHeight: free * .58),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  KeyedSubtree(key: widget.nextKey, child: KeyedSubtree(key: const ValueKey('map-card'), child: _card())),
                  if (widget.onDress != null || widget.onVillagers != null) ...[
                    const SizedBox(height: 10),
                    _buttons(),
                  ],
                ]),
              ),
            ),
          ]),
        ),
      ]);
    });
  }

  // ---- The top: which area this is -----------------------------------------

  Widget _header() {
    final stop = _focus == _lantern ? null : _stops[_focus];
    final glow = [Shadow(color: WColors.white.withOpacity(.7), blurRadius: 6)];
    return Semantics(
      header: true,
      container: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(stop?.band.displayName ?? 'The Lantern',
              key: const ValueKey('map-area'),
              maxLines: 1,
              style: WText.heading.copyWith(fontSize: 28, shadows: glow)),
        ),
        Text(
          stop == null
              ? 'The very top'
              : !_open(stop)
                  ? 'Not here yet'
                  : stop.state == StopState.done
                      ? 'All built!'
                      : '${stop.built.length} of ${stop.buildings.length} built',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: WText.label.copyWith(color: WColors.ink, shadows: glow),
        ),
      ]),
    );
  }

  // ---- The bottom row: how you look, and your villagers ----------------------

  Widget _buttons() => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (widget.onDress case final dress?)
            Expanded(
              child: KeyedSubtree(
                key: widget.dressKey,
                child: PictureTile(
                  key: const ValueKey('me-look'),
                  label: 'My look',
                  says: '${widget.playerName == null ? '' : 'You, ${widget.playerName}. '}Change how you look'
                      '${widget.lanternLighter ? '. You lit the Lantern' : ''}',
                  picture: Stack(clipBehavior: Clip.none, children: [
                    PersonFace(look: widget.look, letter: widget.letter, size: 56),
                    Positioned(
                      right: -12,
                      bottom: -2,
                      child: Container(
                        key: widget.lanternLighter ? const ValueKey('lantern-badge') : null,
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: WColors.sun,
                          shape: BoxShape.circle,
                          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                        ),
                        child: Icon(widget.lanternLighter ? Icons.wb_incandescent : Icons.checkroom,
                            size: 17, color: WColors.ink),
                      ),
                    ),
                  ]),
                  onTap: dress,
                ),
              ),
            ),
          if (widget.onDress != null && widget.onVillagers != null) const SizedBox(width: 10),
          if (widget.onVillagers case final open?)
            Expanded(
              child: PictureTile(
                key: const ValueKey('me-villagers'),
                label: 'Villagers',
                says: widget.waiting == 0 ? 'Villagers' : 'Villagers, ${widget.waiting} waiting for you',
                waiting: widget.waiting,
                picture: OverflowBox(
                  maxHeight: 90,
                  child: VillagerFigure(id: widget.save?.villagers.villagers.firstOrNull?.id ?? 'v0', height: 54),
                ),
                onTap: open,
              ),
            ),
        ]),
      );

  // ---- The map ---------------------------------------------------------------

  Widget _map() => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final wide = math.min(math.min(size.width * 1.02, 600.0), size.height * 1.08);
        final high = wide * kIslandAspect;
        // The front island's middle, and how much higher those beside it are, so
        // they show over its shoulders.
        final front = Offset(size.width / 2, size.height - high * .42);
        final lift = math.max(0.0, front.dy - wide * .2), round = math.min(size.width * .5, wide * .95);
        final beside = (1 - math.cos(2 * math.pi / _count)) / 2;
        final islands = [for (var i = 0; i < _count; i++) RepaintBoundary(child: _picture(i))];
        return Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
          AnimatedBuilder(
            animation: _ring,
            builder: (context, _) {
              // How far each is from the front (in areas), the back ones first.
              // Only the front one and those beside it show; the rest are gone
              // before they are two away.
              double away(int i) => (i - _ring.value + _count / 2) % _count - _count / 2;
              double clear(int i) => ((1.75 - away(i).abs()) / .75).clamp(0.0, 1.0);
              final order = [for (var i = 0; i < _count; i++) if (clear(i) > 0) i]
                ..sort((a, b) => away(b).abs().compareTo(away(a).abs()));
              return Stack(clipBehavior: Clip.none, children: [
                for (final i in order)
                  () {
                    final d = away(i), angle = d * 2 * math.pi / _count, depth = (1 - math.cos(angle)) / 2;
                    final scale = _sizeAt(d.abs()), near = (1 - d.abs() * 1.7).clamp(0.0, 1.0);
                    final at = front + Offset(math.sin(angle) * round, -lift * math.min(1.1, math.pow(depth / beside, .44)));
                    return Positioned(
                      key: ValueKey('area-$i'),
                      left: at.dx - wide / 2,
                      top: at.dy - high * .5,
                      width: wide,
                      height: high,
                      child: Opacity(
                        opacity: clear(i),
                        child: Transform.scale(scale: scale, child: _island(i, wide, islands[i], near)),
                      ),
                    );
                  }(),
              ]);
            },
          ),
          for (final onward in [false, true])
            Positioned(
              left: onward ? null : 10,
              right: onward ? 10 : null,
              bottom: 8,
              child: _Arrow(
                key: ValueKey(onward ? 'map-on' : 'map-back'),
                onward: onward,
                onTap: () => _step(onward ? 1 : -1),
              ),
            ),
        ]);
      });

  // How big an island is, [away] areas from the front.
  static const _sizes = [1.0, .36, .25];
  static double _sizeAt(double away) {
    final i = math.min(away.floor(), _sizes.length - 2);
    return ui.lerpDouble(_sizes[i], _sizes[i + 1], away - i)!;
  }

  bool _ahead(int i) => i == _lantern ? !widget.lanternLighter : !_open(_stops[i]);

  /// An island and its buildings: nothing on it moves. Only the next building shows as a pale shape, so it is plain what to make.
  Widget _picture(int i) {
    final stop = i == _lantern ? null : _stops[i];
    final next = stop != null && _open(stop) ? nextBuilding(stop)?.word : null;
    final picture =
        IslandPicture(picture: _pictures[i], built: stop?.built ?? const {}, ghosts: {if (next != null) next});
    if (!_ahead(i)) return picture;
    return ColorFiltered(colorFilter: ColorFilter.matrix(i == 6 ? _cloudHaze : _hazy), child: picture);
  }

  /// One area on the ring. [near] is 1 at the front and 0 one area away: only
  /// up there do you see its clouds.
  Widget _island(int i, double wide, Widget still, double near) {
    final stop = i < _lantern ? _stops[i] : null, high = wide * kIslandAspect, ahead = _ahead(i);
    Widget show(Widget child) => near >= 1 ? child : Opacity(opacity: near, child: child);
    return Stack(clipBehavior: Clip.none, children: [
      if (stop == null && near > 0)
        Positioned(
          left: -wide * .02,
          top: -wide * .1,
          width: wide * 1.04,
          height: wide * .9,
          child: show(const DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x99FFE08A), Color(0x00FFE08A)])))),
        ),
      Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: high * .82,
        child: Semantics(
          button: true,
          label: stop == null
              ? 'The Lantern, at the very top'
              : ahead
                  ? '${stop.band.displayName}, not here yet'
                  : '${stop.band.displayName}, ${stop.built.length} of ${stop.buildings.length} built'
                      '${i == _here ? '. You are here' : ''}',
          child: ClipPath(
            clipper: const _IslandTap(),
            child: GestureDetector(
              key: ValueKey('island-${stop?.band.name ?? 'peak'}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _tapped(i),
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: _Bobbing(
            clock: widget.clock,
            phase: i * .14,
            by: 3,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: still),
              if (ahead && near > 0)
                for (final (j, (x, y, w)) in const [(.10, .57, .46), (.90, .58, .48), (.56, .70, .54)].indexed)
                  Positioned(
                    left: (x - w / 2) * wide,
                    top: y * high - w * .36 * wide,
                    width: w * wide,
                    child: show(_Bobbing(
                      clock: widget.clock,
                      phase: i * .2 + j * .37,
                      by: 8,
                      sideways: true,
                      child: Image.asset('assets/islands/puff.webp'),
                    )),
                  ),
            ]),
          ),
        ),
      ),
      if (i == _here) _you(wide),
    ]);
  }

  /// You, on your own island. A tap changes how you look.
  Widget _you(double wide) {
    final tall = wide * .33, foot = PersonFigure.footFor(tall);
    return Positioned(
      left: wide * .61 - foot.dx,
      top: wide * kIslandAspect * .655 - foot.dy,
      child: ExcludeSemantics(
        child: GestureDetector(
          key: const ValueKey('me-you'),
          onTap: widget.onDress == null || _focus != _here
              ? () => _tapped(_here)
              : () {
                  playSfx(context, Sfx.tap);
                  widget.onDress!();
                },
          child: _Bobbing(
            clock: widget.clock,
            phase: _here * .14,
            by: 3,
            child: PersonFigure(look: widget.look, letter: widget.letter, height: tall, clock: widget.clock),
          ),
        ),
      ),
    );
  }

  // ---- The card: the one thing to do -----------------------------------------

  Widget _card() {
    final stop = _focus == _lantern ? null : _stops[_focus];
    final next = stop != null && _open(stop) ? nextBuilding(stop) : null;
    if (stop != null && next != null) {
      final first = _stops.every((s) => s.built.isEmpty);
      return NextCard(
        picture: BuildingPicture(next.word,
            silhouette: first ? null : _shape,
            fallback: Icon(next.icon, size: 44, color: first ? WColors.ink : _shape)),
        title: first ? 'Your first building' : 'Build this next',
        // The very first word is told outright; after that it is a riddle.
        text: first ? 'Spell this word:' : next.clue,
        below: _Letters(next.word, shown: first),
        button: _BuildButton(onTap: () => widget.onBuild(stop.band)),
      );
    }
    final home = ChunkyButton(
      key: const ValueKey('map-home'),
      label: 'Back to me',
      icon: Icons.my_location_rounded,
      kind: ChunkyKind.secondary,
      size: ChunkySize.big,
      expand: true,
      onPressed: () => _goTo(_here),
    );
    if (stop == null) {
      return NextCard(
        picture: const Icon(Icons.wb_incandescent, size: 48, color: WColors.sun),
        title: 'The Great Lantern',
        text: 'Climb all the way up, and light it with your family.',
        button: home,
      );
    }
    if (_open(stop)) {
      // Everything here is built: on to the next area, from your own.
      final on = _focus == _here ? _stops.where((s) => s.state == StopState.next).firstOrNull : null;
      return NextCard(
        picture: const Icon(Icons.check_circle_rounded, size: 56, color: WColors.grass),
        title: 'All built!',
        text: on == null ? 'Everything here is finished.' : 'Now climb to ${on.band.displayName}. ${_how(on)}',
        button: _focus == _here ? _BuildButton(onTap: () => widget.onBuild(stop.band)) : home,
      );
    }
    return NextCard(
      picture: const Icon(Icons.lock_rounded, size: 48, color: WColors.muted),
      title: '${stop.buildings.length} buildings wait here',
      text: stop.state == StopState.next ? _how(stop) : 'Climb up one area at a time to get here.',
      button: home,
    );
  }

  /// How the very next area is reached.
  String _how(RegionStop stop) => stop.band == Band.cloudCap
      ? 'The clouds open once your family is joined by roads.'
      : 'Spell words with ${stop.minLetters} letters or more to get there.';
}

const _shape = Color(0xFFB9AE9C);

/// The gold Build button, the same as Play's: it goes to the same place.
class _BuildButton extends StatelessWidget {
  const _BuildButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChunkyButton(
        key: const ValueKey('map-build'),
        label: 'Build',
        icon: Icons.grid_view_rounded,
        kind: ChunkyKind.mode,
        modeColor: WColors.sun,
        size: ChunkySize.big,
        expand: true,
        onPressed: onTap,
      );
}

/// A word in letter tiles, or an empty box for each of its letters.
class _Letters extends StatelessWidget {
  const _Letters(this.word, {required this.shown});

  final String word;
  final bool shown;

  @override
  Widget build(BuildContext context) => Semantics(
        label: shown ? word : '${word.length} letters',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final ch in word.split(''))
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: SizedBox.square(
                  dimension: 28,
                  child: shown
                      ? LetterTile(letter: ch, fontSize: 18)
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            color: WColors.white,
                            border: Border.all(color: WColors.muted, width: 1.5),
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                ),
              ),
          ]),
        ),
      );
}

/// Where a tap counts as this island: not in its picture's empty upper corners,
/// where the islands beside it show.
class _IslandTap extends CustomClipper<Path> {
  const _IslandTap();

  @override
  Path getClip(Size size) => Path()
    ..addRect(Rect.fromLTRB(size.width * .33, 0, size.width * .67, size.height))
    ..addRect(Rect.fromLTRB(0, size.height * .5, size.width, size.height));

  @override
  bool shouldReclip(_IslandTap old) => false;
}

/// To the area before, or the one after.
class _Arrow extends StatelessWidget {
  const _Arrow({super.key, required this.onward, required this.onTap});

  final bool onward;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: onward ? 'Next area' : 'The area before',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            playSfx(context, Sfx.tap);
            onTap();
          },
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: WColors.card,
              shape: BoxShape.circle,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              boxShadow: wLip(WSize.lip),
            ),
            child: Icon(onward ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded, size: 34, color: WColors.ink),
          ),
        ),
      );
}

// ---- The pictures -------------------------------------------------------------

// Paler and lighter: an island in the haze (saturation, then a little white).
List<double> _haze(double s, double lift) {
  final r = .213 * (1 - s), g = .715 * (1 - s), b = .072 * (1 - s);
  return [r + s, g, b, 0, lift, r, g + s, b, 0, lift, r, g, b + s, 0, lift, 0, 0, 0, 1, 0];
}

final _hazy = _haze(.65, 22), _cloudHaze = _haze(.8, -10);

// Still to build: a pale shape of the building, see-through.
const _ghost = <double>[
  .105, .207, .039, 0, 168, //
  .105, .207, .039, 0, 168, //
  .105, .207, .039, 0, 172, //
  0, 0, 0, .55, 0,
];

/// An island and its buildings; those still to build are pale shapes (only
/// [ghosts], when given).
class IslandPicture extends StatelessWidget {
  const IslandPicture({super.key, required this.picture, required this.built, this.ghosts});

  final String picture;
  final Set<String> built;
  final Set<String>? ghosts;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth, h = box.maxHeight;
        return Stack(children: [
          Positioned.fill(child: Image.asset('assets/islands/$picture.webp', fit: BoxFit.fill, gaplessPlayback: true)),
          for (final (word, l, t, bw, bh) in kIslandBuildings[picture]!)
            if (built.contains(word) || (ghosts?.contains(word) ?? true)) Positioned(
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
  const _Bobbing(
      {required this.clock, required this.phase, required this.by, this.sideways = false, required this.child});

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

/// The sky behind the islands: day down at the Shore, evening blue with stars
/// up by the Lantern.
class _SkyPainter extends CustomPainter {
  _SkyPainter(this.ring) : super(repaint: ring);

  final Animation<double> ring;

  static const _low = [Color(0xFF4FA9E8), Color(0xFFA9DCF6), Color(0xFFFDECCF)];
  static const _high = [Color(0xFF7C9BE0), Color(0xFFA8C3F2), Color(0xFFE3E6FA)];

  @override
  void paint(Canvas canvas, Size size) {
    // Up by the sixth area, and down again between the Lantern and the Shore.
    final at = ring.value % _count;
    final up = math.min((at - 4) / 3, _count - at).clamp(0.0, 1.0);
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [for (var i = 0; i < 3; i++) Color.lerp(_low[i], _high[i], up)!],
            stops: const [0, .5, 1],
          ).createShader(rect));
    if (up <= 0) return;
    final star = Paint()..color = Color.fromRGBO(255, 255, 255, .7 * up);
    for (var j = 0; j < 22; j++) {
      canvas.drawCircle(
          Offset((j * 137 % 380) / 380 * size.width, (j * 61 % 330) / 844 * size.height), 1 + j % 3 * .5, star);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.ring != ring;
}
