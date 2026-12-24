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
import '../settings/word_level.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/reward_moment.dart';
import '../ui/tokens.dart';
import 'fair_homes.dart';
import '../ui/wordler_scaffold.dart';
import 'fair_controller.dart';
import 'word_bridge.dart';
import '../ui/loading_screen.dart';

// Word Bridge (spec-21 K334, K337): one plank per letter across the river,
// your letters below, your partner's hidden. Tap letters to set planks in
// order, tap a set plank to take it back, then Lay planks. The partner is
// Mr. W, another player of this phone, or a family member online.

/// Who the bridge is with.
enum BridgeWith { mrW, phone, online }

const _mrWColor = WColors.sun;
const _mrWName = 'Mr. W';

/// Starts (or reopens) your bridge with Mr. W and opens it.
/// [quick]: a short 4-letter bridge that takes about a minute (spec-37).
Future<void> openBridgeWithMrW(BuildContext context, WidgetRef ref, {bool quick = false}) async {
  final rules = await ref.read(bridgeRulesProvider.future);
  final level = ref.read(settingsProvider).wordLevel;
  final length = quick ? 4 : bridgeLengthFor(level, level);
  final bridge = await ref
      .read(fairProvider.notifier)
      .startWithMrW(rules.deal(length, Random(DateTime.now().microsecondsSinceEpoch)), DateTime.now());
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WordBridgeScreen(bridgeId: bridge.id)));
}

/// Starts (or reopens) a bridge with [partner], another player of this phone.
/// Its length follows the lower word level of the two.
Future<void> openBridgeWithPlayer(BuildContext context, WidgetRef ref, Player partner) async {
  final rules = await ref.read(bridgeRulesProvider.future);
  final mine = ref.read(settingsProvider).wordLevel;
  final prefs = await SharedPreferences.getInstance();
  final theirs =
      wordLevelFromName(prefs.getString('${partner.prefix}${SettingsController.wordLevelKey}')) ?? WordLevel.wordsmith;
  final bridge = await ref.read(fairPhoneProvider.notifier).start(
        ref.read(currentPlayerIdProvider),
        partner.id,
        rules.deal(bridgeLengthFor(mine, theirs), Random(DateTime.now().microsecondsSinceEpoch)),
        DateTime.now(),
      );
  if (!context.mounted) return;
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => WordBridgeScreen(bridgeId: bridge.id, kind: BridgeWith.phone)));
}

/// Starts (or reopens) a bridge with [partner], a member of your online
/// family. False when the family can't be reached.
Future<bool> openBridgeOnline(BuildContext context, WidgetRef ref, OnlineMember partner) async {
  final rules = await ref.read(bridgeRulesProvider.future);
  final mine = ref.read(settingsProvider).wordLevel;
  final bridge = await ref.read(familyOnlineProvider.notifier).startBridge(
        partner.uid,
        rules.deal(bridgeLengthFor(mine, partner.level), Random(DateTime.now().microsecondsSinceEpoch)),
      );
  if (bridge == null || !context.mounted) return false;
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => WordBridgeScreen(bridgeId: bridge.id, kind: BridgeWith.online)));
  return true;
}

class WordBridgeScreen extends ConsumerStatefulWidget {
  const WordBridgeScreen({super.key, required this.bridgeId, this.kind = BridgeWith.mrW});

  final String bridgeId;
  final BridgeWith kind;

  @override
  ConsumerState<WordBridgeScreen> createState() => _WordBridgeScreenState();
}

class _WordBridgeScreenState extends ConsumerState<WordBridgeScreen> {
  /// Indexes into your hand, in the order they were set as planks.
  final List<int> _set = [];
  String? _note;
  int _hintStep = 0;
  bool _mrWThinking = false;
  bool _finished = false;
  // The finished bridge, still shown after it has paid and left the save.
  BridgeGame? _doneGame;

  // Your seat and your partner, kept so a finished bridge that has left the
  // save still shows.
  int _seat = 0;
  Player? _partner;
  bool _partnerInFamily = true;
  bool _helping = false;

  BridgeWith get _kind => widget.kind;

  PhoneBridge? get _phone =>
      _kind == BridgeWith.phone ? ref.read(fairPhoneProvider.notifier).byId(widget.bridgeId) : null;

  OnlineBridge? get _online =>
      _kind == BridgeWith.online ? ref.read(familyOnlineProvider.notifier).bridge(widget.bridgeId) : null;

  BridgeGame? get _game => switch (_kind) {
        BridgeWith.mrW => ref.read(fairProvider.notifier).mrWBridge(widget.bridgeId)?.game,
        BridgeWith.phone => _phone?.game,
        BridgeWith.online => _online?.game,
      };

  @override
  void initState() {
    super.initState();
    // If it was Mr. W's turn when the bridge was left, he plays now.
    WidgetsBinding.instance.addPostFrameCallback((_) => _mrWIfHisTurn());
  }

  /// Saves the move from [before] to [g]. False (with a note) when the family
  /// can't be reached, or someone else moved first online.
  Future<bool> _save(BridgeGame before, BridgeGame g) async {
    switch (_kind) {
      case BridgeWith.mrW:
        await ref.read(fairProvider.notifier).updateMrW(widget.bridgeId, g);
      case BridgeWith.phone:
        await ref.read(fairPhoneProvider.notifier).update(widget.bridgeId, g);
      case BridgeWith.online:
        if (await ref.read(familyOnlineProvider.notifier).moveBridge(widget.bridgeId, before, g) == null) {
          if (mounted) {
            setState(() => _note = "Couldn't reach the family just now. Your letters are back; try again.");
          }
          return false;
        }
    }
    return true;
  }

  Future<void> _lay(BridgeRules rules, BridgeGame g) async {
    final letters = [for (final i in _set) g.hands[_seat][i]];
    final r = rules.lay(g, letters);
    if (r.game == null) {
      setState(() {
        _set.clear();
        _note = "The bridge can't get across that way. Try other letters.";
      });
      return;
    }
    playSfx(context, Sfx.clack);
    setState(() {
      _set.clear();
      _note = null;
      _hintStep = 0;
    });
    if (!await _save(g, r.game!)) return;
    unawaited(recordFairPlay(FairGame.bridge));
    if (r.game!.done) {
      await _finish(rules, r.game!);
    } else {
      await _mrWIfHisTurn();
    }
  }

  Future<void> _mrWIfHisTurn() async {
    if (_kind != BridgeWith.mrW) return;
    final rules = ref.read(bridgeRulesProvider).valueOrNull;
    final g = _game;
    if (rules == null || g == null || g.done || g.turn != 1 || _mrWThinking) return;
    setState(() => _mrWThinking = true);
    await Future<void>.delayed(Duration(milliseconds: ref.read(settingsProvider).reduceMotion ? 200 : 900));
    if (!mounted) return;
    final next = rules.lay(g, rules.mrWMove(g)).game;
    setState(() => _mrWThinking = false);
    if (next == null) return; // can't happen: the bridge can always finish
    playSfx(context, Sfx.clack);
    await _save(g, next);
    if (next.done) await _finish(rules, next);
  }

  /// Online, partner away 20 hours (or gone): Mr. W lays their turn.
  Future<void> _askMrW(BridgeRules rules, BridgeGame g) async {
    if (_helping) return;
    setState(() => _helping = true);
    final next = rules.lay(g, rules.mrWMove(g)).game;
    final ok = next != null && await _save(g, next);
    if (!mounted) return;
    setState(() => _helping = false);
    if (!ok) return;
    playSfx(context, Sfx.clack);
    setState(() => _note = 'Mr. W laid ${next.word.substring(g.word.length)} for $_partnerName.');
    if (next.done) await _finish(rules, next);
  }

  String get _partnerName => _kind == BridgeWith.mrW ? _mrWName : (_partner?.name ?? 'your partner');

  Future<void> _finish(BridgeRules rules, BridgeGame g) async {
    if (_finished) return;
    _finished = true;
    _doneGame = g;
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final coins = await ref
        .read(fairProvider.notifier)
        .claim(widget.bridgeId, withMrW: _kind == BridgeWith.mrW, now: DateTime.now());
    unawaited(recordFairPlay(FairGame.bridge));
    if (_kind == BridgeWith.phone) {
      await ref.read(fairPhoneProvider.notifier).markPaid(widget.bridgeId, ref.read(currentPlayerIdProvider));
    }
    // Paid before the moment opens, as everywhere else.
    if (coins > 0) portfolio.addPlayReward(coins);
    final meaning = rules.bundled.where((b) => b.word == g.word).map((b) => b.meaning).firstOrNull;
    if (!mounted) return;
    setState(() {});
    await showRewardMoment(
      context,
      title: 'You built it together!',
      word: g.word,
      message: meaning ?? (coins == 0 ? 'Just for fun.' : null),
      coins: coins,
      buttonLabel: 'Hooray!',
    );
  }

  void _hint(BridgeRules rules, BridgeGame g) {
    // spec-44 B: with its home built, the first Hint goes straight to step 2.
    final step = min(_hintStep + (_hintStep == 0 && hasFairHome(ref, FairGame.bridge) ? 2 : 1), 2);
    final h = rules.hint(g, step);
    final what = h.meaning != null ? 'A word that still works: "${h.meaning}"' : '${h.count} words still work.';
    setState(() {
      _hintStep = step;
      _note = step == 1 ? what : '$what Try ${h.letter} next.';
    });
  }

  Future<void> _tryAnotherWay(BridgeRules rules, BridgeGame g) async {
    final back = rules.tryAnotherWay(g);
    if (back == null) return;
    setState(() {
      _set.clear();
      _note = null;
    });
    if (!await _save(g, back)) return;
    // Now it is Mr. W's turn again; he tries another way.
    await _mrWIfHisTurn();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(fairProvider);
    ref.watch(fairPhoneProvider);
    final online = ref.watch(familyOnlineProvider);
    final rules = ref.watch(bridgeRulesProvider).valueOrNull;
    final g = _game ?? _doneGame;
    final players = ref.watch(playersProvider);
    final me = players.current;
    final phone = _phone;
    if (phone != null) {
      _seat = phone.seatOf(me.id);
      _partner = players.byId(phone.partnerOf(me.id)) ?? _partner;
    }
    final onlineBridge = _online;
    final uid = online.account?.uid;
    if (onlineBridge != null && uid != null) {
      _seat = onlineBridge.seatOf(uid);
      final m = online.family?.member(onlineBridge.partnerOf(uid));
      _partnerInFamily = m != null;
      if (m != null) {
        _partner = Player(id: m.uid, name: m.name, colorIndex: m.colorIndex);
      } else {
        _partner ??= const Player(id: '', name: 'Your partner', colorIndex: 1);
      }
      // Your partner laid the last letters on their phone: your coins now.
      if (g != null && g.done && !_finished && rules != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _finish(rules, g));
      }
    }
    return WordlerScaffold(
      title: 'Word Bridge',
      body: rules == null || g == null || (_kind != BridgeWith.mrW && (_seat < 0 || _partner == null))
          ? const WordlerLoading()
          : _body(rules, g, me),
    );
  }

  Future<void> _again(BuildContext context) async {
    final partner = _partner;
    Navigator.of(context).pop();
    final member = ref.read(familyOnlineProvider).family?.member(partner?.id ?? '');
    if (_kind == BridgeWith.phone && partner != null) {
      await openBridgeWithPlayer(context, ref, partner);
    } else if (_kind == BridgeWith.online && member != null) {
      await openBridgeOnline(context, ref, member);
    } else {
      await openBridgeWithMrW(context, ref);
    }
  }

  Widget _body(BridgeRules rules, BridgeGame g, Player me) {
    final seat = _seat;
    final partnerName = _partnerName;
    final wantColor = _kind == BridgeWith.mrW ? _mrWColor : _partner!.color;
    // Two seats never share a colour.
    final partnerColor =
        wantColor == me.color ? kPlayerColors.firstWhere((c) => c != me.color && c != WColors.white) : wantColor;
    final myTurn = g.turn == seat && !g.done && !_mrWThinking;
    final hand = g.hands[seat];
    final theirs = g.hands[1 - seat];
    final canTry = myTurn && !g.triedAgain && g.planks.isNotEmpty && g.planks.last.seat != seat;
    final passNow = _kind == BridgeWith.phone && !g.done && !myTurn;
    final waitingOnline = _kind == BridgeWith.online && !g.done && !myTurn;
    final online = _online;
    final uid = ref.read(familyOnlineProvider).account?.uid;
    final canAskMrW = waitingOnline &&
        online != null &&
        uid != null &&
        online.mrWCanHelp(uid, DateTime.now(), partnerInFamily: _partnerInFamily);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(WSize.screenPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              g.done
                  ? 'Across!'
                  : myTurn
                      ? 'Your turn: lay 1, 2 or 3 letters.'
                      : "$partnerName's turn now",
              textAlign: TextAlign.center,
              style: WText.heading.copyWith(fontSize: 22),
            ),
            const SizedBox(height: WSize.gap3),
            _River(
              length: g.length,
              planks: g.planks,
              pending: [for (final i in _set) hand[i]],
              colorOf: (s) => s == seat ? me.color : partnerColor,
              pendingColor: me.color,
              onTapPending: (k) => setState(() => _set.removeAt(k)),
            ),
            const SizedBox(height: WSize.gap3),
            Row(children: [
              Text('$partnerName has', style: WText.body),
              const SizedBox(width: WSize.gap2),
              for (var i = 0; i < theirs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Semantics(
                    label: 'hidden letter',
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: partnerColor,
                        border: Border.all(color: WColors.ink, width: 1.5),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: WSize.gap2),
            if (_note != null)
              Text(_note!, key: const ValueKey('bridge-note'), style: WText.body, textAlign: TextAlign.center),
            const Spacer(),
            Text('Your letters', style: WText.label),
            const SizedBox(height: WSize.gap2),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < hand.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: SizedBox(
                      width: 58,
                      height: 58,
                      child: Opacity(
                        opacity: _set.contains(i) ? 0.3 : 1,
                        child: Semantics(
                          button: true,
                          label: hand[i],
                          child: GestureDetector(
                            key: ValueKey('bridge-hand-$i'),
                            onTap: !myTurn || _set.contains(i) || _set.length >= 3
                                ? null
                                : () {
                                    playSfx(context, Sfx.tap);
                                    setState(() => _set.add(i));
                                  },
                            child: LetterTile(letter: hand[i]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: WSize.gap3),
            if (g.done)
              _FinishedButtons(onAgain: () => _again(context))
            else if (passNow) ...[
              ChunkyButton(
                key: const ValueKey('bridge-pass'),
                label: 'Pass to $partnerName',
                expand: true,
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: _partner!))),
              ),
              const SizedBox(height: WSize.gap2),
              ChunkyButton(
                key: const ValueKey('bridge-later'),
                label: 'Later',
                kind: ChunkyKind.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ] else if (waitingOnline) ...[
              if (canAskMrW) ...[
                ChunkyButton(
                  key: const ValueKey('bridge-ask-mrw'),
                  label: 'Ask Mr. W to help',
                  expand: true,
                  onPressed: _helping ? null : () => _askMrW(rules, g),
                ),
                const SizedBox(height: WSize.gap2),
              ] else ...[
                Text(
                  "We'll show you when $partnerName has played.",
                  style: WText.label,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: WSize.gap2),
              ],
              ChunkyButton(
                key: const ValueKey('bridge-back'),
                label: 'Back to fair',
                kind: ChunkyKind.secondary,
                expand: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ] else ...[
              ChunkyButton(
                key: const ValueKey('bridge-lay'),
                label: 'Lay planks',
                expand: true,
                onPressed: myTurn && _set.isNotEmpty ? () => _lay(rules, g) : null,
              ),
              const SizedBox(height: WSize.gap2),
              Row(children: [
                Expanded(
                  child: ChunkyButton(
                    key: const ValueKey('bridge-hint'),
                    label: 'Hint',
                    kind: ChunkyKind.secondary,
                    expand: true,
                    onPressed: myTurn ? () => _hint(rules, g) : null,
                  ),
                ),
                if (canTry) ...[
                  const SizedBox(width: WSize.gap2),
                  Expanded(
                    child: ChunkyButton(
                      key: const ValueKey('bridge-try-again'),
                      label: 'Try another way',
                      kind: ChunkyKind.secondary,
                      expand: true,
                      onPressed: () => _tryAnotherWay(rules, g),
                    ),
                  ),
                ],
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

class _FinishedButtons extends StatelessWidget {
  const _FinishedButtons({required this.onAgain});
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: ChunkyButton(
            label: 'Back to fair',
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
        const SizedBox(width: WSize.gap2),
        Expanded(
          child:
              ChunkyButton(key: const ValueKey('bridge-again'), label: 'Play again', expand: true, onPressed: onAgain),
        ),
      ]);
}

/// The river with one plank per letter: laid ones in their layer's colour,
/// the ones you are setting in yours (tap to take back), dashed for the rest.
class _River extends StatelessWidget {
  const _River({
    required this.length,
    required this.planks,
    required this.pending,
    required this.colorOf,
    required this.pendingColor,
    required this.onTapPending,
  });

  final int length;
  final List<Plank> planks;
  final List<String> pending;
  final Color Function(int seat) colorOf;
  final Color pendingColor;
  final ValueChanged<int> onTapPending;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: WSize.gap3, horizontal: WSize.gap2),
      decoration: BoxDecoration(
        color: WColors.sky,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.home_rounded, size: 30, color: WColors.ink),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final side = min(48.0, (box.maxWidth - 4 * length) / length);
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: SizedBox(
                        width: side,
                        height: side,
                        child: i < planks.length
                            ? LetterTile(letter: planks[i].letter, faceColor: colorOf(planks[i].seat))
                            : i - planks.length < pending.length
                                ? GestureDetector(
                                    key: ValueKey('bridge-pending-${i - planks.length}'),
                                    onTap: () => onTapPending(i - planks.length),
                                    child: Opacity(
                                      opacity: 0.75,
                                      child: LetterTile(letter: pending[i - planks.length], faceColor: pendingColor),
                                    ),
                                  )
                                : Container(
                                    decoration: BoxDecoration(
                                      color: WColors.white.withOpacity(0.25),
                                      border: Border.all(color: WColors.white, width: 2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                      ),
                    ),
                ],
              );
            }),
          ),
          const Icon(Icons.cottage_rounded, size: 30, color: WColors.ink),
        ],
      ),
    );
  }
}
