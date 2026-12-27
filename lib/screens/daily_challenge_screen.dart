import '../util/format.dart';
import 'dart:math';

import 'package:namer_app/components/timer.dart';
import '../components/valid_word_check.dart' show WordCheckResult, initSpellCheck;
import '../daily/daily_challenge_controller.dart';
import '../daily/daily_challenge_data.dart';
import '../daily/daily_guide.dart';
import '../daily/daily_puzzle.dart';
import '../daily/daily_seed.dart';
import '../daily/daily_steps.dart';
import '../daily/daily_tier.dart';
import '../daily/share_card.dart';
import '../online/family_online_controller.dart';
import '../dictionary/definition_service.dart';
import '../dictionary/word_speaker.dart';
import '../game/grid_config.dart';
import '../game/grid_providers.dart';
import '../game/held_tile.dart';
import '../game/letter_tile.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../sound/sound_service.dart';
import '../game/word_landing.dart';
import '../game/word_runs.dart' show WordRun;
import '../game/spell_along.dart';
import '../game/word_landing_banner.dart';
import '../portfolio/portfolio_controller.dart';
import '../shop/shop_controller.dart';
import '../tips/first_tips.dart';
import '../tour/home_tour.dart';
import '../portfolio/property_tier.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/game_layout.dart';
import '../ui/home_nav.dart' show MrWNote;
import '../ui/tokens.dart';
import '../ui/wordler_dialog.dart';
import '../ui/wordler_scaffold.dart';
import '../village/village_cards.dart';
import 'daily_steps_view.dart';
import 'daily_test_screen.dart';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The Daily puzzle: everyone gets the same theme, secret word and
// letters on a given UTC calendar date (see daily_puzzle.dart). There is no
// Swap and no draw pool -- those letters are the whole round -- and a
// Clue button helps find the secret word. The start page picks the step
// (daily_steps.dart). One attempt per day: completing or giving up locks
// today out; simply leaving does not.
class DailyChallengeScreen extends ConsumerStatefulWidget {
  const DailyChallengeScreen(
      {super.key, @visibleForTesting this.today, @visibleForTesting this.level, @visibleForTesting this.step})
      : practice = null;

  /// The test page: plays [puzzle] straight away, saves and pays nothing, and
  /// pops with a [DailyTryResult].
  const DailyChallengeScreen.practice({super.key, required DailyPuzzle puzzle, required DateTime day})
      : practice = puzzle,
        today = day,
        level = null,
        step = null;

  // Overridable only for tests, so a test can pick the day's puzzle.
  final DateTime? today;
  // Null = the player's saved word level.
  final WordLevel? level;
  // Tests: skips the start page and plays this step.
  final DailyStep? step;
  final DailyPuzzle? practice;

  @override
  ConsumerState<DailyChallengeScreen> createState() => _DailyChallengeScreenState();
}

class _DailyChallengeScreenState extends ConsumerState<DailyChallengeScreen> {
  late final DateTime _today;
  late final WordLevel _level;
  // Null until Play is tapped on the start page.
  DailyPuzzle? _puzzle;
  late final bool _alreadyPlayed;

  @override
  void initState() {
    super.initState();
    _today = widget.today ?? DateTime.now();
    _level = widget.level ?? ref.read(settingsProvider).wordLevel;
    final step = widget.step;
    _puzzle = widget.practice ?? (step == null ? null : dailyPuzzleFor(_today, _level, step));
    // ConsumerState's `ref` (unlike ProviderScope.containerOf(context)) is
    // safe to read in initState.
    _alreadyPlayed = widget.practice == null &&
        ref.read(dailyChallengeProvider.notifier).hasPlayedToday(_today);
    if (!_alreadyPlayed) initSpellCheck();
  }

  @override
  Widget build(BuildContext context) {
    if (_alreadyPlayed) return const _AlreadyPlayedView();
    final puzzle = _puzzle;
    if (puzzle == null) {
      return DailyStartView(
        level: _level,
        themeName: dailyPuzzleFor(_today, _level).theme.name,
        onPlay: (step) => setState(() => _puzzle = dailyPuzzleFor(_today, _level, step)),
        extra: kDailyTest ? const DailyTestButton() : null,
      );
    }
    final secret = puzzle.secretWord;
    final info = puzzle.rules;
    return ProviderScope(
      overrides: [
        gridConfigProvider.overrideWithValue(
          GridConfig(
            boardWidth: info.boardSize,
            boardHeight: info.boardSize,
            rackSize: info.letters,
            initialRack: puzzle.letters,
          ),
        ),
        guideSpotProvider.overrideWith((ref) => null),
        landingNoteProvider.overrideWithValue((word) => word.toUpperCase() == secret ? 'Secret word!' : null),
      ],
      child: MusicScope(
        track: MusicTrack.daily,
        child: _DailyChallengeBody(puzzle: puzzle, today: _today, practice: widget.practice != null),
      ),
    );
  }
}

/// Where a Daily round stands. The round checks itself after every move.
enum DailyCheck {
  /// Letters are still to be placed; nothing to say yet.
  playing,

  /// Every letter is placed, in real words that all join up: the round is won.
  win,

  /// Real joined-up words with only the few letters left that this level
  /// allows: the player may finish now or keep going.
  canFinish,

  /// Enough letters are placed, but something isn't a word or doesn't join.
  notYet,
}

DailyCheck dailyCheckOutcome({required bool boardOk, required int lettersLeft, required int leftoverAllowed}) {
  if (lettersLeft > leftoverAllowed) return DailyCheck.playing;
  if (!boardOk) return DailyCheck.notYet;
  return lettersLeft == 0 ? DailyCheck.win : DailyCheck.canFinish;
}

/// The one line that says why a full board hasn't won yet.
String dailyProblem(WordCheckResult result) {
  if (result.areValid) return 'Every letter has to join up in one group.';
  final words = {for (final w in result.words) w.toUpperCase()}.toList();
  if (words.length == 1) return "${words.first} isn't a word yet.";
  return "${words[0]} and ${words.length == 2 ? words[1] : '${words.length - 1} more'} aren't words yet.";
}

class _AlreadyPlayedView extends ConsumerWidget {
  const _AlreadyPlayedView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(dailyChallengeProvider);
    final result = data.lastResult;
    final secret = result?.secretWord;
    return WordlerScaffold(
      title: 'Daily puzzle',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        child: ChunkyCard(
          hero: true,
          color: WColors.skyTint,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Icon(Icons.check_circle, color: WColors.grass, size: 64),
              const SizedBox(height: 12),
              const Text("You've already played today!", style: WText.heading, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Text('Current streak: ${data.streak} day${data.streak == 1 ? '' : 's'}', style: WText.bodyBold),
              // A result saved by an older build has no theme or secret word.
              if (result?.themeName != null) ...[
                const SizedBox(height: 8),
                Text('Theme: ${result!.themeName}', style: WText.body, textAlign: TextAlign.center),
              ],
              if (secret != null) ...[
                const SizedBox(height: 4),
                Text('Secret word: $secret', style: WText.bodyBold, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                ChunkyButton(
                  label: 'What it means',
                  kind: ChunkyKind.secondary,
                  size: ChunkySize.small,
                  onPressed: () => showVillageSheet<void>(
                    context,
                    MeaningCard(
                      word: secret,
                      loadDefinition: ref.read(definitionServiceProvider).getDefinition,
                    ),
                  ),
                ),
              ],
              if (result != null) ...[
                const SizedBox(height: 8),
                Text(
                  result.completed
                      ? 'Completed in ${formatSeconds(result.timeSeconds)}${result.bonusWordFound ? ' (secret word found!)' : ''}'
                      : 'Not finished this time',
                  style: WText.body,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ChunkyButton(
                  label: 'Share Result',
                  icon: Icons.share,
                  kind: ChunkyKind.secondary,
                  onPressed: () => _shareResult(context, result, data.streak),
                ),
              ],
              const SizedBox(height: 16),
              const Text('Come back tomorrow for a new puzzle!', style: WText.body, textAlign: TextAlign.center),
              if (kDailyTest) ...[const SizedBox(height: 16), const DailyTestButton()],
            ],
          ),
        ),
      ),
    );
  }

  void _shareResult(BuildContext context, DailyResult result, int streak) {
    final text = buildDailyShareText(
      dateKey: result.dateKey,
      completed: result.completed,
      timeSeconds: result.timeSeconds,
      streak: streak,
      bonusWordFound: result.bonusWordFound,
      themeName: result.themeName,
      cluesUsed: result.cluesUsed,
    );
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Result copied to clipboard!')),
    );
  }
}

class _DailyChallengeBody extends ConsumerStatefulWidget {
  const _DailyChallengeBody({required this.puzzle, required this.today, required this.practice});

  final DailyPuzzle puzzle;
  final DateTime today;
  // The test page: nothing is saved or paid.
  final bool practice;

  @override
  ConsumerState<_DailyChallengeBody> createState() => _DailyChallengeBodyState();
}

class _DailyChallengeBodyState extends ConsumerState<_DailyChallengeBody> {
  late StopwatchManager _stopwatchManager;
  CountdownManager? _countdown;
  bool _roundEnded = false;
  // Set the first time the secret word is spelled on the board. It stays
  // set if the word is broken up again (the player knows it now); the bonus
  // itself needs the word on the board when the round is won.
  bool _secretFound = false;
  // The meaning clue had nothing to show (offline), so it gave a letter
  // instead (see _fallbackIndex).
  bool _fallbackShown = false;
  // Set while the last word glows for a moment before the result shows, so
  // the clock can't take back a win.
  bool _winning = false;
  // The first Daily is walked through (daily_guide.dart).
  late final bool _firstTime = !widget.practice &&
      ref.read(firstTipsOnProvider) &&
      ref.read(settingsProvider).showTips &&
      !ref.read(firstTipsProvider.notifier).seen(FirstTip.daily);
  late _Guide _guide = _firstTime ? _Guide.tour : _Guide.off;
  late final String? _starter = _info.finishOnSecretWord ? null : starterWordFor(widget.puzzle);
  String? _firstWord;
  final _stripKey = GlobalKey(), _clueKey = GlobalKey(), _rackKey = GlobalKey();
  final _still = ValueNotifier(0);
  DailyCheck _status = DailyCheck.playing;
  String _problem = '';

  String get _secret => widget.puzzle.secretWord;
  DailyRules get _info => widget.puzzle.rules;
  WordLevel get _level => widget.puzzle.level;
  DailyStep get _step => widget.puzzle.step;

  void _endPractice(bool won) =>
      Navigator.of(context).pop<DailyTryResult>((won: won, seconds: _elapsedSeconds));

  // Sprout: one clue per letter of the hidden word.
  int get _maxClues => _info.unlimitedClues ? _secret.length : _info.clues.length;

  // The letter a meaning clue falls back to: the last one, or the third
  // where the level already has a last-letter clue.
  int get _fallbackIndex => _info.clues.contains(ClueKind.lastLetter) ? 2 : _secret.length - 1;

  @override
  void initState() {
    super.initState();
    _stopwatchManager = StopwatchManager(context);
    // Only some steps race a clock.
    final limit = _info.limit;
    if (limit != null) _countdown = CountdownManager(context, duration: limit, onExpired: _timeUp);
    // Being shown round takes no time off it.
    if (_guide == _Guide.off) _startClocks();
  }

  bool _ticking = false;

  void _startClocks() {
    if (_ticking || _roundEnded) return;
    _ticking = true;
    _stopwatchManager.start();
    _countdown?.start();
  }

  Rect? _spot(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  // Shown round, or skipped: on to the first word, or straight to playing.
  void _tourDone({required bool finished}) {
    setState(() => _guide = finished ? _Guide.words : _Guide.off);
    if (!finished) _guideDone();
  }

  void _guideDone() {
    ref.read(firstTipsProvider.notifier).markSeen(FirstTip.daily);
    _startClocks();
  }

  // A real word landed: the first starts the clock, and the next one that
  // isn't only the first grown longer ends the guided words.
  void _wordLanded(List<String> words) {
    if (_guide != _Guide.words || words.isEmpty) return;
    final first = _firstWord, starter = _starter;
    if (first == null) {
      // HE on the way to HEN isn't it yet.
      if (starter != null &&
          (spellAlong(ref.read(gridGameControllerProvider), starter, starterCell(_info.boardSize, starter), null)
                      ?.missing ??
                  0) >
              0) return;
      _guideDone();
      setState(() {
        _firstWord = words.first;
        // The hidden word is the whole puzzle: nothing to cross.
        if (_info.finishOnSecretWord) _guide = _Guide.off;
      });
    } else if (words.any((w) => !w.contains(first))) {
      setState(() => _guide = _Guide.moving);
    } else {
      setState(() => _firstWord = words.first);
    }
  }

  @override
  void dispose() {
    _stopwatchManager.stop();
    _countdown?.stop();
    _still.dispose();
    super.dispose();
  }

  int get _elapsedSeconds {
    final parts = _stopwatchManager.elapsedTime.split(':');
    final minutes = int.tryParse(parts[0]) ?? 0;
    final seconds = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return minutes * 60 + seconds;
  }

  // The countdown reached zero: the round ends like a give-up, after a
  // friendly note.
  Future<void> _timeUp() async {
    if (_roundEnded || _winning || !mounted) return;
    _roundEnded = true;
    _stopwatchManager.stop();
    if (widget.practice) return _endPractice(false);
    ref.read(dailyChallengeProvider.notifier).recordAttempt(
          now: widget.today,
          completed: false,
          timeSeconds: _elapsedSeconds,
          bonusWordFound: false,
          tierAwarded: PropertyTier.empty,
          themeName: widget.puzzle.theme.name,
          secretWord: _secret,
          cluesUsed: _cluesUsed,
          level: _level,
          step: _step,
          levelName: _level.info.name,
        );
    await showWordlerDialog<void>(
      context,
      title: "Time's up!",
      bodyText: "Today's puzzle is over. The secret word was $_secret. A new puzzle comes at midnight.",
      actions: [WordlerDialogAction('OK', () {})],
    );
    if (!mounted) return;
    _leaveAfter();
  }

  // Home, unless there is a step to choose for tomorrow: [opened] by this
  // win, or an easier one after a lost round.
  void _leaveAfter({bool won = false, DailyStep? opened}) {
    if (won ? opened == null : _step.lower == null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => StepAskView(level: _level, played: _step, opened: opened)));
  }

  int _practiceClues = 0;

  int get _cluesUsed =>
      widget.practice ? _practiceClues : ref.read(dailyChallengeProvider.notifier).cluesUsedToday(widget.today);

  void _spendClue() {
    if (widget.practice) {
      _practiceClues++;
    } else {
      ref.read(dailyChallengeProvider.notifier).useClue(widget.today, max: _maxClues);
    }
  }

  Future<void> _giveUp() async {
    if (widget.practice) {
      _roundEnded = true;
      return _endPractice(false);
    }
    var confirmed = false;
    await showWordlerDialog<void>(
      context,
      title: 'Give up?',
      bodyText: "You won't be able to try again today.",
      actions: [
        WordlerDialogAction('Keep Playing', () {}),
        WordlerDialogAction('Give Up', () => confirmed = true, kind: ChunkyKind.danger),
      ],
    );
    if (!confirmed) return;
    if (_roundEnded) return;
    _roundEnded = true;
    _stopwatchManager.stop();
    _countdown?.stop();
    ref.read(dailyChallengeProvider.notifier).recordAttempt(
          now: widget.today,
          completed: false,
          timeSeconds: _elapsedSeconds,
          bonusWordFound: false,
          tierAwarded: PropertyTier.empty,
          themeName: widget.puzzle.theme.name,
          secretWord: _secret,
          cluesUsed: _cluesUsed,
          level: _level,
          step: _step,
          levelName: _level.info.name,
        );
    if (!mounted) return;
    _leaveAfter();
  }

  // The meaning for the meaning clue, with the word itself hidden, or null
  // when there's nothing to show (offline, or no entry).
  Future<String?> _loadClueMeaning() async {
    final meaning = widget.puzzle.meaning ?? await ref.read(definitionServiceProvider).getDefinition(_secret);
    if (meaning == null || meaning.isEmpty) {
      if (mounted) setState(() => _fallbackShown = true);
      return null;
    }
    return hideWordInMeaning(meaning, _secret);
  }

  Future<void> _onClue() async {
    if (_roundEnded || _secretFound) return;
    final used = _cluesUsed;
    if (used >= _maxClues) return;

    if (_info.unlimitedClues) {
      // Sprout: each clue just shows the next letter in the strip.
      _spendClue();
      HapticFeedback.selectionClick();
      setState(() {});
      return;
    }

    final kind = _info.clues[used];
    if (kind == ClueKind.wholeWord) {
      var show = false;
      await showWordlerDialog<void>(
        context,
        title: 'Show the whole word?',
        bodyText: 'This is your last clue. You still get a bonus for spelling it.',
        actions: [
          WordlerDialogAction('Not yet', () {}, kind: ChunkyKind.secondary),
          WordlerDialogAction('Show it', () => show = true),
        ],
      );
      if (!show || !mounted) return;
    }

    _spendClue();
    setState(() {});
    final gotIt = [WordlerDialogAction('Got it', () {})];
    final fallback = _fallbackIndex == _secret.length - 1
        ? 'It ends with ${_secret[_fallbackIndex]}.'
        : 'The third letter is ${_secret[_fallbackIndex]}.';
    switch (kind) {
      case ClueKind.firstLetter:
        await showWordlerDialog<void>(
          context,
          title: 'First letter',
          bodyText: 'It starts with ${_secret[0]}.',
          actions: gotIt,
        );
      case ClueKind.lastLetter:
        await showWordlerDialog<void>(
          context,
          title: 'Last letter',
          bodyText: 'It ends with ${_secret[_secret.length - 1]}.',
          actions: gotIt,
        );
      case ClueKind.secondLetter:
        await showWordlerDialog<void>(
          context,
          title: 'Second letter',
          bodyText: 'The second letter is ${_secret[1]}.',
          actions: gotIt,
        );
      case ClueKind.meaning:
        final meaning = _loadClueMeaning();
        await showWordlerDialog<void>(
          context,
          title: 'What it means',
          body: FutureBuilder<String?>(
            future: meaning,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Text('Looking it up...', style: WText.body.copyWith(color: WColors.muted));
              }
              return Text(snapshot.data ?? fallback, style: WText.body);
            },
          ),
          actions: gotIt,
        );
      case ClueKind.wholeWord:
        await showWordlerDialog<void>(
          context,
          title: 'The secret word',
          bodyText: "It's $_secret. Spell it on the board to earn the bonus.",
          actions: gotIt,
        );
    }
  }

  int get _lettersLeft => ref.read(gridGameControllerProvider).rackCells.where((c) => c != null).length;

  // Runs after every move. Wins by itself once every letter is placed in
  // real words that join up.
  Future<void> _checkBoard() async {
    if (_roundEnded || _info.finishOnSecretWord) return;
    final board = ref.read(gridGameControllerProvider).boardCells;
    var status = DailyCheck.playing;
    WordCheckResult? result;
    if (_lettersLeft <= _info.leftoverAllowed) {
      result = await ref
          .read(gridGameControllerProvider.notifier)
          .checkWords(isValid: ref.read(wordCheckProvider));
      if (!mounted || _roundEnded || !_boardStill(board)) return;
      status = dailyCheckOutcome(
        boardOk: result.areValid && result.areConnected,
        lettersLeft: _lettersLeft,
        leftoverAllowed: _info.leftoverAllowed,
      );
    }
    setState(() {
      _status = status;
      _problem = status == DailyCheck.notYet ? dailyProblem(result!) : '';
    });
    if (status != DailyCheck.win) return;

    // A short pause lets the last word glow on the board first.
    _winning = true;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    _winning = false;
    if (!mounted || _roundEnded) return;
    if (_boardStill(board)) {
      _finishWith(result!);
    } else if (_countdown?.remainingSeconds == 0) {
      _timeUp();
    }
  }

  bool _boardStill(List<String?> board) => listEquals(board, ref.read(gridGameControllerProvider).boardCells);

  // "Finish" with a letter or two left over, where the level allows it.
  Future<void> _finishNow() async {
    final result =
        await ref.read(gridGameControllerProvider.notifier).checkWords(isValid: ref.read(wordCheckProvider));
    if (!mounted || !result.areValid || !result.areConnected) return;
    _finishWith(result);
  }

  void _finishWith(WordCheckResult result) =>
      _finish(secretFound: result.words.map((w) => w.toUpperCase()).contains(_secret));

  // The round is won: save it, pay out, and show the result.
  void _finish({required bool secretFound}) {
    if (_roundEnded) return;
    _roundEnded = true;
    _stopwatchManager.stop();
    _countdown?.stop();
    if (widget.practice) return _endPractice(true);
    final timeSeconds = _elapsedSeconds;
    final cluesUsed = _cluesUsed;
    final tier = tierForDailyResult(
      completed: true,
      time: Duration(seconds: timeSeconds),
      bonusWordFound: secretFound,
    );
    final wordCoins = secretFound ? secretWordCoins(cluesUsed, unlimitedClues: _info.unlimitedClues) : 0;
    final coins = wordCoins + _step.coins;
    // The result card shows the secret word's coins; it gets the reward
    // jingle (spec-12), or the plain chime for a finish without it.
    ref.read(soundProvider).play(secretFound ? Sfx.reward : Sfx.word);

    // A streak freeze quietly covers one missed day.
    final daily = ref.read(dailyChallengeProvider);
    final bridged = daily.streak > 0 &&
        isOneMissedDay(daily.lastPlayedDateKey, widget.today) &&
        ref.read(shopProvider.notifier).useStreakFreeze();
    final opened = ref.read(dailyChallengeProvider.notifier).recordAttempt(
          bridgedMissedDay: bridged,
          now: widget.today,
          completed: true,
          timeSeconds: timeSeconds,
          bonusWordFound: secretFound,
          tierAwarded: tier,
          themeName: widget.puzzle.theme.name,
          secretWord: _secret,
          cluesUsed: cluesUsed,
          level: _level,
          step: _step,
          levelName: _level.info.name,
        );

    // The family word is its own game now (spec-38): a finished Daily no
    // longer uncovers its letters.

    // With a family online, everyone sees this player has played today
    // (spec-08). Does nothing when this player isn't in one.
    ref.read(familyOnlineProvider.notifier).markPlayed(widget.today);

    final portfolioController = ref.read(portfolioProvider.notifier);
    final portfolioData = ref.read(portfolioProvider);
    awardDailyTileToPortfolio(portfolioController, portfolioData, tier);
    final xp = secretFound ? 150 : 100;
    portfolioController.addXp(xp);
    if (coins > 0) portfolioController.addCurrency(coins);

    if (!mounted) return;
    if (_info.finishOnSecretWord) {
      _showSproutResult(coins, opened);
      return;
    }
    final definitions = ref.read(definitionServiceProvider);
    showWordlerDialog<void>(
      context,
      title: 'Daily puzzle complete!',
      barrierDismissible: false,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Time: ${_stopwatchManager.elapsedTime}'),
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.star_rounded, color: WColors.ink),
            const SizedBox(width: 8),
            Text('+$xp XP', style: WText.bodyBold),
          ]),
          const SizedBox(height: 8),
          Text('Theme: ${widget.puzzle.theme.name}'),
          const SizedBox(height: 8),
          if (secretFound)
            Text('Secret word found: $_secret! +$wordCoins coins', style: WText.bodyBold.copyWith(color: WColors.grass))
          else ...[
            Text('The secret word was $_secret.', style: WText.bodyBold),
            FutureBuilder<String?>(
              future: definitions.getDefinition(_secret),
              builder: (context, snapshot) {
                final meaning = snapshot.data;
                if (meaning == null || meaning.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(meaning, style: WText.body.copyWith(color: WColors.muted)),
                );
              },
            ),
          ],
          if (_step.coins > 0) ...[
            const SizedBox(height: 8),
            Text('${_step.label}: +${_step.coins} extra coins', style: WText.bodyBold.copyWith(color: WColors.grass)),
          ],
        ],
      ),
      actions: [
        WordlerDialogAction('Done', () => _leaveAfter(won: true, opened: opened)),
        WordlerDialogAction('Share', () {
          final text = buildDailyShareText(
            dateKey: dailyDateKey(widget.today),
            completed: true,
            timeSeconds: timeSeconds,
            streak: ref.read(dailyChallengeProvider).streak,
            bonusWordFound: secretFound,
            themeName: widget.puzzle.theme.name,
            cluesUsed: cluesUsed,
          );
          Clipboard.setData(ClipboardData(text: text));
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Result copied to clipboard!')),
          );
          _leaveAfter(won: true, opened: opened);
        }, kind: ChunkyKind.secondary),
      ],
    );
  }

  // The Sprout result: the word in big tiles, what it means, and a button
  // to hear it. The learning moment, so there is nothing else on it.
  void _showSproutResult(int coins, DailyStep? opened) {
    final speaker = ref.read(wordSpeakerProvider);
    final meaning = widget.puzzle.meaning;
    showWordlerDialog<void>(
      context,
      title: 'You found it!',
      barrierDismissible: false,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: _secret,
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final l in _secret.split(''))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: SizedBox(width: 52, height: 52, child: LetterTile(letter: l, faceColor: WColors.sun)),
                    ),
                ],
              ),
            ),
          ),
          if (meaning != null) ...[
            const SizedBox(height: WSize.gap3),
            const Text('WHAT IT MEANS', style: WText.label, textAlign: TextAlign.center),
            Text(meaning, style: WText.body.copyWith(fontSize: 18), textAlign: TextAlign.center),
          ],
          const SizedBox(height: WSize.gap3),
          ChunkyButton(
            label: 'Hear the word',
            icon: Icons.volume_up,
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: () => speaker.speak(_secret),
          ),
          const SizedBox(height: WSize.gap3),
          Text('+$coins coins', style: WText.bodyBold.copyWith(color: WColors.grass), textAlign: TextAlign.center),
        ],
      ),
      actions: [
        WordlerDialogAction('Done', () => _leaveAfter(won: true, opened: opened)),
      ],
    );
  }

  // Leaving doesn't record an attempt, so the player can come back later
  // today and start again with the same letters (and the same clues used).
  void _confirmLeave() {
    if (_roundEnded || widget.practice) {
      Navigator.of(context).pop();
      return;
    }
    confirmLeaveRound(
      context,
      title: "Leave today's puzzle?",
      body: 'You can come back later today and start again with the same letters.',
      onLeave: () {
        _stopwatchManager.stop();
        _countdown?.stop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cluesUsed = widget.practice
        ? _practiceClues
        : ref.watch(dailyChallengeProvider).cluesUsedOn(dailyDateKey(widget.today));

    final info = _info;
    final size = info.boardSize;
    ref.listen<List<String?>>(gridGameControllerProvider.select((s) => s.boardCells), (prev, next) {
      if (_guide == _Guide.moving) setState(() => _guide = _Guide.off);
      _checkBoard();
      if (_secretFound || !boardContainsWord(next, size, size, _secret)) return;
      setState(() => _secretFound = true);
      if (info.finishOnSecretWord) {
        // Sprout: that's the whole puzzle. A short pause lets the word
        // glow on the board first.
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (mounted) _finish(secretFound: true);
        });
      }
    });

    ref.listen(tileLandingProvider, (_, landed) => _wordLanded([for (final w in landed?.words ?? const <WordRun>[]) w.word.toUpperCase()]));

    final guide = _guide != _Guide.words
        ? null
        : dailyGuideStep(ref.watch(gridGameControllerProvider), widget.puzzle, ref.watch(heldTileProvider),
            starter: _starter, first: _firstWord);
    if (_firstTime) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(guideSpotProvider.notifier).state = guide?.spot;
      });
    }

    final used = min(cluesUsed, _maxClues);
    final all = [for (int i = 0; i < _secret.length; i++) i];
    final revealed = <int>{
      if (_secretFound) ...all,
      if (info.unlimitedClues)
        for (int i = 0; i < used; i++) i,
      for (int i = 0; i < used && !info.unlimitedClues; i++)
        ...switch (info.clues[i]) {
          ClueKind.firstLetter => [0],
          ClueKind.lastLetter => [_secret.length - 1],
          ClueKind.secondLetter => [1],
          ClueKind.meaning => [if (_fallbackShown) _fallbackIndex],
          ClueKind.wholeWord => all,
        },
    };
    final cluesLeft = _maxClues - used;
    final clueStatus = _secretFound
        ? 'Found'
        : cluesLeft == 0
            ? 'No more'
            : (info.unlimitedClues ? 'Next letter' : '$cluesLeft left');

    // Two rows for a few letters, three for many.
    final columns = info.letters <= 14 ? (info.letters / 2).ceil() : max(6, (info.letters / 3).ceil());

    // The back gesture asks first, the same as the Leave button.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmLeave();
      },
      child: Stack(children: [
      GameLayout(
        rackKey: _rackKey,
        onLeave: _confirmLeave,
        // No clock on screen at Sprout and Explorer; the time is still saved.
        pill: _countdown != null
            ? GamePill(
                label: 'Time left',
                value: _countdown!.remainingTime,
                color: WModeColors.daily,
                alert: _countdown!.remainingSeconds <= 30,
              )
            : GamePill(label: '', value: _step.label, color: _level.info.color),
        // Sprout has clues without limit, so nothing to give up on.
        giveUp: info.finishOnSecretWord ? null : _giveUp,
        rackColumns: columns,
        shortRackColumns: info.letters > 14 ? 8 : null,
        // A few letters: a narrower rack, or the tiles would be huge.
        rackWidthFactor: min(1.0, columns * 0.185),
        header: SecretWordStrip(
          key: _stripKey,
          themeName: widget.puzzle.theme.name,
          secretWord: _secret,
          revealed: revealed,
          found: _secretFound,
        ),
        clue: ClueButton(
          key: _clueKey,
          status: clueStatus,
          onPressed: (_secretFound || cluesLeft == 0) ? null : _onClue,
        ),
        footer: _RoundFooter(
          guided: _firstTime,
          note: _guide == _Guide.moving ? kMoveNote : guide?.text,
          status: _status,
          problem: _problem,
          hint: info.finishOnSecretWord
              ? 'Spell the hidden word to finish.'
              : info.leftoverAllowed > 0
                  ? 'You can finish with ${info.leftoverAllowed} letter${info.leftoverAllowed == 1 ? '' : 's'} left over.'
                  : 'Use every letter in words that join up.',
          onFinish: _finishNow,
        ),
      ),
      if (_guide == _Guide.tour)
        Positioned.fill(
          child: HomeTour(
            moves: _still,
            onPage: (_) {},
            onDone: _tourDone,
            steps: dailyTour(widget.puzzle,
                strip: () => _spot(_stripKey), clue: () => _spot(_clueKey), rack: () => _spot(_rackKey)),
          ),
        ),
      ]),
    );
  }
}

/// The first Daily's walkthrough: things lighting up, then the first words, then
/// how to move a letter (until the next one goes down).
enum _Guide { off, tour, words, moving }

/// The line under the rack: how to finish, what's wrong with a full board,
/// or a Finish button once a level that allows leftovers could end here.
class _RoundFooter extends StatelessWidget {
  const _RoundFooter(
      {required this.status,
      required this.problem,
      required this.hint,
      required this.onFinish,
      this.guided = false,
      this.note});

  final DailyCheck status;
  final String problem;
  final String hint;
  final VoidCallback onFinish;

  /// The first Daily: a little taller all round, for Mr. W's two lines.
  final bool guided;

  /// What Mr. W says instead, in the walkthrough.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final wrong = status == DailyCheck.notYet;
    final note = this.note;
    if (note != null && status == DailyCheck.playing) {
      return SizedBox(
        height: 68,
        child: LayoutBuilder(
          builder: (context, box) => FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth),
              child: Semantics(liveRegion: true, child: MrWNote(text: note)),
            ),
          ),
        ),
      );
    }
    // One height for them all, so the board never jumps.
    return SizedBox(
      height: guided ? 68 : WSize.tapTarget,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: status == DailyCheck.canFinish
              ? ChunkyButton(label: 'Finish now', size: ChunkySize.small, onPressed: onFinish)
              : Semantics(
                  liveRegion: true,
                  child: Text(wrong ? problem : hint,
                      style: wrong ? WText.bodyBold.copyWith(color: WColors.brick) : WText.body),
                ),
        ),
      ),
    );
  }
}

/// The strip above the Daily's board: the theme, and one slot per letter of
/// the secret word (empty, shown by a clue, or all gold once it's found).
class SecretWordStrip extends StatelessWidget {
  const SecretWordStrip({
    super.key,
    required this.themeName,
    required this.secretWord,
    required this.revealed,
    required this.found,
  });

  final String themeName;
  final String secretWord;
  final Set<int> revealed;
  final bool found;

  String get _semantics {
    if (found) return 'Theme: $themeName. Secret word found: $secretWord.';
    final base = 'Theme: $themeName. Secret word, ${secretWord.length} letters, not found yet';
    if (revealed.length >= secretWord.length) return '$base. It is $secretWord.';
    final hints = [
      if (revealed.contains(0)) 'first letter ${secretWord[0]}',
      if (revealed.contains(secretWord.length - 1)) 'last letter ${secretWord[secretWord.length - 1]}',
    ];
    return hints.isEmpty ? '$base.' : '$base, ${hints.join(', ')}.';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _semantics,
      liveRegion: true,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: found ? WColors.tileGlow : WColors.card,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('THEME', style: WText.label),
                    Text(themeName, style: WText.button.copyWith(fontSize: 18, color: WColors.ink)),
                  ],
                ),
              ),
            ),
            const SizedBox(width: WSize.gap2),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text('SECRET WORD', style: WText.label, textScaler: TextScaler.noScaling),
                const SizedBox(height: 2),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (int i = 0; i < secretWord.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: _SecretSlot(
                        key: ValueKey('secret-slot-$i'),
                        letter: revealed.contains(i) ? secretWord[i] : null,
                        found: found,
                      ),
                    ),
                ]),
              ],
            ),
            if (found) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check_circle, color: WColors.grass, size: 24),
            ],
          ],
        ),
      ),
    );
  }
}

class _SecretSlot extends StatelessWidget {
  const _SecretSlot({super.key, required this.letter, required this.found});

  final String? letter;
  final bool found;

  @override
  Widget build(BuildContext context) {
    const size = Size(28, 32);
    final letter = this.letter;
    if (letter == null) {
      return CustomPaint(painter: _DashedSlotPainter(), child: SizedBox.fromSize(size: size));
    }
    return Container(
      width: size.width,
      height: size.height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: found ? WColors.sun : const Color(0xFFD9CBB0),
        border: Border.all(color: found ? WColors.ink : WColors.muted, width: 1.5),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        letter,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontFamily: WFonts.display, fontSize: 19, color: WColors.ink, height: 1.0),
      ),
    );
  }
}

class _DashedSlotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = WColors.muted
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, min(d + 5, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSlotPainter oldDelegate) => false;
}
