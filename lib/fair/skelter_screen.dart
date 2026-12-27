import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/definition_service.dart';
import '../online/family_online_controller.dart';
import '../players/players.dart';
import '../screens/players_screens.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import 'carnival.dart';
import 'fair_homes.dart';
import 'fair_controller.dart';
import 'fair_widgets.dart';
import 'helter_skelter.dart';
import '../ui/loading_screen.dart';

// Helter Skelter (spec-28 LF5-LF6): a word slide the family goes down together.
// Tap a letter of the last word, tap a new letter, and slide down with the new
// word. Every step changes exactly one letter and must be a real word. No timer;
// nothing is typed; a refused word costs nothing.

const String _kAZ = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

const List<Color> _kPins = [WColors.sky, WColors.coral, WColors.leaf, WColors.lilac, WColors.sun];

/// Everyone's own colour where the family is known, so a pin matches their
/// picture and their village.
Color _pinColor(String who, Map<String, Color> colors) =>
    who == kMrWSeat ? WColors.lilac : colors[who] ?? _kPins[who.hashCode.abs() % _kPins.length];

String _ordinal(int n) => switch (n) { 1 => '1st', 2 => '2nd', 3 => '3rd', _ => '${n}th' };

/// "A to O": the letter that changed between two words.
String changeNote(String before, String after) {
  final i = changedIndex(before, after);
  return i < 0 ? '' : '${before[i]} to ${after[i]}';
}

/// The slide in play, or [Slide] finished and its end page.
class SkelterScreen extends ConsumerStatefulWidget {
  const SkelterScreen({super.key});

  @override
  ConsumerState<SkelterScreen> createState() => _SkelterScreenState();
}

class _SkelterScreenState extends ConsumerState<SkelterScreen> {
  SkelterData? _data;
  WordLevel _level = WordLevel.wordsmith;
  int? _pos; // the lifted tile
  String? _letter; // the new letter at _pos
  String? _message;
  bool _good = false;
  int _hintStage = 0;
  String? _hintFor;
  SkelterHint? _hint;
  int _coins = 0;
  bool _thinking = false;
  bool _paid = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await ref.read(fairProvider.notifier).ready;
    await ref.read(fairPhoneSlideProvider.notifier).ready;
    await ref.read(settingsProvider.notifier).ready;
    await ref.read(playersProvider.notifier).ready;
    final data = await ref.read(skelterDataProvider.future);
    if (!mounted) return;
    setState(() {
      _data = data;
      _level = ref.read(settingsProvider).wordLevel;
    });
    var slide = ref.read(skelterTableProvider).slide;
    if (slide == null) {
      await _startNext();
      slide = ref.read(skelterTableProvider).slide;
    }
    if (slide == null || !mounted) return;
    if (slide.done) {
      await _pay(slide);
    } else {
      _maybeMrW();
    }
  }

  Future<void> _startNext() async {
    final data = _data!;
    final table = ref.read(skelterTableProvider);
    final size = slideSizeFor(await _levelsFor(table));
    final graph = data.graph(size.letters);
    final rng = Random();
    final id = ref.read(skelterActionsProvider).newId();
    var fresh = newSlide(graph, size.par, data.ends[size.letters]!, table.recent.toSet(), rng, id: id);
    fresh ??= newSlide(graph, size.par, data.ends[size.letters]!, const {}, rng, id: id);
    if (fresh == null) return;
    await ref.read(skelterActionsProvider).startNext(fresh);
    if (!mounted) return;
    setState(() {
      _pos = null;
      _letter = null;
      _message = null;
      _hintStage = 0;
      _hint = null;
      _hintFor = null;
      _coins = 0;
      _paid = false;
    });
  }

  /// The levels that set a new slide's size: yours with Mr. W, everyone on
  /// this phone's otherwise (read when the slide starts).
  Future<List<WordLevel>> _levelsFor(SkelterTable table) async {
    if (table.mode == SkelterMode.online) {
      final members = ref.read(familyOnlineProvider).family?.members ?? const [];
      return [for (final m in members) m.level];
    }
    if (table.mode != SkelterMode.phone) return [_level];
    final players = ref.read(playersProvider);
    return [
      for (final p in players.players)
        p.id == players.currentId ? _level : (await savedWordLevelOf(p)) ?? WordLevel.wordsmith,
    ];
  }

  /// The player the phone is passed to: the next one after you.
  Player? _passTo() {
    final players = ref.read(playersProvider);
    if (players.players.length < 2) return null;
    final i = players.players.indexWhere((p) => p.id == players.currentId);
    return players.players[(i + 1) % players.players.length];
  }

  // --- the working word ---

  String _working(Slide slide) {
    final last = slide.lastWord;
    if (_pos == null || _letter == null) return last;
    return last.substring(0, _pos!) + _letter! + last.substring(_pos! + 1);
  }

  void _tapTile(Slide slide, int i) {
    if (slide.done || _thinking) return;
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.tap);
    setState(() {
      if (_pos == i) {
        _pos = null;
        _letter = null;
      } else {
        _pos = i;
        _letter = null;
      }
      _message = null;
    });
  }

  void _tapKey(Slide slide, String c) {
    if (slide.done || _thinking) return;
    if (_pos == null) {
      setState(() {
        _good = false;
        _message = 'Tap a letter of ${slide.lastWord} first.';
      });
      return;
    }
    playSfx(context, Sfx.tap);
    setState(() {
      _letter = c == slide.lastWord[_pos!] ? null : c;
      _message = null;
    });
  }

  /// What to say about the working word, and whether it can be slid down with.
  ({String? text, bool good, bool ok}) _eval(Slide slide, SkelterGraph g) {
    final w = _working(slide);
    if (w == slide.lastWord) return (text: null, good: false, ok: false);
    if (!g.all.contains(w)) return (text: "That isn't a word we know.", good: false, ok: false);
    if (slide.used.contains(w)) return (text: '$w is already on the slide.', good: false, ok: false);
    final n = g.stepsTo(w, slide.bottom);
    if (n == null) return (text: '$w is a long way from ${slide.bottom}.', good: false, ok: true);
    if (n == 0) return (text: 'That is the last word. Slide down!', good: true, ok: true);
    final before = g.stepsTo(slide.lastWord, slide.bottom) ?? n;
    final left = '$n ${n == 1 ? 'step' : 'steps'} to go.';
    return switch (feelOf(before, n)) {
      SkelterFeel.closer => (text: 'Closer! $left', good: true, ok: true),
      SkelterFeel.same => (text: 'Good word. $left', good: true, ok: true),
      SkelterFeel.farther => (text: 'A bit farther away. $left', good: true, ok: true),
    };
  }

  Future<void> _slideDown() async {
    final table = ref.read(skelterTableProvider);
    final slide = table.slide!;
    final g = _data!.graph(slide.letters);
    final word = _working(slide);
    final r = addStep(slide, word, table.me, DateTime.now(), g);
    if (r.ok) unawaited(recordFairPlay(FairGame.slide));
    if (!r.ok) {
      HapticFeedback.mediumImpact();
      setState(() {
        _good = false;
        _message = switch (r.refusal!) {
          SkelterRefusal.notAWord => "That isn't a word we know.",
          SkelterRefusal.notOneLetter => 'Change just one letter.',
          SkelterRefusal.alreadyOnSlide => '$word is already on the slide.',
          SkelterRefusal.twoInARow => 'Wait for someone else to add a step.',
          SkelterRefusal.finished => 'This slide is finished.',
        };
      });
      return;
    }
    final next = r.slide!;
    final saved = await ref.read(skelterActionsProvider).step(next);
    if (!mounted) return;
    if (!saved) {
      // Somebody stepped first: the slide shows their step now.
      HapticFeedback.mediumImpact();
      setState(() {
        _pos = null;
        _letter = null;
        _good = false;
        _message = 'Someone just added a step. Have another look!';
      });
      return;
    }
    playSfx(context, next.done ? Sfx.reward : Sfx.word);
    setState(() {
      _pos = null;
      _letter = null;
      _hintStage = 0;
      _hint = null;
      _hintFor = null;
      _good = true;
      _message = next.done
          ? null
          : table.withMrW
              ? 'Your step is on the slide.'
              : 'Your step is on the slide. ${_othersLine(table, next)} can go next.';
    });
    if (next.done) {
      await _pay(next);
    } else {
      _maybeMrW();
    }
  }

  String _othersLine(SkelterTable table, Slide slide) {
    final names = [
      for (final e in table.names.entries)
        if (e.key != table.me && e.key != kMrWSeat) e.value
    ];
    return switch (names.length) {
      0 => 'Someone else',
      1 => names.first,
      2 => '${names.first} or ${names.last}',
      _ => 'Anyone else',
    };
  }

  // --- Mr. W ---

  void _maybeMrW() {
    final table = ref.read(skelterTableProvider);
    final slide = table.slide;
    if (!table.withMrW || slide == null || slide.done || _thinking) return;
    if (slide.steps.isEmpty || slide.steps.last.by == kMrWSeat) return;
    _mrWTurn();
  }

  Future<void> _mrWTurn() async {
    setState(() {
      _thinking = true;
      _message = 'Mr. W is thinking…';
      _good = true;
    });
    final reduce = ref.read(settingsProvider).reduceMotion;
    await Future<void>.delayed(Duration(milliseconds: reduce ? 200 : 900));
    if (!mounted) return;
    final table = ref.read(skelterTableProvider);
    final slide = table.slide!;
    final g = _data!.graph(slide.letters);
    final w = mrWStep(slide, g, Random());
    if (w == null) {
      setState(() => _thinking = false);
      return;
    }
    final r = addStep(slide, w, kMrWSeat, DateTime.now(), g);
    if (!r.ok) {
      setState(() => _thinking = false);
      return;
    }
    await ref.read(skelterActionsProvider).step(r.slide!);
    if (!mounted) return;
    playSfx(context, r.slide!.done ? Sfx.reward : Sfx.word);
    setState(() {
      _thinking = false;
      _message = r.slide!.done ? null : 'Mr. W added $w.';
    });
    if (r.slide!.done) await _pay(r.slide!);
  }

  // --- the end ---

  Future<void> _pay(Slide slide) async {
    if (_paid || !slide.done) return;
    _paid = true;
    final table = ref.read(skelterTableProvider);
    final fair = ref.read(fairProvider.notifier);
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    var coins = 0;
    if (slide.players.contains(table.me)) {
      coins = await fair.claimSlide(slide.id, withMrW: table.withMrW, now: DateTime.now());
      // Paid before the page says so.
      if (coins > 0) portfolio.addPlayReward(coins);
    }
    await fair.markSlideSeen(slide.id);
    if (!mounted) return;
    if (coins > 0) playSfx(context, Sfx.coin);
    setState(() => _coins = coins);
  }

  // --- hints ---

  Future<void> _giveHint(Slide slide) async {
    final g = _data!.graph(slide.letters);
    final key = '${slide.id}:${slide.steps.length}';
    if (_hintFor != key) {
      _hint = hint(slide, g);
      _hintFor = key;
      _hintStage = 0;
    }
    final h = _hint;
    if (h == null) {
      setState(() {
        _good = false;
        _message = 'No hint just now. Any real word one letter away is fine.';
      });
      return;
    }
    // spec-44 B: with the Tower built, the first Hint shows the closer word.
    if (_hintStage == 0 && !hasFairHome(ref, FairGame.slide)) {
      setState(() {
        _hintStage = 1;
        _good = true;
        _pos = null;
        _letter = null;
        _message = 'Try changing the ${_ordinal(h.index + 1)} letter.';
      });
    } else {
      final meaning = await ref.read(definitionServiceProvider).getDefinition(h.word);
      if (!mounted) return;
      setState(() {
        _hintStage = 2;
        _good = true;
        _message = 'Try ${h.word}${meaning == null ? '' : ': $meaning'}';
      });
    }
  }

  Future<void> _meaning(String word) => showWordMeaning(context, ref, word);

  // --- build ---

  // Someone else's step arrived while this page was open: say so, and start
  // your own afresh from their word.
  void _theyStepped(Slide? before, SkelterTable now) {
    final slide = now.slide;
    if (now.withMrW || slide == null || slide.done || before?.id != slide.id) return;
    if (slide.steps.length <= before!.steps.length || slide.steps.last.by == now.me) return;
    playSfx(context, Sfx.word);
    setState(() {
      _pos = null;
      _letter = null;
      _hintStage = 0;
      _hint = null;
      _hintFor = null;
      _good = true;
      _message = '${now.nameOf(slide.steps.last.by)} slid down to ${slide.lastWord}. Your turn!';
    });
  }

  @override
  Widget build(BuildContext context) {
    final table = ref.watch(skelterTableProvider);
    final slide = table.slide;
    ref.listen(skelterTableProvider, (before, now) => _theyStepped(before?.slide, now));
    // Someone else finished it while this page was open: collect now.
    if (slide != null && slide.done && !_paid && _data != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pay(slide);
      });
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.skyTint,
        body: CarnivalSea(
          horizon: 0.24,
          child: SafeArea(
            child: slide == null || _data == null
                ? Column(children: [const FairHeader('Helter Skelter'), const Expanded(child: WordlerLoading())])
                : Column(
                    children: [
                      const FairHeader('Helter Skelter'),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, box) => SingleChildScrollView(
                            key: const ValueKey('skelter-scroll'),
                            padding: const EdgeInsets.symmetric(horizontal: WSize.gap2),
                            child: slide.done
                                ? _end(table, slide)
                                : _myStep(table, slide)
                                    ? _playing(table, slide, box.maxHeight)
                                    : _waiting(table, slide),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(WSize.gap2, WSize.gap1, WSize.gap2, WSize.gap2),
                        child: Row(
                          children: slide.done
                              ? _endButtons()
                              : _myStep(table, slide)
                                  ? _buttons(table, slide)
                                  : _waitButtons(table),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _tower(double height) => Center(child: Image.asset(kTowerPicture, height: height, excludeFromSemantics: true));

  // --- the slide so far ---

  Widget _chip(String word, {String? by, String? name, bool question = false, bool dashed = false}) {
    final face = question ? WColors.sun : (dashed ? WColors.paper : WColors.tile);
    final inner = Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(WSize.radiusButton),
        border: dashed ? null : Border.all(color: WColors.ink, width: WSize.outlineSmall),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (by != null) ...[
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: _pinColor(by, ref.watch(pinColorsProvider)),
                shape: BoxShape.circle,
                border: Border.all(color: WColors.ink)),
            child: Text((name ?? '?').characters.first.toUpperCase(),
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: WColors.ink)),
          ),
          const SizedBox(width: 4),
        ],
        Text(word, style: WText.button.copyWith(fontSize: 16, color: WColors.ink)),
      ]),
    );
    return dashed ? CustomPaint(painter: _DashedRRect(), child: inner) : inner;
  }

  /// The way down so far, in one line: the top word, the last steps, the step
  /// being made, and the word to reach.
  Widget _slideRow(SkelterTable table, Slide slide) {
    final steps = slide.steps;
    final shown = steps.length > 2 ? steps.sublist(steps.length - 2) : steps;
    final chips = [
      if (steps.length > 2) const Icon(Icons.more_horiz, color: WColors.ink) else _chip(slide.top),
      for (final s in shown) _chip(s.word, by: s.by, name: table.nameOf(s.by)),
      if (!slide.done) _chip('?', question: true),
      _chip(slide.bottom, dashed: true),
    ];
    return MediaQuery.withNoTextScaling(
      child: FittedBox(
        key: const ValueKey('skelter-row'),
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, c) in chips.indexed) ...[
            if (i > 0) const Icon(Icons.chevron_right, size: 20, color: WColors.ink),
            c,
          ],
        ]),
      ),
    );
  }

  // --- playing ---

  bool _canStep(SkelterTable table, Slide slide) => slide.canStep(table.me, DateTime.now()) && !_thinking;

  bool _myStep(SkelterTable table, Slide slide) => table.withMrW || _canStep(table, slide);

  List<Widget> _buttons(SkelterTable table, Slide slide) {
    final e = _eval(slide, _data!.graph(slide.letters));
    return [
      ChunkyIconButton(
        key: const ValueKey('skelter-hint'),
        icon: Icons.lightbulb,
        tooltip: 'Hint',
        onPressed: _thinking ? null : () => _giveHint(slide),
      ),
      const SizedBox(width: WSize.gap2),
      Expanded(
        child: ChunkyButton(
          key: const ValueKey('skelter-slide'),
          label: 'Slide down',
          size: ChunkySize.big,
          expand: true,
          onPressed: e.ok && _canStep(table, slide) ? _slideDown : null,
        ),
      ),
    ];
  }

  Widget _playing(SkelterTable table, Slide slide, double height) {
    final g = _data!.graph(slide.letters);
    final working = _working(slide);
    final e = _eval(slide, g);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final still = ref.watch(settingsProvider).reduceMotion;
    return LayoutBuilder(builder: (context, box) {
      final inner = box.maxWidth - WSize.gap2 * 2 - 12;
      // The keys are as big as the page allows, and the tower fills what is
      // left: nothing scrolls while you play.
      const tile = 60.0;
      final fixed = 24 * 1.25 * scale + 34 + (tile + 12) + 16 * 1.2 * 2 * scale + 8 + 4 * 8 + 18;
      final key = min(46.0, min((inner - 6 * 5) / 7, (height - fixed) / 4 - 5)).clamp(30.0, 46.0);
      final tower = height - fixed - 4 * (key + 5) - 14;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tower >= 90) ...[_tower(min(tower, 260)), const SizedBox(height: WSize.gap1)],
          ChunkyCard(
            padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FittedBox(
                  key: const ValueKey('skelter-instruction'),
                  fit: BoxFit.scaleDown,
                  child: Text('Turn ${slide.top} into ${slide.bottom}', style: WText.heading.copyWith(fontSize: 24)),
                ),
                const SizedBox(height: WSize.gap1),
                Center(child: _slideRow(table, slide)),
                SizedBox(
                  height: tile + 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < slide.letters; i++)
                        GestureDetector(
                          key: ValueKey('skelter-tile-$i'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _tapTile(slide, i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: AnimatedContainer(
                              duration: still ? Duration.zero : const Duration(milliseconds: 140),
                              transform: Matrix4.translationValues(0, _pos == i ? -6 : 0, 0),
                              child: SkelterTile(
                                letter: working[i],
                                size: tile,
                                lifted: _pos == i,
                                changed: _pos == i && _letter != null,
                                matches: !(_pos == i) && working[i] == slide.bottom[i],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                FitLines(
                  _message ?? e.text ?? (_pos == null ? 'Tap a letter to change it.' : 'Now tap the new letter.'),
                  key: const ValueKey('skelter-message'),
                  style: WText.bodyBold.copyWith(
                      fontSize: 16,
                      height: 1.2,
                      color: (_message != null ? _good : (e.text == null || e.good)) ? WColors.ink : WColors.brick),
                ),
                _keys(slide, key),
              ],
            ),
          ),
        ],
      );
    });
  }

  /// You added the last step: the slide waits for someone else.
  Widget _waiting(SkelterTable table, Slide slide) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _tower(240),
          const SizedBox(height: WSize.gap1),
          ChunkyCard(
            child: Column(children: [
              _slideRow(table, slide),
              const SizedBox(height: WSize.gap2),
              Text(
                _message ?? 'Good step! ${_othersLine(table, slide)} can go next.',
                key: const ValueKey('skelter-message'),
                textAlign: TextAlign.center,
                style: WText.bodyBold,
              ),
            ]),
          ),
        ],
      );

  List<Widget> _waitButtons(SkelterTable table) {
    final pass = table.mode == SkelterMode.phone ? _passTo() : null;
    return [
      Expanded(
        child: ChunkyButton(
          key: ValueKey(pass == null ? 'skelter-back-fair' : 'skelter-later'),
          label: pass == null ? 'Done' : 'Later',
          kind: pass == null ? ChunkyKind.primary : ChunkyKind.secondary,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      if (pass != null) ...[
        const SizedBox(width: WSize.gap2),
        Expanded(
          flex: 2,
          child: ChunkyButton(
            key: const ValueKey('skelter-pass'),
            label: 'Pass to ${pass.name}',
            expand: true,
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: pass))),
          ),
        ),
      ],
    ];
  }

  Widget _keys(Slide slide, double size) => Column(children: [
        for (var start = 0; start < _kAZ.length; start += 7)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = start; i < min(start + 7, _kAZ.length); i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: GestureDetector(
                      key: ValueKey('skelter-key-${_kAZ[i]}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _tapKey(slide, _kAZ[i]),
                      child: Semantics(
                        button: true,
                        label: _kAZ[i],
                        child: ExcludeSemantics(
                          child: Opacity(
                            opacity: _pos == null ? 0.45 : 1,
                            child: SkelterTile(letter: _kAZ[i], size: size, key_: true),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ]);

  // --- down together ---

  Widget _end(SkelterTable table, Slide slide) {
    final stars = starsFor(slide);
    final n = slide.steps.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChunkyCard(
          padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap1),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Down together!',
                key: const ValueKey('skelter-headline'),
                textAlign: TextAlign.center,
                style: WText.heading.copyWith(fontSize: 26)),
            const SizedBox(height: 2),
            Row(key: const ValueKey('skelter-stars'), mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                Icon(i < stars ? Icons.star : Icons.star_border,
                    size: 40,
                    color: i < stars ? WColors.sun : WColors.muted,
                    semanticLabel: i == 0 ? '$stars ${stars == 1 ? 'star' : 'stars'}' : null),
            ]),
            Text(
                stars == 3
                    ? '$n ${n == 1 ? 'step' : 'steps'}. That is the best there is!'
                    : '$n steps. ${slide.par} would be 3 stars.',
                key: const ValueKey('skelter-steps'),
                textAlign: TextAlign.center,
                style: WText.bodyBold),
            if (_coins > 0)
              Text('+$_coins coins',
                  key: const ValueKey('skelter-coins'), textAlign: TextAlign.center, style: WText.bodyBold),
          ]),
        ),
        const SizedBox(height: WSize.gap1),
        ChunkyCard(
          padding: const EdgeInsets.symmetric(horizontal: WSize.gap2, vertical: WSize.gap1),
          child: Column(children: [
            _line(slide.top, 'start', ''),
            for (var i = 0; i < slide.steps.length; i++)
              _line(slide.steps[i].word, table.nameOf(slide.steps[i].by),
                  changeNote(i == 0 ? slide.top : slide.steps[i - 1].word, slide.steps[i].word),
                  by: slide.steps[i].by),
          ]),
        ),
      ],
    );
  }

  List<Widget> _endButtons() => [
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('skelter-back'),
            label: 'Done',
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        const SizedBox(width: WSize.gap2),
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('skelter-next'),
            label: 'Next slide',
            expand: true,
            onPressed: _startNext,
          ),
        ),
      ];

  Widget _line(String word, String who, String change, {String? by}) => InkWell(
        key: ValueKey('line-$word'),
        onTap: () => _meaning(word),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 70, child: Text(word, style: WText.button.copyWith(fontSize: 18, color: WColors.ink))),
            if (by != null) ...[
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                    color: _pinColor(by, ref.watch(pinColorsProvider)),
                    shape: BoxShape.circle,
                    border: Border.all(color: WColors.ink)),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(child: Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.label)),
            Text(change, style: WText.label.copyWith(color: WColors.ink)),
          ]),
        ),
      );
}

/// A letter tile: the word's letters (big, can lift, can be green when they
/// already match the bottom word) and the A-Z keys (small).
class SkelterTile extends StatelessWidget {
  const SkelterTile({
    super.key,
    required this.letter,
    required this.size,
    this.lifted = false,
    this.changed = false,
    this.matches = false,
    this.key_ = false,
  });
  final String letter;
  final double size;
  final bool lifted;
  final bool changed;
  final bool matches;

  /// A key of the A-Z pad: a plainer, flatter tile.
  final bool key_;

  @override
  Widget build(BuildContext context) {
    final face = matches
        ? WColors.grass
        : changed
            ? WColors.tileGlow
            : (key_ ? WColors.card : WColors.tile);
    final ink = matches ? WColors.white : WColors.ink;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(size * 0.2),
        border: Border.all(color: lifted ? WColors.sun : WColors.ink, width: lifted ? 3 : WSize.outlineSmall),
        boxShadow: lifted ? const [BoxShadow(color: WColors.sun, blurRadius: 8, spreadRadius: 1)] : null,
      ),
      // The tick sits in the tile's corner, not on its letter.
      child: Stack(alignment: Alignment.center, fit: StackFit.expand, children: [
        // Tiles never grow with text size.
        Center(
            child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
          child: Text(letter, style: TextStyle(fontFamily: WFonts.display, fontSize: size * 0.56, color: ink)),
        )),
        if (matches) Positioned(top: 1, right: 1, child: Icon(Icons.check, size: size * 0.24, color: WColors.white)),
      ]),
    );
  }
}

class _DashedRRect extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(WSize.radiusButton)));
    final paint = Paint()
      ..color = WColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = WSize.outlineSmall;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, min(d + 5, m.length)), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
