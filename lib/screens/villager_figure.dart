import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../letterra/globe_art.dart';
import '../letterra/town_layer.dart' show paintTownPerson;
import '../letterra/town_life.dart';
import '../villagers/families.dart' show isKid;
import '../villagers/villager_look.dart';

// A villager standing by themselves (2026-12-24), the same little 3D person as
// on the planet, with their own look: on Me's islands and on the shelves of the
// Villagers page.

/// How long a hop is, and how often one comes, in seconds.
const _hopFor = 0.55, _hopEvery = 6.0;

class VillagerFigure extends StatelessWidget {
  const VillagerFigure({super.key, required this.id, this.best = false, required this.height, this.clock, this.wave = false, this.look});

  final String id;
  final bool best;

  /// Another look than their own, to try on.
  final VillagerLook? look;

  /// How tall they are; the widget is a little taller, for the hop.
  final double height;

  /// Turns once in [kFigureClock]; null or stopped: they stand still.
  final Animation<double>? clock;

  /// Waving, for someone who wants something.
  final bool wave;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: height * 1.1,
        height: height * 1.25,
        child: CustomPaint(painter: _FigurePainter(this)),
      );
}

/// What one turn of Home's slow clock takes, in seconds.
const kFigureClock = 90.0;

class _FigurePainter extends CustomPainter {
  _FigurePainter(this.who)
      : look = who.look ?? VillagerLook.of(who.id),
        super(repaint: Listenable.merge([who.clock, GlobeArt.closeUp]));

  final VillagerLook look;

  final VillagerFigure who;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = Offset(size.width / 2, size.height - who.height * 0.06);
    final sheet = GlobeArt.loaded?.life;
    if (sheet == null) {
      canvas.save();
      canvas.translate(foot.dx, foot.dy);
      canvas.scale(who.height / 44);
      paintVillager(canvas, Offset.zero, look, best: who.best);
      canvas.restore();
      return;
    }
    final clock = who.clock, time = (clock?.value ?? 0) * kFigureClock;
    final moving = clock != null && clock.isAnimating;
    // Everyone hops in their own time.
    final beat = (time + who.id.hashCode % 60 / 10) % _hopEvery;
    final hop = moving && beat < _hopFor ? 0.2 * math.sin(math.pi * beat / _hopFor) : 0.0;
    final pose = hop > 0 ? 'cheer_f2' : (who.wave ? (moving && (time * 3).floor().isOdd ? 'wave_f1' : 'wave_f0') : 'idle_f');
    final walker = TownWalker.standing(TownFolk(id: who.id, name: '', best: who.best), pose: pose, hop: hop, look: look);
    paintTownPerson(canvas, sheet, walker, foot, who.height / 0.9, time);
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.look.key != look.key || old.who.id != who.id || old.who.best != who.best || old.who.height != who.height || old.who.wave != who.wave || old.who.clock != who.clock;
}

/// A villager as a widget: head-to-toe or, with [portrait], head and
/// shoulders cropped for cards. [size] is the height.
class VillagerFace extends StatelessWidget {
  const VillagerFace({super.key, required this.id, required this.name, this.size = 56, this.happy = false, this.wave = 0, this.harbor});

  final String id;
  final String name;
  final double size;

  /// Whose village they live in, by harbor; null for your own.
  final int? harbor;

  /// A best friend wears a gold scarf.
  final bool happy;

  /// 0-1: lifts an arm in a wave (the move-in moment).
  final double wave;

  @override
  Widget build(BuildContext context) {
    final look = VillagerLook.of(id, harbor: harbor);
    return ExcludeSemantics(
      child: SizedBox(
        width: size * 0.9,
        height: size,
        child: CustomPaint(painter: _FacePainter(id, look, happy, wave)),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.id, this.look, this.best, this.wave) : super(repaint: GlobeArt.closeUp);
  final String id;
  final VillagerLook look;
  final bool best;
  final double wave;

  @override
  void paint(Canvas canvas, Size size) {
    final kid = isKid(id), sheet = GlobeArt.loaded?.life;
    if (sheet != null) {
      // The very person who walks about town, a child small beside a grown-up.
      final tall = size.height * (kid ? 0.72 : 0.9);
      final walker = TownWalker.standing(TownFolk(id: id, name: '', best: best),
          pose: wave > 0.5 ? 'wave_f1' : (wave > 0 ? 'wave_f0' : 'idle_f'), look: look);
      paintTownPerson(canvas, sheet, walker, Offset(size.width / 2, size.height * 0.95), tall / 0.9 / walker.size, 0);
      return;
    }
    // The figure is about 56 units tall (hat included) and 30 wide.
    final s = size.height / 56;
    canvas.translate(size.width / 2, size.height - 3 * s);
    canvas.scale(kid ? s * 0.76 : s);
    paintVillager(canvas, Offset.zero, look, best: best, wave: wave, bob: 0);
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.id != id || old.look.key != look.key || old.best != best || old.wave != wave;
}

/// The picture for the "Someone moved in!" moment: a glow, the villager pops
/// out and waves, and a little house appears beside them. With Reduce motion
/// it is just the finished picture.
class MoveInPicture extends StatefulWidget {
  const MoveInPicture({super.key, required this.id, required this.name, this.size = 110});

  final String id;
  final String name;
  final double size;

  @override
  State<MoveInPicture> createState() => _MoveInPictureState();
}

class _MoveInPictureState extends State<MoveInPicture> with SingleTickerProviderStateMixin, CloseUpArt {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = _c.isCompleted;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          // 0-0.2 pop, then wave; the house arrives at 0.25 and stays.
          final t = still ? 1.0 : _c.value;
          final pop = still ? 1.0 : Curves.elasticOut.transform((t / 0.2).clamp(0.0, 1.0));
          final house = still ? 1.0 : Curves.easeOutBack.transform(((t - 0.25) / 0.2).clamp(0.0, 1.0));
          final wave = still ? 0.0 : (t > 0.3 ? (t - 0.3) / 0.7 : 0.0);
          final s = widget.size;
          return SizedBox(
            width: s * 2,
            height: s,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Positioned.fill(
                  child: Center(
                    child: Container(
                      width: s * 1.1,
                      height: s * 1.1,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [const Color(0xFFFFF3B0).withOpacity((0.9 * pop).clamp(0.0, 1.0)), const Color(0x00FFF3B0)]),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: s * 0.12,
                  bottom: 0,
                  child: Transform.scale(
                    scale: house,
                    alignment: Alignment.bottomCenter,
                    child: Icon(Icons.cottage_rounded, size: s * 0.62, color: const Color(0xFFD9825B)),
                  ),
                ),
                Positioned(
                  left: s * 0.3,
                  bottom: 0,
                  child: Transform.scale(
                    scale: pop,
                    alignment: Alignment.bottomCenter,
                    child: VillagerFace(id: widget.id, name: widget.name, size: s, wave: wave),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
