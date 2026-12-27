import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ambient_loop.dart';

/// Moves [child] up and down a few pixels, forever and slowly; still with
/// Reduce motion.
class Bob extends ConsumerStatefulWidget {
  const Bob({super.key, required this.child, this.phase = 0});

  final Widget child;
  final double phase;

  @override
  ConsumerState<Bob> createState() => _BobState();
}

class _BobState extends ConsumerState<Bob> with SingleTickerProviderStateMixin, AmbientLoop {
  @override
  Duration get loopTime => const Duration(milliseconds: 3200);

  @override
  Widget build(BuildContext context) {
    watchMotion();
    return AnimatedBuilder(
      animation: loop,
      child: widget.child,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -5 * math.sin(2 * math.pi * (loop.value + widget.phase))),
        child: child,
      ),
    );
  }
}
