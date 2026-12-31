import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/letter_tile.dart';
import '../letterra/globe_art.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../screens/planet_news_painter.dart' show paintNewsHen;
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import 'play_turn.dart';

// What the screens of Hide the hen and Draw it are made of.

/// One of the screens: something behind, who is talking on top, and what to do
/// at the bottom.
class PlayPage extends StatelessWidget {
  const PlayPage({super.key, this.back, required this.top, this.middle, this.bottom});

  final Widget? back;
  final Widget top;
  final Widget? middle, bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFD6EFEF),
        body: Stack(fit: StackFit.expand, children: [
          back ??
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFBFE6F7), Color(0xFFEAF6E4)],
                  ),
                ),
              ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  ChunkyIconButton(
                      icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 10),
                  Expanded(child: top),
                ]),
                Expanded(child: middle ?? const SizedBox()),
                if (bottom case final b?) b,
              ]),
            ),
          ),
        ]),
      );
}

/// A white card with the usual edge.
class PlayCard extends StatelessWidget {
  const PlayCard({super.key, required this.child, this.padding = const EdgeInsets.all(12)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: WColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: WColors.ink, width: WSize.outline),
          boxShadow: wLip(WSize.lipSmall),
        ),
        child: child,
      );
}

/// Somebody saying something.
class Says extends StatelessWidget {
  const Says(this.who, this.text, {super.key});
  final Player who;
  final String text;

  @override
  Widget build(BuildContext context) => PlayCard(
        child: Row(children: [
          PlayerAvatar(player: who, size: 52),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(text, style: WText.heading.copyWith(fontSize: 20, height: 1.2, color: WColors.ink)),
            ),
          ),
        ]),
      );
}

/// A few words in a pill.
class PlayPill extends StatelessWidget {
  const PlayPill(this.text, {super.key, this.color = WColors.white, this.size = 18});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        child: Text(text, textAlign: TextAlign.center, style: WText.button.copyWith(fontSize: size, color: WColors.ink)),
      );
}

/// The end of a turn: what there is to say, any coins, and the buttons.
class PlayEnd extends StatelessWidget {
  const PlayEnd({super.key, this.line, this.coins = 0, required this.buttons});
  final String? line;
  final int coins;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
          if (line case final l?) PlayPill(l),
          if (coins > 0) PlayPill('+$coins coins', key: const ValueKey('play-coins'), color: WColors.sun),
        ]),
        for (final (i, b) in buttons.indexed) ...[SizedBox(height: i == 0 ? 12 : 8), b],
      ]);
}

/// The hen by herself, for a card or a tile.
class HenPicture extends StatelessWidget {
  const HenPicture({super.key, this.size = 54});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: HenPainter((s) => (at: Offset(s.width / 2, s.height * .97), high: s.height * .94))),
      );
}

/// The hen somewhere in a picture: [where] gives her feet and how tall she is.
class HenPainter extends CustomPainter {
  HenPainter(this.where, {this.clock, this.busy = false}) : super(repaint: Listenable.merge([GlobeArt.closeUp, clock]));
  final ({Offset at, double high}) Function(Size size) where;

  /// Seconds, while she moves.
  final Animation<double>? clock;
  final bool busy;

  @override
  void paint(Canvas canvas, Size size) {
    final hen = where(size), t = clock?.value ?? .2;
    final hop = busy && clock != null ? math.sin(t * 9).abs() * hen.high * .14 : 0.0;
    canvas.drawOval(
      Rect.fromCenter(center: hen.at, width: hen.high * .72, height: hen.high * .2),
      Paint()..color = const Color(0x33000000),
    );
    paintNewsHen(canvas, hen.at.translate(0, -hop), hen.high, t, busy: busy && clock != null);
  }

  @override
  bool shouldRepaint(HenPainter oldDelegate) => true;
}

/// A white feather.
void paintFeather(Canvas c, Offset at, double turn, {double size = 1}) {
  c
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..scale(size)
    ..drawOval(const Rect.fromLTWH(-5, -13, 10, 26), Paint()..color = Colors.white)
    ..drawLine(
        const Offset(0, -10),
        const Offset(0, 17),
        Paint()
          ..color = const Color(0xFFCDB9A6)
          ..strokeWidth = 1.6)
    ..restore();
}

/// The print of a hen's foot.
void paintHenStep(Canvas c, Offset at, double turn, double size) {
  Paint pen(Color color, double wide) => Paint()
    ..color = color
    ..strokeWidth = wide
    ..strokeCap = StrokeCap.round;
  c
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn);
  // (Sandy round the edge, to stand out on the grass.)
  for (final p in [pen(const Color(0xFFF3DDB3), size * .72), pen(const Color(0xFF6B3D16), size * .3)]) {
    for (final a in const [-.65, 0.0, .65]) {
      c.drawLine(Offset.zero, Offset(math.sin(a) * size, -math.cos(a) * size), p);
    }
  }
  c.restore();
}

/// The pens.
const List<({Color color, String name})> kInks = [
  (color: Color(0xFF2E2A33), name: 'Black'),
  (color: Color(0xFFE8703F), name: 'Orange'),
  (color: Color(0xFFF2C230), name: 'Yellow'),
  (color: Color(0xFF4C9A3F), name: 'Green'),
  (color: Color(0xFF3F86D8), name: 'Blue'),
  (color: Color(0xFFB565C9), name: 'Purple'),
];

/// The paper's shape, wide by high.
const double kPaper = 5 / 6;

/// A drawing. [much] (0-1) draws it again as far as that; [length] is
/// [InkText.length] of its lines.
class InkPainter extends CustomPainter {
  InkPainter(this.lines, {this.much, this.length = 0, this.thick = 1, super.repaint});

  /// Times the usual line, for a very small picture.
  final double thick;
  final List<InkLine> lines;
  final Animation<double>? much;
  final double length;

  @override
  void paint(Canvas canvas, Size size) {
    var left = much == null || much!.value >= 1 ? double.infinity : much!.value * length;
    for (final l in lines) {
      if (left <= 0) return;
      left -= .06;
      final pen = Paint()
        ..color = kInks[l.color % kInks.length].color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * .026 * thick
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      Offset on((double, double) p) => Offset(p.$1 * size.width, p.$2 * size.height);
      if (l.points.length < 2) {
        if (l.points.isEmpty) continue;
        canvas.drawCircle(on(l.points.first), size.width * .02, Paint()..color = pen.color);
        continue;
      }
      // Through the middles of the steps, so a line is round and not a row of
      // corners.
      final path = Path()..moveTo(on(l.points.first).dx, on(l.points.first).dy);
      for (var i = 1; i < l.points.length; i++) {
        final (ax, ay) = l.points[i - 1];
        final (bx, by) = l.points[i];
        left -= math.sqrt(math.pow(ax - bx, 2) + math.pow(ay - by, 2));
        final a = on(l.points[i - 1]), mid = (a + on(l.points[i])) / 2;
        path.quadraticBezierTo(a.dx, a.dy, mid.dx, mid.dy);
        if (left <= 0) break;
        if (i == l.points.length - 1) path.lineTo(on(l.points[i]).dx, on(l.points[i]).dy);
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(InkPainter oldDelegate) => oldDelegate.lines != lines || oldDelegate.much != much;
}

/// A finished drawing in its wooden frame. Its lines are read once for as long
/// as it hangs there.
class FramedDrawing extends StatefulWidget {
  const FramedDrawing({super.key, required this.ink, required this.height});
  final String ink;
  final double height;

  @override
  State<FramedDrawing> createState() => _FramedDrawingState();
}

class _FramedDrawingState extends State<FramedDrawing> {
  late List<InkLine> _lines = InkText.read(widget.ink);

  @override
  void didUpdateWidget(FramedDrawing old) {
    super.didUpdateWidget(old);
    if (old.ink != widget.ink) _lines = InkText.read(widget.ink);
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height, wood = h * .055;
    return Container(
      height: h,
      width: (h - wood * 2) * kPaper + wood * 2,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFB9762E), width: wood),
        borderRadius: BorderRadius.circular(h * .03),
        boxShadow: h < 120 ? null : const [BoxShadow(color: Color(0x44000000), blurRadius: 14, offset: Offset(0, 8))],
      ),
      child: RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: InkPainter(_lines))),
    );
  }
}

/// Letters in a row; a space is an empty box. [onTap] gets which one.
class LetterRow extends StatelessWidget {
  const LetterRow(this.letters, {super.key, this.side = 48, this.onTap, this.kept = const {}, this.keyName});
  final List<String> letters;
  final double side;
  final ValueChanged<int>? onTap;

  /// Those that are right and stay.
  final Set<int> kept;
  final String? keyName;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final (i, l) in letters.indexed)
            Semantics(
              label: l == ' ' ? 'empty' : l,
              button: onTap != null && l != ' ',
              excludeSemantics: true,
              onTap: onTap == null || l == ' ' ? null : () => onTap!(i),
              child: GestureDetector(
                key: keyName == null ? null : ValueKey('$keyName-$i'),
                behavior: HitTestBehavior.opaque,
                onTap: onTap == null || l == ' ' ? null : () => onTap!(i),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: SizedBox.square(
                    dimension: side,
                    child: l == ' '
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0x22000000),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: WColors.ink, width: 1.5),
                            ),
                          )
                        : LetterTile(letter: l, faceColor: kept.contains(i) ? WColors.leafTint : null),
                  ),
                ),
              ),
            ),
        ]),
      );
}
