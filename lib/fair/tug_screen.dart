import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dictionary/definition_service.dart';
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
import '../ui/wordler_dialog.dart';
import '../ui/wordler_scaffold.dart';
import 'fair_controller.dart';
import 'tug_of_words.dart';

// Tug of Words (spec-25 TW1-TW3): plain cards, letter tiles and nine squares
// of rope. Your turn: spell a word and pull. Their turn: the words so far.
// The end: who won, coins for both, every word. Your end of the rope is
// always on the right.

/// Who the match is with.
enum TugWith { mrW, phone, online }

/// Said when a turn can't be sent, or someone else moved first.
const _noReach = "Couldn't reach the family just now. Your letters are back; try again.";

const _mrWName = 'Mr. W';

/// Starts (or reopens) your match with Mr. W: its id. [theyStart] has him
/// pull first.
Future<String> startTugWithMrW(WidgetRef ref, {bool theyStart = false}) async {
  final rules = await ref.read(tugRulesProvider.future);
  final level = ref.read(settingsProvider).wordLevel;
  final me = ref.read(playersProvider).current;
  final now = DateTime.now();
  final game = await ref.read(fairProvider.notifier).startTugWithMrW(
        rules.deal(
          'tw${now.millisecondsSinceEpoch}',
          [
            TugSeat(id: me.id, name: me.name, colorIndex: me.colorIndex, level: level),
            TugSeat(id: '', name: _mrWName, level: level),
          ],
          Random(now.microsecondsSinceEpoch),
          firstTurn: theyStart ? 1 : 0,
          now: now.millisecondsSinceEpoch,
        ),
      );
  return game.id;
}

/// Starts (or reopens) your match with [partner], another player of this
/// phone: its id. Each seat keeps the level it has now. [theyStart] has the
/// partner pull first.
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
          firstTurn: theyStart ? 1 : 0,
          now: now.millisecondsSinceEpoch,
        ),
      );
  return tug.id;
}

/// Starts (or reopens) your match with [partner], a member of your online
/// family: its id, or null when the family can't be reached. [theyStart] has
/// the partner pull first.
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
          firstTurn: theyStart ? 1 : 0,
        ),
      );
  return tug?.id;
}

Future<void> openTug(BuildContext context, String id, [TugWith kind = TugWith.mrW]) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => TugScreen(tugId: id, kind: kind)));

/// "1 step", "2 steps".
String _steps(int n) => n == 1 ? '1 step' : '$n steps';

/// One line with your own pull table.
String pullTableLine(WordLevel level) {
  final n = normalLengthFor(level);
  final short = n - 1 == 2 ? '2 letters' : 'up to ${n - 1} letters';
  return 'Your pull: $short 1 step · $n letters 2 · ${n + 1} or more 3';
}

class TugScreen extends ConsumerStatefulWidget {
  const TugScreen({super.key, required this.tugId, this.kind = TugWith.mrW, this.random});

  final String tugId;
  final TugWith kind;

  /// For tests.
  final Random? random;

  @override
  ConsumerState<TugScreen> createState() => _TugScreenState();
}

class _TugScreenState extends ConsumerState<TugScreen> {
  late final Random _random = widget.random ?? Random();

  /// Places in your hand, in the order they were tapped.
  final List<int> _picked = [];
  String? _note;
  int _hintStep = 0;
  int? _hintTile;
  bool _mrWThinking = false;
  bool _saving = false;
  bool _finished = false;

  /// What the finished match paid you; null until it has.
  int? _coins;

  /// The finished match, still shown after it has paid and left the save.
  TugGame? _doneGame;

  /// Your seat, kept so a finished match that has left the save still shows.
  int _seat = 0;

  /// The turns played when the screen last looked.
  int? _turnsSeen;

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
    // If it was Mr. W's turn when the match was left, he plays now.
    WidgetsBinding.instance.addPostFrameCallback((_) => _mrWIfHisTurn());
  }

  /// Saves the turn that led from [before] to [after]. False (with a note)
  /// when it couldn't be saved.
  Future<bool> _save(TugGame before, TugGame after) async {
    switch (_kind) {
      case TugWith.mrW:
        await ref.read(fairProvider.notifier).updateMrWTug(after);
      case TugWith.phone:
        await ref.read(fairPhoneTugProvider.notifier).update(after);
      case TugWith.online:
        if (await ref.read(familyOnlineProvider.notifier).moveTug(widget.tugId, before, after) == null) {
          if (mounted) setState(() => _note = _noReach);
          return false;
        }
    }
    return true;
  }

  /// Your turn is over: save it, then the end or Mr. W.
  Future<void> _take(TugGame before, TugGame after) async {
    setState(() {
      _picked.clear();
      _note = null;
      _hintStep = 0;
      _hintTile = null;
      _saving = true;
    });
    final saved = await _save(before, after);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) return;
    if (after.done) {
      await _finish(after);
    } else {
      await _mrWIfHisTurn();
    }
  }

  Future<void> _pull(TugRules rules, TugGame g) async {
    final word = [for (final i in _picked) g.hands[_seat][i]].join();
    final r = rules.play(g, word, _random, tiles: [..._picked]);
    if (r.game == null) {
      setState(() {
        _picked.clear();
        _note = r.refused == TugRefusal.alreadyPlayed
            ? '$word was already played. Try another.'
            : "That isn't a word we know. Try other letters.";
      });
      return;
    }
    playSfx(context, Sfx.clack);
    await _take(g, r.game!);
  }

  Future<void> _newLetters(TugRules rules, TugGame g) async {
    final next = rules.newLetters(g, _random);
    if (next == null) return;
    playSfx(context, Sfx.whoosh);
    await _take(g, next);
  }

  Future<void> _mrWIfHisTurn() async {
    if (_kind != TugWith.mrW) return;
    final rules = await ref.read(tugRulesProvider.future);
    await ref.read(fairProvider.notifier).ready;
    if (!mounted || _mrWThinking) return;
    final g = _game;
    if (g == null || g.done || g.turn != 1) return;
    setState(() => _mrWThinking = true);
    await Future<void>.delayed(Duration(milliseconds: ref.read(settingsProvider).reduceMotion ? 200 : 900));
    if (!mounted) return;
    final next = rules.mrWMove(g, _random);
    setState(() => _mrWThinking = false);
    playSfx(context, Sfx.clack);
    await _save(g, next);
    if (next.done) await _finish(next);
  }

  /// Online, partner away 20 hours (or gone): Mr. W plays their turn.
  Future<void> _askMrW(TugRules rules, TugGame g) async {
    if (_saving) return;
    final partner = _partnerName(g);
    setState(() {
      _saving = true;
      _note = null;
    });
    final next = rules.mrWMove(g, _random);
    final saved = await _save(g, next);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) return;
    playSfx(context, Sfx.clack);
    final word = next.moves.last.word;
    setState(() =>
        _note = word == null ? 'Mr. W took new letters for $partner.' : 'Mr. W played $word for $partner.');
    if (next.done) await _finish(next);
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
    if (_kind == TugWith.phone) await ref.read(fairPhoneTugProvider.notifier).markPaid(g.id, me);
    // Paid before the end card says so, as everywhere else.
    if (coins > 0) portfolio.addCurrency(coins);
    if (!mounted) return;
    playSfx(context, Sfx.reward);
    setState(() => _coins = coins);
  }

  void _hint(TugRules rules, TugGame g) {
    final step = min(_hintStep + 1, 2);
    final h = rules.hint(g);
    final word = h.word;
    setState(() {
      _hintStep = step;
      if (word == null) {
        _note = 'No word in these letters. Try New letters.';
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

  Future<void> _meaning(String word) async {
    final meaning = await ref.read(definitionServiceProvider).getDefinition(word);
    if (!mounted) return;
    await showWordlerDialog<void>(
      context,
      title: word,
      bodyText: meaning ?? 'No meaning for this one yet.',
      actions: [WordlerDialogAction('Close', () {})],
    );
  }

  /// Play again: the same partner, and they pull first.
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
      // A turn has passed (maybe from another phone): the letters picked and
      // the hint belonged to the hand before it.
      if (g.turnsPlayed != _turnsSeen) {
        _turnsSeen = g.turnsPlayed;
        _picked.clear();
        if (_hintStep > 0) _note = null;
        _hintStep = 0;
        _hintTile = null;
      }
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
    return WordlerScaffold(
      title: 'Tug of Words',
      plain: true,
      body: rules == null || g == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: SingleChildScrollView(
                key: const ValueKey('tug-scroll'),
                padding: const EdgeInsets.all(WSize.gamePadding),
                child: _body(rules, g),
              ),
            ),
    );
  }

  Widget _body(TugRules rules, TugGame g) {
    final seat = _seat;
    final partner = _partnerName(g);
    final myTurn = !g.done && g.turn == seat && !_mrWThinking;
    final children = <Widget>[
      _RopeCard(game: g, seat: seat, partner: partner, headline: _headline(g, seat, partner)),
      if (g.done)
        ..._end(g, seat, partner)
      else if (myTurn)
        ..._yourTurn(rules, g)
      else
        ..._theirTurn(rules, g, partner),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 10), children[i]],
      ],
    );
  }

  String _partnerName(TugGame g) {
    final seat = g.seats[1 - _seat];
    return switch (_kind) {
      TugWith.mrW => seat.name,
      TugWith.phone => ref.read(playersProvider).byId(seat.id)?.name ?? seat.name,
      TugWith.online => _onlineName ?? 'Your partner',
    };
  }

  String _headline(TugGame g, int seat, String partner) {
    if (g.done) {
      if (g.winner == null) return 'Dead even! What a match.';
      return g.winner == seat ? 'You won this one!' : '$partner won this one!';
    }
    if (g.moves.isEmpty) return g.turn == seat ? 'You pull first' : '$partner pulls first';
    final last = g.moves.last;
    final who = last.seat == seat ? 'You' : partner;
    return last.word == null ? '$who took new letters' : '$who played ${last.word}: ${_steps(last.steps)}';
  }

  List<Widget> _yourTurn(TugRules rules, TugGame g) {
    final seat = _seat;
    final hand = g.hands[seat];
    final level = g.seats[seat].level;
    final steps = stepsFor(level, _picked.length);
    return [
      _PlainCard(label: 'YOUR WORD', children: [
        _Tiles(
          count: max(_picked.length, 1),
          builder: (k) => k >= _picked.length
              ? const _EmptySlot()
              : _Tile(
                  key: ValueKey('tug-picked-$k'),
                  letter: hand[_picked[k]],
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
          count: hand.length,
          builder: (i) => _picked.contains(i)
              ? const _EmptySlot()
              : _Tile(
                  key: ValueKey('tug-hand-$i'),
                  letter: hand[i],
                  marked: _hintTile == i,
                  onTap: _saving
                      ? null
                      : () {
                          playSfx(context, Sfx.tap);
                          setState(() {
                            _picked.add(i);
                            // A refusal is old news once you try again.
                            if (_hintStep == 0) _note = null;
                          });
                        },
                ),
        ),
      ]),
      ChunkyButton(
        key: const ValueKey('tug-pull'),
        label: steps == 0 ? 'Pull!' : 'Pull ${_steps(steps)}!',
        size: ChunkySize.big,
        expand: true,
        onPressed: steps == 0 || _saving ? null : () => _pull(rules, g),
      ),
      Row(children: [
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('tug-hint'),
            label: 'Hint',
            kind: ChunkyKind.mode,
            modeColor: WColors.sun,
            expand: true,
            onPressed: _saving ? null : () => _hint(rules, g),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ChunkyButton(
            key: const ValueKey('tug-new'),
            label: 'New letters',
            kind: ChunkyKind.mode,
            modeColor: WColors.sun,
            expand: true,
            onPressed: _saving ? null : () => _newLetters(rules, g),
          ),
        ),
      ]),
      Text(pullTableLine(level), style: WText.label, textAlign: TextAlign.center),
    ];
  }

  List<Widget> _theirTurn(TugRules rules, TugGame g, String partner) {
    final tug = _kind == TugWith.online ? ref.read(familyOnlineProvider.notifier).tug(widget.tugId) : null;
    final uid = ref.read(familyOnlineProvider).account?.uid;
    final canAskMrW = tug != null &&
        uid != null &&
        tug.mrWCanHelp(uid, DateTime.now(), kMrWHelpsAfter, partnerInFamily: _partnerInFamily);
    final line = WText.body.copyWith(fontSize: 15, height: 1.25);
    return [
      _PlainCard(center: false, children: [
        Text("$partner's turn now", style: WText.heading.copyWith(fontSize: 19)),
        if (_note != null)
          Text(_note!, key: const ValueKey('tug-note'), style: line)
        else if (_kind == TugWith.online && !canAskMrW)
          Text("We'll show a red number on Games when $partner has played.", style: line),
      ]),
      _WordsCard(label: 'WORDS SO FAR', game: g, seat: _seat, partner: partner, onWord: _meaning),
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

  List<Widget> _end(TugGame g, int seat, String partner) {
    final coins = _coins;
    return [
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
      _WordsCard(label: 'ALL THE WORDS', game: g, seat: seat, partner: partner, onWord: _meaning, tapNote: true),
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

/// What just happened, the rope, whose end is whose, and the turn.
class _RopeCard extends StatelessWidget {
  const _RopeCard({required this.game, required this.seat, required this.partner, required this.headline});

  final TugGame game;
  final int seat;
  final String partner;
  final String headline;

  @override
  Widget build(BuildContext context) {
    final position = game.markerFor(seat);
    final where = position == 0
        ? 'The marker is in the middle'
        : 'The marker is ${_steps(position.abs())} toward ${position > 0 ? 'you' : partner}';
    final end = WText.label.copyWith(color: WColors.ink);
    return _PlainCard(center: false, children: [
      Text(headline, key: const ValueKey('tug-headline'), style: WText.heading.copyWith(fontSize: 19)),
      const SizedBox(height: 8),
      Semantics(
        label: where,
        child: Row(children: [
          for (var i = 0; i < 2 * kTugGoal + 1; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 40,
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
                        width: 24,
                        height: 24,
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
      if (!game.done)
        Center(child: Text('Turn ${game.turnsPlayed + 1} of $kTugTurns', style: WText.label)),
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

/// Both sides' words; tap one for its meaning.
class _WordsCard extends StatelessWidget {
  const _WordsCard({
    required this.label,
    required this.game,
    required this.seat,
    required this.partner,
    required this.onWord,
    this.tapNote = false,
  });

  final String label;
  final TugGame game;
  final int seat;
  final String partner;
  final ValueChanged<String> onWord;
  final bool tapNote;

  Widget _line(String who, List<String> words) {
    final style = WText.body.copyWith(fontSize: 15);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      children: [
        Text('$who:', style: style.copyWith(fontWeight: FontWeight.w700)),
        if (words.isEmpty) SizedBox(height: 40, child: Center(widthFactor: 1, child: Text('none yet', style: style))),
        for (final w in words)
          Semantics(
            button: true,
            label: w,
            excludeSemantics: true,
            onTap: () => onWord(w),
            child: GestureDetector(
              key: ValueKey('tug-word-$w'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onWord(w),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40, minWidth: 40),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(w, style: style.copyWith(decoration: TextDecoration.underline)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _PlainCard(label: label, center: false, children: [
        _line('You', game.wordsOf(seat)),
        _line(partner, game.wordsOf(1 - seat)),
        if (tapNote) const Text('Tap a word to see what it means.', style: WText.label),
      ]);
}
