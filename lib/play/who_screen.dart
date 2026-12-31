import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../online/family_online_controller.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../talk/safety.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import 'play_screens.dart' show playNotSent;
import 'play_widgets.dart';
import 'round_game.dart';
import 'round_widgets.dart';
import 'rounds.dart';

// Who said it? (spec-48): one silly question, everybody answers, and then
// everybody guesses who said what. One page for all of it.

enum _Now { answer, guess, wait, end }

class WhoScreen extends ConsumerStatefulWidget {
  const WhoScreen({super.key, this.id});

  /// This round; else the one that waits for you, the one going on, or a new
  /// one.
  final String? id;

  @override
  ConsumerState<WhoScreen> createState() => _WhoScreenState();
}

class _WhoScreenState extends ConsumerState<WhoScreen> {
  final _text = TextEditingController();
  final Set<int> _passed = {};

  /// Null before the first answer of a new one.
  WhoRound? _round;
  late _Now _now;
  late int _ask;

  /// The ready-made answer picked, and whom you took each of the others for.
  int? _idea;
  final Map<String, String> _guesses = {};
  String? _wrong;
  bool _busy = false, _shownAll = false;
  int _coins = 0;

  RoundTable get _table => ref.read(roundTableProvider);
  String get _me => _table.me.id;

  /// On one phone everybody may type; online, a grown-up decides.
  bool get _mayType => !_table.play.online || ref.read(familyOnlineProvider).mayType;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {
          if (_text.text.isNotEmpty) _idea = null;
          _wrong = null;
        }));
    final table = _table, id = widget.id;
    final r = (id == null ? null : table.byId(id)) ?? table.waitingIn(RoundKind.who) ?? table.open(RoundKind.who);
    _round = r is WhoRound && !r.stuck(DateTime.now()) ? r : null;
    _ask = _round?.ask ?? nextQuestion(table.rounds, math.Random());
    _now = _step(_round);
    if (_now == _Now.end) unawaited(_collect());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  _Now _step(WhoRound? r) {
    if (r == null) return _Now.answer;
    if (r.over(DateTime.now())) return _Now.end;
    if (r.canAnswer(_me)) return _Now.answer;
    if (r.canGuess(_me)) return _Now.guess;
    // Online you see how it stands at once; on one phone that would give it
    // away to whoever is next.
    return r.playedBy(_me) && _table.play.online ? _Now.end : _Now.wait;
  }

  Future<void> _collect() async {
    if (!_round!.over(DateTime.now())) return;
    final coins = await ref.read(roundActionsProvider).collect(_round!);
    if (mounted) setState(() => _coins = coins);
  }

  Future<void> _go(Future<FamilyRound?> Function(RoundActions actions) step) async {
    setState(() => _busy = true);
    final after = await step(ref.read(roundActionsProvider));
    if (!mounted) return;
    setState(() => _busy = false);
    if (after is! WhoRound) return playNotSent(context);
    FocusScope.of(context).unfocus();
    playSfx(context, Sfx.whoosh);
    setState(() {
      _round = after;
      _now = _step(after);
    });
    if (_now == _Now.end) unawaited(_collect());
  }

  Future<void> _sendAnswer() async {
    final idea = _idea, text = _text.text.trim();
    if (_busy || idea == null && text.isEmpty) return;
    if (idea == null) {
      final filter = await ref.read(talkFilterProvider.future);
      if (!mounted) return;
      // (A typed "#3" would read as a picked one.)
      if (text.startsWith('#')) return setState(() => _wrong = 'Start with a word.');
      if (filter.rude(text)) return setState(() => _wrong = "Let's keep it kind. Try other words.");
      if (!await safetyFirst(context, ref) || !mounted) return;
    }
    final answer = idea == null ? text : ideaAnswer(idea), r = _round;
    await _go((a) => r == null ? a.startWho(_ask, answer) : a.answerWho(r.id, answer));
  }

  Future<void> _guess(String about, String who) async {
    if (_busy) return;
    playSfx(context, Sfx.tap);
    final r = _round!;
    setState(() => _guesses[about] = who);
    if (_guesses.length < r.toGuess(_me).length) return;
    await _go((a) => a.guessWho(r.id, {..._guesses}));
    // It couldn't go: the last one can be tapped again.
    if (mounted && _now == _Now.guess) setState(() => _guesses.remove(about));
  }

  /// What [who] said, unless it doesn't belong here.
  String _said(WhoRound r, String who) {
    final text = r.said(who), rude = ref.watch(talkFilterProvider).valueOrNull?.rude(text) ?? false;
    return rude ? '(hidden)' : text;
  }

  /// Who has something to do now: whom the phone goes to.
  Player? _next(WhoRound r) {
    final now = DateTime.now(), table = _table;
    final id = r.order
        .where((u) => u != table.me.id && table.here(u) && (r.canAnswer(u) || r.canGuess(u)) && !r.over(now))
        .firstOrNull;
    return id == null ? null : table.play.who(id);
  }

  @override
  Widget build(BuildContext context) => switch (_now) {
        _Now.answer => _answering(),
        _Now.guess => _guessing(),
        _Now.wait => _waiting(),
        _Now.end => _ending(),
      };

  Widget _title(String text, [String? small]) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(text, textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 27, color: WColors.ink)),
        if (small != null) Text(small, style: WText.bodyBold.copyWith(fontSize: 17, color: WColors.ink)),
      ]);

  Widget _answering() {
    if (_table.play.online) ref.watch(familyOnlineProvider.select((s) => s.mayType));
    final r = _round, question = kWhoQuestions[_ask % kWhoQuestions.length];
    final done = [for (final u in r?.answers.keys ?? const <String>[]) _table.play.who(u)];
    // Not one that somebody else picked already, as long as there are others.
    final taken = r?.answers.values.toSet() ?? const <String>{};
    final ideas = [for (var i = 0; i < question.ideas.length; i++) if (!taken.contains(ideaAnswer(i))) i];
    return PlayPage(
      top: _title('Who said it?'),
      middle: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Big(question.ask),
            const SizedBox(height: 20),
            if (_mayType) ...[
              SayBox(
                key: const ValueKey('who-box'),
                text: _text,
                hint: 'My silliest answer',
                most: kAnswerLetters,
                lines: 2,
                error: _wrong,
                onSend: _sendAnswer,
              ),
              const SizedBox(height: 14),
            ],
            Text(_mayType ? 'Or tap one of these' : 'Tap your answer',
                textAlign: TextAlign.center, style: WText.bodyBold.copyWith(fontSize: 18, color: WColors.ink)),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 11, children: [
              for (final i in ideas.isEmpty ? [for (var i = 0; i < question.ideas.length; i++) i] : ideas)
                WordChip(
                  key: ValueKey('who-idea-$i'),
                  text: question.ideas[i],
                  picked: _idea == i,
                  onTap: _busy
                      ? null
                      : () {
                          playSfx(context, Sfx.tap);
                          _text.clear();
                          FocusScope.of(context).unfocus();
                          setState(() => _idea = i);
                        },
                ),
            ]),
            if (done.isNotEmpty) ...[
              const SizedBox(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final p in done.take(4))
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: PlayerAvatar(player: p, size: 40)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                      done.length == 1 ? '${done.single.name} has answered.' : '${done.length} have answered.',
                      style: WText.body.copyWith(fontSize: 17, color: WColors.ink)),
                ),
              ]),
            ],
          ]),
        ),
      ),
      bottom: r == null && _idea == null && _text.text.isEmpty
          ? ChunkyButton(
              key: const ValueKey('who-other'),
              label: 'Another question',
              kind: ChunkyKind.secondary,
              size: ChunkySize.big,
              expand: true,
              onPressed: () => setState(() {
                _passed.add(_ask);
                _ask = nextQuestion(_table.rounds, math.Random(), not: _passed);
              }),
            )
          : ChunkyButton(
              key: const ValueKey('who-send'),
              label: 'Send my answer',
              size: ChunkySize.big,
              expand: true,
              onPressed: _busy || _idea == null && _text.text.trim().isEmpty ? null : _sendAnswer,
            ),
    );
  }

  Widget _guessing() {
    final r = _round!, all = r.toGuess(_me), i = math.min(_guesses.length, all.length - 1), about = all[i];
    final people = [for (final u in r.order) if (u != _me && r.answers.containsKey(u)) _table.play.who(u)];
    return PlayPage(
      top: _title('Who said it?', '${i + 1} of ${all.length}'),
      middle: Center(
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(r.question.ask, textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18, color: WColors.ink)),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: Duration(milliseconds: ref.read(settingsProvider).reduceMotion ? 0 : 260),
              transitionBuilder: (child, t) => ScaleTransition(scale: t, child: child),
              child: _Big(_said(r, about), key: ValueKey(about)),
            ),
          ]),
        ),
      ),
      bottom: LayoutBuilder(builder: (context, box) {
        // Up to four in a row, big enough to tap.
        final across = people.length <= 4 ? people.length : (people.length / 2).ceil();
        final wide = math.min(130.0, (box.maxWidth - 10 * (across - 1)) / across);
        return Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
          for (final p in people)
            SizedBox(
              width: wide,
              child: Semantics(
                button: true,
                label: p.name,
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('who-face-${p.id}'),
                  onTap: _busy ? null : () => _guess(about, p.id),
                  child: PlayCard(
                    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      PlayerAvatar(player: p, size: math.min(74, wide - 22)),
                      const SizedBox(height: 6),
                      FittedBox(child: Text(p.name, style: WText.heading.copyWith(fontSize: 18, color: WColors.ink))),
                    ]),
                  ),
                ),
              ),
            ),
        ]);
      }),
    );
  }

  Widget _waiting() {
    final table = ref.watch(roundTableProvider), r = (table.byId(_round!.id) as WhoRound?) ?? _round!;
    final next = _next(r), now = DateTime.now();
    final mine = r.canGuess(_me) || r.over(now);
    final left = r.order.where((u) => !r.answers.containsKey(u) && table.here(u)).length;
    return PlayPage(
      top: Says(
          table.me,
          mine
              ? 'Everyone is ready!'
              : r.closed
                  ? 'Good guessing! Now the others.'
                  : left == 1
                      ? 'Got it! One more answer to come.'
                      : 'Got it! $left more answers to come.'),
      middle: Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _Big(r.question.ask),
            const SizedBox(height: 26),
            RoundFaces(
              people: [for (final id in r.order) if (!r.closed || r.answers.containsKey(id)) table.play.who(id)],
              done: r.closed ? r.playedBy : r.answers.containsKey,
            ),
            const SizedBox(height: 22),
            Text(
                r.closed
                    ? 'When everyone has guessed, you see who said what.'
                    : 'When everyone has answered, you guess who said what.',
                textAlign: TextAlign.center,
                style: WText.body.copyWith(fontSize: 18, color: WColors.ink)),
          ]),
        ),
      ),
      bottom: PlayEnd(buttons: [
        if (mine || r.canClose(_me, now))
          ChunkyButton(
            key: const ValueKey('who-go'),
            label: r.over(now)
                ? 'See who said what'
                : mine
                    ? 'Guess who said what'
                    : "Don't wait, start guessing",
            size: ChunkySize.big,
            expand: true,
            onPressed: _busy
                ? null
                : mine
                    ? () {
                        setState(() {
                          _round = r;
                          _now = _step(r);
                        });
                        if (_now == _Now.end) unawaited(_collect());
                      }
                    : () => _go((a) => a.closeWho(r.id)),
          )
        else
          ...roundButtons(context, ref, next),
      ]),
    );
  }

  Widget _ending() {
    final table = ref.watch(roundTableProvider), still = ref.read(settingsProvider).reduceMotion;
    final r = _round = (table.byId(_round!.id) as WhoRound?) ?? _round!;
    final over = r.over(DateTime.now());
    // Who fooled the most comes last.
    double known(String u) => r.knew(u) / math.max(1, r.guessersOf(u));
    final people = r.answers.keys.toList()..sort((a, b) => known(b).compareTo(known(a)));
    final fooled = r.fooledMost;
    return PlayPage(
      top: _title('Here is who said it!'),
      middle: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: OneByOne(
          count: people.length,
          still: still,
          gap: 1100,
          shown: () => playSfx(context, Sfx.clack),
          onEnd: () {
            if (_shownAll) return;
            if (!still) playSfx(context, Sfx.reward);
            setState(() => _shownAll = true);
          },
          build: (context, pop) => SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(r.question.ask,
                    textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18, color: WColors.ink)),
              ),
              for (final (i, u) in people.indexed)
                pop(
                  i,
                  Padding(
                    padding: const EdgeInsets.only(top: 11),
                    child: _Answer(
                      who: table.play.who(u),
                      text: _said(r, u),
                      line: _line(r, u),
                      color: u == fooled ? WColors.sunTint : WColors.card,
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
      bottom: AnimatedOpacity(
        opacity: _shownAll ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: IgnorePointer(
          ignoring: !_shownAll,
          child: PlayEnd(
            line: fooled == null || !over
                ? 'You got ${r.right(_me)} of ${r.answers.length - 1} right!'
                : fooled == _me
                    ? 'You fooled the most people!'
                    : '${table.play.who(fooled).name} fooled the most people!',
            coins: _coins,
            buttons: [
              if (over && table.open(RoundKind.who) == null && table.enough)
                ChunkyButton(
                  key: const ValueKey('round-again'),
                  label: 'Next question',
                  size: ChunkySize.big,
                  expand: true,
                  onPressed: () => Navigator.of(context)
                      .pushReplacement(MaterialPageRoute<void>(builder: (_) => const WhoScreen())),
                ),
              ChunkyButton(
                key: const ValueKey('play-done'),
                label: 'Done',
                kind: over ? ChunkyKind.secondary : ChunkyKind.primary,
                expand: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// How it went with the answer of [u].
  String _line(WhoRound r, String u) {
    final of = r.guessersOf(u), knew = r.knew(u), name = _table.play.who(u).name, mine = u == _me;
    if (of == 0) return 'Nobody has guessed yet.';
    if (of == 1) {
      if (!mine && r.guesses.containsKey(_me)) return knew == 1 ? 'You knew!' : 'You thought it was ${_table.play.who(r.guesses[_me]![u] ?? '').name}.';
      return knew == 1 ? '1 person knew.' : mine ? 'You fooled them!' : 'Nobody knew!';
    }
    if (knew == of) return 'Everyone knew!';
    if (r.takenFor(u) case final other?) return '${of - knew} of $of thought it was ${other == _me ? 'you' : _table.play.who(other).name}.';
    return knew == 0 ? 'Nobody guessed ${mine ? 'you' : name}!' : '$knew of $of knew.';
  }
}

/// The question, or an answer, big.
class _Big extends StatelessWidget {
  const _Big(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => PlayCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        child: SizedBox(
          width: double.infinity,
          child: Text(text,
              textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 25, height: 1.25, color: WColors.ink)),
        ),
      );
}

class _Answer extends StatelessWidget {
  const _Answer({required this.who, required this.text, required this.line, required this.color});
  final Player who;
  final String text, line;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(WSize.radiusCard),
          border: Border.all(color: WColors.ink, width: WSize.outline),
        ),
        child: Row(children: [
          SizedBox(
            width: 64,
            child: Column(children: [
              PlayerAvatar(player: who, size: 50),
              FittedBox(child: Text(who.name, style: WText.bodyBold.copyWith(fontSize: 15, color: WColors.ink))),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: WText.bodyBold.copyWith(fontSize: 19, height: 1.2, color: WColors.ink)),
              const SizedBox(height: 2),
              Text(line, style: WText.body.copyWith(fontSize: 16.5, color: WColors.ink)),
            ]),
          ),
        ]),
      );
}
