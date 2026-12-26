import 'dart:async';
import 'fair_scenes.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/definition_service.dart';
import '../players/players.dart';
import '../screens/players_screens.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import 'fair_homes.dart';
import '../ui/wordler_dialog.dart';
import 'big_balloon.dart';
import 'fair_controller.dart';
import 'fair_widgets.dart';
import 'skelter_screen.dart' show SkelterTile;
import '../ui/loading_screen.dart';

// Big Balloon (spec-29 LF9-LF10): the family's week-long word chain. Each word
// starts with the last letter of the one before and adds sandbags; when the
// goal is reached the balloon lifts off. Tap letters to build your word, tap a
// tile to take it back. No timer; nothing is typed; nothing is lost.

/// The balloon picture (look A, cropped to the balloon and its basket).

const List<Color> _kPins = [WColors.sky, WColors.coral, WColors.leaf, WColors.lilac, WColors.sun];

Color _pinColor(String who, Map<String, Color> colors) => who == kBalloonMrW
    ? WColors.lilac
    : who == kBalloonGame
        ? WColors.card
        : colors[who] ?? _kPins[who.hashCode.abs() % _kPins.length];

class BalloonScreen extends ConsumerStatefulWidget {
  const BalloonScreen({super.key});

  @override
  ConsumerState<BalloonScreen> createState() => _BalloonScreenState();
}

class _BalloonScreenState extends ConsumerState<BalloonScreen> {
  BalloonData? _data;
  List<String> _hand = const [];
  final List<int> _typed = []; // indexes of hand tiles, in order
  String? _message;
  bool _good = false;
  int _hintStage = 0;
  String? _hintWord;
  bool _thinking = false;
  bool _added = false; // you added a link on this visit
  int _coins = 0;
  bool _paid = false;
  String? _payingFor;
  // The link you just added: its word, its sandbags and the count before it.
  ({String word, int bags, int before})? _just;
  final Random _rng = Random();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String get _today => utcDayKey(DateTime.now());

  Future<void> _load() async {
    await ref.read(fairProvider.notifier).ready;
    await ref.read(settingsProvider.notifier).ready;
    await ref.read(playersProvider.notifier).ready;
    await ref.read(fairPhoneBalloonProvider.notifier).ready;
    final data = await ref.read(balloonDataProvider.future);
    if (!mounted) return;
    _data = data;
    await _refresh(afterLiftOff: false);
    if (!mounted) return;
    await _loadHand();
    _maybeMrW();
  }

  Future<void> _refresh({required bool afterLiftOff}) async {
    final table = ref.read(balloonTableProvider);
    await ref.read(balloonActionsProvider).refresh(
          now: DateTime.now(),
          data: _data!,
          people: table.people,
          rng: _rng,
          afterLiftOff: afterLiftOff,
        );
    if (mounted) setState(() {});
  }

  /// Today's letters: the saved hand when it was dealt today for this chain,
  /// else a new deal (also saved).
  bool _dealing = false;

  Future<void> _loadHand({bool fresh = false}) async {
    if (_dealing) return;
    _dealing = true;
    try {
      await _loadHandOnce(fresh: fresh);
    } finally {
      _dealing = false;
    }
  }

  Future<void> _loadHandOnce({bool fresh = false}) async {
    final table = ref.read(balloonTableProvider);
    final b = table.balloon;
    if (b == null || b.done || _data == null) return;
    final after = '${b.id}:${b.lastWord}';
    final saved = ref.read(fairProvider).balloonHand;
    if (!fresh && saved != null && saved.day == _today && saved.after == after && saved.letters.length == kBalloonHandSize) {
      setState(() {
        _hand = saved.letters.split('');
        _typed.clear();
      });
      return;
    }
    final hand = dealFor(b, _rng, _data!.words);
    await ref
        .read(fairProvider.notifier)
        .saveBalloonHand(BalloonHandSave(day: _today, after: after, letters: hand.letters.join()));
    if (!mounted) return;
    setState(() {
      _hand = hand.letters;
      _typed.clear();
      _hintStage = 0;
      _hintWord = null;
    });
  }

  // --- building the word ---

  String _typedLetters() => _typed.map((i) => _hand[i]).join();

  String _working(Balloon b) => b.startLetter + _typedLetters();

  void _tapHand(int i) {
    if (_typed.contains(i) || _thinking || _typed.length >= kBalloonMaxLetters - 1) return;
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.tap);
    setState(() {
      _typed.add(i);
      _message = null;
    });
  }

  void _tapTyped(int at) {
    if (_thinking) return;
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.tap);
    setState(() {
      _typed.removeAt(at);
      _message = null;
    });
  }

  Future<void> _newLetters() async {
    if (_thinking) return;
    playSfx(context, Sfx.tap);
    await _loadHand(fresh: true);
    if (mounted) {
      setState(() {
        _message = null;
      });
    }
  }

  Future<void> _addLink() async {
    final table = ref.read(balloonTableProvider);
    final b = table.balloon!;
    final word = _working(b);
    final r = addLink(b, word, table.me, _today, isWord: _data!.isWord);
    if (r.ok) unawaited(recordFairPlay(FairGame.balloon));
    if (!r.ok) {
      HapticFeedback.mediumImpact();
      setState(() {
        _good = false;
        _message = switch (r.refusal!) {
          BalloonRefusal.notAWord => "That isn't a word we know. Try other letters.",
          BalloonRefusal.usedThisBalloon => '$word is already on the chain.',
          BalloonRefusal.addedToday => "You've added today's link.",
          BalloonRefusal.wrongLength => 'A link needs 3 to $kBalloonMaxLetters letters.',
          BalloonRefusal.wrongStart => 'Start with ${b.startLetter}.',
          BalloonRefusal.finished => 'This balloon has lifted off.',
        };
      });
      return;
    }
    final next = r.balloon!;
    final saved = await ref.read(balloonActionsProvider).add(next);
    if (!mounted) return;
    if (!saved) {
      HapticFeedback.mediumImpact();
      await _loadHand(fresh: true);
      if (!mounted) return;
      setState(() {
        _good = false;
        _message = 'Someone just added a link. Have another look!';
      });
      return;
    }
    playSfx(context, next.done ? Sfx.reward : Sfx.word);
    HapticFeedback.heavyImpact();
    final gained = next.links.last.bags;
    setState(() {
      _just = (word: word, bags: gained, before: b.bags);
      _typed.clear();
      _added = true;
      _good = true;
      _hintStage = 0;
      _hintWord = null;
      _message = next.done ? null : '${next.bags} of ${next.goal} sandbags. Back tomorrow for the next link.';
    });
    if (!next.done) _maybeMrW();
  }

  // --- Mr. W ---

  void _maybeMrW() {
    final table = ref.read(balloonTableProvider);
    final b = table.balloon;
    if (!table.withMrW || b == null || b.done || _thinking) return;
    // He adds one after yours, once a day.
    if (!addedToday(b, table.me, _today) || b.hasAddedOn(kBalloonMrW, _today) || b.links.last.by == kBalloonMrW) return;
    _mrWTurn();
  }

  Future<void> _mrWTurn() async {
    setState(() => _thinking = true);
    final reduce = ref.read(settingsProvider).reduceMotion;
    await Future<void>.delayed(Duration(milliseconds: reduce ? 200 : 900));
    if (!mounted) return;
    final table = ref.read(balloonTableProvider);
    final b = table.balloon!;
    final w = mrWLink(b, _rng, _data!.words);
    final r = w == null ? null : addLink(b, w, kBalloonMrW, _today, isWord: _data!.isWord);
    if (r == null || !r.ok) {
      setState(() => _thinking = false);
      return;
    }
    await ref.read(balloonActionsProvider).add(r.balloon!);
    if (!mounted) return;
    playSfx(context, r.balloon!.done ? Sfx.reward : Sfx.word);
    setState(() {
      _thinking = false;
      _message = r.balloon!.done ? null : 'Mr. W added $w.';
      _good = true;
    });
  }

  // --- lift-off ---

  Future<void> _pay(Balloon lifted) async {
    if (_payingFor == lifted.id) return;
    _payingFor = lifted.id;
    final table = ref.read(balloonTableProvider);
    final fair = ref.read(fairProvider.notifier);
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    var coins = 0;
    if (lifted.people.contains(table.me)) {
      coins = await fair.claimBalloon(lifted.id);
      // Paid before the page says so.
      if (coins > 0) portfolio.addPlayReward(coins);
    }
    if (!mounted) return;
    if (coins > 0) playSfx(context, Sfx.coin);
    setState(() {
      _coins = coins;
      _paid = true;
    });
  }

  Future<void> _hooray(Balloon lifted) async {
    await ref.read(fairProvider.notifier).markBalloonSeen(lifted.id);
    if (!mounted) return;
    if (!FairGame.balloon.isOpen) return Navigator.of(context).pop();
    final table = ref.read(balloonTableProvider);
    setState(() {
      _paid = false;
      _payingFor = null;
      _coins = 0;
      _added = false;
      _just = null;
    });
    // Alone, the next balloon starts as soon as you have seen this one go.
    if (table.withMrW) await _refresh(afterLiftOff: true);
    if (!mounted) return;
    await _loadHand();
  }

  // --- hints ---

  Future<void> _hint() async {
    final b = ref.read(balloonTableProvider).balloon!;
    _hintWord ??= hintWord(b, _hand, _data!.words);
    final w = _hintWord;
    if (w == null) {
      setState(() {
        _good = false;
        _message = 'No hint just now. Try New letters.';
      });
      return;
    }
    if (_hintStage == 0) {
      final meaning = await ref.read(definitionServiceProvider).getDefinition(w);
      if (!mounted) return;
      // spec-44 B: with the Balloon built, the next letter glows at once.
      final both = hasFairHome(ref, FairGame.balloon);
      setState(() {
        _hintStage = both ? 2 : 1;
        _good = true;
        _message = 'A word you can make: ${meaning ?? 'one that starts with ${b.startLetter}.'}';
        if (both) _message = '$_message Try the glowing letter.';
      });
    } else {
      final next = nextLetterOf(w, _working(b));
      setState(() {
        _hintStage = 2;
        _good = true;
        _message = next == null ? 'Take your letters back and try again.' : 'Try the glowing letter.';
      });
    }
  }

  int? _glowIndex(Balloon b) {
    if (_hintStage < 2 || _hintWord == null) return null;
    final next = nextLetterOf(_hintWord!, _working(b));
    if (next == null) return null;
    for (var i = 0; i < _hand.length; i++) {
      if (!_typed.contains(i) && _hand[i] == next) return i;
    }
    return null;
  }

  Future<void> _meaning(String word) => showWordMeaning(context, ref, word);

  Future<void> _showChain(Balloon b) async {
    await showWordlerDialog<void>(
      context,
      title: 'The chain',
      body: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(child: _chainWrap(b, all: true, tappable: true)),
      ),
      actions: [WordlerDialogAction('Close', () {})],
    );
  }

  // --- build ---

  @override
  Widget build(BuildContext context) {
    final table = ref.watch(balloonTableProvider);
    final fair = ref.watch(fairProvider);
    final b = table.balloon;
    // Online, the balloon can arrive after the first deal was skipped:
    // deal as soon as there is one and no hand yet.
    if (_hand.isEmpty && _data != null && b != null && !b.done && !_dealing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _hand.isEmpty) _loadHand();
      });
    }
    final lift = unseenLiftOff(b, table.me, fair.balloonSeen);
    if (lift != null && _data != null && !_paid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pay(lift);
      });
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.skyTint,
        body: SafeArea(
          child: Column(
            children: [
              const FairHeader('Big Balloon'),
              Expanded(
                child: b == null || _data == null
                    ? const WordlerLoading()
                    : SingleChildScrollView(
                        key: const ValueKey('balloon-scroll'),
                        padding: const EdgeInsets.fromLTRB(WSize.gap2, 0, WSize.gap2, WSize.gap1),
                        child: lift != null
                            ? _liftOff(table, lift)
                            : b.done
                                ? _lifted(table, b)
                                : (addedToday(b, table.me, _today) || _added)
                                    ? _addedPage(table, b)
                                    : _playing(table, b),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- the balloon and its sandbags ---

  Widget _picture(Balloon b, {double width = 84, bool rising = false, int? bags, double lift = 0}) {
    final h = width * 693 / 560;
    final reduce = ref.watch(settingsProvider).reduceMotion;
    final pic = Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(WSize.radiusButton),
        border: Border.all(color: WColors.ink, width: WSize.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(fit: StackFit.expand, children: [
        const FairSceneView(scene: FairScene.balloon),
        CustomPaint(painter: _SandbagPainter(rising ? b.goal : (bags ?? b.bags))),
      ]),
    );
    if (!rising && lift > 0) return Transform.translate(offset: Offset(0, -14 * lift), child: pic);
    if (!rising || reduce) return pic;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1600),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Transform.translate(offset: Offset(0, -18 * t), child: child),
      child: pic,
    );
  }

  Widget _bar(Balloon b, {double? shown}) {
    final count = shown ?? b.bags.toDouble();
    final f = (count / b.goal).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('THIS WEEK', style: WText.label.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Container(
        key: const ValueKey('balloon-bar'),
        height: 14,
        decoration: BoxDecoration(
          color: WColors.paper,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(widthFactor: f, child: Container(color: WColors.coral)),
      ),
      const SizedBox(height: 4),
      Text('${count.round()} of ${b.goal} sandbags',
          key: const ValueKey('balloon-bags'), style: WText.label.copyWith(color: WColors.ink)),
      Text('Words about ${b.topic.title.toLowerCase()} weigh double', style: WText.label.copyWith(fontWeight: FontWeight.w400, color: WColors.ink)),
    ]);
  }

  Widget _top(Balloon b) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        _picture(b),
        const SizedBox(width: WSize.gap2),
        Expanded(child: _bar(b)),
      ]);

  // --- the chain ---

  Widget _chip(String word, {String? by, String? name, bool tappable = false}) {
    final inner = Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: WColors.tile,
        borderRadius: BorderRadius.circular(WSize.radiusButton),
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (by != null && by != kBalloonGame) ...[
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _pinColor(by, ref.watch(pinColorsProvider)), shape: BoxShape.circle, border: Border.all(color: WColors.ink)),
            child: Text((name ?? '?').characters.first.toUpperCase(),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: WColors.ink)),
          ),
          const SizedBox(width: 4),
        ],
        Text(word, style: WText.button.copyWith(fontSize: 16, color: WColors.ink)),
      ]),
    );
    return tappable ? GestureDetector(onTap: () => _meaning(word), child: inner) : inner;
  }

  Widget _chainWrap(Balloon b, {bool all = false, bool tappable = false}) {
    final table = ref.read(balloonTableProvider);
    final links = b.links;
    final long = !all && links.length > 6;
    final shown = long ? [links.first, ...links.sublist(links.length - 4)] : links;
    final wrap = Wrap(
      key: const ValueKey('balloon-chain'),
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var i = 0; i < shown.length; i++) ...[
          if (long && i == 1) Text('…', style: WText.label),
          _chip(shown[i].word, by: shown[i].by, name: table.nameOf(shown[i].by), tappable: tappable),
        ],
      ],
    );
    // A short chain on the page: tap it to see every word.
    return all ? wrap : GestureDetector(key: const ValueKey('balloon-all'), onTap: () => _showChain(b), child: wrap);
  }

  // --- playing ---

  Widget _tile(String letter, {required VoidCallback? onTap, Key? key, bool glow = false, bool empty = false, double size = 48}) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: empty
            ? Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: WColors.paper,
                  borderRadius: BorderRadius.circular(size * 0.2),
                  border: Border.all(color: WColors.ink.withOpacity(0.3), width: WSize.outlineSmall),
                ),
              )
            : SkelterTile(letter: letter, size: size, lifted: glow),
      ),
    );
  }

  Widget _playing(BalloonTable table, Balloon b) {
    final working = _working(b);
    final typed = _typed;
    final enough = working.length >= kBalloonMinLetters;
    final bags = bagsFor(working, b.topic);
    final glow = _glowIndex(b);
    final next = b.startLetter;
    final msg = _message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChunkyCard(
          padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _top(b),
              const SizedBox(height: 6),
              _chainWrap(b),
              Text(
                'Your word starts with $next, the last letter of ${b.lastWord}. Words about ${b.topic.title.toLowerCase()} weigh double.',
                key: const ValueKey('balloon-instruction'),
                textAlign: TextAlign.center,
                style: WText.label.copyWith(fontWeight: FontWeight.w400, color: WColors.ink),
              ),
              const SizedBox(height: 4),
              Text('Your word', textAlign: TextAlign.center, style: WText.label.copyWith(fontWeight: FontWeight.w700)),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  // The first letter is in place and can't be taken back.
                  SkelterTile(letter: next, size: 44, matches: true).padded(3),
                  for (var k = 0; k < typed.length; k++)
                    _tile(_hand[typed[k]], key: ValueKey('balloon-typed-$k'), size: 44, onTap: () => _tapTyped(k)),
                  if (typed.isEmpty) _tile('', empty: true, size: 44, onTap: null),
                ],
              ),
              Text('Your letters', textAlign: TextAlign.center, style: WText.label.copyWith(fontWeight: FontWeight.w700)),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < _hand.length; i++)
                    _tile(_hand[i],
                        key: ValueKey('balloon-tile-$i'),
                        size: 48,
                        empty: _typed.contains(i),
                        glow: glow == i,
                        onTap: _typed.contains(i) ? null : () => _tapHand(i)),
                ],
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      msg ?? (enough ? 'Add $working: $bags ${bags == 1 ? 'sandbag' : 'sandbags'}.' : 'Tap your letters to make a word.'),
                      key: const ValueKey('balloon-message'),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: WText.label.copyWith(color: msg != null && !_good ? WColors.brick : WColors.ink),
                    ),
                  ),
                ),
              ),
              ChunkyButton(
                key: const ValueKey('balloon-add'),
                label: enough ? 'Add $working: $bags ${bags == 1 ? 'sandbag' : 'sandbags'}' : 'Add a link',
                expand: true,
                onPressed: enough && !_thinking ? _addLink : null,
              ),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: ChunkyButton(
                    key: const ValueKey('balloon-new-letters'),
                    label: 'New letters',
                    kind: ChunkyKind.secondary,
                    expand: true,
                    onPressed: _thinking ? null : _newLetters,
                  ),
                ),
                const SizedBox(width: WSize.gap1),
                Expanded(
                  child: ChunkyButton(
                    key: const ValueKey('balloon-hint'),
                    label: 'Hint',
                  icon: Icons.lightbulb,
                    kind: ChunkyKind.secondary,
                    expand: true,
                    onPressed: _thinking ? null : _hint,
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              Text(working.length < 2 ? '' : 'Next person starts with ${working[working.length - 1]}.',
                  key: const ValueKey('balloon-next'),
                  textAlign: TextAlign.center,
                  style: WText.label.copyWith(fontWeight: FontWeight.w400, color: WColors.ink)),
            ],
          ),
        ),
      ],
    );
  }

  /// You added today's link (or already had): the chain and "back tomorrow".
  Widget _addedPage(BalloonTable table, Balloon b) {
    return ChunkyCard(
      padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_just != null) _payoff(b) else _top(b),
          const SizedBox(height: WSize.gap1),
          _chainWrap(b),
          const SizedBox(height: WSize.gap1),
          Text(
            _message ?? "You've added today's link. Back tomorrow.",
            key: const ValueKey('balloon-message'),
            textAlign: TextAlign.center,
            style: WText.body,
          ),
          const SizedBox(height: 4),
          Text('${b.links.last.word} ends on ${b.startLetter}, so the next link starts with ${b.startLetter}.',
              textAlign: TextAlign.center, style: WText.label.copyWith(fontWeight: FontWeight.w400, color: WColors.ink)),
          const SizedBox(height: WSize.gap2),
          if (_passTo(table) case final pass?) ...[
            ChunkyButton(
              key: const ValueKey('balloon-pass'),
              label: 'Pass to ${pass.name}',
              expand: true,
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: pass))),
            ),
            const SizedBox(height: WSize.gap1),
            ChunkyButton(
              key: const ValueKey('balloon-later'),
              label: 'Later',
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ] else
            ChunkyButton(
              key: const ValueKey('balloon-back-fair'),
              label: 'Back to the fair',
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
        ],
      ),
    );
  }

  /// Right after your link: its letters pop in one by one, "+N sandbags"
  /// floats up, and the balloon and bar rise to the new count.
  Widget _payoff(Balloon b) {
    final just = _just!;
    final reduce = ref.watch(settingsProvider).reduceMotion;
    final letters = just.word.split('');
    const popMs = 90;
    final totalMs = reduce ? 0 : 400 + popMs * letters.length + 500;
    return Column(
      key: const ValueKey('balloon-payoff'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: totalMs),
          builder: (context, t, _) {
            final ms = t * totalMs;
            double pop(int i) {
              if (reduce) return 1;
              final start = popMs * i;
              return Curves.elasticOut.transform(((ms - start) / 400).clamp(0.0, 1.0));
            }

            final after = reduce ? 1.0 : ((ms - (400 + popMs * letters.length)) / 500).clamp(0.0, 1.0);
            return Column(children: [
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < letters.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(2),
                      child: Transform.scale(scale: pop(i), child: SkelterTile(letter: letters[i], size: 40, matches: true)),
                    ),
                ],
              ),
              Opacity(
                opacity: after,
                child: Transform.translate(
                  offset: Offset(0, 8 * (1 - after)),
                  child: Text('+${just.bags} ${just.bags == 1 ? 'sandbag' : 'sandbags'}!',
                      key: const ValueKey('balloon-gain'),
                      textAlign: TextAlign.center,
                      style: WText.heading.copyWith(fontSize: 24, color: WColors.soil)),
                ),
              ),
            ]);
          },
        ),
        const SizedBox(height: WSize.gap1),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: just.before.toDouble(), end: b.bags.toDouble()),
          duration: Duration(milliseconds: reduce ? 0 : 1200),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            _picture(b, bags: v.round(), lift: (v / b.goal).clamp(0.0, 1.0)),
            const SizedBox(width: WSize.gap2),
            Expanded(child: _bar(b, shown: v)),
          ]),
        ),
      ],
    );
  }

  /// The player the phone is passed to, when several share it.
  Player? _passTo(BalloonTable table) {
    if (table.mode != BalloonMode.phone) return null;
    final players = ref.read(playersProvider);
    if (players.players.length < 2) return null;
    final i = players.players.indexWhere((p) => p.id == players.currentId);
    return players.players[(i + 1) % players.players.length];
  }

  /// The balloon has lifted off and the next one starts next week.
  Widget _lifted(BalloonTable table, Balloon b) {
    return ChunkyCard(
      padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Up, up and away!',
              key: const ValueKey('balloon-lifted'), textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 24)),
          const SizedBox(height: WSize.gap1),
          _chainWrap(b, all: true, tappable: true),
          const SizedBox(height: WSize.gap1),
          Text("A new balloon starts on Monday.", textAlign: TextAlign.center, style: WText.body),
          const SizedBox(height: WSize.gap2),
          ChunkyButton(
            key: const ValueKey('balloon-back-fair'),
            label: 'Back to the fair',
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  // --- LF10: lift-off ---

  Widget _liftOff(BalloonTable table, Balloon lifted) {
    final nextWeek = themeFor(weekKeyOf(DateTime.now().add(const Duration(days: 7))));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: WSize.gap1),
        Text('Up, up and away!',
            key: const ValueKey('balloon-lifted'), textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 28)),
        // Room for the balloon to rise without touching the title.
        const SizedBox(height: WSize.gap1 + 22),
        Center(child: _picture(lifted, width: 120, rising: true)),
        const SizedBox(height: WSize.gap1),
        ChunkyCard(
          padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _chainWrap(lifted, all: true, tappable: true),
              const SizedBox(height: WSize.gap1),
              Text("Your family's balloon is off to Letterra's sky.",
                  textAlign: TextAlign.center, style: WText.body),
              if (_coins > 0)
                Text('+$_coins coins',
                    key: const ValueKey('balloon-coins'),
                    textAlign: TextAlign.center,
                    style: WText.heading.copyWith(fontSize: 22, color: WColors.soil)),
              const SizedBox(height: 4),
              Text('Next week: words about ${nextWeek.title.toLowerCase()} weigh double.',
                  key: const ValueKey('balloon-next-week'),
                  textAlign: TextAlign.center,
                  style: WText.label.copyWith(fontWeight: FontWeight.w400, color: WColors.ink)),
              const SizedBox(height: WSize.gap2),
              ChunkyButton(
                key: const ValueKey('balloon-hooray'),
                label: 'Hooray!',
                expand: true,
                onPressed: _paid ? () => _hooray(lifted) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension on Widget {
  Widget padded(double v) => Padding(padding: EdgeInsets.all(v), child: this);
}

/// One small sandbag per sandbag so far, hung along the basket of the picture
/// (the picture itself has none).
class _SandbagPainter extends CustomPainter {
  _SandbagPainter(this.bags);
  final int bags;

  @override
  void paint(Canvas canvas, Size size) {
    final shown = min(bags, 16);
    final fill = Paint()..color = WColors.soil;
    final line = Paint()
      ..color = WColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < shown; i++) {
      final row = i ~/ 8;
      final col = i % 8;
      final x = size.width * (0.355 + col * 0.0425);
      final y = size.height * (0.795 + row * 0.04);
      final r = size.width * 0.018;
      final rect = Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 2.4);
      canvas.drawOval(rect, fill);
      canvas.drawOval(rect, line);
    }
  }

  @override
  bool shouldRepaint(_SandbagPainter old) => old.bags != bags;
}
