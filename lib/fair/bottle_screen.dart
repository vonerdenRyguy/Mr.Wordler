import 'dart:async';
import 'fair_scenes.dart';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/word_speaker.dart';
import '../online/family_online_controller.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import 'bottle_words.dart';
import 'fair_controller.dart';
import 'fair_homes.dart';
import '../ui/loading_screen.dart';

// Bottle Words (spec-26 LF11-LF12): Gulp brings a bottle with a secret word.
// Tap letters to fill a row, Try it, and the marks say which letters are in
// the right spot, in the word, or not in it. No timer; nothing is typed; a
// refused word costs no try. The opened page shows the word, its meaning and
// the coins.

/// The bottle picture (Gulp the whale beside a floating bottle).

/// Whose bottle this is: today's own, or one a family member sent (by id).
class BottleScreen extends ConsumerStatefulWidget {
  const BottleScreen({super.key, this.familyId});
  final String? familyId;

  @override
  ConsumerState<BottleScreen> createState() => _BottleScreenState();
}

class _BottleScreenState extends ConsumerState<BottleScreen> with SingleTickerProviderStateMixin {
  BottleGame? _game;
  BottleWords? _words;
  String _cur = '';
  String? _message;
  int _coins = 0;
  List<String> _phoneLines = const [];
  late final AnimationController _bob;

  bool get _fromFamily => widget.familyId != null;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final fair = ref.read(fairProvider.notifier);
    await fair.ready;
    await ref.read(settingsProvider.notifier).ready;
    final words = await ref.read(bottleWordsProvider.future);
    final homes = await ref.read(fairHomesProvider.future);
    if (!mounted) return;
    _dock = homes.contains(FairGame.bottle);
    final level = ref.read(settingsProvider).wordLevel;
    final now = DateTime.now();
    BottleGame game;
    if (_fromFamily) {
      final b = fair.familyBottle(widget.familyId!);
      if (b == null) {
        Navigator.of(context).maybePop();
        return;
      }
      game = BottleGame(
          answer: b.word, level: bottleLevelForLength(b.word.length, mine: level), guesses: b.guesses);
    } else {
      final mine = bottleLevelFor(level);
      final save = await fair.startBottle(mine.letters, now);
      game = BottleGame(
        answer: bottleWordFor(now, save.letters, words).word,
        level: bottleLevelForLength(save.letters, mine: level),
        guesses: save.guesses,
      );
    }
    setState(() {
      _words = words;
      _game = game;
      _cur = _start(game);
    });
    // The bob never runs under tests (it would keep them from settling).
    if (!ref.read(settingsProvider).reduceMotion && !Platform.environment.containsKey('FLUTTER_TEST')) {
      _bob.repeat(reverse: true);
    }
    if (game.done) await _pay();
  }

  /// A new row: a Sprout's first letter is already in place, and one more
  /// when the Dock is built (spec-44 B: bottles wash up at your dock).
  String _start(BottleGame g) => g.answer.substring(0, _shownOf(g));

  int _shownOf(BottleGame g) => (g.level.firstShown ? 1 : 0) + (_dock ? 1 : 0);

  int get _lockedLetters => _shownOf(_game!);

  bool _dock = false;

  void _tap(String letter) {
    final g = _game!;
    if (g.done || _cur.length >= g.level.letters) return;
    HapticFeedback.selectionClick();
    setState(() {
      _cur += letter;
      _message = null;
    });
  }

  void _takeBack() {
    if (_cur.length <= _lockedLetters) return;
    setState(() {
      _cur = _cur.substring(0, _cur.length - 1);
      _message = null;
    });
  }

  Future<void> _try() async {
    final g = _game!;
    if (_cur.length != g.level.letters) return;
    final r = g.tryGuess(_cur, _words!);
    if (r.game == null) {
      setState(() => _message = "That isn't a word we know. Try other letters.");
      return;
    }
    final next = r.game!;
    setState(() {
      _game = next;
      _cur = _start(next);
      _message = null;
    });
    final fair = ref.read(fairProvider.notifier);
    if (_fromFamily) {
      await fair.saveFamilyBottle(widget.familyId!, next);
    } else {
      await fair.saveBottle(next);
    }
    if (next.done) await _pay();
  }

  /// Pays an opened bottle once (before its page shows the coins).
  Future<void> _pay() async {
    unawaited(recordFairPlay(FairGame.bottle));
    final fair = ref.read(fairProvider.notifier);
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final coins = _fromFamily
        ? await fair.claimFamilyBottle(widget.familyId!, DateTime.now())
        : await fair.claimBottle();
    if (coins > 0) portfolio.addPlayReward(coins);
    // An opened bottle sent online is taken off the server.
    if (_fromFamily) await ref.read(familyOnlineProvider.notifier).deleteBottle(widget.familyId!);
    if (mounted) setState(() => _coins = coins);
    if (!_fromFamily) await _shareResult();
  }

  /// Once today's own bottle is open: tell the online family, and read the
  /// other players of this phone (each from their own save).
  Future<void> _shareResult() async {
    final g = _game!;
    final now = DateTime.now();
    final online = ref.read(familyOnlineProvider);
    if (online.stage == OnlineStage.member && online.family != null && online.account != null) {
      await ref.read(familyOnlineProvider.notifier).shareBottle(BottleResult(
          day: utcDayKey(now), letters: g.level.letters, tries: g.guesses.length, found: g.found, word: g.answer));
      return;
    }
    final players = ref.read(playersProvider);
    if (!players.isFamily) return;
    final lines = <String>[];
    for (final p in players.players) {
      if (p.id == players.currentId) continue;
      final r = await bottleResultOf(p, _words!, now);
      if (r != null) lines.add(bottleResultLine(p.name, r, myLetters: g.level.letters));
    }
    if (mounted) setState(() => _phoneLines = lines);
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.skyTint,
        body: SafeArea(
          child: g == null
              ? const WordlerLoading()
              : Column(
                  children: [
                    _picture(),
                    Expanded(
                      child: SingleChildScrollView(
                        key: const ValueKey('bottle-scroll'),
                        padding: const EdgeInsets.fromLTRB(WSize.gap2, 0, WSize.gap2, WSize.gap4),
                        child: g.done ? _opened(g) : _playing(g),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _picture() {
    final reduce = ref.watch(settingsProvider).reduceMotion;
    return SizedBox(
      height: 96,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _bob,
            builder: (context, child) =>
                Transform.translate(offset: Offset(0, reduce ? 0 : (_bob.value - 0.5) * 4), child: child),
            child: const FairSceneView(scene: FairScene.bottle),
          ),
          Positioned(
            left: WSize.screenPadding,
            top: WSize.gap2,
            child: ChunkyIconButton(
              icon: Icons.arrow_back,
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }

  // --- playing ---

  Widget _playing(BottleGame g) {
    final marks = g.letterMarks();
    final full = _cur.length == g.level.letters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: WSize.gap2),
        ChunkyCard(
          padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_fromFamily ? 'A bottle from ${ref.read(fairProvider.notifier).familyBottle(widget.familyId!)?.fromName ?? 'family'}' : 'Gulp brought today\'s bottle',
                  style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
              const SizedBox(height: WSize.gap1),
              const _Key(),
              const SizedBox(height: WSize.gap2),
              for (var r = 0; r < g.level.tries; r++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _row(g, r),
                ),
              const SizedBox(height: WSize.gap2),
              Text(
                _message ?? '${g.triesLeft} ${g.triesLeft == 1 ? 'try' : 'tries'} left',
                key: const ValueKey('bottle-message'),
                style: _message == null ? WText.label : WText.bodyBold.copyWith(color: WColors.brick),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: WSize.gap2),
              _letters(marks),
              const SizedBox(height: WSize.gap2),
              Row(children: [
                ChunkyIconButton(
                  key: const ValueKey('bottle-takeback'),
                  icon: Icons.backspace_outlined,
                  tooltip: 'Take back a letter',
                  onPressed: _cur.length > _lockedLetters ? _takeBack : null,
                ),
                const SizedBox(width: WSize.gap2),
                Expanded(
                  child: ChunkyButton(
                    key: const ValueKey('bottle-try'),
                    label: 'Try',
                    expand: true,
                    onPressed: full ? _try : null,
                  ),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  /// One row of tiles: a past try with its marks, the row being filled, or an
  /// empty one still to come.
  Widget _row(BottleGame g, int r) {
    final n = g.level.letters;
    final past = r < g.guesses.length;
    final current = r == g.guesses.length;
    final marks = past ? g.marksOf(r) : null;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      key: ValueKey('bottle-row-$r'),
      children: [
        for (var i = 0; i < n; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: BottleTile(
              letter: past
                  ? g.guesses[r][i]
                  : current && i < _cur.length
                      ? _cur[i]
                      : '',
              mark: marks?[i],
              size: 40,
              pending: current,
            ),
          ),
      ],
    );
  }

  Widget _letters(Map<String, Mark> marks) {
    const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    final rows = <Widget>[];
    for (var start = 0; start < abc.length; start += 7) {
      final end = start + 7 > abc.length ? abc.length : start + 7;
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = start; i < end; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: GestureDetector(
                  key: ValueKey('bottle-key-${abc[i]}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _tap(abc[i]),
                  child: Semantics(
                    button: true,
                    label: abc[i],
                    child: ExcludeSemantics(child: BottleTile(letter: abc[i], mark: marks[abc[i]], size: 44)),
                  ),
                ),
              ),
          ],
        ),
      ));
    }
    return Column(children: rows);
  }

  // --- opened ---

  Widget _opened(BottleGame g) {
    final entry = _words?.entryFor(g.answer);
    final speak = g.level.letters == 4;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: WSize.gap3),
        ChunkyCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                g.found ? 'You opened the bottle!' : 'The bottle opened itself. The word was:',
                key: const ValueKey('bottle-opened'),
                style: WText.heading.copyWith(fontSize: 24),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: WSize.gap3),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final c in g.answer.split(''))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: BottleTile(letter: c, mark: Mark.right, size: 48),
                  ),
              ]),
              if (entry != null) ...[
                const SizedBox(height: WSize.gap3),
                Text(entry.meaning, style: WText.body.copyWith(fontSize: 18), textAlign: TextAlign.center),
              ],
              if (speak) ...[
                const SizedBox(height: WSize.gap3),
                ChunkyButton(
                  key: const ValueKey('bottle-hear'),
                  label: 'Hear the word',
                  icon: Icons.volume_up,
                  kind: ChunkyKind.secondary,
                  expand: true,
                  onPressed: () => ref.read(wordSpeakerProvider).speak(g.answer.toLowerCase()),
                ),
              ],
              if (_coins > 0) ...[
                const SizedBox(height: WSize.gap3),
                Text('+$_coins coins',
                    key: const ValueKey('bottle-coins'),
                    style: WText.bodyBold.copyWith(color: WColors.grass),
                    textAlign: TextAlign.center),
              ],
              ..._extras(g),
              if (FairGame.bottle.isOpen && !_fromFamily && _canSend) ...[
                const SizedBox(height: WSize.gap3),
                ChunkyButton(
                  key: const ValueKey('bottle-send'),
                  label: 'Send a bottle',
                  icon: Icons.send,
                  expand: true,
                  onPressed: _sendBottle,
                ),
              ],
              const SizedBox(height: WSize.gap3),
              ChunkyButton(
                key: const ValueKey('bottle-back'),
                label: 'Back to the fair',
                kind: ChunkyKind.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  bool get _inOnlineFamily {
    final online = ref.read(familyOnlineProvider);
    return online.stage == OnlineStage.member && online.family != null && online.account != null;
  }

  /// Send a bottle shows when there is someone to send to.
  bool get _canSend {
    final online = ref.watch(familyOnlineProvider);
    final onlineFamily = online.stage == OnlineStage.member && online.family != null && online.account != null;
    return onlineFamily ? online.family!.members.length > 1 : ref.watch(playersProvider).isFamily;
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  /// Pick a person, then one of three words (with their meanings), then it
  /// goes. One a day; nobody types a word.
  Future<void> _sendBottle() async {
    final fair = ref.read(fairProvider);
    final now = DateTime.now();
    if (fair.bottleSentDay == utcDayKey(now)) {
      _say('You sent a bottle today. You can send another tomorrow.');
      return;
    }
    final online = ref.read(familyOnlineProvider);
    final players = ref.read(playersProvider);
    final uid = online.account?.uid;
    // (id, name, level)
    final others = _inOnlineFamily
        ? [
            for (final m in online.family!.members)
              if (m.uid != uid) (m.uid, m.name, m.level),
          ]
        : [
            for (final p in players.players)
              if (p.id != players.currentId) (p.id, p.name, null as WordLevel?),
          ];
    final to = await showModalBottomSheet<(String, String, WordLevel?)>(
      context: context,
      backgroundColor: WColors.paper,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Send a bottle to', style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
              const SizedBox(height: WSize.gap3),
              for (final o in others) ...[
                ChunkyButton(
                  key: ValueKey('bottle-send-to-${o.$1}'),
                  label: o.$2,
                  expand: true,
                  onPressed: () => Navigator.of(sheet).pop(o),
                ),
                const SizedBox(height: WSize.gap2),
              ],
            ],
          ),
        ),
      ),
    );
    if (to == null || !mounted) return;
    var level = to.$3;
    if (!_inOnlineFamily) {
      level = await savedWordLevelOf(players.byId(to.$1)!) ?? WordLevel.wordsmith;
    }
    final letters = level == WordLevel.sprout ? 4 : 5;
    final choices = bottleChoices(_words!, letters, now, to.$1, avoid: _game?.answer);
    if (!mounted) return;
    final word = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: WColors.paper,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pick a word for ${to.$2}', style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
              const SizedBox(height: WSize.gap3),
              for (final e in choices) ...[
                ChunkyCard(
                  key: ValueKey('bottle-send-word-${e.word}'),
                  onTap: () => Navigator.of(sheet).pop(e.word),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.word, style: WText.heading.copyWith(fontSize: 22)),
                      Text(e.meaning, style: WText.body),
                    ],
                  ),
                ),
                const SizedBox(height: WSize.gap2),
              ],
            ],
          ),
        ),
      ),
    );
    if (word == null || !mounted) return;
    final BottleSend result;
    if (_inOnlineFamily) {
      result = await ref.read(familyOnlineProvider.notifier).sendBottle(to.$1, word);
    } else {
      final me = players.byId(players.currentId)!;
      result = await sendPhoneBottle(from: me, to: players.byId(to.$1)!, word: word, now: now);
    }
    if (!mounted) return;
    switch (result) {
      case BottleSend.sent:
        await ref.read(fairProvider.notifier).markBottleSent(now);
        _say('Bottle sent to ${to.$2}.');
      case BottleSend.full:
        _say('${to.$2} has $kBottlesWaiting bottles waiting.');
      case BottleSend.failed:
        _say("Couldn't reach the family just now. Try again in a moment.");
    }
  }

  /// "Your family": a line per person who has opened today's bottle. Only
  /// shown here, once your own is open, so nobody's puzzle is given away.
  List<Widget> _extras(BottleGame g) {
    if (_fromFamily) return const [];
    final online = ref.watch(familyOnlineProvider);
    final now = DateTime.now();
    final lines = online.stage == OnlineStage.member && online.family != null
        ? [
            for (final m in online.family!.members)
              if (m.uid != online.account?.uid && m.bottle != null && m.bottle!.day == utcDayKey(now))
                bottleResultLine(m.name, m.bottle!, myLetters: g.level.letters),
          ]
        : _phoneLines;
    if (lines.isEmpty) return const [];
    return [
      const SizedBox(height: WSize.gap3),
      Text('Your family', style: WText.bodyBold),
      const SizedBox(height: WSize.gap1),
      for (final l in lines) Text(l, key: ValueKey('bottle-family-$l'), style: WText.body),
    ];
  }
}

/// One tile of Bottle Words. Every mark also has a shape: a check for the
/// right spot, a dot for in the word, nothing for not in it. Tiles keep
/// their size whatever the text size.
class BottleTile extends StatelessWidget {
  const BottleTile({super.key, required this.letter, this.mark, this.size = 44, this.pending = false});
  final String letter;
  final Mark? mark;
  final double size;

  /// A row still being filled: a plain tile, not yet marked.
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final (face, ink) = switch (mark) {
      Mark.right => (WColors.grass, WColors.white),
      Mark.inWord => (WColors.sun, WColors.ink),
      Mark.absent => (WColors.boardCell, WColors.muted),
      null => (letter.isEmpty ? WColors.card : WColors.tile, WColors.ink),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: mark == null && letter.isNotEmpty ? WColors.ink : WColors.boardBed, width: 2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
            child: Text(letter, style: WText.buttonBig.copyWith(color: ink, fontSize: size * 0.5)),
          ),
          if (mark == Mark.right)
            Positioned(
              top: 2,
              right: 2,
              child: Icon(Icons.check, size: size * 0.28, color: WColors.white),
            ),
          if (mark == Mark.inWord)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                width: size * 0.16,
                height: size * 0.16,
                decoration: const BoxDecoration(color: WColors.ink, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key();

  @override
  Widget build(BuildContext context) {
    Widget item(Mark m, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          BottleTile(letter: 'A', mark: m, size: 22),
          const SizedBox(width: 4),
          Text(label, style: WText.label),
        ]);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: WSize.gap3,
      runSpacing: 4,
      children: [
        item(Mark.right, 'right spot'),
        item(Mark.inWord, 'in the word'),
        item(Mark.absent, 'not in it'),
      ],
    );
  }
}
