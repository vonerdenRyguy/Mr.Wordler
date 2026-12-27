import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../letterra/globe_art.dart';
import '../letterra/town_layer.dart' show paintTownPerson;
import '../letterra/town_life.dart';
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
        super(repaint: who.clock);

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
