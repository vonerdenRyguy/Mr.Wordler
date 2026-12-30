import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/word_speaker.dart';
import '../game/letter_tile.dart';
import '../online/family_online_models.dart' show kWordGuessesPerDay;
import '../people/person_moves.dart';
import '../people/person_view.dart';
import '../players/family_word.dart';
import '../players/players.dart';
import '../sound/sound_service.dart';
import '../ui/ambient_loop.dart';
import '../ui/chunky_button.dart';
import '../ui/scene_page.dart';
import '../ui/tokens.dart';

// Our word, the page itself (Ryan, 2026-12-28), the same for a family on one
// phone and online. The hidden word is a row of blocks in the sky; a right
// letter flips its block open for everyone. Your family stands under it, each
// with a star for every guess they have left. One keyboard at the bottom does
// both kinds of guess: a letter, or (after "I know it!") the whole word,
// typed straight into the blocks.

/// Someone on the grass.
class WordPerson {
  const WordPerson({required this.player, required this.name, required this.guessesLeft});

  final Player player;

  /// "You", or their name.
  final String name;
  final int guessesLeft;
}

/// How a guess went; null when the family couldn't be reached.
typedef GuessResult = Future<bool?>;

class FamilyWordPage extends ConsumerStatefulWidget {
  const FamilyWordPage({
    super.key,
    required this.entryWord,
    required this.meaning,
    required this.data,
    required this.people,
    required this.colorOf,
    required this.onLetter,
    required this.onWord,
    this.foundBy,
    this.onPass,
  });

  final String entryWord, meaning;
  final FamilyWordData data;

  /// Whoever holds the phone first.
  final List<WordPerson> people;

  /// The colour under the letters someone found.
  final Color? Function(String id) colorOf;
  final GuessResult Function(String letter) onLetter;
  final GuessResult Function(String text) onWord;

  /// Once found: who did it.
  final String? foundBy;

  /// One phone: hands it to someone else.
  final ValueChanged<Player>? onPass;

  @override
  ConsumerState<FamilyWordPage> createState() => _FamilyWordPageState();
}

// Found it! Everyone celebrates in their own way.
const _parties = [PersonMove.cheer, PersonMove.dance, PersonMove.clap, PersonMove.wave];

class _FamilyWordPageState extends ConsumerState<FamilyWordPage>
    with SingleTickerProviderStateMixin, AmbientLoop<FamilyWordPage> {
  @override
  Duration get loopTime => Duration(seconds: kPersonClock.round());

  String? _picked;

  /// The letters typed so far for the whole word; null while picking a letter.
  String? _typed;

  /// How the last guess went.
  String? _news;
  int _misses = 0;
  bool _busy = false;

  String get _word => widget.entryWord.toUpperCase();
  int get _open => _word.length - widget.data.revealed.length;

  /// The word as it stands in the blocks: '' where nothing is known or typed.
  List<String> get _shown {
    final typed = _typed ?? '';
    var next = 0;
    return [
      for (var i = 0; i < _word.length; i++)
        if (widget.data.solved || widget.data.revealed.contains(i))
          _word[i]
        else
          next < typed.length ? typed[next++] : '',
    ];
  }

  Future<void> _guess() async {
    final typed = _typed, letter = _picked;
    setState(() => _busy = true);
    final right = typed == null ? await widget.onLetter(letter!) : await widget.onWord(_shown.join());
    if (!mounted) return;
    if (right != null) playSfx(context, right ? Sfx.magic : Sfx.clack);
    setState(() {
      _busy = false;
      if (right == null) {
        _news = "Couldn't reach your family. Try again.";
        return;
      }
      _picked = _typed = null;
      if (!right) _misses++;
      _news = typed != null
          ? 'Not that word. Good try!'
          : right
              ? 'Yes! $letter is in the word!'
              : 'No $letter in this word. Good try!';
    });
  }

  void _key(String letter) {
    playSfx(context, Sfx.tap);
    setState(() {
      _news = null;
      final typed = _typed;
      if (typed == null) {
        _picked = letter;
      } else if (typed.length < _open) {
        _typed = typed + letter;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    watchMotion();
    final solved = widget.data.solved;
    return ScenePage(
      title: 'Our word',
      actions: [
        if (solved && widget.data.streak >= 2)
          _Pill('${widget.data.streak} days in a row', icon: Icons.local_fire_department),
      ],
      scene: Stack(clipBehavior: Clip.none, children: [
        const Positioned.fill(child: CustomPaint(painter: GrassPainter())),
        if (solved) Positioned.fill(child: Confetti(clock: loop, turns: 9)),
        Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 4, WSize.screenPadding, 0),
            child: _Bubble(title: solved ? 'You found it together!' : null, text: widget.meaning),
          ),
          const Spacer(),
          const SizedBox(height: 14),
          _blocks(),
          const SizedBox(height: 14),
          const Spacer(),
          _family(),
          const SizedBox(height: 10),
        ]),
      ]),
      panel: solved ? _done() : _play(),
    );
  }

  // ---- The scene ----------------------------------------------------------------

  Widget _blocks() {
    final wide = MediaQuery.sizeOf(context).width - WSize.screenPadding * 2, n = _word.length;
    final side = math.min(56.0, (wide - (n - 1) * 6) / n);
    final shown = _shown, solved = widget.data.solved, revealed = widget.data.revealed;
    final said = [for (var i = 0; i < n; i++) revealed.contains(i) ? _word[i] : '_'].join(' ');
    final next = _typed == null ? -1 : shown.indexOf('');
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < n; i++)
        Padding(
          padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
          child: AnimatedBuilder(
            animation: loop,
            builder: (_, child) =>
                Transform.translate(offset: Offset(0, 3 * math.sin(2 * math.pi * (loop.value * 26 + i * .13))), child: child),
            child: SizedBox.square(
              dimension: side,
              child: _FlipBlock(
                open: solved || revealed.contains(i),
                delay: solved ? i * .08 : 0,
                front: _typed == null || revealed.contains(i)
                    ? const _MysteryBlock()
                    : shown[i].isEmpty
                        ? _MysteryBlock(next: i == next)
                        : LetterTile(letter: shown[i], faceColor: WColors.tileGlow),
                back: LetterTile(
                  letter: _word[i],
                  faceColor: solved ? WColors.sun : null,
                  stripe: widget.colorOf(widget.data.finderOf(i) ?? ''),
                ),
              ),
            ),
          ),
        ),
    ]);
    return Semantics(
      label: solved ? 'Our word: $_word' : 'Our word, $n letters: $said',
      excludeSemantics: true,
      // A wrong guess gives the blocks a little shake.
      child: TweenAnimationBuilder<double>(
        key: ValueKey(_misses),
        tween: Tween(begin: _misses == 0 ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 450),
        builder: (_, t, child) =>
            Transform.translate(offset: Offset(9 * (1 - t) * math.sin(t * math.pi * 7), 0), child: child),
        child: FittedBox(fit: BoxFit.scaleDown, child: row),
      ),
    );
  }

  Widget _family() {
    final people = widget.people, solved = widget.data.solved;
    final slot = math.min(104.0, (MediaQuery.sizeOf(context).width - 16) / people.length);
    final tall = math.min(92.0, slot * 1.02), foot = PersonFigure.footFor(tall);
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (i, p) in people.indexed)
        Semantics(
          label: '${p.name}, ${p.guessesLeft} guesses left',
          button: i > 0 && widget.onPass != null && !solved,
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey('word-person-${p.player.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: i == 0 || widget.onPass == null || solved ? null : () => widget.onPass!(p.player),
            child: SizedBox(
              width: slot,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  height: tall,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned(
                      left: slot / 2 - foot.dx,
                      top: tall - foot.dy,
                      child: PersonFigure(
                        look: p.player.person,
                        letter: p.player.initial,
                        height: tall,
                        clock: loop,
                        doing: solved ? _parties[i % _parties.length] : null,
                        phase: i * .23,
                        small: true,
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _Pill(p.name, fill: i == 0 ? WColors.sun : WColors.card),
                  ),
                ),
                if (!solved) ...[
                  const SizedBox(height: 2),
                  _Stars(left: p.guessesLeft, size: 20),
                ],
              ]),
            ),
          ),
        ),
    ]);
    return FittedBox(fit: BoxFit.scaleDown, child: row);
  }

  // ---- The panel ----------------------------------------------------------------

  Widget _play() {
    final me = widget.people.first;
    if (me.guessesLeft == 0) return _out();
    final typing = _typed != null;
    final news = _news ??
        (typing
            ? 'Type the word you think it is'
            : 'You have ${me.guessesLeft} ${me.guessesLeft == 1 ? 'guess' : 'guesses'}');
    final found = {for (final i in widget.data.revealed) _word[i]}, missed = widget.data.missed;
    final full = typing && _typed!.length == _open;
    Widget key(String l) => Expanded(
          child: _Key(
            letter: l,
            state: typing
                ? _KeyState.open
                : found.contains(l)
                    ? _KeyState.right
                    : missed.contains(l)
                        ? _KeyState.wrong
                        : _picked == l
                            ? _KeyState.picked
                            : _KeyState.open,
            onTap: () => _key(l),
          ),
        );
    const gap = SizedBox(width: 5);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _News(news),
      const SizedBox(height: 10),
      for (final row in const ['ABCDEFG', 'HIJKLMN', 'OPQRSTU', 'VWXYZ'])
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            if (row.length < 7) const Spacer(),
            for (final (i, l) in row.split('').indexed) ...[if (i > 0) gap, key(l)],
            if (row.length < 7)
              Expanded(
                child: typing
                    ? Padding(
                        padding: const EdgeInsets.only(left: 5),
                        child: _Key(
                          letter: '',
                          icon: Icons.backspace_rounded,
                          state: _KeyState.open,
                          onTap: () => setState(() {
                            final t = _typed!;
                            if (t.isNotEmpty) _typed = t.substring(0, t.length - 1);
                          }),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
          ]),
        ),
      const SizedBox(height: 4),
      _buttons(
        ChunkyButton(
          key: const ValueKey('word-guess'),
          label: typing
              ? 'Guess it'
              : _picked == null
                  ? 'Pick a letter'
                  : 'Guess $_picked',
          kind: ChunkyKind.mode,
          modeColor: WColors.sun,
          size: ChunkySize.big,
          expand: true,
          onPressed: _busy || (typing ? !full : _picked == null) ? null : _guess,
        ),
        ChunkyButton(
          key: const ValueKey('word-know'),
          label: typing ? 'Back' : 'I know it!',
          kind: ChunkyKind.secondary,
          size: ChunkySize.big,
          expand: true,
          onPressed: _busy
              ? null
              : () => setState(() {
                    _typed = typing ? null : '';
                    _picked = _news = null;
                  }),
        ),
      ),
    ]);
  }

  /// Side by side, or one above the other when the text is very large.
  Widget _buttons(Widget main, Widget other) => MediaQuery.textScalerOf(context).scale(1) > 1.3
      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [main, const SizedBox(height: 10), other])
      : Row(children: [Expanded(flex: 11, child: main), const SizedBox(width: 10), Expanded(flex: 9, child: other)]);

  /// No guesses left: whose turn it is now.
  Widget _out() {
    final next = widget.onPass == null ? null : widget.people.skip(1).where((p) => p.guessesLeft > 0).firstOrNull;
    final others = widget.people.skip(1).any((p) => p.guessesLeft > 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _News(_news ?? 'You used both guesses today'),
      const SizedBox(height: 6),
      Text(
        others ? 'Now the others can help.' : 'A new word comes tomorrow.',
        textAlign: TextAlign.center,
        style: WText.body.copyWith(color: WColors.card),
      ),
      const SizedBox(height: 14),
      ChunkyButton(
        label: next == null ? 'Done' : 'Pass to ${next.name}',
        kind: ChunkyKind.mode,
        modeColor: WColors.sun,
        size: ChunkySize.big,
        expand: true,
        onPressed: () => next == null ? Navigator.of(context).pop() : widget.onPass!(next.player),
      ),
    ]);
  }

  Widget _done() {
    final coins = widget.data.solvedEarly ? kFamilyWordEarlyCoins : kFamilyWordCoins;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.foundBy != null) _News(widget.foundBy!),
      Text(
        '+$coins coins each. New word tomorrow!',
        textAlign: TextAlign.center,
        style: WText.bodyBold.copyWith(color: WColors.card),
      ),
      const SizedBox(height: 14),
      ChunkyButton(
        label: 'Hear the word',
        icon: Icons.volume_up,
        kind: ChunkyKind.secondary,
        expand: true,
        onPressed: () => ref.read(wordSpeakerProvider).speak(widget.entryWord),
      ),
      const SizedBox(height: 10),
      ChunkyButton(
        label: 'Done',
        kind: ChunkyKind.mode,
        modeColor: WColors.sun,
        size: ChunkySize.big,
        expand: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ]);
  }
}

/// What just happened, in big letters on the panel.
class _News extends StatelessWidget {
  const _News(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: WText.heading.copyWith(fontSize: 22, color: WColors.card)),
        ),
      );
}

/// The clue, in a white speech bubble.
class _Bubble extends StatelessWidget {
  const _Bubble({this.title, required this.text});

  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: WColors.white,
          borderRadius: BorderRadius.circular(WSize.radiusCard),
          border: Border.all(color: WColors.ink, width: WSize.outline),
          boxShadow: wLip(WSize.lip),
        ),
        child: Column(children: [
          if (title == null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lightbulb_rounded, size: 22, color: WColors.flame),
              const SizedBox(width: 4),
              Text('Clue', style: WText.buttonSmall.copyWith(color: WColors.ink)),
            ])
          else
            Text(title!, textAlign: TextAlign.center, style: WText.heading),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: WText.bodyBold.copyWith(fontSize: 20, height: 1.25)),
        ]),
      );
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.fill = WColors.sun, this.icon});

  final String text;
  final Color fill;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(WSize.radiusChip),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) Icon(icon, size: 18, color: WColors.brick),
          Text(text, maxLines: 1, style: WText.buttonSmall.copyWith(color: WColors.ink, fontSize: 16)),
        ]),
      );
}

/// A star for each guess: gold while it is left, an outline once used.
class _Stars extends StatelessWidget {
  const _Stars({required this.left, required this.size});

  final int left;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < kWordGuessesPerDay; i++)
          Stack(alignment: Alignment.center, children: [
            Icon(Icons.star_rounded, size: size + 5, color: WColors.ink),
            Icon(Icons.star_rounded, size: size - 2, color: i < left ? WColors.sun : WColors.hillNear),
          ]),
      ]);
}

/// A block nobody has opened yet.
class _MysteryBlock extends StatelessWidget {
  const _MysteryBlock({this.next = false});

  /// Typing the word: the next letter goes here.
  final bool next;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: WSize.lipSmall),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDCCBF8), Color(0xFFB79BEA)]),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: next ? WColors.white : WColors.ink, width: WSize.outline),
          boxShadow: wLip(WSize.lipSmall),
        ),
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Text(next ? '_' : '?',
                textScaler: TextScaler.noScaling, style: WText.heading.copyWith(fontSize: 30, color: WColors.ink)),
          ),
        ),
      );
}

/// Turns over from [front] to [back] when it opens.
class _FlipBlock extends StatelessWidget {
  const _FlipBlock({required this.open, required this.delay, required this.front, required this.back});

  final bool open;

  /// So a whole word opens letter by letter.
  final double delay;
  final Widget front, back;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: open ? 1 : 0),
        duration: Duration(milliseconds: (520 * (1 + delay)).round()),
        curve: Interval(delay / (1 + delay), 1, curve: Curves.easeInOut),
        builder: (_, t, __) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .002)
            ..translate(0.0, -16 * math.sin(math.pi * t))
            ..rotateY(math.pi * (t < .5 ? t : t - 1)),
          child: t < .5 ? front : back,
        ),
      );
}

enum _KeyState { open, picked, right, wrong }

class _Key extends StatelessWidget {
  const _Key({required this.letter, this.icon, required this.state, required this.onTap});

  final String letter;
  final IconData? icon;
  final _KeyState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final used = state == _KeyState.right || state == _KeyState.wrong;
    final fill = switch (state) {
      _KeyState.right => WColors.leaf,
      _KeyState.wrong => WColors.soilDeep,
      _KeyState.picked => WColors.sun,
      _KeyState.open => WColors.card,
    };
    return Semantics(
      button: true,
      enabled: !used,
      label: switch (state) {
        _ when icon != null => 'Take back a letter',
        _KeyState.right => 'Letter $letter, in the word',
        _KeyState.wrong => 'Letter $letter, not in the word',
        _ => 'Letter $letter',
      },
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: used ? null : onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: WColors.ink, width: 2),
            boxShadow: used ? null : wLip(WSize.lipSmall),
          ),
          child: icon != null
              ? Icon(icon, size: 22, color: WColors.ink)
              : Text(
                  letter,
                  textScaler: TextScaler.noScaling,
                  style: WText.button.copyWith(
                    fontSize: 23,
                    color: state == _KeyState.wrong ? WColors.boardBed : WColors.ink,
                    decoration: state == _KeyState.wrong ? TextDecoration.lineThrough : null,
                  ),
                ),
        ),
      ),
    );
  }
}
