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
import 'fair_homes.dart';
import '../ui/wordler_dialog.dart';
import '../ui/wordler_scaffold.dart';
import 'fair_controller.dart';
import 'fair_widgets.dart';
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

Future<void> openTug(BuildContext context, String id, [TugWith kind = TugWith.mrW]) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => TugScreen(tugId: id, kind: kind)));

/// "1 pull", "2 pulls".
String _pulls(int n) => n == 1 ? '1 pull' : '$n pulls';

/// "1:05".
String _clock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// How long a word has to be to pull 1, 2 or 3.
String pullTable(WordLevel level) {
  final n = normalLengthFor(level);
  final short = n - 1 == 2 ? '2 letters' : 'up to ${n - 1} letters';
  return '$short 1 pull · $n letters 2 · ${n + 1} or more 3';
}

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
      final what = h.meaning != null
          ? 'A word you can make: "${h.meaning}"'
          : 'You can make a word of ${word.length} letters.';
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
        plain: true,
        body: rules == null || g == null
            ? const WordlerLoading()
            : SafeArea(
                top: false,
                child: SingleChildScrollView(
                  key: const ValueKey('tug-scroll'),
                  padding: const EdgeInsets.all(WSize.gamePadding),
                  child: _body(rules, g),
                ),
              ),
      ),
    );
  }

  Widget _body(TugRules rules, TugGame g) {
    final seat = _seat;
    final partner = _partnerName(g);
    final List<Widget> children;
    if (g.done) {
      children = _end(g, seat, partner);
    } else if (g.finished[seat] || g.roundOf != seat) {
      children = _over(rules, g, partner);
    } else if (_phase == _Phase.ready) {
      children = _ready(g, partner);
    } else {
      children = _round(rules, g, partner);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 10), children[i]],
      ],
    );
  }

  // ---- 1. Ready ----

  List<Widget> _ready(TugGame g, String partner) {
    final seat = _seat;
    final level = g.seats[seat].level;
    final theyPlayed = g.finished[1 - seat];
    final line = WText.body.copyWith(fontSize: 15, height: 1.25);
    return [
      _PlainCard(center: false, children: [
        Text('Your round: ${g.clockFor(seat)} seconds', style: WText.heading.copyWith(fontSize: 19)),
        const SizedBox(height: 3),
        Text('Spell as many words as you can from 7 letters. $partner gets the same letters.', style: line),
      ]),
      _PlainCard(label: 'YOUR PULLS', center: false, children: [Text(pullTable(level), style: line)]),
      _PlainCard(color: WColors.sunTint, center: false, children: [
        Text(
          _kind == TugWith.mrW
              ? '$partner plays with you. You will see his pulls on the rope.'
              : theyPlayed
                  ? "$partner has played. You'll see $partner's pulls on the rope as you play."
                  : "$partner hasn't played yet. You pull the rope alone.",
          key: const ValueKey('tug-ready-note'),
          style: line,
        ),
      ]),
      ChunkyButton(
        key: const ValueKey('tug-start'),
        label: 'Start',
        size: ChunkySize.big,
        expand: true,
        onPressed: _saving ? null : () => _start(g),
      ),
      ChunkyButton(
        key: const ValueKey('tug-back'),
        label: 'Back to the fair',
        kind: ChunkyKind.secondary,
        expand: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ];
  }

  // ---- 2. Racing ----

  List<Widget> _round(TugRules rules, TugGame g, String partner) {
    final seat = _seat;
    final level = g.seats[seat].level;
    final total = g.clockFor(seat);
    final left = max(0, total - (_ms + 999) ~/ 1000);
    final mine = _plays.fold(0, (sum, p) => sum + p.pulls);
    final theirs = g.pullsAt(1 - seat, _ms ~/ 1000);
    final paused = _phase == _Phase.paused;
    final pulls = stepsFor(level, _picked.length);
    final letters = g.letters;
    return [
      _PlainCard(center: false, children: [
        Row(children: [
          Text(_clock(left), key: const ValueKey('tug-clock'), style: WText.title.copyWith(fontSize: 30)),
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: 1 - _ms / (total * 1000),
                minHeight: 12,
                color: WColors.grass,
                backgroundColor: WColors.boardCell,
              ),
            ),
          ),
          const SizedBox(width: 10),
          ChunkyButton(
            key: const ValueKey('tug-pause'),
            label: paused ? 'Resume' : 'Pause',
            size: ChunkySize.small,
            kind: ChunkyKind.secondary,
            onPressed: _togglePause,
          ),
        ]),
      ]),
      _RopeCard(
        partner: partner,
        mine: mine,
        theirs: theirs,
        flash: _flash,
        showTheirs: g.finished[1 - seat],
      ),
      if (paused)
        _PlainCard(center: false, children: [
          Text('Paused', style: WText.heading.copyWith(fontSize: 19)),
          Text('The clock is stopped. Tap Resume to carry on.', style: WText.body.copyWith(fontSize: 15)),
        ])
      else ...[
        _PlainCard(label: 'YOUR WORD', children: [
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
          const SizedBox(height: 6),
          Text(
            _note ?? (_picked.isEmpty ? 'Tap your letters to spell a word.' : 'Tap a letter to take it back.'),
            key: const ValueKey('tug-note'),
            style: WText.body.copyWith(fontSize: 15, height: 1.25),
            textAlign: TextAlign.center,
          ),
        ]),
        _PlainCard(label: 'YOUR LETTERS', children: [
          _Tiles(
            count: letters.length,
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
      ],
      ChunkyButton(
        key: const ValueKey('tug-pull'),
        label: pulls == 0 ? 'Pull!' : 'Pull +$pulls',
        size: ChunkySize.big,
        expand: true,
        onPressed: pulls == 0 || paused ? null : () => _pull(rules, g),
      ),
      Row(children: [
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('tug-hint'),
            label: 'Hint',
            kind: ChunkyKind.mode,
            modeColor: WColors.sun,
            expand: true,
            onPressed: paused ? null : () => _hint(rules, g),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('tug-shuffle'),
            label: 'Shuffle',
            kind: ChunkyKind.mode,
            modeColor: WColors.sun,
            expand: true,
            onPressed: paused ? null : _shuffle,
          ),
        ),
      ]),
    ];
  }

  // ---- 3. Your round is over ----

  List<Widget> _over(TugRules rules, TugGame g, String partner) {
    final seat = _seat;
    final mine = g.totalOf(seat);
    final tug = _kind == TugWith.online ? ref.read(familyOnlineProvider.notifier).tug(widget.tugId) : null;
    final uid = ref.read(familyOnlineProvider).account?.uid;
    final canAskMrW = tug != null &&
        uid != null &&
        tug.mrWCanHelp(uid, DateTime.now(), kMrWHelpsAfter, partnerInFamily: _partnerInFamily);
    final line = WText.body.copyWith(fontSize: 15, height: 1.25);
    final count = g.plays[seat].length;
    final played = g.finished[seat];
    return [
      _PlainCard(center: false, children: [
        if (played) ...[
          Text(_justEnded ? "Time's up! ${_pulls(mine)}" : 'Your round: ${_pulls(mine)}',
              key: const ValueKey('tug-over'), style: WText.heading.copyWith(fontSize: 19)),
          Text('You spelled $count ${count == 1 ? 'word' : 'words'}.', style: line),
        ] else ...[
          Text('$partner plays first', key: const ValueKey('tug-over'), style: WText.heading.copyWith(fontSize: 19)),
          Text("Then it's your round, and you'll race $partner's pulls.", style: line),
        ],
      ]),
      _PlainCard(center: false, children: [
        Text(played ? '$partner is next' : 'Waiting for $partner', style: WText.heading.copyWith(fontSize: 17)),
        if (_note != null)
          Text(_note!, key: const ValueKey('tug-note'), style: line)
        else if (_kind == TugWith.online && !canAskMrW)
          Text("We'll show a red number on Games when $partner has played.", style: line),
      ]),
      if (played) _WordsCard(label: 'YOUR WORDS', plays: g.plays[seat], onWord: _meaning, tapNote: true),
      if (canAskMrW)
        ChunkyButton(
          key: const ValueKey('tug-ask-mrw'),
          label: 'Ask Mr. W to help',
          kind: ChunkyKind.mode,
          modeColor: WColors.sun,
          expand: true,
          onPressed: _saving ? null : () => _askMrW(rules, g),
        ),
      ..._wayOn(g, partner),
    ];
  }

  /// On one phone, pass it or leave it for later; otherwise back to the fair.
  List<Widget> _wayOn(TugGame g, String partner) {
    final next = _kind == TugWith.phone ? ref.read(playersProvider).byId(g.seats[1 - _seat].id) : null;
    if (next != null) {
      return [
        ChunkyButton(
          key: const ValueKey('tug-pass'),
          label: 'Pass to $partner',
          expand: true,
          onPressed: () =>
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: next))),
        ),
        ChunkyButton(
          key: const ValueKey('tug-later'),
          label: 'Later',
          kind: ChunkyKind.secondary,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ];
    }
    return [
      ChunkyButton(
        key: const ValueKey('tug-back'),
        label: 'Back to the fair',
        expand: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ];
  }

  // ---- 4. The end ----

  List<Widget> _end(TugGame g, int seat, String partner) {
    final coins = _coins;
    return [
      _RopeCard(
        partner: partner,
        mine: g.totalOf(seat),
        theirs: g.totalOf(1 - seat),
        showTheirs: true,
        headline: g.winner == null
            ? 'Dead even! What a match.'
            : g.winner == seat
                ? 'You won this one!'
                : '$partner won this one!',
      ),
      _PlainCard(color: WColors.sunTint, center: false, children: [
        Text('A good match, both of you', style: WText.heading.copyWith(fontSize: 19)),
        if (coins != null)
          Text(
            coins == 0
                ? 'Just for fun.'
                : _kind == TugWith.mrW
                    ? '+$coins coins for you.'
                    : '+$coins coins for you, +$coins for $partner.',
            style: WText.body.copyWith(fontSize: 15),
          ),
      ]),
      _WordsCard(
        label: 'ALL THE WORDS',
        plays: g.plays[seat],
        others: g.plays[1 - seat],
        partner: partner,
        onWord: _meaning,
        tapNote: true,
      ),
      ChunkyButton(key: const ValueKey('tug-again'), label: 'Play again', expand: true, onPressed: _again),
      ChunkyButton(
        key: const ValueKey('tug-back'),
        label: 'Back to the fair',
        kind: ChunkyKind.mode,
        modeColor: WColors.sun,
        expand: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
    ];
  }
}

/// A card with an optional small-capitals label.
class _PlainCard extends StatelessWidget {
  const _PlainCard({required this.children, this.label, this.color = WColors.card, this.center = true});

  final List<Widget> children;
  final String? label;
  final Color color;
  final bool center;

  @override
  Widget build(BuildContext context) => ChunkyCard(
        color: color,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Column(
          crossAxisAlignment: center ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
          children: [
            if (label != null) ...[
              Text(label!, style: WText.label, textAlign: center ? TextAlign.center : TextAlign.start),
              const SizedBox(height: 6),
            ],
            ...children,
          ],
        ),
      );
}

/// The totals, the rope with its marker where the lead is, and whose end is
/// whose. [showTheirs] is false when the partner hasn't played, so you pull
/// the rope alone.
class _RopeCard extends StatelessWidget {
  const _RopeCard({
    required this.partner,
    required this.mine,
    required this.theirs,
    required this.showTheirs,
    this.flash,
    this.headline,
  });

  final String partner;
  final int mine;
  final int theirs;
  final bool showTheirs;
  final String? flash;
  final String? headline;

  @override
  Widget build(BuildContext context) {
    final position = ropeSquares(mine - theirs);
    final where = position == 0
        ? 'The marker is in the middle'
        : 'The marker is ${position.abs()} ${position.abs() == 1 ? 'square' : 'squares'} toward ${position > 0 ? 'you' : partner}';
    final end = WText.label.copyWith(color: WColors.ink);
    final total = WText.heading.copyWith(fontSize: 16);
    return _PlainCard(center: false, children: [
      if (headline != null) ...[
        Text(headline!, key: const ValueKey('tug-headline'), style: WText.heading.copyWith(fontSize: 19)),
        const SizedBox(height: 4),
      ],
      Row(children: [
        Text('You $mine', key: const ValueKey('tug-mine'), style: total),
        const Spacer(),
        if (flash != null) ...[
          Text('$partner $flash', key: const ValueKey('tug-flash'), style: WText.label.copyWith(color: WColors.ink)),
          const SizedBox(width: 8),
        ],
        if (showTheirs) Text('$partner $theirs', key: const ValueKey('tug-theirs'), style: total),
      ]),
      const SizedBox(height: 6),
      Semantics(
        label: where,
        child: Row(children: [
          for (var i = 0; i < 2 * kTugGoal + 1; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == 0
                      ? WColors.lilacTint
                      : i == 2 * kTugGoal
                          ? WColors.sunTint
                          : WColors.boardCell,
                  border: Border.all(color: WColors.ink, width: i == kTugGoal ? WSize.outline : WSize.outlineSmall),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: i - kTugGoal != position
                    ? null
                    : Container(
                        key: ValueKey('tug-marker-$position'),
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: WColors.brick,
                          shape: BoxShape.circle,
                          border: Border.all(color: WColors.ink, width: WSize.outline),
                        ),
                      ),
              ),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 6),
      // The arrows are icons: the game's font has none.
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.arrow_back, size: 16, color: WColors.ink),
        const SizedBox(width: 2),
        Expanded(child: Text('$partner wins here', style: end)),
        const SizedBox(width: WSize.gap2),
        Expanded(child: Text('You win here', style: end, textAlign: TextAlign.end)),
        const SizedBox(width: 2),
        const Icon(Icons.arrow_forward, size: 16, color: WColors.ink),
      ]),
    ]);
  }
}

/// Up to seven tile places in a row, as wide as fits.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.count, required this.builder});

  final int count;
  final Widget Function(int i) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 4.0;
        final side = min(52.0, (box.maxWidth - gap * (kTugHand - 1)) / kTugHand);
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              SizedBox(width: side, height: side + 4, child: builder(i)),
            ],
          ],
        );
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
    required this.label,
    required this.plays,
    required this.onWord,
    this.others,
    this.partner,
    this.tapNote = false,
  });

  final String label;
  final List<TugPlay> plays;
  final List<TugPlay>? others;
  final String? partner;
  final ValueChanged<String> onWord;
  final bool tapNote;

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
  Widget build(BuildContext context) => _PlainCard(label: label, center: false, children: [
        _line(others == null ? null : 'You', plays),
        if (others != null) _line(partner, others!),
        if (tapNote) const Text('Tap a word to see what it means.', style: WText.label),
      ]);
}
