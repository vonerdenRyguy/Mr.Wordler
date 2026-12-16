import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'planet.dart';

/// Ambient life over the planet close-up (spec-36): petals over the towns on
/// the Shore and Meadow,
/// fireflies in the Woods, mist on the River, drifting leaves on the Hills,
/// snow on the Mountains, slow clouds at the Cap. A picture only; the parent
/// leaves it out with Reduce motion. Quiet under tests.
class RegionParticles extends StatefulWidget {
  const RegionParticles({super.key, required this.band});
  final Band band;

  @override
  State<RegionParticles> createState() => _RegionParticlesState();
}

class _RegionParticlesState extends State<RegionParticles> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) => _time.value = d.inMilliseconds / 1000.0);
    if (!Platform.environment.containsKey('FLUTTER_TEST')) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.band == Band.deep || widget.band == Band.northPeak) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: ParticlePainter(band: widget.band, time: _time),
          ),
        ),
      ),
    );
  }
}

class ParticlePainter extends CustomPainter {
  ParticlePainter({required this.band, required this.time}) : super(repaint: time);
  final Band band;
  final ValueListenable<double> time;

  static const count = 18;

  // A cherry petal: round, with a little notch at the tip.
  static final _petal = Path()
    ..moveTo(0, 5.5)
    ..cubicTo(-5, 2.5, -4.6, -4, -1.6, -5.2)
    ..lineTo(0, -3.4)
    ..lineTo(1.6, -5.2)
    ..cubicTo(4.6, -4, 5, 2.5, 0, 5.5)
    ..close();

  static double _sizeOf(int i) => 0.8 + (i * 37 % 10) / 14;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    for (var i = 0; i < count; i++) {
      final r = math.Random(i * 7919 + 13);
      final a = r.nextDouble(), b = r.nextDouble(), speed = 0.4 + r.nextDouble() * 0.6;
      final phase = (t * 0.05 * speed + a) % 1.0;
      switch (band) {
        case Band.sunnyShore || Band.meadow:
          // Petals drift down and sideways.
          final x = (b + phase * 0.35 + math.sin(t * speed + i) * 0.02) % 1.0 * size.width;
          final y = phase * size.height;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(t * speed + i);
          // Turning over as it falls, so it is thin now and wide then.
          canvas.scale(_sizeOf(i), _sizeOf(i) * (0.45 + 0.55 * math.sin(t * speed * 1.7 + i).abs()));
          canvas.drawPath(_petal, Paint()..color = i.isEven ? const Color(0xE6FFB6C8) : const Color(0xE6FFD3DE));
          canvas.restore();
        case Band.whisperWoods:
          // Fireflies wander and pulse.
          final x = (b + math.sin(t * 0.3 * speed + i) * 0.08) * size.width;
          final y = (a + math.cos(t * 0.25 * speed + i * 2) * 0.08) % 1.0 * size.height;
          final glow = 0.35 + 0.35 * math.sin(t * 2 * speed + i);
          canvas.drawCircle(Offset(x, y), 9, Paint()..color = Color.fromRGBO(255, 235, 120, 0.25 * glow));
          canvas.drawCircle(Offset(x, y), 2.5, Paint()..color = Color.fromRGBO(255, 245, 160, 0.4 + glow));
        case Band.ribbonRiver:
          // Soft mist banks.
          final x = ((b + phase * 0.5) % 1.0) * (size.width + 160) - 80;
          final y = (a * 0.6 + 0.35) * size.height;
          canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 150, height: 40),
              Paint()..color = const Color(0x22FFFFFF));
        case Band.ruinHills:
          // Leaves tumbling in the wind.
          final x = ((b + phase * 0.8) % 1.0) * size.width;
          final y = (a + math.sin(t * speed + i) * 0.04) % 1.0 * size.height;
          canvas.drawCircle(Offset(x, y), 3, Paint()..color = const Color(0xAAC9A15A));
        case Band.echoMountains:
          // Snow falling.
          final x = (b + math.sin(t * 0.4 * speed + i) * 0.03) % 1.0 * size.width;
          final y = phase * size.height;
          canvas.drawCircle(Offset(x, y), 2.5, Paint()..color = const Color(0xDDFFFFFF));
        case Band.cloudCap:
          // Big slow clouds.
          final x = ((b + phase * 0.3) % 1.0) * (size.width + 240) - 120;
          final y = a * size.height;
          canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: 220, height: 60),
              Paint()..color = const Color(0x33FFFFFF));
        default:
          break;
      }
    }
  }

  @override
  bool shouldRepaint(ParticlePainter oldDelegate) => oldDelegate.band != band;
}
