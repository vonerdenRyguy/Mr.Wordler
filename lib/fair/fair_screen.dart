import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../screens/players_screens.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/reward_moment.dart';
import '../ui/tokens.dart';
import 'fair_controller.dart';
import 'word_bridge.dart';
import 'word_bridge_screen.dart';

// The Letter Fair (spec-21 K332): the fair picture fills the page; Back, the
// title, and cards at the bottom: bridges waiting for you first, then the
// others, then Start a bridge. Only the Word Bridge tent is open.

/// The fair picture.
const kFairPicture = 'assets/fair/fair.jpg';

class FairScreen extends ConsumerStatefulWidget {
  const FairScreen({super.key});

  @override
  ConsumerState<FairScreen> createState() => _FairScreenState();
}

class _FairScreenState extends ConsumerState<FairScreen> {
  bool _collecting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _collect());
  }

  /// A bridge your partner finished (on this phone, or on theirs online):
  /// your coins and the moment, once, the next time you open the fair.
  Future<void> _collect() async {
    if (_collecting) return;
    _collecting = true;
    final phone = ref.read(fairPhoneProvider.notifier);
    await phone.ready;
    await ref.read(fairProvider.notifier).ready;
    final me = ref.read(currentPlayerIdProvider);
    final rules = await ref.read(bridgeRulesProvider.future);
    final online = ref.read(familyOnlineProvider);
    final uid = online.account?.uid;
    final finished = <({String id, String word, String? partner, bool onPhone})>[
      for (final b in ref.read(fairPhoneProvider))
        if (b.game.done && b.seats.contains(me) && !b.paid.contains(me))
          (id: b.id, word: b.game.word, partner: ref.read(playersProvider).byId(b.partnerOf(me))?.name, onPhone: true),
      if (uid != null)
        for (final b in online.bridges)
          if (b.game.done && b.has(uid) && !ref.read(fairProvider).claimed.contains(b.id))
            (id: b.id, word: b.game.word, partner: online.family?.member(b.partnerOf(uid))?.name, onPhone: false),
    ];
    for (final b in finished) {
      if (!mounted) break;
      final portfolio = ref.read(portfolioProvider.notifier);
      await portfolio.ready;
      final coins = await ref.read(fairProvider.notifier).claim(b.id, withMrW: false, now: DateTime.now());
      if (coins > 0) portfolio.addCurrency(coins);
      if (b.onPhone) await phone.markPaid(b.id, me);
      if (!mounted) break;
      final partner = b.partner;
      final meaning = rules.bundled.where((w) => w.word == b.word).map((w) => w.meaning).firstOrNull;
      await showRewardMoment(
        context,
        title: 'You built it together!',
        word: b.word,
        message: [
          if (partner != null) 'With $partner.',
          if (meaning != null) meaning else if (coins == 0) 'Just for fun.'
        ].join(' '),
        coins: coins,
        buttonLabel: 'Hooray!',
      );
    }
    _collecting = false;
  }

  /// Online family members to play with, else the other players here.
  List<Player> _partners() {
    final online = ref.read(familyOnlineProvider);
    final uid = online.account?.uid;
    if (_inOnlineFamily(online)) {
      return [
        for (final m in online.family!.members)
          if (m.uid != uid && !online.bridges.any((b) => !b.game.done && b.has(m.uid)))
            Player(id: m.uid, name: m.name, colorIndex: m.colorIndex),
      ];
    }
    final players = ref.read(playersProvider);
    final me = players.currentId;
    final phone = ref.read(fairPhoneProvider.notifier);
    return [
      for (final p in players.players)
        if (p.id != me && phone.openBetween(me, p.id) == null) p,
    ];
  }

  static bool _inOnlineFamily(FamilyOnlineState s) =>
      s.stage == OnlineStage.member && s.account != null && s.family != null;

  Future<void> _start() async {
    final others = _partners();
    final choice = await showModalBottomSheet<Player?>(
      context: context,
      backgroundColor: WColors.paper,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Build a bridge with', style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
              const SizedBox(height: WSize.gap3),
              for (final p in others) ...[
                ChunkyButton(
                  key: ValueKey('fair-start-${p.id}'),
                  label: p.name,
                  expand: true,
                  onPressed: () => Navigator.of(sheet).pop(p),
                ),
                const SizedBox(height: WSize.gap2),
              ],
              if (ref.read(fairProvider).mrW.every((b) => b.game.done))
                ChunkyButton(
                  key: const ValueKey('fair-start-mrw'),
                  label: 'Mr. W',
                  kind: ChunkyKind.secondary,
                  expand: true,
                  onPressed: () => Navigator.of(sheet).pop(const Player(id: '', name: 'Mr. W', colorIndex: 0)),
                ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final member = ref.read(familyOnlineProvider).family?.member(choice.id);
    if (choice.id.isEmpty) {
      await openBridgeWithMrW(context, ref);
    } else if (member != null) {
      if (!await openBridgeOnline(context, ref, member) && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't reach the family just now. Try again in a moment.")),
        );
      }
    } else {
      await openBridgeWithPlayer(context, ref, choice);
    }
    if (mounted) await _collect();
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _collect();
  }

  @override
  Widget build(BuildContext context) {
    final fair = ref.watch(fairProvider);
    final players = ref.watch(playersProvider);
    final me = players.currentId;
    final online = ref.watch(familyOnlineProvider);
    final uid = online.account?.uid;
    // A bridge finished on someone else's phone while the fair is open.
    ref.listen(familyOnlineProvider, (_, next) {
      final u = next.account?.uid;
      if (u != null &&
          next.bridges.any((b) => b.game.done && b.has(u) && !ref.read(fairProvider).claimed.contains(b.id))) {
        _collect();
      }
    });
    final onlineOpen = [
      if (uid != null)
        for (final b in online.bridges)
          if (!b.game.done && b.has(uid)) b,
    ];
    final phone = [
      for (final b in ref.watch(fairPhoneProvider))
        if (!b.game.done && b.seats.contains(me) && players.byId(b.partnerOf(me)) != null) b,
    ];
    final mrW = [
      for (final b in fair.mrW)
        if (!b.game.done) b
    ];
    final rows = <_Row>[
      for (final b in mrW)
        _Row(
            partner: null,
            game: b.game,
            yourTurn: b.game.turn == 0,
            open: () => _open(WordBridgeScreen(bridgeId: b.id))),
      for (final b in phone)
        _Row(
          partner: players.byId(b.partnerOf(me)),
          game: b.game,
          yourTurn: b.game.turn == b.seatOf(me),
          open: () => _open(WordBridgeScreen(bridgeId: b.id, kind: BridgeWith.phone)),
          canPass: true,
        ),
      for (final b in onlineOpen)
        _Row(
          partner: _asPlayer(online.family?.member(b.partnerOf(uid!))),
          game: b.game,
          yourTurn: b.game.turn == b.seatOf(uid!),
          open: () => _open(WordBridgeScreen(bridgeId: b.id, kind: BridgeWith.online)),
        ),
    ]..sort((a, b) => (b.yourTurn ? 1 : 0) - (a.yourTurn ? 1 : 0));
    final full = rows.length >= kMaxOpenBridges;
    final anyOther = _partners().isNotEmpty;
    final canStartMrW = mrW.isEmpty;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.skyTint,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Cut at the sides, never squeezed.
            Image.asset(kFairPicture, fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(WSize.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      ChunkyIconButton(
                        icon: Icons.arrow_back,
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          'Letter Fair',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: WText.heading.copyWith(fontSize: 28, color: WColors.ink),
                        ),
                      ),
                      const SizedBox(width: WSize.tapTarget),
                    ]),
                    const SizedBox(height: WSize.gap3),
                    Expanded(
                      child: SingleChildScrollView(
                        reverse: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final r in rows)
                              Padding(
                                padding: const EdgeInsets.only(bottom: WSize.gap2),
                                child: _BridgeRow(
                                  partner: r.partner?.name ?? 'Mr. W',
                                  game: r.game,
                                  yourTurn: r.yourTurn,
                                  onPlay: r.open,
                                  onPass: !r.canPass || r.yourTurn
                                      ? null
                                      : () => Navigator.of(context).push(
                                          MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: r.partner!))),
                                ),
                              ),
                            ChunkyCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('Word Bridge', style: WText.heading.copyWith(fontSize: 22)),
                                  const SizedBox(height: 4),
                                  const Text('Build one word across the river, taking turns.', style: WText.body),
                                  const SizedBox(height: WSize.gap2),
                                  if (full)
                                    const Text('Six bridges going. Finish one to start another.', style: WText.body)
                                  else if ((players.isFamily || _inOnlineFamily(online)) && (anyOther || canStartMrW))
                                    ChunkyButton(
                                      key: const ValueKey('fair-start'),
                                      label: 'Start a bridge',
                                      expand: true,
                                      onPressed: _start,
                                    )
                                  else if (canStartMrW)
                                    ChunkyButton(
                                      key: const ValueKey('fair-start-mrw'),
                                      label: 'Start a bridge with Mr. W',
                                      expand: true,
                                      onPressed: () async {
                                        await openBridgeWithMrW(context, ref);
                                        if (mounted) await _collect();
                                      },
                                    ),
                                  const SizedBox(height: WSize.gap2),
                                  const Text('More tents are opening later.', style: WText.label),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Player _asPlayer(OnlineMember? m) => m == null
    ? const Player(id: '', name: 'Someone', colorIndex: 0)
    : Player(id: m.uid, name: m.name, colorIndex: m.colorIndex);

class _Row {
  _Row({required this.partner, required this.game, required this.yourTurn, required this.open, this.canPass = false});
  final Player? partner; // null: Mr. W
  final BridgeGame game;
  final bool yourTurn;
  final VoidCallback open;

  /// A player of this phone: the phone can be passed to them.
  final bool canPass;
}

/// One bridge: who with, the word so far (`PLAN _ _`), and Play (your turn)
/// or Pass (a player of this phone's turn).
class _BridgeRow extends StatelessWidget {
  const _BridgeRow(
      {required this.partner, required this.game, required this.yourTurn, required this.onPlay, this.onPass});

  final String partner;
  final BridgeGame game;
  final bool yourTurn;
  final VoidCallback onPlay;
  final VoidCallback? onPass;

  @override
  Widget build(BuildContext context) {
    final sofar = [game.word, for (var i = game.planks.length; i < game.length; i++) '_'].join(' ').trim();
    return ChunkyCard(
      color: yourTurn ? WColors.sunTint : WColors.card,
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(yourTurn ? 'Your turn' : "$partner's turn", style: WText.bodyBold),
              Text('With $partner · $sofar', style: WText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        if (yourTurn)
          ChunkyButton(label: 'Play', size: ChunkySize.small, onPressed: onPlay)
        else if (onPass != null)
          ChunkyButton(label: 'Pass', size: ChunkySize.small, kind: ChunkyKind.secondary, onPressed: onPass),
      ]),
    );
  }
}
