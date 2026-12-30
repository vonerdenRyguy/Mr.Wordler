import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/word_speaker.dart';
import '../game/letter_tile.dart';
import '../letterra/globe_art.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/tokens.dart';
import '../villagers/catch_up.dart';
import '../villagers/village_book.dart';
import '../villagers/villager_look.dart' show Hearts;
import 'news_painter.dart';
import 'say_bubble.dart';
import 'villager_figure.dart';

// The little movie a villager tells the news with (spec-45): a few pictures
// with one short line each, tap to go on, and a choice at the end. Everything
// is said by someone in the picture, and a speaker button reads it aloud.

/// Plays [news], opening like an eye at [from] (where on the screen the
/// villager stands). The present chosen, or null if you left before choosing.
Future<NewsGift?> showVillageNews(BuildContext context, VillageNews news, {Offset? from}) {
  final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return Navigator.of(context).push<NewsGift>(PageRouteBuilder<NewsGift>(
    transitionDuration: Duration(milliseconds: still ? 0 : 620),
    reverseTransitionDuration: Duration(milliseconds: still ? 0 : 420),
    pageBuilder: (_, __, ___) => VillageNewsScreen(news: news),
    transitionsBuilder: (_, a, __, child) => a.isCompleted
        ? child
        : ClipPath(clipper: _Iris(CurvedAnimation(parent: a, curve: Curves.easeInOutCubic), from), child: child),
  ));
}

// A round hole that opens until the whole page shows.
class _Iris extends CustomClipper<Path> {
  _Iris(this.open, this.from) : super(reclip: open);
  final Animation<double> open;
  final Offset? from;

  @override
  Path getClip(Size size) {
    final at = from ?? Offset(size.width / 2, size.height * .6);
    final far = [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]
        .map((c) => (c - at).distance)
        .reduce(math.max);
    return Path()..addOval(Rect.fromCircle(center: at, radius: far * open.value));
  }

  @override
  bool shouldReclip(_Iris old) => old.open != open || old.from != from;
}

class VillageNewsScreen extends ConsumerStatefulWidget {
  const VillageNewsScreen({super.key, required this.news});

  final VillageNews news;

  /// Tests stand still, except those that take pictures of it moving.
  @visibleForTesting
  static bool moveInTests = false;

  @override
  ConsumerState<VillageNewsScreen> createState() => _VillageNewsScreenState();
}

class _VillageNewsScreenState extends ConsumerState<VillageNewsScreen> with SingleTickerProviderStateMixin {
  // The time in this picture, in seconds up to a minute (then round again).
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  bool _still = false;

  int _at = 0;

  /// What was chosen: the last picture shows how it went.
  NewsGift? _chosen;

  /// Read to them once, and the rest is read too.
  bool _aloud = false;
  late final WordSpeaker _speaker = ref.read(wordSpeakerProvider);

  VillageNews get _news => widget.news;
  int get _count => _news.pages.length + 1;
  bool get _asking => _chosen == null && _news.pages[_at].shot == NewsShot.ask;

  String get _text => _chosen == null ? _news.pages[_at].text : _news.thanksFor(_chosen!);
  Villager get _by => _chosen == null ? _news.teller : (_news.to ?? _news.teller);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = ref.read(settingsProvider).reduceMotion ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        (Platform.environment.containsKey('FLUTTER_TEST') && !VillageNewsScreen.moveInTests);
    if (!_clock.isAnimating) _start();
  }

  @override
  void dispose() {
    if (_aloud) _speaker.stop();
    _clock.dispose();
    super.dispose();
  }

  void _start() {
    if (_still) {
      _clock.value = NewsPainter.stillAt / 60;
    } else {
      _clock
        ..value = 0
        ..repeat();
    }
    if (_aloud) _speaker.speak(_text);
  }

  void _next() {
    if (_asking) return;
    if (_chosen != null) return Navigator.of(context).pop(_chosen);
    HapticFeedback.selectionClick();
    setState(() => _at++);
    playSfx(context, _news.pages[_at].shot == NewsShot.thing ? Sfx.building : Sfx.tap);
    _start();
  }

  void _choose(NewsGift gift) {
    HapticFeedback.lightImpact();
    playSfx(context, Sfx.word);
    setState(() => _chosen = gift);
    _start();
  }

  void _readAloud() {
    _aloud = true;
    _speaker.speak(_text);
  }

  @override
  Widget build(BuildContext context) {
    final page = _news.pages[_at], size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final text = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, size.height < 720 ? 1.25 : 1.4);
    final cast = NewsCast.of(_news, page, _chosen);
    // Two big pictures to pick from, and what the people stand above.
    final pickHigh = (size.height * .21).clamp(132.0, 176.0) + 12 * (text - 1);
    final low = pad.bottom + (_asking ? pickHigh + 34 : cast.item != null ? 104 : 76);
    final word = _chosen == null ? page.word : null;
    // The bubble comes down towards their heads where there is room.
    final heads = size.height - low - NewsPainter.unitFor(size) * 1.15;
    final down = cast.thing != null ? 0.0 : math.max(0.0, heads - pad.top - 64 - (word == null ? 190 : 260) * text) * .55;
    return PopScope<NewsGift>(
      canPop: _chosen == null,
      // (The phone's own Back on the last picture keeps what was chosen.)
      onPopInvokedWithResult: (gone, _) {
        if (!gone) Navigator.of(context).pop(_chosen);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: wordlerOverlayStyle,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: text,
          minScaleFactor: text,
          child: Material(
            color: const Color(0xFF8FD3F4),
            child: GestureDetector(
              key: const ValueKey('news-next'),
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: Stack(fit: StackFit.expand, children: [
                if (GlobeArt.loaded?.life == null)
                  _faces(cast)
                else
                  ExcludeSemantics(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: NewsPainter(cast, _clock, low: low, still: _still)),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, pad.top + 10, 16, pad.bottom + 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _bar(),
                    SizedBox(height: 10 + down),
                    _Pop(
                      key: ValueKey('$_at-${_chosen?.id}'),
                      still: _still,
                      // They say thank you once it is in their hands.
                      wait: _chosen != null && !_chosen!.play ? 1100 : 0,
                      from: Alignment(cast.speakerX * 2 - 1, 1),
                      child: SayBubble(by: _by, text: _text, tail: cast.speakerX, onSpeak: _readAloud),
                    ),
                    if (word != null) ...[const SizedBox(height: 4), _WordTiles(word, clock: _clock)],
                    const Spacer(),
                    if (_asking)
                      SizedBox(
                        height: pickHigh,
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(child: _GiftButton(_news.two.$1, onTap: () => _choose(_news.two.$1))),
                          const SizedBox(width: 14),
                          Expanded(child: _GiftButton(_news.two.$2, onTap: () => _choose(_news.two.$2))),
                        ]),
                      )
                    else
                      _tapHint(),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // How far the movie is, and the way out.
  Widget _bar() => Row(children: [
        for (var i = 0; i < _count; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 10,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: i <= (_chosen == null ? _at : _count) ? WColors.sun : WColors.white.withOpacity(.8),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: WColors.ink, width: 1.5),
              ),
            ),
          ),
        Semantics(
          button: true,
          label: 'Close',
          child: InkResponse(
            key: const ValueKey('news-close'),
            radius: 26,
            onTap: () => Navigator.of(context).pop(_chosen),
            child: const SizedBox(width: 44, height: 44, child: Icon(Icons.close_rounded, size: 30, color: WColors.ink)),
          ),
        ),
      ]);

  Widget _tapHint() => Center(
        child: Semantics(
          button: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
            decoration: BoxDecoration(
              color: WColors.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(_chosen == null ? Icons.touch_app_rounded : Icons.favorite, size: 24, color: _chosen == null ? WColors.ink : Hearts.pink),
              const SizedBox(width: 8),
              Text(_chosen == null ? 'Tap to go on' : 'Bye, ${_news.teller.name}!', style: WText.button.copyWith(color: WColors.ink)),
            ]),
          ),
        ),
      );

  // Without the planet's pictures: just who it is.
  Widget _faces(NewsCast cast) => Align(
        alignment: const Alignment(0, .5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final a in cast.actors) VillagerFace(id: a.who.id, name: a.who.name, size: 150, happy: a.who.bestFriend),
        ]),
      );
}

// Pops up from whoever says it.
class _Pop extends StatelessWidget {
  const _Pop({super.key, required this.still, this.wait = 0, required this.from, required this.child});
  final bool still;
  final int wait;
  final Alignment from;
  final Widget child;

  @override
  Widget build(BuildContext context) => still
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: wait + 420),
          curve: Interval(wait / (wait + 420), 1, curve: Curves.easeOutBack),
          builder: (_, k, child) => Opacity(
            opacity: (k * 2).clamp(0.0, 1.0),
            child: Transform.scale(scale: .55 + .45 * k, alignment: from, child: child),
          ),
          child: child,
        );
}

// The word you spelled, its tiles dropping in one after the other.
class _WordTiles extends StatelessWidget {
  const _WordTiles(this.word, {required this.clock});
  final String word;
  final Animation<double> clock;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final side = math.min(54.0, box.maxWidth / word.length - 4);
        return ExcludeSemantics(
          child: AnimatedBuilder(
            animation: clock,
            builder: (context, _) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final (i, l) in word.split('').indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Builder(builder: (context) {
                    final k = ((clock.value * 60 - .25 - i * .09) / .45).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: (k * 4).clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, -90 * (1 - Curves.bounceOut.transform(k))),
                        child: SizedBox(width: side, height: side, child: LetterTile(letter: l, isBoard: true)),
                      ),
                    );
                  }),
                ),
            ]),
          ),
        );
      });
}

// One of the two: a picture and its word, as big as it goes.
class _GiftButton extends StatefulWidget {
  const _GiftButton(this.gift, {required this.onTap});
  final NewsGift gift;
  final VoidCallback onTap;

  @override
  State<_GiftButton> createState() => _GiftButtonState();
}

class _GiftButtonState extends State<_GiftButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.gift.label,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('news-gift-${widget.gift.id}'),
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down ? .94 : 1,
            duration: const Duration(milliseconds: 90),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: WColors.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: WColors.ink, width: WSize.outline),
                boxShadow: wLip(6),
              ),
              child: Column(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
                    child: CustomPaint(size: Size.infinite, painter: NewsThingPainter(widget.gift.pic)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: FittedBox(child: Text(widget.gift.label, style: WText.heading.copyWith(fontSize: 24))),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// "Otto has news!": the way to the movie from wherever you are in the village.
class NewsPill extends StatefulWidget {
  const NewsPill({super.key, required this.teller, required this.onTap, this.still = false});

  final Villager teller;
  final VoidCallback onTap;
  final bool still;

  @override
  State<NewsPill> createState() => _NewsPillState();
}

class _NewsPillState extends State<NewsPill> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));

  @override
  void initState() {
    super.initState();
    widget.still ? _in.value = 1 : _in.forward();
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: CurvedAnimation(parent: _in, curve: Curves.elasticOut),
        child: Semantics(
          button: true,
          label: '${widget.teller.name} has news. Tap to watch.',
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('news-pill'),
            onTap: widget.onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 3, 14, 3),
              decoration: BoxDecoration(
                color: WColors.white,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: WColors.ink, width: WSize.outline),
                boxShadow: wLip(WSize.lipSmall),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                VillagerFace(id: widget.teller.id, name: widget.teller.name, size: 46, happy: widget.teller.bestFriend, wave: 1),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('${widget.teller.name} has news!',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.button.copyWith(color: WColors.ink)),
                ),
                const SizedBox(width: 10),
                const Icon(Icons.play_circle_fill_rounded, size: 32, color: WColors.coral),
              ]),
            ),
          ),
        ),
      );
}


/// Over the building where [teller] waits with news: their own face in a
/// speech bubble, bobbing gently.
class TellerBubble extends StatefulWidget {
  const TellerBubble({super.key, required this.teller, this.still = false});

  final Villager teller;
  final bool still;

  @override
  State<TellerBubble> createState() => _TellerBubbleState();
}

class _TellerBubbleState extends State<TellerBubble> with SingleTickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (!widget.still && !Platform.environment.containsKey('FLUTTER_TEST')) _bob.repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _bob,
        builder: (_, child) => Transform.translate(offset: Offset(0, -5 * Curves.easeInOut.transform(_bob.value)), child: child),
        child: CustomPaint(
          painter: const _RoundBubble(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 7, 9, 17),
            child: FittedBox(child: VillagerFace(id: widget.teller.id, name: widget.teller.name, size: 52, happy: widget.teller.bestFriend)),
          ),
        ),
      );
}

class _RoundBubble extends CustomPainter {
  const _RoundBubble();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 3, mid = Offset(size.width / 2, r + 2);
    final shape = Path.combine(
      PathOperation.union,
      Path()..addOval(Rect.fromCircle(center: mid, radius: r)),
      Path()
        ..moveTo(mid.dx - 10, mid.dy + r - 5)
        ..lineTo(mid.dx, size.height)
        ..lineTo(mid.dx + 10, mid.dy + r - 5)
        ..close(),
    );
    canvas
      ..drawPath(shape.shift(const Offset(0, 2)), Paint()..color = const Color(0x553B2A1E))
      ..drawPath(shape, Paint()..color = WColors.white)
      ..drawPath(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round
            ..color = WColors.ink);
  }

  @override
  bool shouldRepaint(_RoundBubble oldDelegate) => false;
}
