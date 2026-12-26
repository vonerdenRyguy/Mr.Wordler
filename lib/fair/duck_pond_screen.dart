import 'dart:async';
import 'fair_scenes.dart';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/definition_service.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../online/family_online_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import 'fair_homes.dart';
import 'duck_pond.dart';
import 'fair_controller.dart';
import 'fair_widgets.dart';
import '../ui/loading_screen.dart';

// Duck Pond (spec-27 LF1-LF2): eight ducks, each carrying a letter. Tap ducks
// to spell a word, keep three, say "I'm done", then see everyone's words: a
// gold word is one only you found, and it counts double. No timer; nothing is
// typed; a word that isn't kept costs nothing.

/// The pond picture (look A, no letters: the app draws them).

/// Where each duck's letter sits on the picture, as fractions of its width
/// and height.
const List<Offset> kDuckSpots = [
  Offset(0.2233, 0.198),
  Offset(0.459, 0.164),
  Offset(0.7836, 0.204),
  Offset(0.1972, 0.521),
  Offset(0.5473, 0.487),
  Offset(0.7999, 0.519),
  Offset(0.3339, 0.82),
  Offset(0.6793, 0.845),
];

/// Which ducks look right, so no beak meets the next duck.
const _looksRight = [false, true, true, true, false, true, false, true];

const String _kMrWId = '_mrw';

/// Today's pond, or [extra]: another pond with Mr. W.
class DuckPondScreen extends ConsumerStatefulWidget {
  const DuckPondScreen({super.key, this.extra = false});
  final bool extra;

  @override
  ConsumerState<DuckPondScreen> createState() => _DuckPondScreenState();
}

class _DuckPondScreenState extends ConsumerState<DuckPondScreen>
    with SingleTickerProviderStateMixin {
  Pond? _pond;
  Set<String> _words = const {};
  WordLevel _level = WordLevel.wordsmith;
  PondSave _save = const PondSave(day: 0);
  ExtraPond? _extraPond;
  List<int> _used = [];
  String? _message;
  bool _good = false;
  String? _hintWord;
  int _hintStage = 0;
  int? _glow;
  int _coins = 0;
  late final AnimationController _bob;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 5200));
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
    final ponds = await ref.read(pondsProvider.future);
    final words = await ref.read(pondWordsProvider.future);
    if (!mounted) return;
    final level = ref.read(settingsProvider).wordLevel;
    final now = DateTime.now();
    final PondSave save;
    final Pond pond;
    ExtraPond? extra;
    if (widget.extra) {
      final rng = Random();
      final index = otherPond(pondDayNumber(now), ponds, rng);
      final fresh = ExtraPond(
        id: 'x${now.millisecondsSinceEpoch}',
        save: PondSave(day: ponds.indexOf(index)),
        mrW: mrWPicks(index, level, rng),
      );
      extra = await fair.startExtraPond(fresh);
      save = extra.save;
      pond = ponds[save.day % ponds.length];
    } else {
      save = await fair.startPond(now);
      pond = pondFor(save.day, ponds);
    }
    final used = ducksFor(save.word, pond.letters);
    setState(() {
      _words = words;
      _pond = pond;
      _level = level;
      _save = used == null ? save.copyWith(word: '') : save;
      _extraPond = extra;
      _used = used ?? [];
    });
    if (!ref.read(settingsProvider).reduceMotion &&
        !Platform.environment.containsKey('FLUTTER_TEST')) {
      _bob.repeat();
    }
    if (_save.done) await _pay();
  }

  String get _word => _used.map((i) => _pond!.letters[i]).join();

  Future<void> _persist() async {
    final fair = ref.read(fairProvider.notifier);
    if (_extraPond != null) {
      _extraPond = _extraPond!.copyWith(save: _save);
      await fair.saveExtraPond(_extraPond!);
    } else {
      await fair.savePond(_save);
    }
  }

  void _setUsed(List<int> used) {
    setState(() {
      _used = used;
      _save = _save.copyWith(word: _word);
      _message = null;
      _good = false;
      _glow = null;
    });
    _persist();
  }

  void _tapDuck(int i) {
    if (_save.done || _used.contains(i)) return;
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.tap);
    _setUsed([..._used, i]);
  }

  void _tapTile(int pos) {
    if (_save.done) return;
    _setUsed([..._used]..removeAt(pos));
  }

  void _keep() {
    final (refusal, next) = keepWord(_save, _word, _pond!, _words.contains);
    if (refusal != null) {
      HapticFeedback.mediumImpact();
      setState(() => _good = false);
      setState(() => _message = switch (refusal) {
            PondRefusal.tooShort => 'Use at least 3 ducks.',
            PondRefusal.notAWord =>
              "That isn't a word we know. Try other ducks.",
            PondRefusal.alreadyKept => 'You kept $_word already.',
            PondRefusal.full => 'You have your three.',
          });
      return;
    }
    final kept = _word;
    final stars = starsFor(_level, kept.length);
    playSfx(context, Sfx.word);
    setState(() {
      _save = next;
      _used = [];
      _good = true;
      _message = switch (stars) {
        4 => '$kept: four stars! Great find.',
        3 => '$kept: three stars. Nice!',
        _ => next.kept.length == kPondKeep
            ? "That's your three. Tap I'm done!"
            : '$kept kept. ${kPondKeep - next.kept.length} to go.',
      };
      _glow = null;
    });
    _persist();
  }

  void _putBack(int k) {
    if (_save.done) return;
    final w = _save.kept[k];
    final ducks = ducksFor(w, _pond!.letters) ?? [];
    setState(() {
      _save = _save.copyWith(kept: [..._save.kept]..removeAt(k), word: w);
      _used = ducks;
      _message = null;
    });
    _persist();
  }

  Future<void> _hint() async {
    final pond = _pond!;
    if (_hintWord == null ||
        _save.kept.contains(_hintWord) ||
        _hintStage >= 2) {
      _hintWord = pondHintWord(pond, _level, _save.kept.toSet(), Random());
      _hintStage = 0;
    }
    final w = _hintWord;
    if (w == null) {
      setState(
          () => _message = 'No hint just now. Any word you can spell counts.');
      return;
    }
    if (_hintStage == 0) {
      final meaning =
          await ref.read(definitionServiceProvider).getDefinition(w);
      if (!mounted) return;
      // spec-44 B: with the Well built, both clues come at once.
      final both = hasFairHome(ref, FairGame.pond);
      setState(() {
        _hintStage = both ? 2 : 1;
        _good = true;
        _message = 'Hint: ${meaning ?? 'a word of ${w.length} letters'}';
        if (both) {
          _glow = ducksFor(w, pond.letters)?.first;
          _message = '$_message Look at the glowing duck.';
        }
      });
    } else {
      setState(() {
        _hintStage = 2;
        _good = true;
        _glow = ducksFor(w, pond.letters)?.first;
        _message = 'Look at the glowing duck.';
      });
    }
  }

  Future<void> _done() async {
    if (_save.kept.length != kPondKeep || _save.done) return;
    setState(() => _save = _save.copyWith(done: true));
    await _persist();
    await _pay();
  }

  Future<void> _pay() async {
    unawaited(recordFairPlay(FairGame.pond));
    final fair = ref.read(fairProvider.notifier);
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final coins = _extraPond != null
        ? await fair.claimExtraPond(_extraPond!.id, DateTime.now())
        : await fair.claimPond();
    // Paid before the reveal says so.
    if (coins > 0) portfolio.addPlayReward(coins);
    if (_extraPond == null) {
      // The family sees what you picked (one phone: through the phone's list).
      final players = ref.read(playersProvider);
      final online = ref.read(familyOnlineProvider);
      if (online.stage == OnlineStage.member && online.family != null) {
        await ref.read(familyOnlineProvider.notifier).submitPond(_save.kept, _level);
      } else if (ref.read(pondCrowdProvider).expected > 0 &&
          players.isFamily &&
          ref.read(familyOnlineProvider).stage != OnlineStage.member) {
        await ref
            .read(fairPhonePondProvider.notifier)
            .record(_save.day, players.currentId, _save.kept, _level);
      }
      await fair.markPondSeen(ref.read(pondCrowdProvider).others.length);
    }
    if (!mounted) return;
    playSfx(context, coins > 0 ? Sfx.coin : Sfx.reward);
    setState(() => _coins = coins);
  }

  Future<void> _meaning(String word) => showWordMeaning(context, ref, word);

  // --- build ---

  @override
  Widget build(BuildContext context) {
    final pond = _pond;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.skyTint,
        body: SafeArea(
          child: pond == null
              ? const WordlerLoading()
              : Column(
                  children: [
                    const FairHeader('Duck Pond'),
                    Expanded(
                      child: SingleChildScrollView(
                        key: const ValueKey('pond-scroll'),
                        padding: const EdgeInsets.fromLTRB(
                            WSize.gap2, 0, WSize.gap2, WSize.gap1),
                        child: _save.done ? _reveal(pond) : _playing(pond),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// The picture with a letter on each duck.
  Widget _pondPicture(Pond pond, {required bool playable}) {
    final reduce = ref.watch(settingsProvider).reduceMotion;
    return LayoutBuilder(builder: (context, box) {
      // Bigger where there is room for it.
      final w = min(box.maxWidth, MediaQuery.sizeOf(context).height >= 820 ? 350.0 : 300.0);
      final h = w * 770 / 780;
      return Center(
        child: Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(WSize.radiusButton),
            border: Border.all(color: WColors.ink, width: WSize.outline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            Positioned.fill(
                child: const FairSceneView(scene: FairScene.pond)),
            for (var i = 0; i < pond.letters.length; i++)
              Positioned(
                left: kDuckSpots[i].dx * w - 35,
                top: kDuckSpots[i].dy * h - 28,
                width: 70,
                height: 62,
                child: AnimatedBuilder(
                  animation: _bob,
                  // Each duck rocks a little and paddles to and fro.
                  builder: (context, duck) {
                    final a = reduce ? 0.0 : (_bob.value + i * 0.37) * 2 * pi;
                    return Transform.translate(
                      offset: Offset(sin(a) * 3, sin(a * 2) * 1.6),
                      child: Transform.rotate(angle: reduce ? 0 : sin(a * 2 + 1) * 0.04, child: duck),
                    );
                  },
                  child: RepaintBoundary(child: _duckTile(pond, i, playable)),
                ),
              ),
          ]),
        ),
      );
    });
  }

  Widget _duckTile(Pond pond, int i, bool playable) {
    final used = _used.contains(i);
    return Semantics(
      button: true,
      label: 'Duck with the letter ${pond.letters[i]}',
      child: GestureDetector(
        key: ValueKey('duck-$i'),
        behavior: HitTestBehavior.opaque,
        onTap: playable ? () => _tapDuck(i) : null,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Positioned.fill(child: CustomPaint(painter: DuckPainter(flip: _looksRight[i]))),
          // A picked letter hops off its duck and into your word.
          AnimatedScale(
            scale: used ? 0 : 1,
            duration: Duration(milliseconds: ref.read(settingsProvider).reduceMotion ? 0 : 180),
            curve: Curves.easeInOut,
            child: PondTile(letter: pond.letters[i], size: 36, glow: _glow == i),
          ),
        ]),
      ),
    );
  }

  // --- picking ---

  String _pickedLine() {
    final crowd = ref.watch(pondCrowdProvider);
    final names = [
      for (final p in crowd.others) crowd.names[p.player] ?? 'Someone'
    ];
    if (_extraPond != null || (names.isEmpty && crowd.expected == 0)) {
      return 'Mr. W is picking too';
    }
    return pickedLine(names);
  }

  Widget _playing(Pond pond) {
    final kept = _save.kept;
    final word = _word;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _pondPicture(pond, playable: true),
        const SizedBox(height: WSize.gap2),
        ChunkyCard(
          padding: const EdgeInsets.symmetric(
              horizontal: WSize.gap2, vertical: WSize.gap2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Text('YOUR WORD', style: WText.label),
                const SizedBox(width: WSize.gap1),
                Expanded(
                  child: Text(_pickedLine(),
                      key: const ValueKey('pond-picked'),
                      textAlign: TextAlign.end,
                      style: WText.label.copyWith(fontWeight: FontWeight.w400)),
                ),
              ]),
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                child: Center(
                  child: word.isEmpty
                      ? Text('Tap the ducks', style: WText.label)
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var k = 0; k < _used.length; k++)
                              GestureDetector(
                                key: ValueKey('word-tile-$k'),
                                onTap: () => _tapTile(k),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 1.5),
                                  child: PondTile(
                                      letter: _pond!.letters[_used[k]],
                                      size: 38),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Text('YOUR THREE', style: WText.label),
              const SizedBox(height: 4),
              Row(children: [
                for (var k = 0; k < kPondKeep; k++) ...[
                  if (k > 0) const SizedBox(width: 6),
                  Expanded(
                      child: _keptChip(k, k < kept.length ? kept[k] : null)),
                ],
              ]),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 20),
                child: Text(
                  _message ??
                      '${_hiding(pond)} words or so to find. Keep three!',
                  key: const ValueKey('pond-message'),
                  textAlign: TextAlign.center,
                  style: WText.label.copyWith(
                      color: _message == null || _good
                          ? WColors.ink
                          : WColors.brick),
                ),
              ),
              const SizedBox(height: 4),
              Row(children: [
                ChunkyButton(
                  key: const ValueKey('pond-clear'),
                  label: 'Clear',
                  kind: ChunkyKind.secondary,
                  onPressed: _used.isEmpty ? null : () => _setUsed([]),
                ),
                const SizedBox(width: WSize.gap1),
                Expanded(
                  child: ChunkyButton(
                    key: const ValueKey('pond-keep'),
                    label: word.length >= kPondMinLetters &&
                            kept.length < kPondKeep
                        ? 'Keep $word'
                        : 'Keep',
                    expand: true,
                    onPressed: word.length >= kPondMinLetters &&
                            kept.length < kPondKeep
                        ? _keep
                        : null,
                  ),
                ),
              ]),
              const SizedBox(height: WSize.gap1),
              Row(children: [
                ChunkyButton(
                  key: const ValueKey('pond-hint'),
                  label: 'Hint',
                  icon: Icons.lightbulb,
                  kind: ChunkyKind.secondary,
                  onPressed: _hint,
                ),
                const SizedBox(width: WSize.gap1),
                Expanded(
                  child: ChunkyButton(
                    key: const ValueKey('pond-done'),
                    label: "I'm done",
                    expand: true,
                    onPressed: kept.length == kPondKeep ? _done : null,
                  ),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }

  /// A round number of the everyday words in the pond, to make the hunt feel big.
  int _hiding(Pond pond) => (pond.everyday.length ~/ 5) * 5;

  Widget _keptChip(int k, String? word) => GestureDetector(
        key: ValueKey('kept-$k'),
        onTap: word == null ? null : () => _putBack(k),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: word == null ? WColors.paper : WColors.tile,
            borderRadius: BorderRadius.circular(WSize.radiusButton),
            border: Border.all(
                color: word == null ? WColors.boardBed : WColors.ink,
                width: WSize.outlineSmall),
          ),
          child: word == null
              ? const SizedBox.shrink()
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(word,
                        style: WText.button.copyWith(color: WColors.ink)),
                    const SizedBox(width: 4),
                    Text('★' * starsFor(_level, word.length),
                        style:
                            const TextStyle(fontSize: 14, color: WColors.soil)),
                  ]),
                ),
        ),
      );

  // --- the reveal ---

  Widget _reveal(Pond pond) {
    final crowd = ref.watch(pondCrowdProvider);
    final me = ref.watch(currentPlayerIdProvider);
    final alone =
        _extraPond != null || (crowd.expected == 0 && crowd.others.isEmpty);
    final picks = <PondPick>[
      PondPick(player: me, level: _level, words: _save.kept),
      if (!alone) ...crowd.others,
      if (alone)
        PondPick(
            player: _kMrWId,
            level: _level,
            words: _extraPond?.mrW ??
                mrWPicks(pond, _level, Random(_save.day * 31 + _level.index))),
    ];
    final names = {...crowd.names, me: 'You', _kMrWId: 'Mr. W'};
    final people = alone ? 2 : max(crowd.expected, picks.length);
    final complete = alone || picks.length >= people;
    final r = revealOf(pond, picks, complete: complete);
    final picked = picks.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChunkyCard(
          padding: EdgeInsets.all(r.cards.length > 3 ? WSize.gap1 : WSize.gap2),
          child: Column(children: [
            Text(
              complete
                  ? (alone ? 'Mr. W has picked!' : 'Everyone has picked!')
                  : '${picked + 1} of $people have picked. More may come today.',
              key: const ValueKey('pond-headline'),
              textAlign: TextAlign.center,
              style: WText.heading.copyWith(fontSize: r.cards.length > 3 ? 19 : 22),
            ),
            const SizedBox(height: 2),
            Text('A gold word is one only you found. It counts double.',
                textAlign: TextAlign.center,
                style: WText.label.copyWith(fontWeight: FontWeight.w400)),
            const SizedBox(height: WSize.gap1),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.star, color: WColors.sun, size: r.cards.length > 3 ? 22 : 30),
              const SizedBox(width: 4),
              Text('${r.familyStars}',
                  key: const ValueKey('pond-stars'), style: r.cards.length > 3 ? WText.number.copyWith(fontSize: 22) : WText.number),
              const SizedBox(width: 8),
              Text(alone ? 'stars together' : "the family's stars",
                  style: WText.bodyBold),
            ]),
          ]),
        ),
        const SizedBox(height: WSize.gap1),
        for (var i = 0; i < r.cards.length; i++)
          _Pop(
            delay: Duration(milliseconds: 350 * i),
            reduce: ref.watch(settingsProvider).reduceMotion,
            child: _personCard(
                r.cards[i],
                names[r.cards[i].player] ?? 'Someone',
                r.cards[i].player == me,
                r.cards.length > 3),
          ),
        if (r.surpriseWord != null)
          _funLine(
              '${names[r.surprisePlayer] == 'You' ? 'You' : names[r.surprisePlayer] ?? 'Someone'} found '
              '${r.surpriseWord}. ${r.surprisePlayer == me ? "Nobody else saw it!" : 'Nobody else saw it!'}',
              r.surpriseWord!,
              r.cards.length > 3),
        if (r.missedWord != null)
          _funLine('A word nobody picked: ${r.missedWord}', r.missedWord!,
              r.cards.length > 3),
        if (_coins > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('+$_coins coins',
                key: const ValueKey('pond-coins'),
                textAlign: TextAlign.center,
                style: WText.bodyBold.copyWith(color: WColors.grass)),
          ),
        const SizedBox(height: WSize.gap1),
        if (FairGame.pond.isOpen)
          ChunkyButton(
          key: const ValueKey('pond-another'),
          label: 'Another pond with Mr. W',
          expand: true,
          onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                  builder: (_) => const DuckPondScreen(extra: true))),
        ),
        const SizedBox(height: WSize.gap1),
        ChunkyButton(
          key: const ValueKey('pond-back'),
          label: 'Back to the fair',
          kind: ChunkyKind.secondary,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _funLine(String text, String word, bool compact) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: GestureDetector(
          onTap: () => _meaning(word),
          behavior: HitTestBehavior.opaque,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 20 : 44),
            child: Center(
                child: Text(text,
                    textAlign: TextAlign.center, style: WText.bodyBold)),
          ),
        ),
      );

  Widget _personCard(PondCard c, String name, bool mine, bool compact) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: ChunkyCard(
          key: ValueKey('pond-card-${c.player}'),
          padding: EdgeInsets.symmetric(
              horizontal: WSize.gap2, vertical: compact ? 2 : WSize.gap1),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: WText.bodyBold)),
              const Icon(Icons.star, color: WColors.sun, size: 20),
              const SizedBox(width: 2),
              Text('${c.stars}', style: WText.button),
            ]),
            SizedBox(height: compact ? 2 : 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final chip in c.chips) _resultChip(chip, mine, compact)
            ]),
          ]),
        ),
      );

  Widget _resultChip(PondChip chip, bool mine, bool compact) => GestureDetector(
        key: ValueKey('chip-${chip.word}'),
        onTap: () => _meaning(chip.word),
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 32 : 44),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: chip.gold ? WColors.sun : WColors.tile,
            borderRadius: BorderRadius.circular(WSize.radiusButton),
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          ),
          child: Center(
              widthFactor: 1,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (chip.gold)
                  const Icon(Icons.star, size: 16, color: WColors.ink),
                if (chip.gold) const SizedBox(width: 2),
                Text(chip.word,
                    style: WText.button.copyWith(color: WColors.ink)),
                if (chip.gold && chip.soFar && mine)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text('only you so far',
                        style: WText.label.copyWith(color: WColors.ink)),
                  ),
              ])),
        ),
      );
}

/// "Nana has picked", "Nana and Sam have picked", "Nobody has picked yet".
String pickedLine(List<String> names) {
  if (names.isEmpty) return 'Nobody has picked yet';
  if (names.length == 1) return '${names.first} has picked';
  if (names.length == 2) return '${names[0]} and ${names[1]} have picked';
  return '${names.length} have picked';
}

/// A cream letter tile for a duck or a word.
class PondTile extends StatelessWidget {
  const PondTile(
      {super.key, required this.letter, required this.size, this.glow = false});
  final String letter;
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: glow ? WColors.sun : WColors.tile,
          borderRadius: BorderRadius.circular(size * 0.24),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          boxShadow: glow
              ? const [
                  BoxShadow(color: WColors.sun, blurRadius: 12, spreadRadius: 3)
                ]
              : null,
        ),
        // Tiles never grow with text size.
        child: MediaQuery(
          data:
              MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
          child: Text(letter,
              style: TextStyle(
                  fontFamily: WFonts.display,
                  fontSize: size * 0.58,
                  color: WColors.ink)),
        ),
      );
}

/// A card that pops in a moment after the page opens, so the reveal builds up
/// one person at a time. Shown at once with Reduce motion and under tests.
class _Pop extends StatefulWidget {
  const _Pop({required this.delay, required this.reduce, required this.child});
  final Duration delay;
  final bool reduce;
  final Widget child;

  @override
  State<_Pop> createState() => _PopState();
}

class _PopState extends State<_Pop> {
  bool _shown = false;

  bool get _instant =>
      widget.reduce || Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    if (_instant) {
      _shown = true;
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) setState(() => _shown = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_instant) return widget.child;
    return AnimatedOpacity(
      opacity: _shown ? 1 : 0,
      duration: const Duration(milliseconds: 250),
      child: AnimatedScale(
        scale: _shown ? 1 : 0.9,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
