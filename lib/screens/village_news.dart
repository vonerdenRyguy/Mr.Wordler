import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/word_speaker.dart';
import '../game/letter_tile.dart';
import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band;
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/tokens.dart';
import '../village/block_homes.dart';
import '../villagers/catch_up.dart';
import '../villagers/story_movies.dart';
import '../villagers/town_story.dart' show TownStory;
import '../villagers/village_book.dart';
import '../villagers/villager_look.dart' show Hearts;
import 'homes_screens.dart' show BlockTiles, HomePicture, kSampleHomes;
import 'news_painter.dart';
import 'planet_news_painter.dart' show PlanetNewsPainter;
import 'say_bubble.dart';
import 'story_scene.dart';
import 'villager_figure.dart';
import 'villagers_screens.dart' show StorySteps;

// The little movie a villager tells the news with (spec-45): a few pictures
// with one short line each, tap to go on, and a choice at the end. Everything
// is said by someone in the picture, and a speaker button reads it aloud.

/// One picture of a movie, as the screen shows it.
class MovieFrame {
  const MovieFrame(this.by, this.text, this.cast, {this.word, this.steps, this.sample, this.ask = false, this.wait = 0, this.picture, this.under, this.aloud});

  final Villager by;
  final String text;
  final NewsCast cast;

  /// Under the bubble: a word you spelled, how far a story is, or how big a
  /// house they mean.
  final String? word;
  final TownStory? steps;
  final HomeKind? sample;

  /// The choice belongs to this one.
  final bool ask;

  /// Milliseconds before they speak.
  final int wait;

  /// Another picture than the usual one of [cast] (Planet News): whoever is in
  /// it stands [low] above the bottom of the screen.
  final Widget Function(Animation<double> clock, double low, bool still)? picture;

  /// Something else under the bubble.
  final Widget? under;

  /// Read aloud instead of [text].
  final String? aloud;
}

/// One of the two to choose: [id] comes back, [picture] is over its [label].
class MovieChoice {
  const MovieChoice(this.id, this.label, this.picture, this.after);
  final String id, label;
  final Widget picture;

  /// What came of it.
  final List<MovieFrame> Function() after;
}

/// A whole movie, ready to play.
class MovieShow {
  const MovieShow({required this.frames, this.two, required this.bye, this.title, this.skip = false});

  final List<MovieFrame> frames;
  final (MovieChoice, MovieChoice)? two;

  /// Under the last picture.
  final String bye;

  /// Over the first bubble: the chapter this is (story/chapter_movies.dart).
  final String? title;

  /// Skip instead of a cross.
  final bool skip;

  factory MovieShow.news(VillageNews news) {
    MovieChoice gift(NewsGift g) => MovieChoice(
          g.id,
          g.label,
          CustomPaint(size: Size.infinite, painter: NewsThingPainter(g.pic)),
          // They say thank you once it is in their hands.
          () => [MovieFrame(news.to ?? news.teller, news.thanksFor(g), NewsCast.of(news, news.pages.last, g), wait: g.play ? 0 : 1100)],
        );
    return MovieShow(
      frames: [
        for (final p in news.pages)
          MovieFrame(news.teller, p.text, NewsCast.of(news, p, null), word: p.word, ask: p.shot == NewsShot.ask),
      ],
      two: (gift(news.two.$1), gift(news.two.$2)),
      bye: 'Bye, ${news.teller.name}!',
    );
  }

  /// [rowsOf]: the letters a home is made of.
  factory MovieShow.story(StoryMovie movie, List<String> Function(BlockHome home) rowsOf) {
    MovieFrame frame(StoryPage p, {bool ask = false}) =>
        MovieFrame(p.by, p.text, NewsCast.story(movie, p, rowsOf), steps: p.steps, sample: p.sample, ask: ask);
    MovieChoice choice(StoryChoice c) => MovieChoice(
        c.id, c.label, _StoryPicture(c, movie.a, movie.b, rowsOf), () => [for (final p in movie.after!(c)) frame(p)]);
    final two = movie.two, last = movie.pages.length - 1;
    return MovieShow(
      frames: [for (final (i, p) in movie.pages.indexed) frame(p, ask: two != null && i == last)],
      two: two == null ? null : (choice(two.$1), choice(two.$2)),
      bye: 'Bye, ${movie.a.name} and ${movie.b.name}!',
    );
  }
}

/// Plays [show], opening like an eye at [from] (where on the screen the
/// villager stands). What was chosen, or null if you left before choosing (or
/// there was nothing to choose).
Future<String?> showMovie(BuildContext context, MovieShow show, {Offset? from}) {
  final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return Navigator.of(context).push<String>(PageRouteBuilder<String>(
    transitionDuration: Duration(milliseconds: still ? 0 : 620),
    reverseTransitionDuration: Duration(milliseconds: still ? 0 : 420),
    pageBuilder: (_, __, ___) => MovieScreen(show: show),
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

class MovieScreen extends ConsumerStatefulWidget {
  const MovieScreen({super.key, required this.show});

  final MovieShow show;

  /// Tests stand still, except those that take pictures of it moving.
  @visibleForTesting
  static bool moveInTests = false;

  @override
  ConsumerState<MovieScreen> createState() => _MovieScreenState();
}

class _MovieScreenState extends ConsumerState<MovieScreen> with SingleTickerProviderStateMixin, CloseUpArt {
  // The time in this picture, in seconds up to a minute (then round again).
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  bool _still = false;

  int _at = 0;

  /// All pictures so far: what came of your choice joins at the end.
  late final _frames = [...widget.show.frames];
  String? _chosen;

  /// Read to them once, and the rest is read too.
  bool _aloud = false;
  late final WordSpeaker _speaker = ref.read(wordSpeakerProvider);

  MovieFrame get _frame => _frames[_at];
  bool get _asking => _chosen == null && _frame.ask;
  bool get _last => _at == _frames.length - 1 && !_asking;

  // (One more is to come after a choice.)
  int get _count => _frames.length + (_chosen == null && widget.show.two != null ? 1 : 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = ref.read(settingsProvider).reduceMotion ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
        (Platform.environment.containsKey('FLUTTER_TEST') && !MovieScreen.moveInTests);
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
    if (_aloud) _speaker.speak(_frame.aloud ?? _frame.text);
  }

  void _next() {
    if (_asking) return;
    if (_last) return Navigator.of(context).pop(_chosen);
    HapticFeedback.selectionClick();
    setState(() => _at++);
    playSfx(context, _frame.cast.thing != null || _frame.cast.house != null ? Sfx.building : Sfx.tap);
    _start();
  }

  void _choose(MovieChoice choice) {
    HapticFeedback.lightImpact();
    playSfx(context, Sfx.word);
    final after = choice.after();
    if (after.isEmpty) return Navigator.of(context).pop(choice.id);
    setState(() {
      _chosen = choice.id;
      _frames.addAll(after);
      _at++;
    });
    _start();
  }

  void _readAloud() {
    _aloud = true;
    _speaker.speak(_frame.aloud ?? _frame.text);
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame, two = widget.show.two, size = MediaQuery.sizeOf(context), pad = MediaQuery.paddingOf(context);
    final text = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, size.height < 720 ? (frame.picture != null ? 1.1 : 1.25) : 1.4);
    // (On a small phone the card with the house would cover their faces.)
    final cast = frame.sample != null && size.height < 720 ? frame.cast.empty : frame.cast;
    // Two big pictures to pick from, and what the people stand above.
    final show = frame.picture, big = PlanetNewsPainter.scaleFor(size);
    final pickHigh = show != null ? 124 * big : (size.height * .21).clamp(132.0, 176.0) + 12 * (text - 1);
    final low = pad.bottom + (show != null ? 14 + 250 * big : _asking ? pickHigh + 34 : cast.item != null ? 104 : 76);
    final word = frame.word, below = word != null || frame.steps != null || frame.sample != null || frame.under != null;
    // The bubble comes down towards their heads where there is room.
    final heads = size.height - low - (cast.scene != null ? NewsPainter.sceneHigh(size) * .93 : NewsPainter.unitFor(size) * 1.15);
    final down = show != null || cast.thing != null || cast.house != null ? 0.0 : math.max(0.0, heads - pad.top - 64 - (below ? 260 : 190) * text) * .55;
    return PopScope<String>(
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
                else if (show != null)
                  ExcludeSemantics(child: show(_clock, low, _still))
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
                    if (widget.show.title case final title? when _at == 0) _title(title),
                    _Pop(
                      key: ValueKey(_at),
                      still: _still,
                      wait: frame.wait,
                      from: Alignment(cast.speakerX * 2 - 1, 1),
                      child: SayBubble(by: frame.by, text: frame.text, tail: cast.speakerX, onSpeak: _readAloud),
                    ),
                    // (There they would cover the face at the desk.)
                    if (word != null && !(show != null && size.height < 720)) ...[const SizedBox(height: 4), _WordTiles(word, clock: _clock)],
                    if (frame.under case final under?) ...[const SizedBox(height: 6), under],
                    if (frame.steps case final steps?) ...[const SizedBox(height: 8), _Steps(steps)],
                    if (frame.sample case final kind?) ...[const SizedBox(height: 8), _HouseSize(kind)],
                    const Spacer(),
                    if (_asking)
                      SizedBox(
                        height: pickHigh,
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(child: _ChoiceButton(two!.$1, onTap: () => _choose(two.$1))),
                          const SizedBox(width: 14),
                          Expanded(child: _ChoiceButton(two.$2, onTap: () => _choose(two.$2))),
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
                color: i <= _at ? WColors.sun : WColors.white.withOpacity(.8),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: WColors.ink, width: 1.5),
              ),
            ),
          ),
        if (widget.show.skip) _skip() else Semantics(
          button: true,
          label: 'Close',
          child: InkResponse(
            key: const ValueKey('news-close'),
            radius: 26,
            onTap: () => Navigator.of(context).pop(_chosen),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: WColors.white.withOpacity(.85), shape: BoxShape.circle),
                  child: const Icon(Icons.close_rounded, size: 28, color: WColors.ink),
                ),
              ),
            ),
          ),
        ),
      ]);

  Widget _skip() => Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('news-close'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(_chosen),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                    color: WColors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: WColors.ink, width: WSize.outlineSmall)),
                child: Text('Skip', style: WText.button.copyWith(fontSize: 16, color: WColors.ink)),
              ),
            ),
          ),
        ),
      );

  Widget _title(String title) => Center(
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          decoration: BoxDecoration(
              color: WColors.sun, borderRadius: BorderRadius.circular(18), border: Border.all(color: WColors.ink, width: WSize.outlineSmall)),
          child: FittedBox(child: Text(title, style: WText.heading.copyWith(fontSize: 19))),
        ),
      );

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
              Icon(_last ? (widget.show.skip ? Icons.arrow_forward_rounded : Icons.favorite) : Icons.touch_app_rounded,
                  size: 24, color: _last && !widget.show.skip ? Hearts.pink : WColors.ink),
              const SizedBox(width: 8),
              Flexible(
                child: Text(_last ? widget.show.bye : 'Tap to go on',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.button.copyWith(color: WColors.ink)),
              ),
            ]),
          ),
        ),
      );

  // Without the planet's pictures: just who it is.
  Widget _faces(NewsCast cast) => Align(
        alignment: const Alignment(0, .5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final who in [for (final a in cast.actors) a.who, if (cast.scene case final s?) ...[s.a, s.b, if (s.kid != null) s.kid!]])
            Flexible(child: FittedBox(child: VillagerFace(id: who.id, name: who.name, size: 150, happy: who.bestFriend))),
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
class _ChoiceButton extends StatefulWidget {
  const _ChoiceButton(this.choice, {required this.onTap});
  final MovieChoice choice;
  final VoidCallback onTap;

  @override
  State<_ChoiceButton> createState() => _ChoiceButtonState();
}

class _ChoiceButtonState extends State<_ChoiceButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: widget.choice.label,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('news-gift-${widget.choice.id}'),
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
                    child: widget.choice.picture,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  child: FittedBox(child: Text(widget.choice.label, style: WText.heading.copyWith(fontSize: 24))),
                ),
              ]),
            ),
          ),
        ),
      );
}

// What a choice of a story looks like.
class _StoryPicture extends StatelessWidget {
  const _StoryPicture(this.choice, this.a, this.b, this.rowsOf);
  final StoryChoice choice;
  final Villager a, b;
  final List<String> Function(BlockHome home) rowsOf;

  @override
  Widget build(BuildContext context) {
    Widget icon(IconData icon, Color color) => FittedBox(child: Icon(icon, color: color));
    if (choice.build) return icon(Icons.construction_rounded, WColors.coral);
    if (choice.later) return icon(Icons.schedule_rounded, WColors.muted);
    if (GlobeArt.loaded?.life == null) return icon(Icons.favorite, Hearts.pink);
    if (choice.home case final home?) return HomePicture(kind: home.kind, band: home.band, rows: rowsOf(home));
    if (choice.place case final place?) return CustomPaint(size: Size.infinite, painter: NewsThingPainter(place.pic, building: true));
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: CustomPaint(
        size: Size.infinite,
        painter: StoryScenePainter(choice.play!, const AlwaysStoppedAnimation(StoryScenePainter.stillAt / 60), a: a, b: b),
      ),
    );
  }
}

// How far they are: a row of hearts (or little houses).
class _Steps extends StatelessWidget {
  const _Steps(this.story);
  final TownStory story;

  @override
  Widget build(BuildContext context) => _Card(child: StorySteps(story, size: story.need > 7 ? 24 : 32));
}

// "This big": the block of letters that makes such a house, and the house.
class _HouseSize extends StatelessWidget {
  const _HouseSize(this.kind);
  final HomeKind kind;

  @override
  Widget build(BuildContext context) => _Card(
        child: SizedBox(
          height: 104,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: BlockTiles(rows: kSampleHomes[kind]!, tile: 44)),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Icon(Icons.arrow_forward_rounded, size: 32, color: WColors.ink)),
            SizedBox(width: 116, child: HomePicture(kind: kind, band: Band.meadow)),
          ]),
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: WColors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          ),
          child: child,
        ),
      );
}

/// "Otto has news!": the way to the movie from wherever you are in the village.
class NewsPill extends StatefulWidget {
  const NewsPill({super.key, required this.teller, required this.onTap, this.still = false, this.title});

  final Villager teller;

  /// What it says instead of "Otto has news!".
  final String? title;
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
          label: '${widget.title ?? '${widget.teller.name} has news'}. Tap to watch.',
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
                  child: Text(widget.title ?? '${widget.teller.name} has news!',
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
