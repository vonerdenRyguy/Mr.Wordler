import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/players.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../sound/sound_service.dart';
import '../talk/safety.dart' show safetyFirst;
import '../ui/chunky_button.dart';
import '../ui/game_layout.dart' show confirmLeaveRound;
import '../ui/tokens.dart';
import 'play_screens.dart';
import 'play_turn.dart';
import 'play_widgets.dart';
import 'plays.dart';
import 'sketch.dart';

// Draw it: one person draws a word with a finger, the other watches it being
// drawn again and spells what it is. Then it hangs in both their villages.

/// Draws a word for [to].
class DrawScreen extends ConsumerStatefulWidget {
  const DrawScreen({super.key, required this.to});
  final Player to;

  @override
  ConsumerState<DrawScreen> createState() => _DrawScreenState();
}

class _DrawScreenState extends ConsumerState<DrawScreen> {
  final _rng = math.Random();
  final _sketch = Sketch();
  final Set<String> _passed = {};
  WordLevel? _level;
  String? _word;
  bool _busy = false, _sent = false;

  @override
  void initState() {
    super.initState();
    _sketch.addListener(() => setState(() {}));
    _pick();
  }

  @override
  void dispose() {
    _sketch.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final level = _level ??= await ref.read(playActionsProvider).levelOf(widget.to.id);
    if (!mounted) return;
    final table = ref.read(playTableProvider);
    final used = {
      ..._passed,
      for (final t in table.turns)
        if (t.kind == PlayKind.draw && t.between(table.me.id, widget.to.id)) t.word,
    };
    setState(() => _word = drawWordFor(level, _rng, used: used));
  }

  void _another() {
    _passed.add(_word!);
    _pick();
  }

  Future<void> _send() async {
    if (!await safetyFirst(context, ref) || !mounted) return;
    setState(() => _busy = true);
    _sketch.locked = true;
    final ok = await ref.read(playActionsProvider).sendDrawing(widget.to.id, word: _word!, ink: _sketch.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sent = ok;
      _sketch.locked = ok;
    });
    if (!ok) return playNotSent(context);
    playSfx(context, Sfx.whoosh);
  }

  @override
  Widget build(BuildContext context) {
    final word = _word, name = widget.to.name;
    return PopScope(
      canPop: _sent || _sketch.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        confirmLeaveRound(context, title: 'Leave your drawing?', body: 'It will be gone.', onLeave: _sketch.clear);
      },
      child: PlayPage(
        top: _sent
            ? Says(ref.read(playTableProvider).me, 'On its way! Now $name has to guess it.')
            : PlayCard(
                child: Column(children: [
                  Text('Draw this for $name', style: WText.button.copyWith(fontSize: 19, color: WColors.ink), textAlign: TextAlign.center),
                  const SizedBox(height: 6),
                  if (word != null) LetterRow(word.split(''), side: 42),
                ]),
              ),
        middle: SketchPaper(_sketch),
        bottom: _sent
            ? PlayEnd(buttons: sentButtons(context, ref, widget.to))
            : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SketchPens(_sketch),
                const SizedBox(height: 10),
                _sketch.isEmpty
                    ? ChunkyButton(
                        key: const ValueKey('draw-other-word'),
                        label: 'Another word',
                        kind: ChunkyKind.secondary,
                        size: ChunkySize.big,
                        expand: true,
                        onPressed: word == null ? null : _another,
                      )
                    : ChunkyButton(
                        key: const ValueKey('draw-send'),
                        label: _sketch.full ? 'No more ink! Send it' : 'Send it',
                        size: ChunkySize.big,
                        expand: true,
                        onPressed: _busy ? null : _send,
                      ),
              ]),
      ),
    );
  }
}

/// Guesses what somebody drew; and afterwards, for both, the drawing in its
/// frame.
class GuessScreen extends ConsumerStatefulWidget {
  const GuessScreen({super.key, required this.turn});
  final PlayTurn turn;

  @override
  ConsumerState<GuessScreen> createState() => _GuessScreenState();
}

class _GuessScreenState extends ConsumerState<GuessScreen> with TickerProviderStateMixin {
  late final List<InkLine> _lines = InkText.read(widget.turn.ink);
  late final double _length = InkText.length(_lines);
  // It is drawn again in front of you, faster the longer it is.
  late final _drawn = AnimationController(
      vsync: this, duration: Duration(milliseconds: (900 + _length * 700).clamp(1200, 6500).round()));
  late final AnimationController _shake;
  late final Player _me = ref.read(playTableProvider).me;
  late final Player _partner = ref.read(playTableProvider).who(_turn.partnerOf(_me.id));

  PlayTurn get _turn => widget.turn;
  bool get _mine => _turn.from == _me.id;
  late bool _done = _turn.done;
  late int _tries = _turn.tries;
  int _coins = 0;

  /// For each box of the word, which of the letters is in it.
  late final List<int?> _boxes = List.filled(_turn.word.length, null);
  final Set<int> _kept = {};

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    if (ref.read(settingsProvider).reduceMotion) {
      _drawn.value = 1;
    } else {
      _drawn.forward();
    }
    if (_done) unawaited(_collect());
  }

  @override
  void dispose() {
    _drawn.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _collect() async {
    final coins = await ref.read(playActionsProvider).collect(_turn);
    if (!mounted) return;
    setState(() => _coins = coins);
    playSfx(context, Sfx.reward);
  }

  void _put(int letter) {
    if (_done || _boxes.contains(letter)) return;
    final box = _boxes.indexOf(null);
    if (box < 0) return;
    playSfx(context, Sfx.clack);
    setState(() => _boxes[box] = letter);
    if (!_boxes.contains(null)) _check();
  }

  void _takeBack(int box) {
    if (_done || _kept.contains(box)) return;
    playSfx(context, Sfx.tap);
    setState(() => _boxes[box] = null);
  }

  void _check() {
    final word = [for (final i in _boxes) _turn.letters[i!]].join();
    if (word == _turn.word) {
      setState(() => _done = true);
      _drawn.value = 1;
      playSfx(context, Sfx.reward);
      unawaited(ref.read(playActionsProvider).finish(_turn, _tries).then((coins) {
        if (mounted) setState(() => _coins = coins);
      }));
      return;
    }
    _tries++;
    if (!ref.read(settingsProvider).reduceMotion) _shake.forward(from: 0);
    // What is right stays. From the second time on another letter helps.
    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (!mounted || _done) return;
      setState(() {
        for (var i = 0; i < _boxes.length; i++) {
          _turn.letters[_boxes[i]!] == _turn.word[i] ? _kept.add(i) : _boxes[i] = null;
        }
        if (_tries < 2) return;
        final help = _boxes.indexOf(null);
        // (Never the last one: that is yours.)
        if (_boxes.where((b) => b == null).length < 2) return;
        for (var l = 0; l < _turn.letters.length; l++) {
          if (_turn.letters[l] == _turn.word[help] && !_boxes.contains(l)) {
            _boxes[help] = l;
            _kept.add(help);
            break;
          }
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final thing = aThing(_turn.word), table = ref.watch(playTableProvider);
    if (!_done) return _guessing();
    final next = openPlay(table.turns.where((t) => t.id != _turn.id), PlayKind.draw, _me.id, _partner.id) == null;
    final said = '${thing[0].toUpperCase()}${thing.substring(1)}!';
    return PlayPage(
      top: _mine ? Says(_partner, '$said I guessed it.') : Says(_me, '$said I guessed it.'),
      middle: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Flexible(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: LayoutBuilder(
              builder: (_, box) => TweenAnimationBuilder<double>(
                tween: Tween(begin: .8, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                builder: (_, k, child) => Transform.scale(scale: k, child: child),
                child: FramedDrawing(
                    key: const ValueKey('framed'), ink: _turn.ink, height: math.min(box.maxHeight, box.maxWidth / kPaper * .8).clamp(120.0, 420.0)),
              ),
            ),
          ),
        ),
        PlayPill(drawingName(_turn, table)),
        const SizedBox(height: 10),
        Text('It hangs in both your villages now.',
            textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18, color: WColors.ink)),
      ]),
      bottom: PlayEnd(coins: _coins, buttons: [
        if (!_mine && next)
          ChunkyButton(
            key: const ValueKey('draw-my-turn'),
            label: 'My turn to draw',
            size: ChunkySize.big,
            expand: true,
            onPressed: () => Navigator.of(context)
                .pushReplacement(MaterialPageRoute<void>(builder: (_) => DrawScreen(to: _partner))),
          ),
        ChunkyButton(
          key: const ValueKey('play-done'),
          label: _mine || !next ? 'Done' : 'Later',
          kind: _mine || !next ? ChunkyKind.primary : ChunkyKind.secondary,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ]),
    );
  }

  Widget _guessing() {
    final letters = [
      for (var i = 0; i < _turn.letters.length; i++) _boxes.contains(i) ? ' ' : _turn.letters[i],
    ];
    final half = (letters.length / 2).ceil();
    return PlayPage(
      top: Says(_partner, _tries == 0 ? 'Guess what I drew!' : 'Not quite. Green letters are right!'),
      middle: PlayPaper(
        child: Semantics(
          label: 'A drawing',
          child: CustomPaint(size: Size.infinite, painter: InkPainter(_lines, much: _drawn, length: _length, repaint: _drawn)),
        ),
      ),
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: _shake,
          builder: (_, child) =>
              Transform.translate(offset: Offset(math.sin(_shake.value * math.pi * 6) * 9 * (1 - _shake.value), 0), child: child),
          child: LetterRow(
            [for (final b in _boxes) b == null ? ' ' : _turn.letters[b]],
            side: 52,
            kept: _kept,
            keyName: 'guess-box',
            onTap: _takeBack,
          ),
        ),
        const SizedBox(height: 14),
        LetterRow(letters.sublist(0, half), side: 56, keyName: 'guess-letter', onTap: _put),
        LetterRow(letters.sublist(half), side: 56, keyName: 'guess-letter2', onTap: (i) => _put(i + half)),
      ]),
    );
  }
}

/// "Snail, by Ryan".
String drawingName(PlayTurn t, PlayTable table) =>
    '${t.word[0]}${t.word.substring(1).toLowerCase()}, by ${t.from == table.me.id ? 'you' : table.who(t.from).name}';
