import 'package:flutter/material.dart';

import 'tokens.dart';

/// Floats a small "+12 XP" up from [child] whenever [xp] goes up. Gains that
/// land close together add up in the same bubble. With Reduce motion the
/// bubble fades in place instead of rising. The first value is never a gain.
class XpGainPop extends StatefulWidget {
  const XpGainPop({super.key, required this.xp, required this.child, this.reduceMotion = false});

  final int xp;
  final Widget child;
  final bool reduceMotion;

  @override
  State<XpGainPop> createState() => _XpGainPopState();
}

class _XpGainPopState extends State<XpGainPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  int _gain = 0;

  @override
  void didUpdateWidget(XpGainPop old) {
    super.didUpdateWidget(old);
    if (widget.xp > old.xp) {
      _gain = (_c.isAnimating ? _gain : 0) + (widget.xp - old.xp);
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                if (!_c.isAnimating) return const SizedBox.shrink();
                final t = _c.value;
                final fade = t < 0.15 ? t / 0.15 : (t > 0.7 ? (1 - t) / 0.3 : 1.0);
                final rise = widget.reduceMotion ? 0.0 : Curves.easeOut.transform(t) * 22;
                return OverflowBox(
                  maxHeight: double.infinity,
                  maxWidth: double.infinity,
                  alignment: Alignment.topCenter,
                  child: Transform.translate(
                    offset: Offset(0, -6 - rise),
                    child: Opacity(
                      opacity: fade.clamp(0.0, 1.0),
                      child: Semantics(
                        liveRegion: true,
                        label: 'Plus $_gain XP',
                        excludeSemantics: true,
                        child: Container(
                          key: const ValueKey('xp-pop'),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: WColors.grass,
                            borderRadius: BorderRadius.circular(WSize.radiusChip),
                            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                          ),
                          child: Text('+$_gain XP',
                              textScaler: TextScaler.noScaling,
                              style: WText.label.copyWith(color: WColors.white, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
