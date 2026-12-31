import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/globe_view.dart' show TownGift;
import '../ui/chunky_button.dart' show ChunkyKind;
import '../ui/wordler_dialog.dart';
import 'draw_screens.dart' show drawingName;
import 'play_turn.dart';
import 'play_widgets.dart';
import 'plays.dart';

// Guessed drawings hang beside the buildings of both villages (Draw it).

/// So many hang at once, the newest ones.
const int kHungDrawings = 3;

/// The drawings by [buildings] (their words, in the village's order) in the
/// village of [who]. [taken] counts what stands by each building already.
List<TownGift> drawingGifts(
  PlayTable table,
  String who, {
  required List<String> buildings,
  required Map<String, int> taken,
  required void Function(PlayTurn drawing) onTap,
}) {
  if (buildings.isEmpty) return const [];
  return [
    for (final t in drawingsOf(table.turns, who).take(kHungDrawings))
      if (playNumber(t.id) % buildings.length case final run)
        (
          run: run,
          home: null,
          spot: taken[buildings[run]] = (taken[buildings[run]] ?? -1) + 1,
          big: 1.55,
          label: 'A drawing: ${drawingName(t, table)}',
          build: (size) => _Easel(ink: t.ink, size: size),
          onTap: () => onTap(t),
        ),
  ];
}

/// The drawing on a wooden easel, standing on the grass.
class _Easel extends StatelessWidget {
  const _Easel({required this.ink, required this.size});
  final String ink;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: const _EaselPainter(),
        child: Align(
          alignment: const Alignment(0, -.72),
          child: FramedDrawing(ink: ink, height: size * .72),
        ),
      );
}

class _EaselPainter extends CustomPainter {
  const _EaselPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    Offset at(double x, double y) => Offset(x * s, y * s);
    canvas.drawOval(Rect.fromCenter(center: at(.56, .955), width: s * .74, height: s * .1), Paint()..color = const Color(0x3A1E3408));
    void leg(Offset from, Offset to, Color color) => canvas.drawLine(
        from,
        to,
        Paint()
          ..color = color
          ..strokeWidth = s * .05
          ..strokeCap = StrokeCap.round);
    // The one behind, the two in front, and the ledge it stands on.
    leg(at(.5, .1), at(.6, .9), const Color(0xFF7C4B1B));
    leg(at(.46, .04), at(.24, .96), const Color(0xFFA66626));
    leg(at(.54, .04), at(.76, .96), const Color(0xFFA66626));
    leg(at(.2, .835), at(.8, .835), const Color(0xFF8D5520));
  }

  @override
  bool shouldRepaint(_EaselPainter old) => false;
}

/// The drawing, big, with the way to take it down.
Future<void> showDrawing(BuildContext context, WidgetRef ref, PlayTurn t) async {
  var down = false;
  await showWordlerDialog<void>(
    context,
    title: drawingName(t, ref.read(playTableProvider)),
    body: Center(child: FramedDrawing(ink: t.ink, height: 260)),
    actions: [
      WordlerDialogAction('Close', () {}),
      WordlerDialogAction('Take it down', () => down = true, kind: ChunkyKind.secondary),
    ],
  );
  if (!down || !context.mounted) return;
  await showWordlerDialog<void>(
    context,
    title: 'Take it down?',
    bodyText: 'It will be gone from both your villages.',
    actions: [
      WordlerDialogAction('Keep it', () {}),
      WordlerDialogAction('Take it down', () => ref.read(playActionsProvider).takeDown(t), kind: ChunkyKind.danger),
    ],
  );
}

/// A pencil drawing, for a card or a tile.
class DrawPicture extends StatelessWidget {
  const DrawPicture({super.key, this.size = 54});
  final double size;

  // A house with the sun over it, the way everybody draws one.
  static const _lines = [
    InkLine(1, [(.18, .5), (.18, .9), (.72, .9), (.72, .5)]),
    InkLine(5, [(.1, .54), (.45, .22), (.8, .54)]),
    InkLine(4, [(.38, .88), (.38, .66), (.54, .66), (.54, .88)]),
    InkLine(2, [(.8, .14), (.88, .1), (.94, .17), (.88, .24), (.8, .2), (.8, .14)]),
    InkLine(3, [(.04, .93), (.5, .95), (.96, .92)]),
  ];

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Center(
          child: Container(
            width: size * kPaper,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFB9762E), width: size * .07),
              borderRadius: BorderRadius.circular(size * .06),
            ),
            child: CustomPaint(painter: InkPainter(_lines, thick: 2.2)),
          ),
        ),
      );
}
