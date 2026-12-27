import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/word_speaker.dart';
import '../screens/home_tips.dart' show HomePage;
import '../settings/settings_controller.dart';
import '../ui/bob.dart' show ambientMotionProvider;
import '../ui/chunky_button.dart';
import '../ui/home_nav.dart';
import '../ui/tokens.dart';

// The first look round Home (2026-12-27): the real screen goes a little dark,
// one real thing at a time stays lit, and Mr. W says in a line what it is.
// It took the place of three cards of text that pointed at nothing.

class TourStep {
  const TourStep(this.title, this.text, {this.page = HomePage.play, this.target, this.round = false, this.button = 'Next'});

  final String title;

  /// One short sentence, two at most.
  final String text;

  /// The page it is on; the tour goes there by itself.
  final HomePage page;

  /// Where the lit thing is on the screen; null: nothing in particular.
  final Rect? Function()? target;
  final bool round;
  final String button;
}

class HomeTour extends ConsumerStatefulWidget {
  const HomeTour({super.key, required this.steps, required this.moves, required this.onPage, required this.onDone});

  final List<TourStep> steps;

  /// Moves while Home goes from page to page: the light follows.
  final Listenable moves;
  final void Function(HomePage page) onPage;

  /// [finished]: the last button was tapped; false: Skip.
  final void Function({required bool finished}) onDone;

  @override
  ConsumerState<HomeTour> createState() => _HomeTourState();
}

class _HomeTourState extends ConsumerState<HomeTour> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  int _at = 0;
  Rect? _lit;

  TourStep get _step => widget.steps[_at];

  @override
  void initState() {
    super.initState();
    widget.moves.addListener(_measure);
    _measure();
  }

  @override
  void dispose() {
    widget.moves.removeListener(_measure);
    _pulse.dispose();
    super.dispose();
  }

  // Once everything is laid out: where is it now?
  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final now = _step.target?.call();
        if (now != _lit) setState(() => _lit = now);
      });

  void _next() {
    if (_at == widget.steps.length - 1) return widget.onDone(finished: true);
    final from = _step.page;
    setState(() => _at++);
    if (_step.page != from) widget.onPage(_step.page);
    _measure();
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(ambientMotionProvider) && !ref.watch(settingsProvider.select((s) => s.reduceMotion));
    if (on && !_pulse.isAnimating) _pulse.repeat(reverse: true);
    if (!on && _pulse.isAnimating) _pulse.stop();
    // A page turned or the text size changed.
    _measure();
    final step = _step, last = _at == widget.steps.length - 1;
    final media = MediaQuery.of(context), tall = media.size.height;
    final lit = _lit?.inflate(step.round ? 8 : 6);
    // The card goes where there is more room.
    final below = lit == null ? null : lit.center.dy < tall * .5;
    // With big letters the card needs the room more than the light does.
    final most = MediaQuery.textScalerOf(context).scale(1) > 1.3 || tall < 700 ? .34 : .6;
    final card = _TourCard(
      key: ValueKey('tour-$_at'),
      step: step,
      at: _at,
      of: widget.steps.length,
      onNext: _next,
      onSkip: last ? null : () => widget.onDone(finished: false),
      onHear: () => ref.read(wordSpeakerProvider).speak('${step.title}. ${step.text}'),
    );
    return Material(
      type: MaterialType.transparency,
      child: Stack(fit: StackFit.expand, children: [
        // Nothing underneath can be tapped meanwhile; a tap anywhere goes on.
        GestureDetector(
          key: const ValueKey('tour-scrim'),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: _next,
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) => CustomPaint(painter: _LightPainter(lit, round: step.round, pulse: _pulse.value)),
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              below == true ? math.min(lit!.bottom + 16, tall * most) : media.viewPadding.top + 12,
              18,
              below == false ? (tall - lit!.top + 16).clamp(media.viewPadding.bottom + 12, tall * most) : media.viewPadding.bottom + 12,
            ),
            child: Align(
              alignment: below == null ? const Alignment(0, .8) : (below ? Alignment.topCenter : Alignment.bottomCenter),
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: card),
            ),
          ),
        ),
      ]),
    );
  }
}

class _TourCard extends StatelessWidget {
  const _TourCard({
    super.key,
    required this.step,
    required this.at,
    required this.of,
    required this.onNext,
    required this.onSkip,
    required this.onHear,
  });

  final TourStep step;
  final int at, of;
  final VoidCallback onNext, onHear;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: mrWBoxDecoration(),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const MrW(size: 44),
                const SizedBox(width: 12),
                Expanded(child: Text(step.title, style: WText.heading.copyWith(fontSize: 23))),
                ChunkyIconButton(
                    key: const ValueKey('tour-hear'), icon: Icons.volume_up_rounded, tooltip: 'Hear it', onPressed: onHear),
              ]),
              const SizedBox(height: 8),
              Text(step.text, style: WText.body.copyWith(fontSize: 18, height: 1.3)),
                ]),
              ),
            ),
              const SizedBox(height: 10),
              PageDots(count: of, index: at),
              const SizedBox(height: 10),
              Row(children: [
                if (onSkip != null)
                  TextButton(
                    style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
                    onPressed: onSkip,
                    child: Text('Skip', style: WText.body.copyWith(color: WColors.muted)),
                  ),
                Expanded(
                  child: ChunkyButton(
                      key: const ValueKey('tour-next'), label: step.button, expand: true, onPressed: onNext),
                ),
              ]),
          ]),
        ),
      );
}

/// The dark, with a hole round what is lit and a gold ring that breathes.
class _LightPainter extends CustomPainter {
  const _LightPainter(this.lit, {required this.round, required this.pulse});

  final Rect? lit;
  final bool round;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()..color = WColors.ink.withOpacity(lit == null ? .45 : .62);
    final all = Path()..addRect(Offset.zero & size);
    final r = lit;
    if (r == null) {
      canvas.drawPath(all, dark);
      return;
    }
    RRect shape(double by) {
      final box = r.inflate(by);
      return RRect.fromRectAndRadius(box, Radius.circular(round ? box.longestSide / 2 : 20 + by));
    }

    canvas
      ..drawPath(Path.combine(PathOperation.difference, all, Path()..addRRect(shape(0))), dark)
      ..drawRRect(
          shape(3 + 7 * pulse),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..color = WColors.sun.withOpacity(.75 - .5 * pulse))
      ..drawRRect(
          shape(1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = WColors.sun);
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.lit != lit || old.pulse != pulse || old.round != round;
}
