import 'package:flutter/material.dart';

import 'tokens.dart';

/// An open chest full of coins, for the reward moment.
class GoldChest extends StatelessWidget {
  const GoldChest({super.key, this.size = 118});

  final double size;

  @override
  Widget build(BuildContext context) =>
      ExcludeSemantics(child: CustomPaint(size: Size(size * 1.2, size), painter: const _ChestPainter()));
}

class _ChestPainter extends CustomPainter {
  const _ChestPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120, size.height / 100);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = WColors.ink;
    void box(RRect r, List<Color> colors) {
      canvas.drawRRect(
          r,
          Paint()
            ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors)
                .createShader(r.outerRect));
      canvas.drawRRect(r, ink);
    }

    RRect at(double l, double t, double w, double h, [double round = 6]) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(round));

    // A glow, then the lid standing open behind.
    canvas.drawCircle(
        const Offset(60, 48),
        58,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFFFFF3B0), Color(0x00FFF3B0)])
              .createShader(Rect.fromCircle(center: const Offset(60, 48), radius: 58)));
    const wood = [Color(0xFFB9743A), Color(0xFF8A4F22)], gold = [Color(0xFFFFE07A), Color(0xFFE3A21A)];
    box(at(18, 12, 84, 36, 16), wood);
    box(at(26, 19, 68, 26, 10), const [Color(0xFF6E3C18), Color(0xFF4E2A10)]);
    for (final x in const [24.0, 86.0]) {
      box(at(x, 12, 10, 34, 4), gold);
    }
    // Coins heaped to the brim.
    for (final (x, y) in const [(34.0, 47.0), (86.0, 47.0), (47.0, 41.0), (73.0, 41.0), (60.0, 36.0), (40.0, 52.0), (80.0, 52.0), (60.0, 49.0)]) {
      final c = Offset(x, y);
      canvas.drawCircle(c, 10, Paint()..color = const Color(0xFFF6C443));
      canvas.drawCircle(c, 10, ink..strokeWidth = 2.2);
      canvas.drawCircle(
          c,
          5.6,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0xFFFFE9A0));
    }
    ink.strokeWidth = 3;
    box(at(14, 52, 92, 40, 8), wood);
    box(at(14, 52, 92, 9, 4), gold);
    for (final x in const [22.0, 88.0]) {
      box(at(x, 52, 10, 40, 3), gold);
    }
    box(at(51, 55, 18, 20, 5), gold);
    canvas.drawCircle(const Offset(60, 63), 3, Paint()..color = WColors.ink);
    canvas.drawRect(const Rect.fromLTWH(58.6, 63, 2.8, 7), Paint()..color = WColors.ink);
  }

  @override
  bool shouldRepaint(_ChestPainter old) => false;
}
