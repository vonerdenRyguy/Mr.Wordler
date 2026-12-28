import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show Drag;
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
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import '../village/village_save.dart';
import 'island_sheet.dart';
import 'island_spots.dart';
import 'journey_screen.dart' show stopsFromSave;
import 'villager_figure.dart';

// Your map (Ryan, 2026-12-28): the Me tab as a game's world map, simple enough
// for a small child or a grandparent. One area fills the screen, the one you
// are in, and you stand on its path. Every stop on the path is a building:
// gold once it is built, yours is the next one. The card at the bottom says
// what to build, with one big button. Swipe or tap an arrow to look at the
// other areas. The islands' pictures are made by
// tool/me_climb_art/make_islands.py.

/// The areas' pictures, in the order you reach them; the last is the Lantern.
const _pictures = ['shore', 'meadow', 'woods', 'river', 'hills', 'mtn', 'cloud', 'peak'];
const _lantern = 7;

/// The path over an island's front, as parts of its picture: in on the left,
/// out on the right.
const _pathIn = Offset(.115, .55), _pathBend = Offset(.5, .765), _pathOut = Offset(.885, .55);

Offset _onPath(double t) => Offset.lerp(Offset.lerp(_pathIn, _pathBend, t), Offset.lerp(_pathBend, _pathOut, t), t)!;

/// Where stop [n] of [count] is along the path (0 to 1).
double _stopAt(int n, int count) => count < 2 ? .5 : .17 + .66 * n / (count - 1);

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

class _MeMapState extends ConsumerState<MeMap> with SingleTickerProviderStateMixin {
  PageController? _pages;
  Drag? _drag;

  /// The area in the middle of the screen, and yours.
  int _focus = 0, _here = 0;

  List<RegionStop> _stops = const [];
  Object? _stopsFor;

  /// Who lives on whose land. Making the island map takes a fifth of a second,
  /// so it is made once, never while you swipe.
  final _folk = <Band, List<String>>{};

  /// Walks you from the stop you stood on last time to the next one.
  late final _walk = AnimationController(vsync: this, value: 1, duration: const Duration(milliseconds: 1100));
  int _walkFrom = 0;
  Timer? _soon;

  /// The area and how much was built when each player last saw their map.
  static final _seen = <String, ({int area, int built})>{};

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
      'puff',
    ]) {
      precacheImage(AssetImage('assets/islands/$p.webp'), context, onError: (_, __) {});
    }
  }

  @override
  void dispose() {
    _soon?.cancel();
    _pages?.dispose();
    _walk.dispose();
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
    _folk.clear();
    if (save != null && save.villagers.villagers.isNotEmpty) {
      final map = IslandMap.letterra(seed: save.mapSeed, slot: save.planetSlot ?? 0);
      for (final v in save.villagers.villagers) {
        (_folk[map.bandAtIndex(v.cell)] ??= []).add(v.id);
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
    _here = areaYouAreIn(_stops);
    _moveOn();
  }

  /// Something was built, or a new area reached, since you last looked: the
  /// map shows it, by walking you there.
  void _moveOn() {
    final who = PlayerKeys.of('map'), built = _stops[_here].built.length;
    final was = _seen[who];
    _seen[who] = (area: _here, built: built);
    final pages = _pages;
    if (pages == null) {
      // The first look at it: in your own area, or in the one you came from.
      _focus = was != null && was.area < _here && !_still ? was.area : _here;
      _pages = PageController(initialPage: _focus, viewportFraction: .62)..addListener(_turned);
    }
    final moved = was != null && was.area != _here, more = was != null && !moved && was.built < built;
    if (more && !_still) {
      _walkFrom = was.built;
      _walk.value = 0;
    }
    if (!moved && !more && pages == null) return;
    // A moment to see where you were, then off you go.
    _soon?.cancel();
    _soon = Timer(Duration(milliseconds: _still ? 0 : 350), () {
      if (!mounted || !_pages!.hasClients) return;
      if (_pages!.page!.round() != _here) _goTo(_here);
      if (more && !_still) _walk.forward(from: 0);
    });
  }

  void _turned() {
    final now = _pages!.page!.round();
    if (now != _focus) setState(() => _focus = now);
  }

  void _goTo(int area) {
    final pages = _pages!;
    if (!pages.hasClients) return;
    if (_still) {
      pages.jumpToPage(area);
    } else {
      final far = (area - pages.page!).abs();
      pages.animateToPage(area,
          duration: Duration(milliseconds: 380 + (110 * far).round().clamp(0, 500)), curve: Curves.easeInOutCubic);
    }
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
        RepaintBoundary(child: CustomPaint(painter: _SkyPainter(_pages!))),
        Padding(
          padding: EdgeInsets.only(top: pad.top + 4, bottom: pad.bottom + 8),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding),
              child: _header(),
            ),
            if (free > 540) ...[const SizedBox(height: 6), _Dots(focus: _focus, here: _here, look: widget.look, letter: widget.letter)],
            Expanded(child: _map()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding),
              child: ConstrainedBox(
                // With very large text the card scrolls, so the island stays.
                constraints: BoxConstraints(maxHeight: free * .56),
                child: SingleChildScrollView(child: KeyedSubtree(key: widget.nextKey, child: KeyedSubtree(key: const ValueKey('map-card'), child: _card()))),
              ),
            ),
          ]),
        ),
      ]);
    });
  }

  // ---- The top: how you look, where you are, your villagers ----------------

  Widget _header() {
    final stop = _focus == _lantern ? null : _stops[_focus];
    final reached = stop != null && _open(stop);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: _RoundButton.wide,
        child: widget.onDress == null
            ? null
            : KeyedSubtree(
                key: widget.dressKey,
                child: _RoundButton(
                  key: const ValueKey('me-look'),
                  label: 'My look',
                  says: '${widget.playerName == null ? '' : 'You, ${widget.playerName}. '}Change how you look${widget.lanternLighter ? '. You lit the Lantern' : ''}',
                  onTap: widget.onDress!,
                  corner: Container(
                    key: widget.lanternLighter ? const ValueKey('lantern-badge') : null,
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: WColors.sun,
                      shape: BoxShape.circle,
                      border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                    ),
                    child: Icon(widget.lanternLighter ? Icons.wb_incandescent : Icons.checkroom, size: 16, color: WColors.ink),
                  ),
                  child: PersonFace(look: widget.look, letter: widget.letter, size: 52),
                ),
              ),
      ),
      Expanded(
        child: Semantics(
          header: true,
          container: true,
          child: Column(children: [
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(stop?.band.displayName ?? 'The Lantern',
                  key: const ValueKey('map-area'), maxLines: 1, style: WText.heading.copyWith(fontSize: 30)),
            ),
            const SizedBox(height: 2),
            _Chip(
              text: stop == null
                  ? 'The very top'
                  : !reached
                      ? 'Not here yet'
                      : stop.state == StopState.done
                          ? 'All built!'
                          : '${stop.built.length} of ${stop.buildings.length} built',
              icon: stop != null && !reached
                  ? Icons.lock_rounded
                  : stop?.state == StopState.done
                      ? Icons.check_rounded
                      : null,
              gold: stop?.state == StopState.done,
            ),
          ]),
        ),
      ),
      SizedBox(
        width: _RoundButton.wide,
        child: widget.onVillagers == null
            ? null
            : _RoundButton(
                key: const ValueKey('me-villagers'),
                label: 'Villagers',
                says: widget.waiting == 0 ? 'Villagers' : 'Villagers, ${widget.waiting} waiting for you',
                onTap: widget.onVillagers!,
                corner: widget.waiting == 0
                    ? null
                    : Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: WColors.brick,
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: WColors.white, width: 2),
                        ),
                        child: Text('${widget.waiting}',
                            textScaler: TextScaler.noScaling,
                            style: WText.buttonSmall.copyWith(fontSize: 14, height: 1, color: WColors.white)),
                      ),
                child: OverflowBox(
                  maxWidth: 100,
                  maxHeight: 100,
                  alignment: const Alignment(0, .1),
                  child: VillagerFigure(id: widget.save?.villagers.villagers.firstOrNull?.id ?? 'v0', height: 54),
                ),
              ),
      ),
    ]);
  }

  // ---- The map ---------------------------------------------------------------

  Widget _map() => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final wide = math.min(math.min(size.width * .96, 480.0), size.height / (kIslandAspect * .84));
        final high = wide * kIslandAspect;
        // The rock under the island may hang behind the card.
        final top = (size.height - high * .84) / 2 - high * .07;
        final apart = size.width * .62;
        final islands = [for (var i = 0; i <= _lantern; i++) _island(i, wide)];
        Offset place(int i, double p) => Offset(size.width / 2 + (i - p) * apart, top + high * .53 + 10 * (i - p).abs().clamp(0.0, 1.0));
        double scale(int i, double p) => 1 - .36 * (i - p).abs().clamp(0.0, 1.0);
        return GestureDetector(
          key: const ValueKey('map'),
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => _drag = _pages!.position.drag(d, () => _drag = null),
          onHorizontalDragUpdate: (d) => _drag?.update(d),
          onHorizontalDragEnd: (d) => _drag?.end(d),
          onHorizontalDragCancel: () => _drag?.cancel(),
          child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
            // Only for how it turns: every swipe comes to rest on an area.
            // (Home must not hear it scroll.)
            NotificationListener<Notification>(
              onNotification: (_) => true,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: PageView.builder(
                    controller: _pages,
                    physics: const _AreaPhysics(),
                    itemCount: _lantern + 1,
                    itemBuilder: (_, __) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _pages!,
              builder: (context, _) {
                final p = _pages!.hasClients && _pages!.position.haveDimensions ? _pages!.page! : _focus.toDouble();
                final near = [for (var i = 0; i <= _lantern; i++) if ((i - p).abs() < 1.7) i]
                  ..sort((a, b) => (b - p).abs().compareTo((a - p).abs()));
                Offset edge(int i, Offset part) =>
                    place(i, p) + Offset((part.dx - .5) * wide, (part.dy - .53) * high) * scale(i, p);
                return Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _StonesPainter([
                        for (var i = 0; i < _lantern; i++)
                          if ((i + .5 - p).abs() < 1.6)
                            (edge(i, _pathOut), edge(i + 1, _pathIn), i + 1 <= _here),
                      ]),
                    ),
                  ),
                  for (final i in near)
                    Positioned(
                      key: ValueKey('area-$i'),
                      left: place(i, p).dx - wide / 2,
                      top: place(i, p).dy - high * .53,
                      width: wide,
                      height: high,
                      child: Transform.scale(scale: scale(i, p), alignment: const Alignment(0, .06), child: islands[i]),
                    ),
                ]);
              },
            ),
            if (_focus > 0)
              Positioned(
                left: 8,
                top: top + high * .53 - 28,
                child: _Arrow(key: const ValueKey('map-back'), onward: false, onTap: () => _goTo(_focus - 1)),
              ),
            if (_focus < _lantern)
              Positioned(
                right: 8,
                top: top + high * .53 - 28,
                child: _Arrow(key: const ValueKey('map-on'), onward: true, onTap: () => _goTo(_focus + 1)),
              ),
          ]),
        );
      });

  /// One area's island, [wide] big: its buildings, its path, and you on it.
  Widget _island(int i, double wide) {
    final stop = i < _lantern ? _stops[i] : null, high = wide * kIslandAspect;
    final ahead = stop == null ? !widget.lanternLighter : !_open(stop);
    Widget still = _Island(picture: _pictures[i], built: stop?.built ?? const {});
    if (ahead) still = ColorFiltered(colorFilter: ColorFilter.matrix(i == 6 ? _cloudHaze : _hazy), child: still);
    final n = stop?.buildings.length ?? 0, built = stop?.built.length ?? 0;
    final folk = ahead ? const <String>[] : _folk[stop?.band] ?? const <String>[];
    return Stack(clipBehavior: Clip.none, children: [
      if (stop == null)
        Positioned(
          left: -wide * .02,
          top: -wide * .1,
          width: wide * 1.04,
          height: wide * .9,
          child: const DecoratedBox(
              decoration: BoxDecoration(gradient: RadialGradient(colors: [Color(0x99FFE08A), Color(0x00FFE08A)]))),
        ),
      Positioned.fill(
        child: Semantics(
          button: true,
          label: stop == null
              ? 'The Lantern, at the very top'
              : ahead
                  ? '${stop.band.displayName}, not here yet'
                  : '${stop.band.displayName}, $built of $n built${i == _here ? '. You are here' : ''}',
          child: GestureDetector(
            key: ValueKey('island-${stop?.band.name ?? 'peak'}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _tapped(i),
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
              Positioned.fill(child: RepaintBoundary(child: still)),
              for (final (j, id) in folk.take(2).indexed)
                () {
                  final tall = wide * .15, foot = Offset((j == 0 ? .84 : .16) * wide, .53 * high);
                  return Positioned(
                    left: foot.dx - tall * .55,
                    top: foot.dy - tall * 1.19,
                    child: VillagerFigure(id: id, height: tall, clock: widget.clock),
                  );
                }(),
              if (stop != null)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _PathPainter(count: n, built: ahead ? 0 : built, here: i == _here, faint: ahead),
                  ),
                ),
              if (ahead)
                for (final (j, (x, y, w)) in const [(.12, .56, .5), (.88, .58, .52), (.5, .72, .6)].indexed)
                  Positioned(
                    left: (x - w / 2) * wide,
                    top: y * high - w * .36 * wide,
                    width: w * wide,
                    child: _Bobbing(
                      clock: widget.clock,
                      phase: i * .2 + j * .37,
                      by: 8,
                      sideways: true,
                      child: Opacity(opacity: .92, child: Image.asset('assets/islands/puff.webp')),
                    ),
                  ),
            ]),
          ),
        ),
      ),
      if (i == _here) _you(wide, n, built),
    ]);
  }

  /// You, on the stop of the next building. A tap changes how you look.
  Widget _you(double wide, int n, int built) => AnimatedBuilder(
        animation: _walk,
        builder: (_, figure) {
          double at(int k) => k >= n ? .97 : _stopAt(k, n);
          final u = Curves.easeInOut.transform(_walk.value);
          final t = at(_walkFrom) + (at(built) - at(_walkFrom)) * u;
          final part = _onPath(_walk.value < 1 ? t : at(built));
          final hop = math.sin(_walk.value * math.pi * 3).abs() * wide * .05 * (_walk.value < 1 ? 1 : 0);
          final tall = wide * .30, foot = PersonFigure.footFor(tall);
          return Positioned(
            left: part.dx * wide - foot.dx,
            top: part.dy * wide * kIslandAspect - foot.dy - hop,
            child: figure!,
          );
        },
        child: Semantics(
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('me-you'),
            onTap: widget.onDress == null
                ? null
                : () {
                    playSfx(context, Sfx.tap);
                    widget.onDress!();
                  },
            child: _Bobbing(
              clock: widget.clock,
              phase: _here * .14,
              by: 3,
              child: PersonFigure(look: widget.look, letter: widget.letter, height: wide * .30, clock: widget.clock),
            ),
          ),
        ),
      );

  // ---- The card: the one thing to do -----------------------------------------

  Widget _card() {
    final stop = _focus == _lantern ? null : _stops[_focus];
    final next = stop != null && _open(stop) ? nextBuilding(stop) : null;
    if (stop != null && next != null) {
      final first = _stops.every((s) => s.built.isEmpty);
      return NextCard(
        picture: BuildingPicture(next.word,
            silhouette: first ? null : _shape, fallback: Icon(next.icon, size: 44, color: first ? WColors.ink : _shape)),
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

/// A round picture with its name under it.
class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.label, required this.says, required this.onTap, required this.child, this.corner});

  static const double wide = 78;

  final String label;

  /// For a screen reader.
  final String says;
  final VoidCallback onTap;
  final Widget child;
  final Widget? corner;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: says,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            playSfx(context, Sfx.tap);
            onTap();
          },
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 60,
                height: 60,
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: WColors.leaf, shape: BoxShape.circle, boxShadow: wLip(WSize.lip)),
                foregroundDecoration:
                    BoxDecoration(shape: BoxShape.circle, border: Border.all(color: WColors.ink, width: WSize.outline)),
                child: child,
              ),
              if (corner != null) Positioned(right: -6, top: -4, child: corner!),
            ]),
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: WColors.card, borderRadius: BorderRadius.circular(10)),
                child: Text(label, maxLines: 1, style: WText.buttonSmall.copyWith(fontSize: 15, color: WColors.ink)),
              ),
            ),
          ]),
        ),
      );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.icon, this.gold = false});

  final String text;
  final IconData? icon;
  final bool gold;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(
            color: gold ? WColors.sun : WColors.card,
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 18, color: WColors.ink), const SizedBox(width: 4)],
            Text(text, maxLines: 1, style: WText.buttonSmall.copyWith(color: WColors.ink)),
          ]),
        ),
      );
}

/// The whole way in one line: a dot for each area, your face on yours, and a
/// ring round the one you are looking at.
class _Dots extends StatelessWidget {
  const _Dots({required this.focus, required this.here, required this.look, required this.letter});

  final int focus, here;
  final PersonLook look;
  final String letter;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          height: 34,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i <= _lantern; i++) ...[
              if (i > 0)
                Container(width: 10, height: 4, color: i <= here ? WColors.sun : WColors.white.withOpacity(.6)),
              Container(
                width: i == here ? 34 : (i == focus ? 22 : 16),
                height: i == here ? 34 : (i == focus ? 22 : 16),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i <= here ? WColors.sun : WColors.white,
                  shape: BoxShape.circle,
                ),
                foregroundDecoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: WColors.ink, width: i == focus ? WSize.outline : 1.5),
                ),
                child: i == here ? PersonFace(look: look, letter: letter, size: 30) : null,
              ),
            ],
          ]),
        ),
      );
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

/// One swipe, one area.
class _AreaPhysics extends PageScrollPhysics {
  const _AreaPhysics({super.parent});

  @override
  _AreaPhysics applyTo(ScrollPhysics? ancestor) => _AreaPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 1, stiffness: 150, ratio: 1.05);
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

/// The path over an island and its stops: gold with a tick once built, the
/// next one white with a gold ring, the rest pale.
class _PathPainter extends CustomPainter {
  const _PathPainter({required this.count, required this.built, required this.here, required this.faint});

  final int count, built;
  final bool here, faint;

  @override
  void paint(Canvas canvas, Size size) {
    Offset at(double t) => Offset(_onPath(t).dx * size.width, _onPath(t).dy * size.height);
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var j = 1; j <= 24; j++) {
      path.lineTo(at(j / 24).dx, at(j / 24).dy);
    }
    final u = size.width / 350;
    Paint line(double wide, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = wide * u
      ..color = color;
    canvas
      ..drawPath(path, line(17, WColors.wood.withOpacity(faint ? .25 : .75)))
      ..drawPath(path, line(11, WColors.path.withOpacity(faint ? .5 : 1)));
    if (faint) return;
    for (var k = 0; k < count; k++) {
      final c = at(_stopAt(k, count)), done = k < built, next = here && k == built;
      final wide = (next ? 50 : 38) * u, high = wide * .64;
      Rect disc(double grow, double down) =>
          Rect.fromCenter(center: c.translate(0, down * u), width: wide + grow * u, height: high + grow * u);
      canvas
        ..drawOval(disc(5, 5), Paint()..color = WColors.ink)
        ..drawOval(disc(5, 0), Paint()..color = WColors.ink)
        ..drawOval(disc(0, 0), Paint()..color = done || next ? WColors.sun : WColors.card);
      if (next) canvas.drawOval(disc(-14, 0), Paint()..color = WColors.white);
      if (done) {
        canvas.drawPath(
            Path()
              ..moveTo(c.dx - 7 * u, c.dy)
              ..lineTo(c.dx - 2 * u, c.dy + 5 * u)
              ..lineTo(c.dx + 8 * u, c.dy - 5 * u),
            line(4.5, WColors.ink)..strokeJoin = StrokeJoin.round);
      }
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) =>
      old.count != count || old.built != built || old.here != here || old.faint != faint;
}

/// Stepping stones over the sky from one island to the next: gold once you
/// have crossed them.
class _StonesPainter extends CustomPainter {
  const _StonesPainter(this.ways);

  final List<(Offset, Offset, bool)> ways;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (from, to, crossed) in ways) {
      if (to.dx - from.dx < 24) continue;
      final n = ((to.dx - from.dx) / 20).round().clamp(2, 7);
      for (var j = 1; j < n; j++) {
        final u = j / n, c = Offset.lerp(from, to, u)!.translate(0, -math.sin(u * math.pi) * 10);
        final stone = Rect.fromCenter(center: c, width: 13, height: 9);
        canvas
          ..drawOval(stone.inflate(2).translate(0, 2), Paint()..color = WColors.ink.withOpacity(crossed ? 1 : .45))
          ..drawOval(stone, Paint()..color = crossed ? WColors.sun : WColors.card);
      }
    }
  }

  @override
  bool shouldRepaint(_StonesPainter old) => true;
}

/// The sky behind the islands: day down at the Shore, evening blue with stars
/// up by the Lantern.
class _SkyPainter extends CustomPainter {
  _SkyPainter(this.pages) : super(repaint: pages);

  final PageController pages;

  static const _low = [Color(0xFF4FA9E8), Color(0xFFA9DCF6), Color(0xFFFDECCF)];
  static const _high = [Color(0xFF7C9BE0), Color(0xFFA8C3F2), Color(0xFFE3E6FA)];

  @override
  void paint(Canvas canvas, Size size) {
    final at = pages.hasClients && pages.position.haveDimensions ? pages.page! : pages.initialPage.toDouble();
    final up = ((at - 4) / 3).clamp(0.0, 1.0);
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
      canvas.drawCircle(Offset((j * 137 % 380) / 380 * size.width, (j * 61 % 330) / 844 * size.height), 1 + j % 3 * .5, star);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.pages != pages;
}
