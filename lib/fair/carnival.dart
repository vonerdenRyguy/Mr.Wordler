import 'package:flutter/material.dart';

import '../sound/sound_service.dart';
import '../ui/bob.dart';
import '../ui/tokens.dart';
import 'fair_homes.dart';

// The carnival raft (2026-12-27): it floats at the planet's South Pole, its
// name under it, and a tap goes to the games on it.
// tool/globe_art/raft_part.js draws it.

const kRaftPicture = 'assets/fair/raft.webp';
const kTowerPicture = 'assets/fair/tower.webp';
const double kRaftShape = 855 / 893;

/// The raft on the planet: its name, and a red number when a game waits for
/// you.
class CarnivalRaft extends StatelessWidget {
  const CarnivalRaft({super.key, required this.waiting, required this.width, required this.onTap});

  static const double _nameHigh = 27, _nameGap = 3;

  /// How high it is with its name under it.
  static double heightFor(double width) => width / kRaftShape + _nameGap + _nameHigh;

  /// How much its name and red number show. While the raft is still tiny they
  /// would cover it, and the Carnival button says both already.
  static double signsFor(double width) => ((width - 100) / 40).clamp(0.0, 1.0);

  final int waiting;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: waiting == 0 ? 'Carnival games' : 'Carnival games, $waiting waiting for you',
        child: GestureDetector(
          key: const ValueKey('planet-carnival'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            playSfx(context, Sfx.tap);
            onTap();
          },
          child: ExcludeSemantics(
            child: Bob(
              child: SizedBox(
                width: width,
                height: heightFor(width),
                child: Stack(clipBehavior: Clip.none, children: [
                  Image.asset(kRaftPicture, width: width, cacheWidth: 855),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: _nameHigh,
                    child: Opacity(
                      opacity: signsFor(width),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                          decoration: BoxDecoration(
                            color: WColors.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                          ),
                          child: Text('Carnival',
                              textScaler: TextScaler.noScaling,
                              style: WText.buttonSmall.copyWith(fontSize: 16, color: WColors.ink)),
                        ),
                      ),
                    ),
                  ),
                  if (waiting > 0)
                    Positioned(
                      right: 0,
                      top: width * .2,
                      child: Opacity(opacity: signsFor(width), child: WaitingDot(waiting)),
                    ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// The red number.
class WaitingDot extends StatelessWidget {
  const WaitingDot(this.count, {super.key, this.pop = 0});

  final int count;

  /// It pops each time this goes up.
  final int pop;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: ValueKey(pop),
        tween: Tween(begin: pop > 0 ? 2.0 : 1.0, end: 1.0),
        duration: Duration(milliseconds: pop > 0 ? 700 : 0),
        curve: Curves.elasticOut,
        builder: (_, k, child) => Transform.scale(scale: k, child: child),
        child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        height: 26,
        constraints: const BoxConstraints(minWidth: 26),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: WColors.brick,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: WColors.white, width: 2),
        ),
        child: Text(count > 9 ? '9+' : '$count',
            textScaler: TextScaler.noScaling,
            style: WText.buttonSmall.copyWith(fontSize: 14, height: 1, color: WColors.white)),
      ));
}

/// The raft up close, on its own sea: the tower goes to Helter Skelter, the
/// tent and the two on the rope to Tug of Words.
class RaftUpClose extends StatelessWidget {
  const RaftUpClose({super.key, required this.onGame});

  final ValueChanged<FairGame> onGame;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = (box.maxHeight * kRaftShape).clamp(0.0, box.maxWidth);
        Widget spot(FairGame game, double left, double right, double top) => Positioned(
              left: w * left,
              right: w * right,
              top: w / kRaftShape * top,
              bottom: 0,
              child: GestureDetector(
                key: ValueKey('raft-${game.name}'),
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: () => onGame(game),
              ),
            );
        return Center(
          child: Bob(
            child: SizedBox(
              width: w,
              height: w / kRaftShape,
              child: Stack(children: [
                const Positioned.fill(child: CustomPaint(painter: _RipplePainter())),
                Positioned.fill(child: Image.asset(kRaftPicture, excludeFromSemantics: true)),
                spot(FairGame.slide, 0, 0.52, 0),
                spot(FairGame.tug, 0.48, 0, 0.2),
              ]),
            ),
          ),
        );
      });
}

/// Two rings of foam on the water round the raft.
class _RipplePainter extends CustomPainter {
  const _RipplePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, c = Offset(w / 2, size.height - w * .2);
    for (final (wide, strong) in const [(1.07, .75), (1.2, .3)]) {
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w * wide, height: w * wide * .42),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .014
          ..color = Color.fromRGBO(255, 255, 255, strong),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) => false;
}

/// Evening sky over the sea, behind the raft and its games.
class CarnivalSea extends StatelessWidget {
  const CarnivalSea({super.key, this.horizon = 0.5, this.child});

  /// Where the sea begins, from the top.
  final double horizon;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SeaPainter(horizon), child: child);
}

class _SeaPainter extends CustomPainter {
  const _SeaPainter(this.horizon);

  final double horizon;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height * horizon;
    void band(Rect r, List<Color> colors) => canvas.drawRect(
        r,
        Paint()
          ..shader =
              LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(r));
    band(Rect.fromLTRB(0, 0, size.width, y), const [Color(0xFF6FBDF0), Color(0xFFFFE6C4)]);
    band(Rect.fromLTRB(0, y, size.width, size.height), const [Color(0xFF4FA9DE), Color(0xFF1F6FB2)]);
    final glint = Paint()
      ..color = const Color(0x40FFFFFF)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 26; i++) {
      final k = (i * 0.618) % 1.0, d = (i + 0.5) / 26;
      final x = size.width * k, at = y + (size.height - y) * d * d + 4, w = 8 + 22 * d;
      canvas.drawLine(Offset(x, at), Offset(x + w, at), glint);
    }
  }

  @override
  bool shouldRepaint(_SeaPainter oldDelegate) => oldDelegate.horizon != horizon;
}
