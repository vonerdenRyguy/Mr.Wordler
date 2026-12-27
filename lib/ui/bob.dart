import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';

/// Whether the slow background motion on Me and Family runs (off in tests, and
/// always off with Reduce motion).
final ambientMotionProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// Moves [child] up and down a few pixels, forever and slowly; still with
/// Reduce motion.
class Bob extends ConsumerStatefulWidget {
  const Bob({required this.child, this.phase = 0});

  final Widget child;
  final double phase;

  @override
  ConsumerState<Bob> createState() => _BobState();
}

class _BobState extends ConsumerState<Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(ambientMotionProvider) && !ref.watch(settingsProvider.select((s) => s.reduceMotion));
    if (on && !_c.isAnimating) {
      _c.repeat();
    } else if (!on && _c.isAnimating) {
      _c.stop();
    }
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -5 * math.sin(2 * math.pi * (_c.value + widget.phase))),
        child: child,
      ),
    );
  }
}
