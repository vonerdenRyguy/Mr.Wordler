import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/player_summary.dart';
import '../players/players.dart';
import '../screens/players_screens.dart' show PassPhoneScreen;
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import 'play_widgets.dart';
import 'plays.dart';

// What the pages of Pass it on, Who said it? and Family talk share.

/// The box you type in, big and round.
class SayBox extends StatelessWidget {
  const SayBox({
    super.key,
    required this.text,
    required this.hint,
    required this.most,
    this.onSend,
    this.lettersOnly = false,
    this.lines = 1,
    this.error,
  });

  final TextEditingController text;
  final String hint;

  /// The most letters that fit.
  final int most;
  final VoidCallback? onSend;

  /// One word, for a guess.
  final bool lettersOnly;
  final int lines;

  /// What is wrong with it, under the box.
  final String? error;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder edge(double wide) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: WColors.ink, width: wide));
    return TextField(
      controller: text,
      minLines: 1,
      maxLines: lines,
      textInputAction: TextInputAction.send,
      textCapitalization: lettersOnly ? TextCapitalization.characters : TextCapitalization.sentences,
      // (No red lines or offered words while guessing.)
      autocorrect: !lettersOnly,
      enableSuggestions: !lettersOnly,
      inputFormatters: [
        LengthLimitingTextInputFormatter(most),
        if (lettersOnly) FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
      ],
      onSubmitted: (_) => onSend?.call(),
      style: WText.body.copyWith(fontSize: 19, color: WColors.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: WText.body.copyWith(fontSize: 19, color: WColors.muted),
        errorText: error,
        errorMaxLines: 3,
        errorStyle: WText.bodyBold.copyWith(fontSize: 16, color: const Color(0xFFB3392B)),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        enabledBorder: edge(WSize.outlineSmall),
        focusedBorder: edge(WSize.outline),
        errorBorder: edge(WSize.outlineSmall),
        focusedErrorBorder: edge(WSize.outline),
      ),
    );
  }
}

/// Everybody in the round and how far they are: a tick for who has had their
/// turn.
class RoundFaces extends StatelessWidget {
  const RoundFaces({super.key, required this.people, required this.done, this.now, this.size = 62});

  final List<Player> people;
  final bool Function(String id) done;

  /// Whose turn it is.
  final String? now;
  final double size;

  @override
  Widget build(BuildContext context) => Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 14, children: [
        for (final p in people)
          Semantics(
            label: '${p.name}, ${done(p.id) ? 'done' : p.id == now ? 'busy now' : 'not yet'}',
            excludeSemantics: true,
            child: SizedBox(
              width: size + 18,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Stack(clipBehavior: Clip.none, children: [
                  Opacity(opacity: done(p.id) || p.id == now ? 1 : .55, child: PlayerAvatar(player: p, size: size)),
                  if (done(p.id))
                    Positioned(
                      right: -4,
                      bottom: -2,
                      child: Container(
                        decoration: BoxDecoration(
                            color: WColors.grass, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                        child: const Icon(Icons.check_rounded, size: 20, color: Colors.white),
                      ),
                    ),
                ]),
                const SizedBox(height: 4),
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.bodyBold.copyWith(fontSize: 16)),
              ]),
            ),
          ),
      ]);
}

/// After your turn: on one phone it goes to [next], else you are done.
List<Widget> roundButtons(BuildContext context, WidgetRef ref, Player? next) {
  final online = ref.read(playTableProvider).online, pass = !online && next != null;
  return [
    if (pass)
      ChunkyButton(
        key: const ValueKey('play-pass'),
        label: 'Pass the phone to ${next.name}',
        size: ChunkySize.big,
        expand: true,
        onPressed: () =>
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: next))),
      ),
    ChunkyButton(
      key: const ValueKey('play-done'),
      label: pass ? 'Later' : 'Done',
      size: pass ? ChunkySize.normal : ChunkySize.big,
      kind: pass ? ChunkyKind.secondary : ChunkyKind.primary,
      expand: true,
      onPressed: () => Navigator.of(context).pop(),
    ),
  ];
}

/// Things that appear one after the other, each with a small jump. [shown]
/// says a new one is there.
class OneByOne extends StatefulWidget {
  const OneByOne({super.key, required this.count, required this.build, this.still = false, this.gap = 850, this.shown, this.onEnd});

  final int count;

  /// Builds number i, once it may be seen.
  final Widget Function(BuildContext context, Widget Function(int i, Widget child) pop) build;
  final bool still;

  /// Milliseconds between two.
  final int gap;
  final VoidCallback? shown, onEnd;

  @override
  State<OneByOne> createState() => _OneByOneState();
}

class _OneByOneState extends State<OneByOne> with SingleTickerProviderStateMixin {
  late final AnimationController _time;
  int _seen = 0;

  @override
  void initState() {
    super.initState();
    _time = AnimationController(vsync: this, duration: Duration(milliseconds: math.max(1, widget.gap * widget.count)))
      ..addListener(_tick)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onEnd?.call();
      });
    if (widget.still) {
      _seen = widget.count;
      // (Its owner may still be building.)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _time.value = 1;
      });
    } else {
      _time.forward();
    }
  }

  void _tick() {
    final now = (_time.value * widget.count).ceil();
    if (now <= _seen) return;
    _seen = now;
    widget.shown?.call();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        // In a hurry: a tap shows them all.
        behavior: HitTestBehavior.translucent,
        onTap: () => _time.value = 1,
        child: widget.build(
          context,
          (i, child) => AnimatedBuilder(
            animation: _time,
            child: child,
            builder: (_, child) {
              final t = widget.still ? 1.0 : ((_time.value * widget.count - i) * 2.2).clamp(0.0, 1.0);
              return Opacity(
                opacity: math.min(1, t * 2),
                child: Transform.scale(scale: .6 + .4 * Curves.easeOutBack.transform(t), child: child),
              );
            },
          ),
        ),
      );
}

/// Two drawings and a question, handed on: the picture of Pass it on.
class PassPicture extends StatelessWidget {
  const PassPicture({super.key, this.size = 84});

  /// How high it is; it is half as wide again.
  final double size;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size * 128 / 84, height: size, child: const CustomPaint(painter: _PassPainter()));
}

class _PassPainter extends CustomPainter {
  const _PassPainter();

  static Paint _pen(Color color, double w) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Path _line(List<double> p) {
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i < p.length; i += 2) {
      final x = p[i], y = p[i + 1], px = p[i - 2], py = p[i - 1];
      // A slightly unsteady hand.
      path.quadraticBezierTo((px + x) / 2 + (y - py) * .05, (py + y) / 2 - (x - px) * .05, x, y);
    }
    return path;
  }

  // A rocket that could be a carrot, and a carrot that could be a torch.
  static final _rocket = [
    (_line([50, 88, 36, 58, 33, 36, 50, 27, 67, 36, 64, 58, 50, 88]), _pen(kInks[1].color, 6)),
    (_line([42, 27, 34, 10]), _pen(kInks[3].color, 6)),
    (_line([50, 25, 50, 6]), _pen(kInks[3].color, 6)),
    (_line([58, 27, 67, 11]), _pen(kInks[3].color, 6)),
  ];
  static final _carrot = [
    (_line([38, 44, 46, 92, 54, 92, 62, 44, 38, 44]), _pen(kInks[1].color, 6)),
    (_line([40, 42, 32, 26, 42, 30, 44, 10, 52, 26, 60, 8, 60, 28, 69, 24, 61, 42]), _pen(kInks[3].color, 6)),
  ];

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 128);
    for (final (i, x) in const [24.0, 64.0, 104.0].indexed) {
      c
        ..save()
        ..translate(x, 42)
        ..rotate((i - 1) * .12);
      final sheet = RRect.fromRectAndRadius(const Rect.fromLTWH(-17, -26, 34, 52), const Radius.circular(5));
      c
        ..drawRRect(sheet, Paint()..color = Colors.white)
        ..drawRRect(sheet, _pen(WColors.ink, 2.4));
      if (i == 1) {
        final t = TextPainter(
            text: TextSpan(text: '?', style: WText.heading.copyWith(fontSize: 34, color: WColors.ink)),
            textDirection: TextDirection.ltr)
          ..layout();
        t.paint(c, Offset(-t.width / 2, -t.height / 2));
        t.dispose();
      } else {
        c
          ..translate(-15, -15)
          ..scale(.3);
        for (final (path, pen) in i == 0 ? _rocket : _carrot) {
          c.drawPath(path, pen);
        }
      }
      c.restore();
      if (i < 2) c.drawPath(Path()..moveTo(x + 21, 38)..lineTo(x + 25, 42)..lineTo(x + 21, 46), _pen(WColors.ink, 2.6));
    }
  }

  @override
  bool shouldRepaint(_PassPainter oldDelegate) => false;
}

/// Two faces and a question between them: the picture of Who said it?.
class WhoPicture extends StatelessWidget {
  const WhoPicture({super.key, this.size = 84, this.people = const []});

  /// How high it is; it is half as wide again.
  final double size;

  /// Two of the family, when there are.
  final List<Player> people;

  static const _anyone = [
    Player(id: 'a', name: 'A', colorIndex: 1),
    Player(id: 'b', name: 'B', colorIndex: 5, look: '1,bun,5,happy,none,cardigan,6,none,0,round,g,3'),
  ];

  @override
  Widget build(BuildContext context) {
    final two = people.length < 2 ? _anyone : people, k = size / 84;
    return SizedBox(
      width: 128 * k,
      height: size,
      child: Stack(children: [
        Positioned(left: 4 * k, bottom: 2 * k, child: PlayerAvatar(player: two[0], size: 40 * k)),
        Positioned(right: 4 * k, bottom: 2 * k, child: PlayerAvatar(player: two[1], size: 40 * k)),
        Positioned(
          left: 34 * k,
          top: 0,
          child: Container(
            width: 60 * k,
            height: 44 * k,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16 * k),
                border: Border.all(color: WColors.ink, width: 2.4 * k)),
            child: Text('?',
                textScaler: TextScaler.noScaling, style: WText.heading.copyWith(fontSize: 30 * k, height: 1.1, color: WColors.ink)),
          ),
        ),
      ]),
    );
  }
}

/// Words to tap, like a small button.
class WordChip extends StatelessWidget {
  const WordChip({super.key, required this.text, this.onTap, this.picked = false, this.color = WColors.white});
  final String text;
  final VoidCallback? onTap;
  final bool picked;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: picked,
        label: text,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: picked ? WColors.sun : color,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: WColors.ink, width: picked ? WSize.outline : WSize.outlineSmall),
              boxShadow: wLip(3),
            ),
            child: Text(text, style: WText.bodyBold.copyWith(fontSize: 18, height: 1.15, color: WColors.ink)),
          ),
        ),
      );
}
