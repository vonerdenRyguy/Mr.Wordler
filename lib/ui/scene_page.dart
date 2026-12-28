import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';
import 'wordler_scaffold.dart';

// A page that is a little scene: sky with clouds at the top, grass with your
// family on it, and one brown panel at the bottom with the thing to do (Our
// word and Our goal, 2026-12-28).

class ScenePage extends StatelessWidget {
  const ScenePage({super.key, required this.title, required this.scene, required this.panel, this.actions = const []});

  final String title;

  /// Fills the room the panel leaves. It may not use a LayoutBuilder.
  final Widget scene;
  final Widget panel;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => WordlerScaffold(
        title: title,
        actions: actions,
        // Sky above, and soil behind the phone's own bar, so both run to the
        // edges of the glass.
        behind: Column(children: [
          const Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [WColors.sky, WColors.wallSky, WColors.wallSky],
                  stops: [0, .65, 1],
                ),
              ),
              child: SizedBox.expand(),
            ),
          ),
          Container(height: MediaQuery.paddingOf(context).bottom, color: WColors.soil),
        ]),
        // Only very large text needs to scroll.
        body: CustomScrollView(slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: scene),
              Container(
                padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 14, WSize.screenPadding, 12),
                decoration: const BoxDecoration(
                  color: WColors.soil,
                  border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
                ),
                child: panel,
              ),
            ]),
          ),
        ]),
      );
}

/// Rolling grass along the bottom of its box, [height] of it at the middle.
class GrassPainter extends CustomPainter {
  const GrassPainter({this.height = 70});

  final double height;

  @override
  void paint(Canvas canvas, Size size) {
    // The sky to the panel, whatever is behind the page.
    canvas.clipRect(Offset.zero & size);
    void hill(double top, double lean, Color color) => canvas.drawPath(
        Path()
          ..moveTo(0, size.height - top + lean)
          ..quadraticBezierTo(size.width / 2, size.height - top - 34, size.width, size.height - top - lean)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        Paint()..color = color);
    hill(height + 16, -18, WColors.hillFar);
    hill(height, 12, WColors.hillMid);
    hill(height * .45, -4, WColors.hillNear);
  }

  @override
  bool shouldRepaint(GrassPainter oldDelegate) => oldDelegate.height != height;
}

/// Paper bits falling over a happy page. Standing still they are just spread
/// about.
class Confetti extends StatelessWidget {
  const Confetti({super.key, required this.clock, required this.turns});

  final Animation<double> clock;

  /// How often they fall while [clock] goes round once.
  final int turns;

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: CustomPaint(size: Size.infinite, painter: _ConfettiPainter(clock, turns)));
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.clock, this.turns) : super(repaint: clock);

  final Animation<double> clock;
  final int turns;

  static const _colors = [WColors.sun, WColors.coral, WColors.lilac, WColors.leaf, WColors.white, WColors.brick];
  static final _bits = () {
    final r = math.Random(7);
    return [for (var i = 0; i < 46; i++) (r.nextDouble(), r.nextDouble(), 1 + r.nextInt(2), r.nextDouble() * 6)];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    for (final (i, (x, y, speed, spin)) in _bits.indexed) {
      final t = clock.value * turns * speed;
      final at = Offset((x + .03 * math.sin(2 * math.pi * t * 2 + spin)) * size.width,
          ((y + t) % 1.0) * (size.height + 30) - 15);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(spin + 2 * math.pi * t * 3)
        ..drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -3.5, 10, 7), const Radius.circular(2)),
            Paint()..color = _colors[i % _colors.length])
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => oldDelegate.clock != clock;
}
