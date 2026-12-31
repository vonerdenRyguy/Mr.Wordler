import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import 'play_turn.dart';
import 'play_widgets.dart';

// The paper you draw on with a finger, for Draw it and Pass it on.

/// The sheet of paper, as big as there is room for.
class PlayPaper extends StatelessWidget {
  const PlayPaper({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: AspectRatio(
            aspectRatio: kPaper,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: WColors.ink, width: WSize.outline),
                boxShadow: wLip(WSize.lipSmall),
              ),
              child: ClipRRect(borderRadius: BorderRadius.circular(16), child: RepaintBoundary(child: child)),
            ),
          ),
        ),
      );
}

/// A drawing being made. Tells its listeners when a line starts, ends or goes;
/// [pen] when the line gets longer.
class Sketch extends ChangeNotifier {
  // Counts the points, so the paper is drawn again and nothing else.
  final pen = ValueNotifier(0);
  final List<InkLine> lines = [];
  int color = 0;
  int _ink = 0;
  int? _finger;

  /// No more lines: it is on its way.
  bool locked = false;

  /// Points nearer than this to the last one are left out.
  static const _least = .008;

  bool get isEmpty => lines.isEmpty;
  bool get full => _ink >= InkText.limit - 16;
  String get text => InkText.write(lines);

  void _down(PointerDownEvent e, Size size) {
    if (_finger != null || full || locked) return;
    _finger = e.pointer;
    _ink += 6;
    lines.add(InkLine(color, [_on(e.localPosition, size)]));
    notifyListeners();
  }

  void _move(PointerMoveEvent e, Size size) {
    if (e.pointer != _finger || full) return;
    final points = lines.last.points, p = _on(e.localPosition, size);
    final (x, y) = points.last;
    if (math.sqrt(math.pow(p.$1 - x, 2) + math.pow(p.$2 - y, 2)) < _least) return;
    points.add(p);
    _ink += 4;
    pen.value++;
  }

  void _up(PointerEvent e) {
    if (e.pointer != _finger) return;
    _finger = null;
    notifyListeners();
  }

  (double, double) _on(Offset p, Size size) =>
      ((p.dx / size.width).clamp(0.0, 1.0), (p.dy / size.height).clamp(0.0, 1.0));

  void pick(int color) {
    this.color = color;
    notifyListeners();
  }

  void undo() {
    final gone = lines.removeLast();
    _ink -= 2 + gone.points.length * 4;
    _finger = null;
    notifyListeners();
  }

  void clear() {
    lines.clear();
    _ink = 0;
    _finger = null;
    notifyListeners();
  }

  @override
  void dispose() {
    pen.dispose();
    super.dispose();
  }
}

/// The paper to draw [sketch] on.
class SketchPaper extends StatelessWidget {
  const SketchPaper(this.sketch, {super.key});
  final Sketch sketch;

  @override
  Widget build(BuildContext context) => PlayPaper(
        child: LayoutBuilder(
          builder: (context, box) => Listener(
            key: const ValueKey('draw-paper'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => sketch._down(e, box.biggest),
            onPointerMove: (e) => sketch._move(e, box.biggest),
            onPointerUp: sketch._up,
            onPointerCancel: sketch._up,
            child: Semantics(
              label: 'Paper to draw on',
              child: Stack(fit: StackFit.expand, children: [
                if (sketch.isEmpty)
                  Center(child: Text('Draw here', style: WText.heading.copyWith(fontSize: 24, color: WColors.muted))),
                CustomPaint(size: Size.infinite, painter: InkPainter(List.of(sketch.lines), repaint: sketch.pen)),
              ]),
            ),
          ),
        ),
      );
}

/// The pens, and taking a line back.
class SketchPens extends StatelessWidget {
  const SketchPens(this.sketch, {super.key});
  final Sketch sketch;

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (final (i, ink) in kInks.indexed)
          Semantics(
            button: true,
            selected: sketch.color == i,
            label: ink.name,
            child: GestureDetector(
              key: ValueKey('ink-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => sketch.pick(i),
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: sketch.color == i ? 46 : 36,
                    height: sketch.color == i ? 46 : 36,
                    decoration: BoxDecoration(
                      color: ink.color,
                      shape: BoxShape.circle,
                      border: Border.all(color: sketch.color == i ? WColors.ink : Colors.white, width: 3.5),
                    ),
                  ),
                ),
              ),
            ),
          ),
        IconButton(
          key: const ValueKey('draw-undo'),
          tooltip: 'Take back',
          iconSize: 32,
          color: WColors.ink,
          onPressed: sketch.isEmpty ? null : sketch.undo,
          icon: const Icon(Icons.undo_rounded),
        ),
      ]);
}

/// Somebody's drawing, drawn again in front of you, faster the longer it is.
class InkReplay extends StatefulWidget {
  const InkReplay(this.ink, {super.key, this.still = false});
  final String ink;
  final bool still;

  @override
  State<InkReplay> createState() => _InkReplayState();
}

class _InkReplayState extends State<InkReplay> with SingleTickerProviderStateMixin {
  late final List<InkLine> _lines = InkText.read(widget.ink);
  late final double _length = InkText.length(_lines);
  late final AnimationController _drawn;

  @override
  void initState() {
    super.initState();
    _drawn = AnimationController(
        vsync: this, duration: Duration(milliseconds: (900 + _length * 700).clamp(1200, 6500).round()));
    widget.still ? _drawn.value = 1 : _drawn.forward();
  }

  @override
  void dispose() {
    _drawn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'A drawing',
        child: CustomPaint(size: Size.infinite, painter: InkPainter(_lines, much: _drawn, length: _length, repaint: _drawn)),
      );
}
