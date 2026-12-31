import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/word_list.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../talk/safety.dart' show safetyFirst;
import '../ui/chunky_button.dart';
import '../ui/game_layout.dart' show confirmLeaveRound;
import '../ui/tokens.dart';
import 'play_screens.dart' show playNotSent;
import 'play_widgets.dart';
import 'round_game.dart';
import 'round_widgets.dart';
import 'rounds.dart';
import 'sketch.dart';

// Pass it on (spec-48): draw a word, the next one guesses, the next one draws
// that guess. One page for all of it: your turn, waiting, and how it went.

enum _Now { draw, guess, wait, end }

class PassScreen extends ConsumerStatefulWidget {
  const PassScreen({super.key, this.id});

  /// This round; else the one that waits for you, the one going on, or a new
  /// one.
  final String? id;

  @override
  ConsumerState<PassScreen> createState() => _PassScreenState();
}

class _PassScreenState extends ConsumerState<PassScreen> {
  final _sketch = Sketch();
  final _guess = TextEditingController();
  final Set<String> _passed = {};

  /// As it was when you opened it, and after your turn. Null before the first
  /// drawing of a new one.
  PassRound? _round;
  late _Now _now;
  String? _word, _wrong;
  bool _busy = false, _sent = false, _shownAll = false;
  int _coins = 0;

  RoundTable get _table => ref.read(roundTableProvider);

  @override
  void initState() {
    super.initState();
    _sketch.addListener(() => setState(() {}));
    final table = _table, now = DateTime.now(), me = table.me.id;
    final id = widget.id;
    final r = (id == null ? null : table.byId(id)) ?? table.waitingIn(RoundKind.pass) ?? table.open(RoundKind.pass);
    _round = r is PassRound && !r.stuck(now) || r is PassRound && r.canStep(me, now, here: table.here) ? r : null;
    _now = switch (_round) {
      null => _Now.draw,
      final r when r.over(now) => _Now.end,
      final r when r.canStep(me, now, here: table.here) => r.drawsNext ? _Now.draw : _Now.guess,
      _ => _Now.wait,
    };
    if (_round case final r? when _now == _Now.draw) {
      _word = r.lastWord;
    } else if (_now == _Now.draw) {
      unawaited(_pick());
    }
    if (_now == _Now.end) unawaited(_collect());
  }

  @override
  void dispose() {
    _sketch.dispose();
    _guess.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final word = await ref.read(roundActionsProvider).newWord(_passed);
    if (mounted) setState(() => _word = word);
  }

  Future<void> _collect() async {
    final coins = await ref.read(roundActionsProvider).collect(_round!);
    if (mounted) setState(() => _coins = coins);
  }

  Future<void> _send(Future<PassRound?> Function() go) async {
    setState(() => _busy = true);
    _sketch.locked = true;
    final after = await go();
    if (!mounted) return;
    if (after == null) {
      _sketch.locked = false;
      setState(() => _busy = false);
      return playNotSent(context);
    }
    FocusScope.of(context).unfocus();
    playSfx(context, Sfx.whoosh);
    setState(() {
      _busy = false;
      _round = after;
      _sent = true;
      _now = after.done ? _Now.end : _Now.wait;
    });
    if (after.done) unawaited(_collect());
  }

  Future<void> _sendDrawing() async {
    if (!await safetyFirst(context, ref) || !mounted) return;
    final actions = ref.read(roundActionsProvider), r = _round, ink = _sketch.text;
    unawaited(_send(() async => await (r == null ? actions.startPass(_word!, ink) : actions.stepPass(r, ink: ink)) as PassRound?));
  }

  Future<void> _sendGuess() async {
    final word = _guess.text.trim().toUpperCase();
    if (_busy || word.isEmpty) return;
    // Only words of the game: nothing rude, and nothing the next can't read.
    final ok = word.length >= 3 && word.length <= 8 && await isWord(word) && !(await loadNotForKids()).contains(word);
    if (!mounted) return;
    if (!ok) {
      playSfx(context, Sfx.tap);
      return setState(() => _wrong = word.length > 8
          ? 'That is too long. Try a word of 8 letters or fewer.'
          : 'I don\'t know that word. Try another one.');
    }
    setState(() => _wrong = null);
    await _send(() async => await ref.read(roundActionsProvider).stepPass(_round!, word: word) as PassRound?);
  }

  /// Who it goes to from here.
  Player? _next(PassRound? r) {
    final table = _table;
    final id = r == null
        ? null
        : r.order.where((u) => u != table.me.id && !r.playedBy(u) && table.here(u)).firstOrNull;
    return id == null ? null : table.play.who(id);
  }

  @override
  Widget build(BuildContext context) => switch (_now) {
        _Now.draw => _drawing(),
        _Now.guess => _guessing(),
        _Now.wait => _waiting(),
        _Now.end => _ending(),
      };

  Widget _drawing() {
    final word = _word, next = _next(_round);
    return PopScope(
      canPop: _sketch.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        confirmLeaveRound(context, title: 'Leave your drawing?', body: 'It will be gone.', onLeave: _sketch.clear);
      },
      child: PlayPage(
        top: PlayCard(
          child: Column(children: [
            Text(next == null ? 'Draw this. The next one guesses!' : 'Draw this for ${next.name}',
                style: WText.button.copyWith(fontSize: 19, color: WColors.ink), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            if (word != null) LetterRow(word.split(''), side: 42) else const SizedBox(height: 48),
          ]),
        ),
        middle: SketchPaper(_sketch),
        bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SketchPens(_sketch),
          const SizedBox(height: 10),
          _sketch.isEmpty && _round == null
              ? ChunkyButton(
                  key: const ValueKey('draw-other-word'),
                  label: 'Another word',
                  kind: ChunkyKind.secondary,
                  size: ChunkySize.big,
                  expand: true,
                  onPressed: word == null
                      ? null
                      : () {
                          _passed.add(word);
                          _pick();
                        },
                )
              : ChunkyButton(
                  key: const ValueKey('draw-send'),
                  label: _sketch.full
                      ? 'No more ink! Pass it on'
                      : next == null
                          ? 'Pass it on'
                          : 'Pass it to ${next.name}',
                  size: ChunkySize.big,
                  expand: true,
                  onPressed: _busy || _sketch.isEmpty || word == null ? null : _sendDrawing,
                ),
        ]),
      ),
    );
  }

  Widget _guessing() {
    final r = _round!, next = _next(r);
    return PlayPage(
      top: Says(_table.play.who(r.steps.last.by), 'What did I draw?'),
      middle: PlayPaper(child: InkReplay(r.steps.last.ink, still: ref.read(settingsProvider).reduceMotion)),
      bottom: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SayBox(
          key: const ValueKey('pass-guess'),
          text: _guess,
          hint: 'One word',
          most: 12,
          lettersOnly: true,
          error: _wrong,
          onSend: _sendGuess,
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: _guess,
          builder: (_, __) => ChunkyButton(
            key: const ValueKey('pass-send'),
            label: next == null ? 'That is it!' : 'Pass it to ${next.name}',
            size: ChunkySize.big,
            expand: true,
            onPressed: _busy || _guess.text.trim().length < 3 ? null : _sendGuess,
          ),
        ),
      ]),
    );
  }

  Widget _waiting() {
    ref.watch(roundTableProvider);
    final r = (_table.byId(_round!.id) as PassRound?) ?? _round!;
    final next = _next(r), draws = r.drawsNext;
    final busy = next == null ? null : '${next.name} ${draws ? 'draws' : 'guesses'} now.';
    return PlayPage(
      top: Says(_table.me, _sent ? 'On its way! ${busy ?? ''}'.trim() : busy ?? 'It is still going round.'),
      middle: Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const PassPicture(size: 120),
            const SizedBox(height: 26),
            RoundFaces(people: [for (final id in r.order) _table.play.who(id)], done: r.playedBy, now: next?.id),
            const SizedBox(height: 22),
            Text('When everyone has had a turn, you see what became of it.',
                textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18, color: WColors.ink)),
          ]),
        ),
      ),
      bottom: PlayEnd(buttons: roundButtons(context, ref, next)),
    );
  }

  Widget _ending() {
    final r = _round!, table = ref.watch(roundTableProvider), still = ref.read(settingsProvider).reduceMotion;
    final rows = [
      _Step(table.play.who(r.steps.first.by), 'the word', _Word(r.word, color: WColors.leafTint)),
      for (final (i, s) in r.steps.indexed)
        _Step(
          table.play.who(s.by),
          s.isDrawing ? (i == 0 ? 'drew it' : 'drew that') : 'guessed',
          s.isDrawing
              ? FittedBox(child: FramedDrawing(ink: s.ink, height: 180))
              : _Word(s.word, color: i == r.steps.length - 1 && s.word != r.word ? WColors.coralTint : WColors.white),
        ),
    ];
    return PlayPage(
      top: Text('How it went round!',
          textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 28, color: WColors.ink)),
      middle: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: OneByOne(
          count: rows.length,
          still: still,
          shown: () => playSfx(context, Sfx.clack),
          onEnd: () {
            if (_shownAll) return;
            if (!still) playSfx(context, Sfx.reward);
            setState(() => _shownAll = true);
          },
          build: (context, pop) => LayoutBuilder(builder: (context, box) {
            // Words need less room than drawings; a long trip scrolls.
            final words = 1 + r.steps.where((s) => !s.isDrawing).length, drawings = rows.length - words;
            const wordHigh = 78.0;
            final high = ((box.maxHeight - words * wordHigh) / drawings).clamp(118.0, 210.0);
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final (i, row) in rows.indexed)
                    pop(i, SizedBox(height: row.what is _Word ? wordHigh : high, child: row)),
                ]),
              ),
            );
          }),
        ),
      ),
      bottom: AnimatedOpacity(
        opacity: _shownAll ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: IgnorePointer(
          ignoring: !_shownAll,
          child: PlayEnd(line: passStory(r), coins: _coins, buttons: [
            if (table.open(RoundKind.pass) == null && table.enough)
              ChunkyButton(
                key: const ValueKey('round-again'),
                label: 'Again!',
                size: ChunkySize.big,
                expand: true,
                onPressed: () => Navigator.of(context)
                    .pushReplacement(MaterialPageRoute<void>(builder: (_) => const PassScreen())),
              ),
            ChunkyButton(
              key: const ValueKey('play-done'),
              label: 'Done',
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One step of the trip: who, what came out, and how.
class _Step extends StatelessWidget {
  const _Step(this.who, this.how, this.what);
  final Player who;
  final String how;
  final Widget what;

  @override
  Widget build(BuildContext context) => Row(children: [
        SizedBox(
          width: 76,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PlayerAvatar(player: who, size: 48),
              Text(who.name, maxLines: 1, style: WText.bodyBold.copyWith(fontSize: 16)),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Center(child: what))),
        const SizedBox(width: 8),
        SizedBox(width: 78, child: Text(how, style: WText.body.copyWith(fontSize: 16, height: 1.15, color: WColors.ink))),
      ]);
}

class _Word extends StatelessWidget {
  const _Word(this.word, {required this.color});
  final String word;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(word, style: WText.heading.copyWith(fontSize: 26, color: WColors.ink))),
      );
}
