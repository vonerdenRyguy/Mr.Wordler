import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// Shown for a moment while the planet's pictures load. The tile is where the
/// phone's own start-up screen had it, so the two run into each other.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: WColors.paper,
        body: Semantics(
          label: 'Loading Mr. Wordler',
          child: const Stack(
            alignment: Alignment.center,
            children: [
              HoppingTile(size: 100),
              // Under the middle, so it can't push the tile up.
              Align(
                alignment: Alignment(0, 0.3),
                child: ExcludeSemantics(child: Text('Mr. Wordler', style: WText.title)),
              ),
            ],
          ),
        ),
      );
}

/// The game's one "just a moment": the W tile, hopping. It waits a little
/// before it shows, so quick loads don't flash.
class WordlerLoading extends StatelessWidget {
  const WordlerLoading({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Semantics(
          label: 'Loading',
          child: const Padding(
            padding: EdgeInsets.all(WSize.gap3),
            child: HoppingTile(size: 48, wait: Duration(milliseconds: 250)),
          ),
        ),
      );
}

/// The W tile from the app's icon, hopping on the spot. With Reduce motion it
/// stands still.
class HoppingTile extends StatefulWidget {
  const HoppingTile({super.key, required this.size, this.wait = Duration.zero});

  final double size;

  /// Nothing is shown for this long.
  final Duration wait;

  @override
  State<HoppingTile> createState() => _HoppingTileState();
}

class _HoppingTileState extends State<HoppingTile> with SingleTickerProviderStateMixin {
  static const _hopMs = 900;

  late final _hop = AnimationController.unbounded(vsync: this)
    ..repeat(min: 0, max: 1000, period: const Duration(milliseconds: 1000 * _hopMs));

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final s = widget.size;
    final tile = Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: WColors.sun,
        border: Border.all(color: WColors.ink, width: s * 0.045),
        borderRadius: BorderRadius.circular(s * 0.17),
        boxShadow: wLip(s * 0.055),
      ),
      child: Text(
        'W',
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontFamily: WFonts.display, fontSize: s * 0.78, height: 1, color: WColors.ink),
      ),
    );
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _hop,
        child: tile,
        builder: (context, child) {
          final ms = _hop.value * _hopMs;
          final hidden = ms < widget.wait.inMilliseconds;
          // Up and down in the first part of each hop, then a short squash.
          final t = _hop.value % 1;
          final up = still || t > 0.6 ? 0.0 : math.sin(t / 0.6 * math.pi);
          final squash = still || t <= 0.6 ? 0.0 : math.sin((t - 0.6) / 0.4 * math.pi) * 0.07;
          return Opacity(
            opacity: hidden ? 0 : 1,
            child: Transform.translate(
              offset: Offset(0, -up * s * 0.28),
              child: Transform.scale(
                scaleX: 1 + squash,
                scaleY: 1 - squash,
                alignment: Alignment.bottomCenter,
                child: Transform.rotate(angle: -7 * math.pi / 180, child: child),
              ),
            ),
          );
        },
      ),
    );
  }
}
