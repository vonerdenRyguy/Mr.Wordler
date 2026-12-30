import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import '../villagers/village_book.dart';

/// What is said about [v]: pink for a girl, blue for a boy.
Color sayColor(Villager v) => v.girl ? const Color(0xFFB0376A) : const Color(0xFF23669E);

/// What [by] says, in a speech bubble that points at them, with a button that
/// reads it aloud.
class SayBubble extends StatelessWidget {
  const SayBubble({super.key, required this.by, required this.text, this.tail = .5, this.up = false, this.showName = true, required this.onSpeak});
  final Villager by;
  final String text;

  /// Where it points, from 0 (left) to 1.
  final double tail;

  /// Whether they are above it rather than below.
  final bool up, showName;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _BubblePainter(tail, up),
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 10 + (up ? _BubblePainter.tailHigh : 0), 6, 14 + (up ? 0 : _BubblePainter.tailHigh)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Semantics(
                  liveRegion: true,
                  label: '${by.name}: $text',
                  excludeSemantics: true,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (showName) ...[
                      Text(by.name, style: WText.label.copyWith(fontSize: 18, color: sayColor(by))),
                      const SizedBox(height: 2),
                    ],
                    Text(text, key: const ValueKey('say-text'), style: WText.heading.copyWith(fontSize: 26, height: 1.18)),
                  ]),
                ),
              ),
            ),
            Semantics(
              button: true,
              label: 'Read it to me',
              child: InkResponse(
                key: const ValueKey('say-aloud'),
                radius: 28,
                onTap: onSpeak,
                child: const SizedBox(width: 48, height: 48, child: Icon(Icons.volume_up_rounded, size: 30, color: WColors.ink)),
              ),
            ),
          ]),
        ),
      );
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.tail, this.up);
  final double tail;
  final bool up;
  static const tailHigh = 20.0;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromLTWH(0, up ? tailHigh : 0, size.width, size.height - tailHigh);
    final x = (size.width * tail).clamp(44.0, size.width - 44);
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(24))),
      Path()
        ..moveTo(x - 16, up ? box.top + 2 : box.bottom - 2)
        ..lineTo(x + (tail < .5 ? -4 : 4), up ? 0 : size.height)
        ..lineTo(x + 16, up ? box.top + 2 : box.bottom - 2)
        ..close(),
    );
    canvas
      ..drawPath(shape.shift(const Offset(0, 4)), Paint()..color = const Color(0x333B2A1E))
      ..drawPath(shape, Paint()..color = WColors.white)
      ..drawPath(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round
            ..color = WColors.ink);
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) => oldDelegate.tail != tail || oldDelegate.up != up;
}
