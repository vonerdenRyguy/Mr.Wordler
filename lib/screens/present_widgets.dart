import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/letter_tile.dart';
import '../sound/sound_service.dart';
import '../ui/reward_moment.dart';
import '../ui/tokens.dart';
import '../villagers/presents.dart';

// The present itself: wiggling by a building in the town, and popping open
// when tapped (boards VL3-VL4).

/// Where the lid ends, as a part of the picture's height.
const _kLid = 0.46;

/// A present that gives a little shake every couple of seconds.
class WigglingPresent extends StatefulWidget {
  const WigglingPresent({super.key, required this.size, this.reduceMotion = false});

  final double size;
  final bool reduceMotion;

  @override
  State<WigglingPresent> createState() => _WigglingPresentState();
}

class _WigglingPresentState extends State<WigglingPresent> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void initState() {
    super.initState();
    if (!widget.reduceMotion) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(kPresentAsset, width: widget.size, height: widget.size, fit: BoxFit.contain);
    if (widget.reduceMotion) return img;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        // Still for most of the loop, then a quick wobble and a hop.
        final t = _c.value;
        final w = t < 0.62 ? 0.0 : (t - 0.62) / 0.38;
        final turn = math.sin(w * math.pi * 4) * (1 - w) * 0.16;
        final hop = -math.sin(w * math.pi) * widget.size * 0.10;
        return Transform.translate(
          offset: Offset(0, hop),
          child: Transform.rotate(angle: turn, alignment: Alignment.bottomCenter, child: child),
        );
      },
      child: img,
    );
  }
}

/// What came out of the present, as a picture.
Widget presentItemPicture(Present p, {double size = 96}) => switch (p.kind) {
      PresentKind.letter => SizedBox(
          width: size * 0.8,
          height: size * 0.8,
          child: LetterTile(letter: p.letter ?? 'A', fontSize: size * 0.46),
        ),
      PresentKind.coins => _Badge(
          size: size * 0.8,
          color: WColors.sun,
          child: Text('${p.amount}', textScaler: TextScaler.noScaling, style: WText.number.copyWith(fontSize: size * 0.32)),
        ),
      PresentKind.xp => _Badge(
          size: size * 0.8,
          color: const Color(0xFF8FD3F4),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.star_rounded, size: size * 0.34, color: WColors.ink),
            Text('XP', textScaler: TextScaler.noScaling, style: WText.number.copyWith(fontSize: size * 0.18, height: 1)),
          ]),
        ),
      PresentKind.keepsake => Image.asset(p.keepsake!.asset, width: size, height: size, fit: BoxFit.contain),
    };

class _Badge extends StatelessWidget {
  const _Badge({required this.size, required this.color, required this.child});
  final double size;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: WColors.ink, width: WSize.outline),
          boxShadow: wLip(WSize.lipSmall),
        ),
        child: child,
      );
}

/// The present shakes harder and harder, its lid flies off, and [item] rises
/// out with a burst of sparkles. With [reduceMotion], just [item].
class PresentPop extends StatefulWidget {
  const PresentPop({super.key, required this.item, this.reduceMotion = false, this.onPop});

  final Widget item;
  final bool reduceMotion;

  /// When the lid comes off (for a sound).
  final VoidCallback? onPop;

  @override
  State<PresentPop> createState() => _PresentPopState();
}

class _PresentPopState extends State<PresentPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));
  bool _popped = false;

  static const _shakeEnd = 0.42;

  @override
  void initState() {
    super.initState();
    if (widget.reduceMotion) {
      _c.value = 1;
    } else {
      _c.addListener(() {
        if (!_popped && _c.value >= _shakeEnd) {
          _popped = true;
          widget.onPop?.call();
        }
      });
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
    return LayoutBuilder(builder: (context, box) {
      final double h = math.min(box.maxHeight.isFinite ? box.maxHeight : 170.0, 170.0);
      final boxSize = h * 0.62;
      return AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final shakeT = (t / _shakeEnd).clamp(0.0, 1.0);
          final after = ((t - _shakeEnd) / (1 - _shakeEnd)).clamp(0.0, 1.0);
          final shake = t < _shakeEnd ? math.sin(shakeT * math.pi * 10) * shakeT * 0.14 : 0.0;
          final squash = t < _shakeEnd ? 1 - 0.08 * math.sin(shakeT * math.pi * 10).abs() * shakeT : 1.0;
          // The lid flies up and right, turning, and fades.
          final lidUp = Curves.easeOut.transform(after) * h * 0.9;
          final lidFade = (1 - after * 1.6).clamp(0.0, 1.0);
          // The box sinks away under the item.
          final boxFade = (1 - after * 2.4).clamp(0.0, 1.0);
          final rise = Curves.elasticOut.transform(((t - _shakeEnd) / 0.5).clamp(0.0, 1.0));
          final burst = Curves.easeOutCubic.transform(((t - _shakeEnd) / 0.45).clamp(0.0, 1.0));
          final bottom = (h - boxSize) / 2;
          Widget part(double from, double to) => ClipRect(
                child: Align(
                  alignment: Alignment(0, from == 0 ? -1 : 1),
                  heightFactor: to - from,
                  child: Image.asset(kPresentAsset, width: boxSize, height: boxSize, fit: BoxFit.contain),
                ),
              );
          return SizedBox(
            height: h,
            width: double.infinity,
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              if (t >= _shakeEnd && burst < 1)
                Positioned.fill(child: CustomPaint(painter: _BurstPainter(burst))),
              if (t >= _shakeEnd)
                Transform.translate(
                  offset: Offset(0, (1 - rise) * h * 0.2 - rise * h * 0.08),
                  child: Transform.scale(scale: 0.35 + 0.65 * rise, child: widget.item),
                ),
              if (boxFade > 0)
                Positioned(
                  bottom: bottom,
                  child: Opacity(
                    opacity: boxFade,
                    child: Transform.rotate(
                      angle: shake,
                      alignment: Alignment.bottomCenter,
                      child: Transform.scale(
                        scaleY: squash,
                        alignment: Alignment.bottomCenter,
                        // Whole while it shakes; in two once the lid comes off.
                        child: t < _shakeEnd
                            ? Image.asset(kPresentAsset, width: boxSize, height: boxSize, fit: BoxFit.contain)
                            : Column(mainAxisSize: MainAxisSize.min, children: [
                          Transform.translate(
                            offset: Offset(lidUp * 0.45, -lidUp),
                            child: Transform.rotate(
                              angle: after * 0.9,
                              child: Opacity(opacity: lidFade, child: part(0, _kLid)),
                            ),
                          ),
                          Transform.translate(offset: Offset(0, -boxSize * 0.02), child: part(_kLid - 0.02, 1)),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          );
        },
      );
    });
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * (0.18 + 0.42 * t);
    final paint = Paint()
      ..color = const Color(0xFFFFE27A).withOpacity(1 - t)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final a = i / 12 * math.pi * 2 + 0.2;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * r * 0.55, c + d * r, paint);
    }
    canvas.drawCircle(c, r * 0.5, Paint()..color = const Color(0xFFFFF3B0).withOpacity((1 - t) * 0.6));
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// The words for what came out of a present from [name].
({String title, String message}) presentWords(Present p, String name, {bool first = false}) {
  final (title, message) = switch (p.kind) {
    PresentKind.letter => (
        'A letter ${p.letter}!',
        'It\'s waiting in your letter bag. Use it in any word.',
      ),
    PresentKind.coins => ('${p.amount} coins!', '$name saved these up for you.'),
    PresentKind.xp => ('+${p.amount} XP!', '$name cheered you on. You\'re closer to your next level.'),
    PresentKind.keepsake => (
        'A ${p.keepsake!.label.toLowerCase()}!',
        '$name put it by the ${p.word.toLowerCase()} for the whole village to enjoy. It stays there for good.',
      ),
  };
  return (
    title: title,
    message: first ? '$message\n\nVillagers you help leave presents like this. Keep helping for more!' : message,
  );
}

/// Opens [p] in a reward moment. Coins must already be paid.
Future<void> showPresentOpening(BuildContext context, Present p,
    {required String name, required bool reduceMotion, required SoundController sound, bool first = false}) {
  final words = presentWords(p, name, first: first);
  return showRewardMoment(
    context,
    ribbon: 'A present from $name',
    title: words.title,
    message: words.message,
    coins: p.kind == PresentKind.coins ? p.amount : 0,
    picture: PresentPop(
      item: presentItemPicture(p),
      reduceMotion: reduceMotion,
      onPop: () => sound.play(Sfx.magic),
    ),
    buttonLabel: 'Yay!',
  );
}

/// The Well's free letter, waiting on the planet: a water drop to tap.
class FreeLetterDrop extends StatelessWidget {
  const FreeLetterDrop({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: WColors.skyTint,
          shape: BoxShape.circle,
          border: Border.all(color: WColors.ink, width: WSize.outline),
          boxShadow: wLip(WSize.lipSmall),
        ),
        child: Icon(Icons.water_drop, size: size * 0.6, color: WColors.sky),
      );
}
