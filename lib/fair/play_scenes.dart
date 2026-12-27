import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../players/player_summary.dart';
import '../players/players.dart';
import '../ui/tokens.dart';

// The pictures two of the fair's games are played on: the rope of Tug of
// Words and the river of Word Bridge (2026-12-25; they were a row of boxes and
// a plain blue bar).

const _grass = Color(0xFF8CC95A), _hill = Color(0xFFA6D77F);
const _skyTop = Color(0xFF8FD3F4), _skyLow = Color(0xFFD9F1FB);

Paint _fill(Color c) => Paint()..color = c;

Paint _line(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _paintSky(Canvas canvas, Size size) {
  canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_skyTop, _skyLow])
            .createShader(Offset.zero & size));
  void cloud(double x, double y, double r) {
    final p = _fill(const Color(0xCCFFFFFF));
    canvas
      ..drawCircle(Offset(x, y), r, p)
      ..drawCircle(Offset(x + r * 0.95, y + r * 0.25), r * 0.72, p)
      ..drawCircle(Offset(x - r * 0.95, y + r * 0.28), r * 0.62, p);
  }

  cloud(size.width * 0.22, size.height * 0.16, 9);
  cloud(size.width * 0.72, size.height * 0.12, 11);
}

/// Two people never wear the same colour: [wanted], or another when it is
/// already [taken].
Color otherColor(Color wanted, Color taken) =>
    wanted == taken ? kPlayerColors.firstWhere((c) => c != taken && c != WColors.white) : wanted;

/// The rope between the two of you: them on the left, you on the right, and
/// the flag in the middle moving toward whoever is ahead.
class TugRopeScene extends StatelessWidget {
  const TugRopeScene({
    super.key,
    required this.position,
    required this.goal,
    required this.them,
    required this.me,
    this.fromMiddle = false,
    this.height = 116,
  });

  /// Squares toward you (minus: toward them), up to [goal] either way.
  final int position;
  final int goal;
  final Player them, me;

  /// The end of a match: the flag starts in the middle and goes to where it
  /// finished.
  final bool fromMiddle;
  final double height;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    final side = (height * 0.4).clamp(38.0, 76.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: fromMiddle ? 0 : position.toDouble(), end: position.toDouble()),
          duration: still ? Duration.zero : Duration(milliseconds: fromMiddle ? 1100 : 450),
          curve: fromMiddle ? Curves.easeInOutBack : Curves.easeOutBack,
          builder: (context, at, _) {
            // Whoever is being pulled leans in with the rope.
            final lean = at / goal * 9;
            return CustomPaint(
              painter: _TugPainter(at: at, goal: goal, them: them.color, me: me.color, lean: lean, side: side),
              child: Stack(children: [
                SizedBox.shrink(key: ValueKey('tug-marker-$position')),
                Positioned(left: 8 + lean, top: height * 0.5 - side / 2, child: PlayerAvatar(player: them, size: side)),
                Positioned(right: 8 - lean, top: height * 0.5 - side / 2, child: PlayerAvatar(player: me, size: side)),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _TugPainter extends CustomPainter {
  const _TugPainter(
      {required this.at, required this.goal, required this.them, required this.me, required this.lean, required this.side});

  final double at, lean, side;
  final int goal;
  final Color them, me;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    _paintSky(canvas, size);
    canvas
      ..drawOval(Rect.fromLTWH(-w * 0.2, h * 0.52, w * 0.9, h), _fill(_hill))
      ..drawOval(Rect.fromLTWH(w * 0.35, h * 0.55, w * 0.95, h), _fill(_hill))
      ..drawRect(Rect.fromLTRB(0, h * 0.68, w, h), _fill(_grass));
    // The mud between you, a peg at each end and one in the middle.
    final mid = w / 2, reach = w / 2 - side - 32, y = h * 0.5;
    canvas.drawOval(
        Rect.fromCenter(center: Offset(mid, h * 0.86), width: reach * 1.25, height: 18), _fill(const Color(0xFFB98A56)));
    void peg(double x, Color c, double top) {
      canvas
        ..drawLine(Offset(x, h * 0.88), Offset(x, h * 0.88 - top), _line(WColors.ink, 6))
        ..drawLine(Offset(x, h * 0.88), Offset(x, h * 0.88 - top), _line(c, 3));
    }

    peg(mid - reach, them, 20);
    peg(mid + reach, me, 20);
    peg(mid, WColors.white, 12);
    // The rope, from hand to hand.
    final a = Offset(side + lean, y), b = Offset(w - side + lean, y);
    canvas
      ..drawLine(a.translate(0, h * 0.3), b.translate(0, h * 0.3), _line(const Color(0x221B3A4A), 6))
      ..drawLine(a, b, _line(WColors.ink, 12))
      ..drawLine(a, b, _line(const Color(0xFFD9A25F), 8))
      ..drawLine(a.translate(0, -1.6), b.translate(0, -1.6), _line(const Color(0xFFF1CB8E), 2.4));
    final strand = _line(const Color(0xFF9A6630), 1.6);
    // The twist travels with the pull.
    for (var x = a.dx + 4 + (at * reach / goal) % 9; x < b.dx - 2; x += 9) {
      canvas.drawLine(Offset(x - 2, y + 3), Offset(x + 2, y - 3), strand);
    }
    // The flag.
    final fx = mid + at / goal * reach;
    final flag = Path()
      ..moveTo(fx - 11, y + 4)
      ..lineTo(fx + 11, y + 4)
      ..lineTo(fx + 11, y + 32)
      ..lineTo(fx, y + 25)
      ..lineTo(fx - 11, y + 32)
      ..close();
    final knot = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(fx, y), width: 27, height: 15), const Radius.circular(6));
    canvas
      ..drawPath(flag, _fill(WColors.brick))
      ..drawPath(flag, _line(WColors.ink, 2.5))
      ..drawRRect(knot, _fill(const Color(0xFFE0604A)))
      ..drawRRect(knot, _line(WColors.ink, 2.5));
  }

  @override
  bool shouldRepaint(_TugPainter o) => o.at != at || o.them != them || o.me != me || o.lean != lean || o.side != side;
}

/// The river of Word Bridge: a bank on each side with one of you on it, and a
/// place for each plank on the arch between.
class RiverScene extends StatelessWidget {
  const RiverScene({super.key, required this.length, required this.left, required this.right, required this.plank});

  final int length;

  /// You on the left, your partner on the right.
  final Player left, right;

  /// The plank at place [i], drawn in a square of [side].
  final Widget Function(int i, double side) plank;

  static const _height = 210.0, _bank = 34.0;

  @override
  Widget build(BuildContext context) => Container(
        height: _height,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: BoxDecoration(
          border: Border.all(color: WColors.ink, width: WSize.outline),
          borderRadius: BorderRadius.circular(16),
        ),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final step = math.min(52.0, (w - _bank * 2) / length), side = step - 3;
          final start = (w - step * length) / 2;
          // The arch: highest in the middle.
          Offset at(double k) => Offset(start + step * length * k, 122 - 34 * 4 * k * (1 - k));
          double tilt(double k) => -34 * 4 * (1 - 2 * k) / (step * length);
          return CustomPaint(
            painter: _RiverPainter(from: at(0), to: at(1), at: at),
            child: Stack(children: [
              Positioned(left: 6, top: 52, child: PlayerAvatar(player: left, size: 36)),
              Positioned(right: 6, top: 52, child: PlayerAvatar(player: right, size: 36)),
              for (var i = 0; i < length; i++)
                Positioned(
                  left: at((i + 0.5) / length).dx - side / 2,
                  top: at((i + 0.5) / length).dy - side / 2,
                  width: side,
                  height: side,
                  child: Transform.rotate(angle: math.atan(tilt((i + 0.5) / length)) * 0.8, child: plank(i, side)),
                ),
            ]),
          );
        }),
      );
}

class _RiverPainter extends CustomPainter {
  const _RiverPainter({required this.from, required this.to, required this.at});

  final Offset from, to;
  final Offset Function(double k) at;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    _paintSky(canvas, size);
    canvas
      ..drawOval(Rect.fromLTWH(-w * 0.15, 78, w * 0.8, 120), _fill(_hill))
      ..drawOval(Rect.fromLTWH(w * 0.4, 84, w * 0.8, 120), _fill(_hill))
      ..drawRect(
          Rect.fromLTRB(0, 142, w, h),
          Paint()
            ..shader = const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5BB9EE), Color(0xFF2F86C9)])
                .createShader(Rect.fromLTRB(0, 142, w, h)));
    final ripple = _line(const Color(0x66FFFFFF), 2);
    for (final (x, y) in const [(0.3, 156.0), (0.62, 164.0), (0.42, 178.0), (0.72, 190.0), (0.26, 194.0)]) {
      canvas.drawPath(
          Path()
            ..moveTo(w * x - 14, y)
            ..quadraticBezierTo(w * x - 7, y - 4, w * x, y)
            ..quadraticBezierTo(w * x + 7, y + 4, w * x + 14, y),
          ripple);
    }
    // The two banks.
    void bank(double edge, double out) {
      final path = Path()
        ..moveTo(edge - out * 60, 88)
        ..lineTo(edge, 88 + 22)
        ..quadraticBezierTo(edge + out * 16, 134, edge + out * 4, 160)
        ..quadraticBezierTo(edge + out * 2, 190, edge + out * 14, h + 4)
        ..lineTo(edge - out * 60, h + 4)
        ..close();
      canvas
        ..drawPath(path, _fill(const Color(0xFFB98A56)))
        ..save()
        ..clipPath(path)
        ..drawRect(Rect.fromLTRB(0, 80, w, 124), _fill(_grass))
        ..restore()
        ..drawPath(path, _line(WColors.ink.withOpacity(0.35), 2));
    }

    bank(math.max(from.dx, 26), 1);
    bank(math.min(to.dx, w - 26), -1);
    // The rope under the planks.
    final under = Path();
    for (var i = 0; i <= 24; i++) {
      final p = at(i / 24).translate(0, 14);
      i == 0 ? under.moveTo(p.dx, p.dy) : under.lineTo(p.dx, p.dy);
    }
    canvas
      ..drawPath(under.shift(const Offset(0, 52)), _line(const Color(0x221B3A4A), 12))
      ..drawPath(under, _line(WColors.ink, 7))
      ..drawPath(under, _line(const Color(0xFFD9A25F), 4));
  }

  @override
  bool shouldRepaint(_RiverPainter o) => o.from != from || o.to != to;
}
