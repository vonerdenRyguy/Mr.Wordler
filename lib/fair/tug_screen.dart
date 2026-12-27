import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/letter_tile.dart';
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../screens/players_screens.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import 'carnival.dart';
import 'fair_homes.dart';
import '../ui/wordler_dialog.dart';
import '../ui/wordler_scaffold.dart';
import 'fair_controller.dart';
import 'fair_widgets.dart';
import 'play_scenes.dart';
import 'tug_of_words.dart';
import '../ui/loading_screen.dart';

// Tug of Words (spec-25b, boards TW6-TW9): plain cards, letter tiles and nine
// squares of rope. Tap Start and a countdown runs; spell as many words as you
// can from the same 7 letters. Whoever plays second sees the first player's
// pulls arrive on the rope as they happened. Your end of the rope is always
// on the right.

/// Who the match is with.
enum TugWith { mrW, phone, online }

/// Said when a round can't be sent.
const _noReach = "Couldn't reach the family just now. Your words are kept; try again.";

const _mrWName = 'Mr. W';

/// Starts (or reopens) your match with Mr. W: its id. His round is played
/// already and shows on the rope as a replay while you play.
Future<String> startTugWithMrW(WidgetRef ref, {bool theyStart = false}) async {
  final rules = await ref.read(tugRulesProvider.future);
  final level = ref.read(settingsProvider).wordLevel;
  final me = ref.read(playersProvider).current;
  final now = DateTime.now();
  final game = await ref.read(fairProvider.notifier).startTugWithMrW(
        rules.dealWithMrW(
          'tw${now.millisecondsSinceEpoch}',
          [
            TugSeat(id: me.id, name: me.name, colorIndex: me.colorIndex, level: level),
            TugSeat(id: '', name: _mrWName, level: level),
          ],
          Random(now.microsecondsSinceEpoch),
          now: now.millisecondsSinceEpoch,
        ),
      );
  return game.id;
}

/// Starts (or reopens) your match with [partner], another player of this
/// phone: its id. Each seat keeps the level it has now. [theyStart] has the
/// partner play first.
Future<String> startTugWithPlayer(WidgetRef ref, Player partner, {bool theyStart = false}) async {
  final rules = await ref.read(tugRulesProvider.future);
  final mine = ref.read(settingsProvider).wordLevel;
  final me = ref.read(playersProvider).current;
  final prefs = await SharedPreferences.getInstance();
  final theirs =
      wordLevelFromName(prefs.getString('${partner.prefix}${SettingsController.wordLevelKey}')) ?? WordLevel.wordsmith;
  final now = DateTime.now();
  final tug = await ref.read(fairPhoneTugProvider.notifier).start(
        rules.deal(
          'tf${now.millisecondsSinceEpoch}',
          [
            TugSeat(id: me.id, name: me.name, colorIndex: me.colorIndex, level: mine),
            TugSeat(id: partner.id, name: partner.name, colorIndex: partner.colorIndex, level: theirs),
          ],
          Random(now.microsecondsSinceEpoch),
          first: theyStart ? 1 : 0,
          now: now.millisecondsSinceEpoch,
        ),
      );
  return tug.id;
}

/// Starts (or reopens) your match with [partner], a member of your online
/// family: its id, or null when the family can't be reached. [theyStart] has
/// the partner play first.
Future<String?> startTugOnline(WidgetRef ref, OnlineMember partner, {bool theyStart = false}) async {
  final rules = await ref.read(tugRulesProvider.future);
  final mine = ref.read(settingsProvider).wordLevel;
  final uid = ref.read(familyOnlineProvider).account?.uid;
  if (uid == null) return null;
  final tug = await ref.read(familyOnlineProvider.notifier).startTug(
        partner.uid,
        (id) => rules.deal(
          id,
          [TugSeat(id: uid, level: mine), TugSeat(id: partner.uid, level: partner.level)],
          Random(DateTime.now().microsecondsSinceEpoch),
          first: theyStart ? 1 : 0,
        ),
      );
  return tug?.id;
}

Future<void> openTug(BuildContext context, String id, [TugWith kind = TugWith.mrW]) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TugScreen(tugId: id, kind: kind)));

/// "1 pull", "2 pulls".
String _pulls(int n) => n == 1 ? '1 pull' : '$n pulls';

/// "1:05".
String _clock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

enum _Phase { ready, running, paused }

class TugScreen extends ConsumerStatefulWidget {
  const TugScreen({super.key, required this.tugId, this.kind = TugWith.mrW, this.random});

  final String tugId;
  final TugWith kind;

  /// For tests.
  final Random? random;

  @override
  ConsumerState<TugScreen> createState() => _TugScreenState();
}

class _TugScreenState extends ConsumerState<TugScreen> with WidgetsBindingObserver {
  late final Random _random = widget.random ?? Random();

  /// Places in the letters, in the order they were tapped.
  final List<int> _picked = [];

  /// The order the 7 tiles are shown in (Shuffle moves them).
  final List<int> _order = List.generate(kTugHand, (i) => i);
  String? _note;
  int _hintStep = 0;
  int? _hintTile;

  // The round you are playing.
  _Phase _phase = _Phase.ready;
  Timer? _timer;
  int _ms = 0;
  final List<TugPlay> _plays = [];
  int _theirSeen = 0;
  String? _flash;
  int _flashUntil = 0;

  bool _saving = false;
  bool _finished = false;
  bool _justEnded = false;

  /// What the finished match paid you; null until it has.
  int? _coins;

  /// The finished match, still shown after it has paid and left the save.
  TugGame? _doneGame;

  /// Your seat, kept so a finished match that has left the save still shows.
  int _seat = 0;

  /// An online partner's name, kept if they leave the family.
  String? _onlineName;
  bool _partnerInFamily = true;

  TugWith get _kind => widget.kind;

  TugGame? get _game => switch (_kind) {
        TugWith.mrW => ref.read(fairProvider.notifier).mrWTug(widget.tugId),
        TugWith.phone => ref.read(fairPhoneTugProvider.notifier).byId(widget.tugId)?.game,
        TugWith.online => ref.read(familyOnlineProvider.notifier).tug(widget.tugId)?.game,
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  // A phone call or another app: the clock stops until you are back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _phase == _Phase.running) setState(() => _phase = _Phase.paused);
  }

  // ---- The round ----

  void _start(TugGame g) {
    playSfx(context, Sfx.whoosh);
    setState(() {
      _phase = _Phase.running;
      _ms = 0;
      _plays.clear();
      _picked.clear();
      _note = null;
      _hintStep = 0;
      _hintTile = null;
      _theirSeen = 0;
      _flash = null;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _tick() {
    if (!mounted || _phase != _Phase.running) return;
    final g = _game;
    if (g == null) return;
    setState(() => _ms += 100);
    // What your partner pulled by now, on the replay.
    final theirs = g.pullsAt(1 - _seat, _ms ~/ 1000);
    if (theirs > _theirSeen) {
      _flash = '+${theirs - _theirSeen}';
      _flashUntil = _ms + 2000;
      _theirSeen = theirs;
    } else if (_flash != null && _ms >= _flashUntil) {
      _flash = null;
    }
    if (_ms >= g.clockFor(_seat) * 1000) _endRound(g);
  }

  void _togglePause() => setState(() => _phase = _phase == _Phase.running ? _Phase.paused : _Phase.running);

  Future<void> _endRound(TugGame g) async {
    _timer?.cancel();
    final words = [..._plays];
    setState(() {
      _phase = _Phase.ready;
      _picked.clear();
      _note = null; // the last word's note belongs to the round, not the end screen
      _justEnded = true;
      _saving = true;
    });
    playSfx(context, Sfx.reward);
    final after = await _save(g, words);
    // Your round is played, whether or not theirs is.
    if (after != null) unawaited(recordFairPlay(FairGame.tug));
    if (!mounted) return;
    setState(() => _saving = false);
    if (after != null && after.done) await _finish(after);
  }

  /// Saves your finished round. The match as it is now, or null (with a note)
  /// when it can't be sent.
  Future<TugGame?> _save(TugGame g, List<TugPlay> words) async {
    switch (_kind) {
      case TugWith.mrW:
        final after = g.withRound(_seat, words);
        await ref.read(fairProvider.notifier).updateMrWTug(after);
        return after;
      case TugWith.phone:
        final after = g.withRound(_seat, words, movedAt: DateTime.now().millisecondsSinceEpoch);
        await ref.read(fairPhoneTugProvider.notifier).update(after);
        return after;
      case TugWith.online:
        final saved = await ref.read(familyOnlineProvider.notifier).finishTugRound(widget.tugId, _seat, words);
        if (saved == null && mounted) setState(() => _note = _noReach);
        return saved?.game;
    }
  }

  void _pull(TugRules rules, TugGame g) {
    final letters = g.letters;
    final word = [for (final i in _picked) letters[i]].join();
    final why = rules.refuse(letters, _plays, word);
    if (why != null) {
      setState(() {
        _picked.clear();
        _note = why == TugRefusal.alreadyPlayed
            ? '$word was already played. Try another.'
            : "That isn't a word we know. Try other letters.";
      });
      return;
    }
    final pulls = stepsFor(g.seats[_seat].level, word.length);
    playSfx(context, Sfx.clack);
    setState(() {
      _plays.add(TugPlay(_ms ~/ 1000, word, pulls));
      _picked.clear();
      _note = '$word: ${_pulls(pulls)}.';
      _hintStep = 0;
      _hintTile = null;
    });
  }

  void _hint(TugRules rules, TugGame g) {
    // spec-44 B: with its home built, the first Hint goes straight to step 2.
    final step = min(_hintStep + (_hintStep == 0 && hasFairHome(ref, FairGame.tug) ? 2 : 1), 2);
    final h = rules.hint(g.letters, {for (final p in _plays) p.word}, g.seats[_seat].level);
    final word = h.word;
    setState(() {
      _hintStep = step;
      if (word == null) {
        _note = 'No more words in these letters.';
        return;
      }
      final what =
          h.meaning != null ? 'A word you can make: "${h.meaning}"' : 'You can make a word of ${word.length} letters.';
      _note = step == 1 ? what : '$what It starts with ${word[0]}.';
      if (step == 2) {
        _picked.clear();
        _hintTile = h.tile;
      }
    });
  }

  void _shuffle() => setState(() {
        _order.shuffle(_random);
        _picked.clear();
      });

  Future<void> _confirmLeave() async {
    final wasRunning = _phase == _Phase.running;
    if (wasRunning) setState(() => _phase = _Phase.paused);
    var leave = false;
    await showWordlerDialog<void>(
      context,
      title: 'Leave this round?',
      bodyText: "The clock stops and this round won't count. You can start it again.",
      actions: [
        WordlerDialogAction('Keep playing', () {}),
        WordlerDialogAction('Leave', () => leave = true, kind: ChunkyKind.secondary),
      ],
    );
    if (!mounted) return;
    if (leave) {
      _timer?.cancel();
      setState(() => _phase = _Phase.ready);
      // The round is off, so the page can be left without asking again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    } else if (wasRunning) {
      setState(() => _phase = _Phase.running);
    }
  }

  // ---- Everything else ----

  /// Online, partner away 20 hours (or gone): Mr. W plays their round.
  Future<void> _askMrW(TugRules rules, TugGame g) async {
    if (_saving) return;
    final partner = _partnerName(g);
    final seat = 1 - _seat;
    setState(() {
      _saving = true;
      _note = null;
    });
    final words = rules.mrWRound(g.letters, g.seats[seat].level, _random);
    final saved = await ref.read(familyOnlineProvider.notifier).finishTugRound(widget.tugId, seat, words);
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved == null) {
      setState(() => _note = _noReach);
      return;
    }
    playSfx(context, Sfx.clack);
    final total = words.fold(0, (sum, p) => sum + p.pulls);
    setState(() => _note = "Mr. W played $partner's round: ${_pulls(total)}.");
    if (saved.game.done) await _finish(saved.game);
  }

  /// Pays for the finished match, once.
  Future<void> _finish(TugGame g) async {
    if (_finished) return;
    _finished = true;
    _doneGame = g;
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final me = ref.read(currentPlayerIdProvider);
    final coins = await ref
        .read(fairProvider.notifier)
        .claim(g.id, withMrW: _kind == TugWith.mrW, tug: true, now: DateTime.now());
    unawaited(recordFairPlay(FairGame.tug));
    if (_kind == TugWith.phone) await ref.read(fairPhoneTugProvider.notifier).markPaid(g.id, me);
    // Paid before the end card says so, as everywhere else.
    if (coins > 0) portfolio.addPlayReward(coins);
    if (!mounted) return;
    playSfx(context, Sfx.reward);
    setState(() => _coins = coins);
  }

  Future<void> _meaning(String word) => showWordMeaning(context, ref, word);

  /// Play again: the same partner, and they play first.
  Future<void> _again() async {
    final g = _game ?? _doneGame;
    if (g == null) return;
    final String id;
    switch (_kind) {
      case TugWith.mrW:
        id = await startTugWithMrW(ref, theyStart: true);
      case TugWith.phone:
        final partner = ref.read(playersProvider).byId(g.seats[1 - _seat].id);
        if (partner == null) return;
        id = await startTugWithPlayer(ref, partner, theyStart: true);
      case TugWith.online:
        final member = ref.read(familyOnlineProvider).family?.member(g.seats[1 - _seat].id);
        if (member == null) return;
        final started = await startTugOnline(ref, member, theyStart: true);
        if (started == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Couldn't reach the family just now. Try again in a moment.")),
            );
          }
          return;
        }
        id = started;
    }
    if (!mounted) return;
    await Navigator.of(context)
        .pushReplacement(MaterialPageRoute<void>(builder: (_) => TugScreen(tugId: id, kind: _kind)));
  }

  Player get _me => ref.read(playersProvider).current;

  /// Your partner, in a colour that isn't yours.
  Player _them(TugGame g, String name) {
    final id = g.seats[1 - _seat].id;
    final wanted = switch (_kind) {
      TugWith.mrW => WColors.sun,
      TugWith.phone => ref.read(playersProvider).byId(id)?.color ?? WColors.sun,
      TugWith.online =>
        Player(id: id, name: name, colorIndex: ref.read(familyOnlineProvider).family?.member(id)?.colorIndex ?? 1)
            .color,
    };
    final look = switch (_kind) {
      TugWith.mrW => null,
      TugWith.phone => ref.read(playersProvider).byId(id)?.person.code,
      TugWith.online => ref.read(familyOnlineProvider).family?.member(id)?.look,
    };
    return Player(id: id, name: name, colorIndex: kPlayerColors.indexOf(otherColor(wanted, _me.color)), look: look);
  }

  String _partnerName(TugGame g) {
    final seat = g.seats[1 - _seat];
    return switch (_kind) {
      TugWith.mrW => seat.name,
      TugWith.phone => ref.read(playersProvider).byId(seat.id)?.name ?? seat.name,
      TugWith.online => _onlineName ?? 'Your partner',
    };
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(fairProvider);
    ref.watch(fairPhoneTugProvider);
    ref.watch(playersProvider);
    final rules = ref.watch(tugRulesProvider).valueOrNull;
    final g = _game ?? _doneGame;
    final player = ref.watch(currentPlayerIdProvider);
    final online = ref.watch(familyOnlineProvider);
    final me = _kind == TugWith.online ? (online.account?.uid ?? '') : player;
    if (g != null) {
      // Someone else holding the phone is not a seat of this match: keep the
      // view as it was.
      if (g.seatOf(me) >= 0) _seat = g.seatOf(me);
      if (_kind == TugWith.online) {
        final member = online.family?.member(g.seats[1 - _seat].id);
        _partnerInFamily = member != null;
        _onlineName = member?.name ?? _onlineName;
      }
      // Finished elsewhere (or opened from the fair already finished).
      if (g.done && !_finished) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _finish(g));
      }
    }
    final roundOn = _phase != _Phase.ready;
    // The back arrow and gesture ask first while a round is on.
    return PopScope(
      canPop: !roundOn,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmLeave();
      },
      child: WordlerScaffold(
        title: 'Tug of Words',
        fair: true,
        behind: const CarnivalSea(horizon: 0.24),
        body: rules == null || g == null ? const WordlerLoading() : _body(rules, g),
      ),
    );
  }

  /// The page of the moment, and its buttons, which stay put at the bottom.
  Widget _body(TugRules rules, TugGame g) {
    final seat = _seat;
    final partner = _partnerName(g);
    return LayoutBuilder(builder: (context, box) {
      final (List<Widget> children, List<Widget> buttons) = g.done
          ? (_end(g, seat, partner), _endButtons())
          : g.finished[seat] || g.roundOf != seat
              ? (_over(g, partner), _overButtons(rules, g, partner))
              : _phase == _Phase.ready
                  ? (_ready(g, partner), _readyButtons(g))
                  : (_round(g, partner, box.maxHeight), _roundButtons(rules, g));
      final middle = !g.done && (_phase == _Phase.ready);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, room) => SingleChildScrollView(
              key: const ValueKey('tug-scroll'),
              padding: const EdgeInsets.symmetric(horizontal: WSize.gamePadding),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: room.maxHeight),
                child: Column(
                  mainAxisAlignment: middle ? MainAxisAlignment.center : MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) const SizedBox(height: _gap),
                      children[i],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(WSize.gamePadding, WSize.gap1, WSize.gamePadding, WSize.gap2),
          child: Row(children: [
            for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(width: _gap), b],
          ]),
        ),
      ]);
    });
  }

  static const double _gap = 10;

  bool get _short => MediaQuery.sizeOf(context).height < 700;

  double get _scale => MediaQuery.textScalerOf(context).scale(1);

  // ---- 1. Ready ----

  List<Widget> _ready(TugGame g, String partner) {
    final theyPlayed = _kind != TugWith.mrW && g.finished[1 - _seat];
    return [
      _RopeCard(partner: partner, them: _them(g, partner), me: _me, mine: 0, theirs: 0, showTheirs: false, height: 150),
      _PlainCard(children: [
        Text('Spell words to pull the rope!', style: WText.heading.copyWith(fontSize: 24), textAlign: TextAlign.center),
        Text(
          'Long words pull harder. You have ${g.clockFor(_seat)} seconds.',
          style: WText.body,
          textAlign: TextAlign.center,
        ),
        if (theyPlayed)
          Text(
            '$partner has pulled already. Beat them!',
            key: const ValueKey('tug-ready-note'),
            style: WText.bodyBold,
            textAlign: TextAlign.center,
          ),
      ]),
    ];
  }

  List<Widget> _readyButtons(TugGame g) => [
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('tug-start'),
            label: 'Start',
            size: ChunkySize.big,
            expand: true,
            onPressed: _saving ? null : () => _start(g),
          ),
        ),
      ];

  // ---- 2. Racing ----

  List<Widget> _round(TugGame g, String partner, double height) {
    final seat = _seat;
    final total = g.clockFor(seat);
    final left = max(0, total - (_ms + 999) ~/ 1000);
    final mine = _plays.fold(0, (sum, p) => sum + p.pulls);
    final theirs = g.pullsAt(1 - seat, _ms ~/ 1000);
    final paused = _phase == _Phase.paused;
    final letters = g.letters;
    // Nothing scrolls while the clock runs: the letters take two rows, and the
    // rope grows, only where there is room.
    final text = 78 * _scale;
    final spare = height - 72 - 48 - text - 4 * 62 - 3 * _gap - 44;
    final twoRows = spare > 100;
    final rope = (twoRows ? spare : spare + 62).clamp(84.0, 190.0);
    return [
      Row(children: [
        Text(_clock(left),
            key: const ValueKey('tug-clock'),
            textScaler: TextScaler.noScaling,
            style: WText.title.copyWith(fontSize: 32)),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: 1 - _ms / (total * 1000),
              minHeight: 16,
              color: left <= 10 ? WColors.brick : WColors.grass,
              backgroundColor: WColors.card,
            ),
          ),
        ),
        const SizedBox(width: 10),
        ChunkyIconButton(
          key: const ValueKey('tug-pause'),
          icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          tooltip: paused ? 'Carry on' : 'Pause',
          onPressed: _togglePause,
        ),
      ]),
      _RopeCard(
        partner: partner,
        them: _them(g, partner),
        me: _me,
        mine: mine,
        theirs: theirs,
        flash: _flash,
        showTheirs: g.finished[1 - seat],
        height: rope,
      ),
      if (paused)
        _PlainCard(children: [
          Text('Paused', style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
          const SizedBox(height: WSize.gap2),
          ChunkyButton(label: 'Carry on', expand: true, onPressed: _togglePause),
        ])
      else
        _PlainCard(children: [
          _Tiles(
            count: max(_picked.length, 1),
            builder: (k) => k >= _picked.length
                ? const _EmptySlot()
                : _Tile(
                    key: ValueKey('tug-picked-$k'),
                    letter: letters[_picked[k]],
                    onTap: () => setState(() => _picked.removeAt(k)),
                  ),
          ),
          // Always two lines tall, so nothing jumps; a long hint shrinks to fit.
          FitLines(
            _note ?? (_picked.isEmpty ? 'Tap letters to spell a word.' : ''),
            key: const ValueKey('tug-note'),
            style: WText.body.copyWith(fontSize: 16, height: 1.2),
          ),
          _Tiles(
            count: letters.length,
            rows: twoRows ? 2 : 1,
            builder: (pos) {
              final i = _order[pos];
              return _picked.contains(i)
                  ? const _EmptySlot()
                  : _Tile(
                      key: ValueKey('tug-hand-$i'),
                      letter: letters[i],
                      marked: _hintTile == i,
                      onTap: () {
                        playSfx(context, Sfx.tap);
                        setState(() {
                          _picked.add(i);
                          if (_hintStep == 0) _note = null;
                        });
                      },
                    );
            },
          ),
        ]),
    ];
  }

  List<Widget> _roundButtons(TugRules rules, TugGame g) {
    final paused = _phase == _Phase.paused;
    final pulls = stepsFor(g.seats[_seat].level, _picked.length);
    return [
      ChunkyIconButton(
        key: const ValueKey('tug-hint'),
        icon: Icons.lightbulb,
        tooltip: 'Hint',
        onPressed: paused ? null : () => _hint(rules, g),
      ),
      Expanded(
        child: ChunkyButton(
          key: const ValueKey('tug-pull'),
          label: pulls == 0 ? 'Pull!' : 'Pull +$pulls',
          size: ChunkySize.big,
          expand: true,
          onPressed: pulls == 0 || paused ? null : () => _pull(rules, g),
        ),
      ),
      ChunkyIconButton(
        key: const ValueKey('tug-shuffle'),
        icon: Icons.shuffle_rounded,
        tooltip: 'Mix the letters',
        onPressed: paused ? null : _shuffle,
      ),
    ];
  }

  // ---- 3. Your round is over ----

  /// Mr. W may play for a partner who has been away a day.
  bool _canAskMrW() {
    final tug = _kind == TugWith.online ? ref.read(familyOnlineProvider.notifier).tug(widget.tugId) : null;
    final uid = ref.read(familyOnlineProvider).account?.uid;
    return tug != null &&
        uid != null &&
        tug.mrWCanHelp(uid, DateTime.now(), kMrWHelpsAfter, partnerInFamily: _partnerInFamily);
  }

  List<Widget> _over(TugGame g, String partner) {
    final mine = g.totalOf(_seat);
    final played = g.finished[_seat];
    return [
      _RopeCard(
        partner: partner,
        them: _them(g, partner),
        me: _me,
        mine: mine,
        theirs: 0,
        showTheirs: false,
        height: _short ? 96 : 140,
        headline:
            played ? (_justEnded ? "Time's up! ${_pulls(mine)}" : 'You made ${_pulls(mine)}') : '$partner pulls first',
      ),
      _PlainCard(children: [
        Text(
          _note ?? (played ? "Now it's $partner's turn." : "Then it's your turn."),
          key: const ValueKey('tug-note'),
          style: WText.bodyBold,
          textAlign: TextAlign.center,
        )
      ]),
      if (played) _WordsCard(plays: g.plays[_seat], onWord: _meaning),
    ];
  }

  /// On one phone, pass it or leave it for later.
  List<Widget> _overButtons(TugRules rules, TugGame g, String partner) {
    final next = _kind == TugWith.phone ? ref.read(playersProvider).byId(g.seats[1 - _seat].id) : null;
    final ask = _canAskMrW();
    Widget done(String key, String label, {bool main = false}) => Expanded(
          child: ChunkyButton(
            key: ValueKey(key),
            label: label,
            kind: main ? ChunkyKind.primary : ChunkyKind.secondary,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        );
    return [
      if (next != null) ...[
        done('tug-later', 'Later'),
        Expanded(
          flex: 2,
          child: ChunkyButton(
            key: const ValueKey('tug-pass'),
            label: 'Pass to $partner',
            expand: true,
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: next))),
          ),
        ),
      ] else
        done('tug-back', 'Done', main: !ask),
      if (ask)
        Expanded(
          flex: 2,
          child: ChunkyButton(
            key: const ValueKey('tug-ask-mrw'),
            label: 'Ask Mr. W to help',
            expand: true,
            onPressed: _saving ? null : () => _askMrW(rules, g),
          ),
        ),
    ];
  }

  // ---- 4. The end ----

  List<Widget> _end(TugGame g, int seat, String partner) {
    final coins = _coins;
    return [
      _RopeCard(
        partner: partner,
        them: _them(g, partner),
        me: _me,
        mine: g.totalOf(seat),
        theirs: g.totalOf(1 - seat),
        showTheirs: true,
        height: _short ? 96 : 140,
        fromMiddle: true,
        headline: g.winner == null
            ? 'Dead even!'
            : g.winner == seat
                ? 'You won!'
                : '$partner won!',
      ),
      if (coins != null)
        _PlainCard(children: [
          Text(
            coins == 0
                ? 'Good match! Just for fun.'
                : _kind == TugWith.mrW
                    ? 'Good match! +$coins coins'
                    : 'Good match! +$coins coins each',
            key: const ValueKey('tug-coins'),
            style: WText.bodyBold,
            textAlign: TextAlign.center,
          )
        ]),
      _WordsCard(plays: g.plays[seat], others: g.plays[1 - seat], partner: partner, onWord: _meaning),
    ];
  }

  List<Widget> _endButtons() => [
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('tug-back'),
            label: 'Done',
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        Expanded(
          child: ChunkyButton(key: const ValueKey('tug-again'), label: 'Play again', expand: true, onPressed: _again),
        ),
      ];
}

class _PlainCard extends StatelessWidget {
  const _PlainCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ChunkyCard(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}

/// The rope with its flag where the lead is, and each side's pulls over its own
/// end: them on the left, you on the right. [showTheirs] is false when the
/// partner hasn't played, so you pull the rope alone.
class _RopeCard extends StatelessWidget {
  const _RopeCard({
    required this.partner,
    required this.them,
    required this.me,
    required this.mine,
    required this.theirs,
    required this.showTheirs,
    required this.height,
    this.flash,
    this.headline,
    this.fromMiddle = false,
  });

  final String partner;
  final Player them, me;
  final int mine;
  final int theirs;
  final bool showTheirs;
  final double height;
  final String? flash;
  final String? headline;
  final bool fromMiddle;

  @override
  Widget build(BuildContext context) {
    final position = ropeSquares(mine - theirs);
    final where = position == 0
        ? 'The flag is in the middle'
        : 'The flag is ${position.abs()} ${position.abs() == 1 ? 'square' : 'squares'} toward ${position > 0 ? 'you' : partner}';
    final total = WText.heading.copyWith(fontSize: 18);
    return _PlainCard(children: [
      if (headline != null) ...[
        Text(headline!,
            key: const ValueKey('tug-headline'),
            style: WText.heading.copyWith(fontSize: 24),
            textAlign: TextAlign.center),
        const SizedBox(height: 4),
      ],
      Row(children: [
        Expanded(
          child: Text(showTheirs ? '$partner $theirs' : partner,
              key: const ValueKey('tug-theirs'), style: total, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        if (flash != null) ...[
          const SizedBox(width: 8),
          Text(flash!, key: const ValueKey('tug-flash'), style: total.copyWith(color: WColors.brick)),
        ],
        const SizedBox(width: 8),
        Text('You $mine', key: const ValueKey('tug-mine'), style: total),
      ]),
      const SizedBox(height: 4),
      Semantics(
        label: where,
        child: TugRopeScene(
            position: position, goal: kTugGoal, them: them, me: me, fromMiddle: fromMiddle, height: height),
      ),
    ]);
  }
}

/// Up to seven tile places, in one row or (bigger) in two.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.count, required this.builder, this.rows = 1});

  final int count, rows;
  final Widget Function(int i) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 4.0;
        final across = rows == 1 ? kTugHand : (kTugHand + 1) ~/ 2;
        final side = min(rows == 1 ? 54.0 : 58.0, (box.maxWidth - gap * (across - 1)) / across);
        return Column(children: [
          for (var r = 0; r < rows; r++)
            Padding(
              padding: EdgeInsets.only(top: r == 0 ? 0 : gap),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = r * across; i < min(count, (r + 1) * across); i++) ...[
                    if (i > r * across) SizedBox(width: rows == 1 ? gap : gap * 2),
                    SizedBox(width: side, height: side + 4, child: builder(i)),
                  ],
                ],
              ),
            ),
        ]);
      });
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.letter, required this.onTap, this.marked = false});

  final String letter;
  final VoidCallback? onTap;

  /// The hint's first letter.
  final bool marked;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: marked ? '$letter, the first letter' : letter,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: LetterTile(letter: letter, faceColor: marked ? WColors.sun : null),
        ),
      );
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: WColors.muted, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(9),
        ),
      );
}

/// Your words (and, once it's over, your partner's); tap one for its meaning.
class _WordsCard extends StatelessWidget {
  const _WordsCard({
    required this.plays,
    required this.onWord,
    this.others,
    this.partner,
  });

  final List<TugPlay> plays;
  final List<TugPlay>? others;
  final String? partner;
  final ValueChanged<String> onWord;

  Widget _line(String? who, List<TugPlay> words) {
    final style = WText.body.copyWith(fontSize: 15);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      children: [
        if (who != null) Text('$who:', style: style.copyWith(fontWeight: FontWeight.w700)),
        if (words.isEmpty) SizedBox(height: 40, child: Center(widthFactor: 1, child: Text('none yet', style: style))),
        for (final p in words)
          Semantics(
            button: true,
            label: p.word,
            excludeSemantics: true,
            onTap: () => onWord(p.word),
            child: GestureDetector(
              key: ValueKey('tug-word-${p.word}-${who ?? ''}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onWord(p.word),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40, minWidth: 40),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(p.word, style: style.copyWith(decoration: TextDecoration.underline)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _PlainCard(children: [
        _line(others == null ? null : 'You', plays),
        if (others != null) _line(partner, others!),
        const Text('Tap a word to see what it means.', style: WText.label),
      ]);
}
