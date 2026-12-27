import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../letterra/planet.dart' show Band;
import '../people/person_look.dart';
import '../people/person_view.dart';
import '../players/players.dart' show PlayerKeys;
import '../ui/tokens.dart';
import 'climb_spots.dart';

// The Climb (2026-12-21): the top of the Family tab. The planet drawn as a
// mountain, one layer per region from the Sunny Shore up to the North Peak,
// with the Great Lantern on top. Each person stands (as their own character) on the
// layer they have reached. Pawns that played today hop now and then; when
// someone has climbed since you last looked, their pawn hops up to the new
// layer and the news drops in. The sky follows the time of day. The pictures
// are made by tool/climb_art/make_climb.py.

/// The mountain's layers, bottom to top.
const kClimbLayers = [
  Band.sunnyShore,
  Band.meadow,
  Band.whisperWoods,
  Band.ribbonRiver,
  Band.ruinHills,
  Band.echoMountains,
  Band.cloudCap,
  Band.northPeak,
];

const _spotKey = {
  Band.sunnyShore: 'shore',
  Band.meadow: 'meadow',
  Band.whisperWoods: 'woods',
  Band.ribbonRiver: 'river',
  Band.ruinHills: 'hills',
  Band.echoMountains: 'mtn',
  Band.cloudCap: 'cloud',
  Band.northPeak: 'peak',
};

/// Which layer someone stands on: nothing known yet, or the Deep, is the shore.
int climbStep(Band? band) {
  final i = band == null ? -1 : kClimbLayers.indexOf(band);
  return i < 0 ? 0 : i;
}

class ClimbPerson {
  const ClimbPerson({
    required this.uid,
    required this.name,
    required this.color,
    this.look = const PersonLook(),
    this.letter = '',
    this.band,
    this.played = false,
    this.me = false,
  });

  final String uid;
  final String name;
  final Color color;
  final PersonLook look;
  final String letter;
  final Band? band;

  /// Played today: they hop now and then, with a sparkle.
  final bool played;
  final bool me;
}

/// Where each person stands on the picture (fractions of it). People are
/// placed one by one, lowest layer first, each on the free spot of their
/// layer clearest of everyone standing just below, beside or above it
/// (so name tags don't land on someone's face), the middle when there's room.
/// More people than spots squeeze in between.
Map<String, Offset> climbPlaces(List<ClimbPerson> people) {
  final placed = <({int step, Offset at})>[];
  final used = <int, Set<int>>{};
  final out = <String, Offset>{};
  final sorted = [...people]..sort((a, b) => climbStep(a.band).compareTo(climbStep(b.band)));
  for (final p in sorted) {
    final step = climbStep(p.band);
    final spots = kClimbSpots[_spotKey[kClimbLayers[step]]]!;
    final taken = used.putIfAbsent(step, () => {});
    final mid = (spots.length - 1) / 2;
    int? best;
    var bestScore = double.negativeInfinity;
    for (var i = 0; i < spots.length; i++) {
      if (taken.contains(i)) continue;
      var near = .16;
      for (final q in placed) {
        // Someone (and their name) is about a fifth of the picture tall.
        final up = (q.at.dy - spots[i].dy).abs(), side = (q.at.dx - spots[i].dx).abs();
        near = math.min(near, side + math.max(0, up - .12) * .9);
      }
      final score = near - .02 * (i - mid).abs();
      if (score > bestScore) {
        bestScore = score;
        best = i;
      }
    }
    final Offset at;
    if (best != null) {
      taken.add(best);
      at = spots[best];
    } else {
      final k = (taken.length - spots.length) % (spots.length - 1);
      taken.add(spots.length + taken.length);
      at = Offset.lerp(spots[k], spots[k + 1], .5)!;
    }
    placed.add((step: step, at: at));
    out[p.uid] = at;
  }
  return out;
}

enum ClimbSky { morning, day, evening, night }

ClimbSky climbSkyAt(DateTime t) => switch (t.hour) {
      >= 5 && < 8 => ClimbSky.morning,
      >= 8 && < 17 => ClimbSky.day,
      >= 17 && < 20 => ClimbSky.evening,
      _ => ClimbSky.night,
    };

/// Someone who has climbed since this phone last looked.
typedef ClimbNews = ({String uid, int from, int to});

/// Who climbed, given what was seen before. Someone new to [seen] is not news.
List<ClimbNews> climbNews(Map<String, int> seen, List<ClimbPerson> people) => [
      for (final p in people)
        if (seen[p.uid] != null && climbStep(p.band) > seen[p.uid]!)
          (uid: p.uid, from: seen[p.uid]!, to: climbStep(p.band)),
    ];

class ClimbHero extends StatefulWidget {
  const ClimbHero({
    super.key,
    required this.title,
    required this.people,
    this.streak = 0,
    this.lanternLit = 0,
    this.nextLine,
    this.onPerson,
    this.onLantern,
    this.reduceMotion = false,
    this.topPadding = 0,
    this.now,
    this.atTime,
    this.layerLine,
  });

  final String title;
  final List<ClimbPerson> people;

  /// Days in a row the family has played: the campfire.
  final int streak;

  /// How much of the Great Lantern is lit, 0 to 1.
  final double lanternLit;

  /// Under the mountain: how far you are and what comes next.
  final String? nextLine;
  final ValueChanged<String>? onPerson;
  final VoidCallback? onLantern;
  final bool reduceMotion;

  /// Room left at the top for Home's floating bar.
  final double topPadding;

  /// For tests and pictures: the time of day to draw.
  final DateTime? now;

  /// For pictures: the moment of the animations to draw (seconds).
  final double? atTime;

  /// What a tap on a layer of the mountain says about it.
  final String Function(Band band)? layerLine;

  @override
  State<ClimbHero> createState() => _ClimbHeroState();
}

class _ClimbHeroState extends State<ClimbHero> with TickerProviderStateMixin {
  static final _testing = Platform.environment.containsKey('FLUTTER_TEST');
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);
  late final AnimationController _enter;
  late final AnimationController _climb;
  late final String _seenKey = PlayerKeys.of('climbSeen');

  /// The layer each person stood on when this phone last looked.
  Map<String, int>? _seen;
  List<ClimbNews> _news = const [];

  /// A layer someone tapped, and where: its name shows there for a moment.
  ({Band band, Offset at, double since})? _tapped;

  bool get _moving => !widget.reduceMotion && !_testing;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6);
    _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    _climb = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
    if (_moving) {
      _ticker.start();
      _enter.forward();
    } else {
      _enter.value = 1;
    }
    _readSeen();
  }

  Future<void> _readSeen() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_seenKey);
    Map<String, int> seen = {};
    if (raw != null) {
      try {
        seen = {for (final e in (jsonDecode(raw) as Map).entries) e.key as String: e.value as int};
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _seen = seen;
      _news = climbNews(seen, widget.people);
    });
    if (_news.isNotEmpty) {
      if (_moving) {
        await Future<void>.delayed(const Duration(milliseconds: 900));
        if (!mounted) return;
        await _climb.forward(from: 0);
      } else {
        _climb.value = 1;
      }
    } else {
      _climb.value = 1;
    }
    await _save();
  }

  Future<void> _save() async {
    final now = {for (final p in widget.people) p.uid: climbStep(p.band)};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_seenKey, jsonEncode({...?_seen, ...now}));
  }

  @override
  void didUpdateWidget(ClimbHero old) {
    super.didUpdateWidget(old);
    // Someone climbed while the page was open.
    final seen = _seen;
    if (seen == null) return;
    final was = {for (final p in old.people) p.uid: climbStep(p.band)};
    final news = climbNews({...seen, ...was}, widget.people);
    if (news.isNotEmpty) {
      setState(() => _news = news);
      if (_moving) {
        _climb.forward(from: 0);
      } else {
        _climb.value = 1;
      }
      _seen = {...seen, ...was};
      _save();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _enter.dispose();
    _climb.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sky = climbSkyAt(widget.now ?? DateTime.now());
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final imgW = w * 1.0;
      final imgH = imgW / kClimbAspect;
      const header = 74.0;
      final top = widget.topPadding + header;
      // room for the one-line pill under the picture, at any text size
      final next = widget.nextLine == null ? 0.0 : 30 + MediaQuery.textScalerOf(context).scale(15) * 1.4;
      final h = top + imgH + next;
      final img = Rect.fromLTWH((w - imgW) / 2, top, imgW, imgH);
      return SizedBox(
        height: h,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_time, _enter, _climb]),
            builder: (context, _) => _scene(context, sky, w, h, img),
          ),
        ),
      );
    });
  }

  Widget _scene(BuildContext context, ClimbSky sky, double w, double h, Rect img) {
    final t = widget.atTime ?? _time.value;
    final dark = sky == ClimbSky.night || sky == ClimbSky.evening;
    final places = climbPlaces(widget.people);
    final pawnH = img.width * .115;
    final pawnW = pawnH * .56;
    final news = {for (final n in _news) n.uid: n};
    Offset at(Offset f) => Offset(img.left + f.dx * img.width, img.top + f.dy * img.height);

    // Each pawn's feet, mid-climb if they have news.
    final feet = <String, Offset>{};
    for (final p in widget.people) {
      var pos = at(places[p.uid]!);
      final n = news[p.uid];
      if (n != null && _climb.value < 1) {
        // from the spot below nearest to where they end up
        final below = kClimbSpots[_spotKey[kClimbLayers[n.from]]]!;
        final end = places[p.uid]!;
        final from = at(below.reduce((x, y) => (x.dx - end.dx).abs() <= (y.dx - end.dx).abs() ? x : y));
        final e = Curves.easeInOut.transform(_climb.value);
        // two hops up the mountain
        final hop = math.sin(e * math.pi * 2).abs() * pawnH * .9;
        pos = Offset.lerp(from, pos, e)! - Offset(0, hop);
      }
      feet[p.uid] = pos;
    }
    final order = [...widget.people]..sort((a, b) => feet[a.uid]!.dy.compareTo(feet[b.uid]!.dy));
    final lantern = at(kClimbSpots['lantern']!.first);
    final lit = widget.lanternLit.clamp(0.0, 1.0);

    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(child: CustomPaint(painter: _SkyPainter(sky: sky, t: t, img: img))),
      // far clouds drift by
      for (final (i, c) in const [(.0, .22, .9, 7.0), (.45, .1, .6, 5.0), (.7, .32, .75, 9.0)].indexed)
        _cloud(w, img, t, i, c.$1, c.$2, c.$3, c.$4, dark),
      // the mountain
      Positioned.fromRect(
        rect: img,
        // Tinted once and kept, not on every frame.
        child: RepaintBoundary(
          child: ColorFiltered(
            colorFilter: ColorFilter.matrix(_tint(sky)),
            child: Image.asset('assets/climb/mountain.png', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
          ),
        ),
      ),
      if (widget.layerLine != null)
        Positioned.fromRect(
          rect: img,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (d) => setState(() => _tapped = (
                  band: _layerAt(Offset(d.localPosition.dx / img.width, d.localPosition.dy / img.height)),
                  at: d.localPosition + img.topLeft,
                  since: _time.value,
                )),
          ),
        ),
      // glints and boats on the sea
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _SeaPainter(t: t, img: img, moving: _moving)))),
      for (final (i, b) in const [(150.0, 1.0), (32.0, -1.0)].indexed) _boat(img, t, i, b.$1, b.$2),
      // the Lantern's light: brighter the more panes are lit
      Positioned(
        left: lantern.dx - img.width * .16,
        top: lantern.dy - img.width * .16,
        width: img.width * .32,
        height: img.width * .32,
        child: IgnorePointer(
          child: CustomPaint(
            painter: _GlowPainter(
              strength: (.25 + .75 * lit) * (dark ? 1.3 : 1) * (.88 + .12 * math.sin(t * 2.2)),
              beams: lit >= 1,
              t: t,
            ),
          ),
        ),
      ),
      if (widget.onLantern != null)
        Positioned(
          left: lantern.dx - 30,
          top: lantern.dy - 30,
          width: 60,
          height: 70,
          child: Semantics(
            button: true,
            label: 'The Lantern at the top of the mountain',
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onLantern),
          ),
        ),
      // birds, by day
      if (!dark) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BirdPainter(t: t, img: img)))),
      if (sky == ClimbSky.night)
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _FireflyPainter(t: t, img: img)))),
      for (final (i, p) in order.indexed) _pawn(p, i, feet[p.uid]!, pawnW, pawnH, t, news[p.uid] != null),
      // names last, so nobody stands in front of one
      for (final p in order)
        Positioned(
          left: feet[p.uid]!.dx - 46,
          top: feet[p.uid]!.dy + 1,
          width: 92,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: _enter.value,
                child: Center(child: _NameTag(text: p.me ? 'You' : p.name, color: p.color, me: p.me)),
              ),
            ),
          ),
        ),
      // header: the family's name, who played, the campfire
      Positioned(
        left: WSize.screenPadding,
        right: WSize.screenPadding,
        top: widget.topPadding + 4,
        child: _Header(
          title: widget.title,
          people: widget.people,
          streak: widget.streak,
          dark: dark,
          t: t,
        ),
      ),
      if (_tapped != null && widget.layerLine != null && (!_moving || _time.value - _tapped!.since < 3))
        _layerLabel(w, _tapped!, _moving ? _time.value - _tapped!.since : 1),
      if (_news.isNotEmpty && _climb.value > .6)
        _newsBanner(img)
      else if (widget.nextLine != null)
        Positioned(
          left: WSize.screenPadding,
          right: WSize.screenPadding,
          top: img.bottom - 6,
          child: Center(child: _NextPill(text: widget.nextLine!)),
        ),
    ]);
  }

  Widget _cloud(double w, Rect img, double t, int i, double off, double y, double size, double speed, bool dark) {
    final cw = img.width * .22 * size;
    final span = w + cw * 2;
    final x = ((off * span + t * speed) % span) - cw;
    return Positioned(
      left: x,
      top: img.top + img.height * y - cw * .3,
      width: cw,
      child: IgnorePointer(
        child: Image.asset('assets/climb/cloud.png',
            opacity: AlwaysStoppedAnimation(dark ? .35 : .85), filterQuality: FilterQuality.medium),
      ),
    );
  }

  Widget _boat(Rect img, double t, int i, double deg, double flip) {
    final s = kClimbSpots['sea']!;
    final cx = (s[0].dx + s[2].dx) / 2, cy = (s[1].dy + s[3].dy) / 2;
    final ax = (s[0].dx - s[2].dx) / 2, ay = (s[1].dy - s[3].dy) / 2;
    // they drift a little way along the shore and back
    final a = (deg + 7 * math.sin(t * .09 + i * 2)) * math.pi / 180;
    final f = Offset(cx + ax * .93 * math.cos(a), cy + ay * .93 * math.sin(a));
    final p = Offset(img.left + f.dx * img.width, img.top + f.dy * img.height);
    final bw = img.width * .065;
    final bob = math.sin(t * 1.7 + i * 1.3) * 1.6;
    final tilt = math.sin(t * 1.3 + i) * .07;
    return Positioned(
      left: p.dx - bw / 2,
      top: p.dy - bw * 1.05 + bob,
      width: bw,
      child: IgnorePointer(
        child: Transform.rotate(
          angle: tilt,
          alignment: Alignment.bottomCenter,
          child: Transform.flip(
            flipX: flip < 0,
            child: Image.asset('assets/climb/boat.png', filterQuality: FilterQuality.medium),
          ),
        ),
      ),
    );
  }

  Widget _pawn(ClimbPerson p, int i, Offset foot, double pw, double ph, double t, bool climbing) {
    // dropping in when the page opens, one after another
    final delay = (i * .08).clamp(0.0, .5);
    final e = ((_enter.value - delay) / (1 - delay)).clamp(0.0, 1.0);
    final drop = (1 - Curves.bounceOut.transform(e)) * ph * 2.4;
    // a happy hop now and then for those who played today
    var hop = 0.0, squash = 1.0;
    if (p.played && !climbing) {
      final period = 3.2 + (p.uid.hashCode % 7) * .37;
      final u = (t + (p.uid.hashCode % 13) * .41) % period;
      if (u < .5) {
        hop = math.sin(u / .5 * math.pi) * ph * .32;
      } else if (u < .62) {
        squash = 1 - math.sin((u - .5) / .12 * math.pi) * .1;
      }
    }
    final breathe = 1 + math.sin(t * 2 + i) * .015;
    return Positioned(
      left: foot.dx - 46,
      top: foot.dy - ph - 30,
      width: 92,
      height: ph + 58,
      child: Opacity(
        opacity: e == 0 ? 0 : 1,
        child: Semantics(
          button: widget.onPerson != null,
          label:
              '${p.me ? 'You' : p.name}, ${kClimbLayers[climbStep(p.band)].displayName}${p.played ? ', played today' : ''}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onPerson == null ? null : () => widget.onPerson!(p.uid),
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
              // shadow on the ground
              Positioned(
                top: 30 + ph - pw * .16,
                child: Container(
                  width: pw * 1.1,
                  height: pw * .32,
                  decoration: BoxDecoration(
                      color: WColors.ink.withOpacity((1 - (hop + drop) / (ph * 2)).clamp(.2, 1.0) * .35),
                      borderRadius: BorderRadius.circular(pw)),
                ),
              ),
              if (p.me)
                Positioned(
                  top: 30 + ph - pw * .3,
                  child: _Ring(width: pw * 1.7, t: t, color: WColors.sun),
                ),
              Positioned(
                top: 30 - hop - drop,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(2 - squash * breathe, squash * breathe, 1),
                  child: SizedBox(
                    width: pw,
                    height: ph,
                    child: OverflowBox(
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      alignment: Alignment.topLeft,
                      child: Transform.translate(
                        offset: Offset(pw / 2, ph) - PersonFigure.footFor(ph),
                        child: PersonFigure(
                          look: p.look,
                          letter: p.letter,
                          height: ph,
                          time: _moving || widget.atTime != null ? t : null,
                          phase: i * .37,
                          small: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (p.played)
                Positioned(
                  top: 26 - hop - drop,
                  left: 46 - pw * .5 - 12,
                  child: _Sparkle(t: t + i, size: 14),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  /// The layer under a point of the picture (fractions of it): the one with
  /// the nearest standing spot.
  Band _layerAt(Offset f) {
    var best = Band.sunnyShore;
    var dist = double.infinity;
    for (final b in kClimbLayers) {
      for (final spot in kClimbSpots[_spotKey[b]]!) {
        // spots are where feet stand; the ground a finger taps is a bit above
        final d = (spot - const Offset(0, .03) - f).distance;
        if (d < dist) {
          dist = d;
          best = b;
        }
      }
    }
    return best;
  }

  Widget _layerLabel(double w, ({Band band, Offset at, double since}) tap, double age) {
    final e = Curves.easeOutBack.transform((age / .25).clamp(0.0, 1.0));
    final fade = age > 2.6 ? (3 - age) / .4 : 1.0;
    const width = 230.0;
    return Positioned(
      left: (tap.at.dx - width / 2).clamp(8.0, w - width - 8),
      top: tap.at.dy - 64,
      width: width,
      child: IgnorePointer(
        child: Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: .6 + .4 * e,
            alignment: Alignment.bottomCenter,
            child: Container(
              key: const ValueKey('climb-layer'),
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 7),
              decoration: BoxDecoration(
                color: WColors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                boxShadow: wLip(3),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(tap.band.displayName,
                    textScaler: TextScaler.noScaling, style: WText.buttonSmall.copyWith(color: WColors.ink)),
                Text(widget.layerLine!(tap.band),
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: WText.label.copyWith(color: WColors.ink)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _newsBanner(Rect img) {
    final n = _news.first;
    final who = widget.people.firstWhere((p) => p.uid == n.uid);
    final where = kClimbLayers[n.to].displayName;
    final more = _news.length - 1;
    final text = '${who.me ? 'You' : who.name} reached ${n.to == kClimbLayers.length - 1 ? 'the top' : where}!'
        '${more > 0 ? ' (+$more more)' : ''}';
    final e = ((_climb.value - .6) / .25).clamp(0.0, 1.0);
    return Positioned(
      left: WSize.screenPadding,
      right: WSize.screenPadding,
      top: img.bottom - 8 + (1 - Curves.easeOutBack.transform(e)) * 24,
      child: IgnorePointer(
        child: Opacity(
          opacity: e,
          child: Center(
            child: Container(
              key: const ValueKey('climb-news'),
              padding: const EdgeInsets.fromLTRB(14, 7, 16, 7),
              decoration: BoxDecoration(
                color: WColors.sun,
                borderRadius: BorderRadius.circular(WSize.radiusChip),
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                boxShadow: wLip(3),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.flag_rounded, size: 20, color: WColors.ink),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textScaler: TextScaler.noScaling,
                      style: WText.buttonSmall.copyWith(color: WColors.ink)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The mountain's colours by time of day.
List<double> _tint(ClimbSky sky) {
  final (r, g, b, add) = switch (sky) {
    ClimbSky.morning => (1.04, .97, .92, 6.0),
    ClimbSky.day => (1.0, 1.0, 1.0, 0.0),
    ClimbSky.evening => (1.02, .88, .84, 4.0),
    // moonlit, not murky: the paths and pawns still read
    ClimbSky.night => (.64, .7, .98, 10.0),
  };
  return [r, 0, 0, 0, add, 0, g, 0, 0, add, 0, 0, b, 0, add, 0, 0, 0, 1, 0];
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.people, required this.streak, required this.dark, required this.t});

  final String title;
  final List<ClimbPerson> people;
  final int streak;
  final bool dark;
  final double t;

  @override
  Widget build(BuildContext context) {
    final played = people.where((p) => p.played).length;
    final ink = dark ? WColors.white : WColors.ink;
    final line = people.length == 1
        ? (played == 1 ? 'You played today' : 'Play today to start the climb')
        : played == people.length
            ? 'Everyone played today!'
            : '$played of ${people.length} played today';
    final shadow = [Shadow(color: (dark ? WColors.ink : WColors.white).withOpacity(.7), blurRadius: 6)];
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        // (Kept: its soft glow is slow to draw.)
        child: RepaintBoundary(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Semantics(
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(title,
                  key: const ValueKey('family-banner'),
                  maxLines: 1,
                  style: WText.heading.copyWith(fontSize: 28, color: ink, shadows: shadow)),
            ),
          ),
          Text(line,
              key: const ValueKey('family-played'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: WText.label.copyWith(color: ink, shadows: shadow)),
        ])),
      ),
      if (streak >= 2) ...[
        const SizedBox(width: 8),
        Container(
          key: const ValueKey('climb-campfire'),
          padding: const EdgeInsets.fromLTRB(6, 3, 12, 3),
          decoration: BoxDecoration(
            color: WColors.card,
            borderRadius: BorderRadius.circular(WSize.radiusChip),
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            boxShadow: wLip(3),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(1 - math.sin(t * 9) * .03, 1 + math.sin(t * 9) * .06, 1),
              child: Image.asset('assets/climb/fire.png', height: 30, filterQuality: FilterQuality.medium),
            ),
            const SizedBox(width: 4),
            Text('$streak days in a row', style: WText.buttonSmall.copyWith(color: WColors.ink)),
          ]),
        ),
      ],
    ]);
  }
}

class _NameTag extends StatelessWidget {
  const _NameTag({required this.text, required this.color, required this.me});

  final String text;
  final Color color;
  final bool me;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 88),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(
          color: me ? WColors.sun : WColors.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: WColors.ink, width: 1.5),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(fontFamily: WFonts.display, fontSize: 14, color: WColors.ink, height: 1.15),
        ),
      );
}

class _NextPill extends StatelessWidget {
  const _NextPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('climb-next'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: WColors.card.withOpacity(.92),
          borderRadius: BorderRadius.circular(WSize.radiusChip),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        child: Text(text,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: WText.label.copyWith(color: WColors.ink, fontSize: 15)),
      );
}

/// A gold ring that breathes under your own pawn.
class _Ring extends StatelessWidget {
  const _Ring({required this.width, required this.t, required this.color});

  final double width;
  final double t;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final k = .9 + .1 * math.sin(t * 3);
    return Container(
      width: width * k,
      height: width * .36 * k,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.all(Radius.elliptical(width, width * .36)),
        border: Border.all(color: color, width: 3),
        color: color.withOpacity(.25),
      ),
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.t, required this.size});

  final double t;
  final double size;

  @override
  Widget build(BuildContext context) {
    final k = .6 + .4 * math.sin(t * 3.1).abs();
    return Transform.rotate(
      angle: t * .8,
      child: CustomPaint(size: Size.square(size * k), painter: _StarPainter()),
    );
  }
}

class _StarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final d = i.isEven ? r : r * .32;
      final p = c + Offset(math.cos(a) * d, math.sin(a) * d);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFE27A));
    canvas.drawPath(
        path,
        Paint()
          ..color = WColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(_StarPainter old) => false;
}

class _SkyPainter extends CustomPainter {
  _SkyPainter({required this.sky, required this.t, required this.img});

  final ClimbSky sky;
  final double t;
  final Rect img;

  static const _stops = {
    ClimbSky.morning: [Color(0xFFFFD3B0), Color(0xFFFFE8CC), Color(0xFFCFEFFA)],
    ClimbSky.day: [Color(0xFF79C9F0), Color(0xFFB8E3F7), Color(0xFFE3F5FB)],
    ClimbSky.evening: [Color(0xFF6C5BA6), Color(0xFFE48C8F), Color(0xFFFFC98E)],
    ClimbSky.night: [Color(0xFF121A40), Color(0xFF26306C), Color(0xFF45508F)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final c = _stops[sky]!;
    canvas.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c[0], c[1], c[2], WColors.paper],
          stops: const [0, .45, .82, 1],
        ).createShader(r),
    );
    // the sun or the moon
    final night = sky == ClimbSky.night;
    final sun = Offset(size.width * (sky == ClimbSky.morning ? .12 : .86),
        img.top + img.height * (sky == ClimbSky.evening ? .32 : .02));
    final glow = night
        ? const Color(0xFFDDE6FF)
        : sky == ClimbSky.evening
            ? const Color(0xFFFFB27A)
            : const Color(0xFFFFF1B0);
    canvas.drawCircle(
        sun,
        64,
        Paint()
          ..shader = RadialGradient(colors: [glow.withOpacity(.55), glow.withOpacity(0)]).createShader(
            Rect.fromCircle(center: sun, radius: 64),
          ));
    canvas.drawCircle(
        sun,
        20,
        Paint()
          ..color = night
              ? const Color(0xFFF4F1DE)
              : sky == ClimbSky.evening
                  ? const Color(0xFFFF9F5A)
                  : const Color(0xFFFFE07A));
    if (night) {
      canvas.drawCircle(sun + const Offset(8, -5), 17, Paint()..color = c[0]);
      // stars twinkle
      final rnd = math.Random(5);
      for (var i = 0; i < 46; i++) {
        final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * (img.top + img.height * .55));
        final k = .45 + .55 * math.sin(t * (1 + rnd.nextDouble() * 2) + i).abs();
        canvas.drawCircle(p, .8 + rnd.nextDouble() * 1.3, Paint()..color = Colors.white.withOpacity(k));
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.t != t || old.sky != sky || old.img != img;
}

/// Little glints of light on the sea.
class _SeaPainter extends CustomPainter {
  _SeaPainter({required this.t, required this.img, required this.moving});

  final double t;
  final Rect img;
  final bool moving;

  @override
  void paint(Canvas canvas, Size size) {
    final s = kClimbSpots['sea']!;
    final cx = (s[0].dx + s[2].dx) / 2, cy = (s[1].dy + s[3].dy) / 2;
    final ax = (s[0].dx - s[2].dx) / 2, ay = (s[1].dy - s[3].dy) / 2;
    final rnd = math.Random(3);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    for (var i = 0; i < 14; i++) {
      final a = (.08 + rnd.nextDouble() * .84) * math.pi; // the front half
      final k = .86 + rnd.nextDouble() * .1;
      final f = Offset(cx + ax * k * math.cos(a), cy + ay * k * math.sin(a));
      final p = Offset(img.left + f.dx * img.width, img.top + f.dy * img.height);
      final o = moving ? math.pow(math.max(0, math.sin(t * 1.4 + i * 2.3)), 3).toDouble() : .5;
      paint.color = Colors.white.withOpacity(.85 * o);
      canvas.drawLine(p - const Offset(4, 0), p + const Offset(4, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_SeaPainter old) => old.t != t || old.img != img;
}

class _BirdPainter extends CustomPainter {
  _BirdPainter({required this.t, required this.img});

  final double t;
  final Rect img;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = WColors.ink.withOpacity(.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final (i, b) in const [(0.0, .1, 26.0), (.3, .16, 21.0), (.55, .07, 24.0)].indexed) {
      final span = size.width + 120;
      final x = ((b.$1 * span + t * b.$3) % span) - 60;
      final y = img.top + img.height * b.$2 + math.sin(t * .8 + i) * 6;
      final flap = math.sin(t * 7 + i * 2) * 4;
      final w = 7.0 - i;
      canvas.drawPath(
        Path()
          ..moveTo(x - w, y - flap)
          ..quadraticBezierTo(x - w / 2, y - 3 - flap / 2, x, y)
          ..quadraticBezierTo(x + w / 2, y - 3 - flap / 2, x + w, y - flap),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BirdPainter old) => old.t != t;
}

class _GlowPainter extends CustomPainter {
  _GlowPainter({required this.strength, required this.beams, required this.t});

  final double strength;
  final bool beams;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    if (beams) {
      // all lit: two soft beams sweep round
      for (var i = 0; i < 2; i++) {
        final a = t * .6 + i * math.pi;
        final far = Offset(math.cos(a) * r * 2.2, math.sin(a) * r * .55);
        final side = Offset(-math.sin(a), math.cos(a) * .25) * r * .32;
        final path = Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + far.dx + side.dx, c.dy + far.dy + side.dy)
          ..lineTo(c.dx + far.dx - side.dx, c.dy + far.dy - side.dy)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
            ..shader = RadialGradient(colors: [
              const Color(0xFFFFEDB0).withOpacity(.55),
              const Color(0xFFFFEDB0).withOpacity(0),
            ]).createShader(Rect.fromCircle(center: c, radius: r * 2.2)),
        );
      }
    }
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFE27A).withOpacity((.7 * strength).clamp(0, 1)),
          const Color(0xFFFFC23D).withOpacity((.25 * strength).clamp(0, 1)),
          const Color(0xFFFFC23D).withOpacity(0),
        ], stops: const [
          0,
          .35,
          1
        ]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.strength != strength || old.t != t || old.beams != beams;
}

/// At night, fireflies drift over the meadow and woods.
class _FireflyPainter extends CustomPainter {
  _FireflyPainter({required this.t, required this.img});

  final double t;
  final Rect img;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(9);
    for (var i = 0; i < 18; i++) {
      // round the front of the lower layers
      final a = (.05 + rnd.nextDouble() * .9) * math.pi;
      final k = .55 + rnd.nextDouble() * .3;
      final f = Offset(.5 + .42 * k * math.cos(a), .5 + .34 * k * math.sin(a) + .05);
      final p = Offset(img.left + f.dx * img.width, img.top + f.dy * img.height) +
          Offset(math.sin(t * .7 + i) * 6, math.cos(t * .9 + i * 1.7) * 5);
      final o = math.pow(math.max(0, math.sin(t * 1.3 + i * 1.9)), 2).toDouble();
      canvas.drawCircle(p, 5, Paint()..color = const Color(0xFFFFF08A).withOpacity(.25 * o));
      canvas.drawCircle(p, 1.8, Paint()..color = const Color(0xFFFFF6B0).withOpacity(.95 * o));
    }
  }

  @override
  bool shouldRepaint(_FireflyPainter old) => old.t != t;
}
