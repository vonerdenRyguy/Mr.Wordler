import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../play/hung_drawings.dart' show DrawPicture;
import '../play/play_screens.dart' show playKind;
import '../play/play_turn.dart' show PlayKind;
import '../play/play_widgets.dart' show HenPicture;
import '../play/plays.dart' show playTableProvider, playWaitingProvider;
import '../play/round_game.dart';
import '../play/round_screens.dart';
import '../play/round_widgets.dart' show PassPicture, WhoPicture;
import '../play/rounds.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../screens/players_screens.dart';
import '../ui/choose_sheet.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../reminders/game_notes_watch.dart' show FairOpen;
import '../ui/reward_moment.dart';
import '../ui/sheet_bars.dart';
import '../ui/tokens.dart';
import 'bottle_screen.dart';
import 'duck_pond.dart';
import 'duck_pond_screen.dart';
import 'fair_island.dart';
import 'fair_controller.dart';
import 'fair_homes.dart';
import 'balloon_screen.dart';
import 'picture_post.dart';
import 'post_screen.dart';
import 'big_balloon.dart';
import 'skelter_screen.dart';
import 'tug_of_words.dart';
import 'tug_screen.dart';
import 'turn_news.dart' show PlayNews, roundNews;
import 'word_bridge.dart';
import 'word_bridge_screen.dart';

// The carnival (once the Letter Fair, spec-21): the raft, and a card for each
// open game (kOpenFairGames). A tap plays. Tug of Words asks who with, when
// there is anyone to ask; matches going on are in that same list.

class FairScreen extends ConsumerStatefulWidget {
  const FairScreen({super.key, this.open});

  /// A game to open the card of (from Today's list).
  final FairGame? open;

  @override
  ConsumerState<FairScreen> createState() => _FairScreenState();
}

class _FairScreenState extends ConsumerState<FairScreen> {
  bool _collecting = false;

  @override
  void dispose() {
    FairOpen.leave();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    FairOpen.enter();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // spec-44 B: the village may have new buildings since last time; read
      // them now so the games and sheets have them.
      if (mounted) {
        ref.invalidate(fairHomesProvider);
        unawaited(ref.read(fairHomesProvider.future));
      }
      await ref.read(fairProvider.notifier).ready;
      if (mounted) await receiveOnlineBottles(ref);
      if (mounted) unawaited(ensureMrWPosts(ref));
      if (mounted) {
        _closeSheet();
        await _collect();
      }
      await _openAsked();
    });
  }

  Map<String, _TentTile> _tents = const {};

  /// The matches going on.
  List<_Row> _rows = const [];

  /// Opens the match already going, by game.
  Map<String, VoidCallback> _going = const {};

  /// Opens the game asked for.
  Future<void> _openAsked() async {
    final id = _homeOf.entries.where((e) => e.value == widget.open).firstOrNull?.key;
    if (id == null || !mounted || !_onTop) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_onTop) return;
    if (id == 'tug') return _playTug();
    if (id == 'skelter') return _open(const SkelterScreen());
    final tent = _tents[id];
    if (tent != null && tent.start != null && !tent.full) await _showSheet(id, tent);
  }

  /// A bridge your partner finished (on this phone, or on theirs online):
  /// your coins and the moment, once, the next time you open the fair.
  Future<void> _collect() async {
    if (_collecting) return;
    _collecting = true;
    final phone = ref.read(fairPhoneProvider.notifier);
    await phone.ready;
    await ref.read(fairProvider.notifier).ready;
    final phoneTugs = ref.read(fairPhoneTugProvider.notifier);
    await phoneTugs.ready;
    final me = ref.read(currentPlayerIdProvider);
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
    // The bridge words are only needed for a finished bridge's meaning.
    final rules = finished.isEmpty || !mounted ? null : await ref.read(bridgeRulesProvider.future);
    for (final b in finished) {
      if (!mounted || rules == null) break;
      final portfolio = ref.read(portfolioProvider.notifier);
      await portfolio.ready;
      final coins = await ref.read(fairProvider.notifier).claim(b.id, withMrW: false, now: DateTime.now());
      unawaited(recordFairPlay(FairGame.bridge));
      if (coins > 0) portfolio.addPlayReward(coins);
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
    // A finished match shows its own end: who won, coins and the words.
    final ended = [
      for (final g in ref.read(fairProvider).mrWTugs)
        if (g.done) (id: g.id, kind: TugWith.mrW),
      for (final t in ref.read(fairPhoneTugProvider))
        if (t.game.done && t.has(me) && !t.paid.contains(me)) (id: t.id, kind: TugWith.phone),
      if (uid != null)
        for (final t in ref.read(familyOnlineProvider).tugs)
          if (t.game.done && t.has(uid) && !ref.read(fairProvider).claimed.contains(tugClaimKey(t.id)))
            (id: t.id, kind: TugWith.online),
    ];
    for (final t in ended) {
      // Only from the fair itself, never on top of a match being played.
      if (!mounted || !_onTop) break;
      await openTug(context, t.id, t.kind);
    }
    _collecting = false;
  }

  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  /// Online family members to build a bridge with, else the other players
  /// here.
  List<Player> _bridgePartners() {
    final online = ref.read(familyOnlineProvider);
    final uid = online.account?.uid;
    if (_inOnlineFamily(online)) {
      return [
        for (final m in online.family!.members)
          if (m.uid != uid && !online.bridges.any((b) => !b.game.done && b.has(m.uid)))
            Player(id: m.uid, name: m.name, colorIndex: m.colorIndex, look: m.look),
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

  /// Online family members, else the other players here.
  List<Player> _tugPartners() {
    final online = ref.read(familyOnlineProvider);
    final uid = online.account?.uid;
    if (_inOnlineFamily(online)) {
      return [
        for (final m in online.family!.members)
          if (m.uid != uid) _asPlayer(m),
      ];
    }
    final players = ref.read(playersProvider);
    return [
      for (final p in players.players)
        if (p.id != players.currentId) p,
    ];
  }

  /// "Who with?": a button for each of [others], and Mr. W if [mrW]. Mr. W
  /// comes back with an empty id.
  Future<Player?> _choose(String title, String key, List<Player> others, {required bool mrW}) =>
      showChooseSheet<Player>(
        context,
        title: title,
        choices: (sheet) => [
          for (final p in others)
            ChunkyButton(
              key: ValueKey('$key-${p.id}'),
              label: p.name,
              expand: true,
              onPressed: () => Navigator.of(sheet).pop(p),
            ),
          if (mrW)
            ChunkyButton(
              key: ValueKey('$key-mrw'),
              label: 'Mr. W',
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => Navigator.of(sheet).pop(const Player(id: '', name: 'Mr. W', colorIndex: 0)),
            ),
        ],
      );

  /// Tug of Words: with nobody else about, straight to a match with Mr. W.
  /// Otherwise one list of everyone, with whose turn it is; a match going on
  /// opens, and anyone else starts one.
  Future<void> _playTug() async {
    if (_sheetUp) return;
    final rows = [
      for (final r in _rows)
        if (r.game == 'tug') r
    ];
    final others = _tugPartners();
    final mrW = rows.where((r) => r.partner == null).firstOrNull;
    if (others.isEmpty && rows.every((r) => r.partner == null)) return mrW == null ? _startTugWithMrW() : mrW.open();
    final open = {
      for (final r in rows)
        if (r.partner != null) r.partner!.id: r
    };
    final people = [
      ...others,
      // (Someone who has left the family since.)
      for (final r in open.values)
        if (!others.any((p) => p.id == r.partner!.id)) r.partner!,
    ];
    final full = _rows.length >= kMaxOpenFairGames;
    _sheetUp = true;
    final go = await showModalBottomSheet<VoidCallback>(
      context: context,
      backgroundColor: WColors.paper,
      isScrollControlled: true,
      builder: (sheet) {
        Widget who(String id, String name, _Row? row, VoidCallback start) => Padding(
              padding: const EdgeInsets.only(bottom: WSize.gap2),
              child: ChunkyButton(
                key: ValueKey('tug-start-$id'),
                label: row == null ? name : '$name: ${row.yourTurn ? 'your turn!' : 'waiting'}',
                kind: row?.yourTurn ?? false ? ChunkyKind.primary : ChunkyKind.secondary,
                expand: true,
                onPressed: row == null && full ? null : () => Navigator.of(sheet).pop(row?.open ?? start),
              ),
            );
        return SheetBars(
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(WSize.screenPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Who do you want to pull against?',
                      style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
                  const SizedBox(height: WSize.gap3),
                  for (final p in people) who(p.id, p.name, open[p.id], () => _startTug(p)),
                  who('mrw', 'Mr. W', mrW, _startTugWithMrW),
                  if (full)
                    Text('Six games are going. Finish one to start another.',
                        style: WText.label, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        );
      },
    );
    _sheetUp = false;
    if (mounted) go?.call();
  }

  Future<void> _startTug(Player partner) async {
    final member = ref.read(familyOnlineProvider).family?.member(partner.id);
    final kind = member == null ? TugWith.phone : TugWith.online;
    final id = member == null ? await startTugWithPlayer(ref, partner) : await startTugOnline(ref, member);
    if (!mounted) return;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't reach the family just now. Try again in a moment.")),
      );
      return;
    }
    await openTug(context, id, kind);
    if (mounted) await _collect();
  }

  Future<void> _startTugWithMrW() async {
    final id = await startTugWithMrW(ref);
    if (!mounted) return;
    await openTug(context, id);
    if (mounted) await _collect();
  }

  Future<void> _start() async {
    final choice = await _choose('Build a bridge with', 'fair-start', _bridgePartners(),
        mrW: ref.read(fairProvider).mrW.every((b) => b.game.done));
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
    if (mounted) {
      _closeSheet();
      await _collect();
    }
  }

  /// One tent's tile: a picture, its name, what it is, and the way to start.
  /// Two to a row (2026-12-07); a tile is as tall as its neighbour.
  _TentTile _tent(String title, String line, {required bool full, ChunkyButton? start, Widget? quick, String? foot}) =>
      _TentTile(
        title: title,
        quick: quick,
        line: line,
        full: full,
        start: start,
        foot: foot,
      );

  /// The Duck Pond card: today's pond, or who has picked.
  _TentTile _pondTent(FairData fair) {
    final today = fair.pond?.day == pondDayNumber(DateTime.now()) ? fair.pond : null;
    final done = today != null && today.done;
    final crowd = ref.watch(pondCrowdProvider);
    final names = [for (final p in crowd.others) crowd.names[p.player] ?? 'Someone'];
    final line = !done
        ? "Today's pond is ready."
        : names.isEmpty
            ? 'You picked your three. Nobody else yet.'
            : '${pickedLine(names)}. See the pond.';
    return _tent(
      'Duck Pond',
      line,
      full: false,
      start: ChunkyButton(
        key: const ValueKey('pond-open'),
        label: done ? 'See the pond' : (today != null && today.kept.isNotEmpty ? 'Keep going' : 'Play'),
        kind: done ? ChunkyKind.secondary : ChunkyKind.primary,
        expand: true,
        onPressed: () => _open(const DuckPondScreen()),
      ),
    );
  }

  /// Where the Helter Skelter stands: your turn, who stepped last, or a
  /// finished slide.
  (String, String) _slideLine(FairData fair) {
    final table = ref.watch(skelterTableProvider);
    final slide = table.slide;
    if (slide == null) return ('Change one letter at a time.', 'Play');
    if (slide.done) {
      return fair.slidesSeen.contains(slide.id)
          ? ('Change one letter at a time.', 'Play')
          : ('Down together! See the slide.', 'Play');
    }
    if (!slide.canStep(table.me, DateTime.now())) {
      return ('${table.nameOf(slide.steps.last.by)} added ${slide.lastWord}. Someone else is next.', 'Look');
    }
    return ('Turn ${slide.lastWord} into ${slide.bottom}.', 'Play');
  }

  /// The Big Balloon card: sandbags so far, or a lift-off to see.
  _TentTile _balloonTent(FairData fair) {
    final table = ref.watch(balloonTableProvider);
    final b = table.balloon;
    final String line;
    final String button;
    var kind = ChunkyKind.primary;
    if (b == null) {
      line = 'A balloon is ready for its first link.';
      button = 'Play';
    } else if (unseenLiftOff(b, table.me, fair.balloonSeen) != null) {
      line = 'Up, up and away! See it go.';
      button = 'See it go';
    } else if (b.done) {
      line = 'Lifted off! A new balloon starts on Monday.';
      button = 'Look';
      kind = ChunkyKind.secondary;
    } else if (addedToday(b, table.me, utcDayKey(DateTime.now()))) {
      line = "You've added today's link. Back tomorrow.";
      button = 'Look';
      kind = ChunkyKind.secondary;
    } else {
      line = '${b.bags} of ${b.goal} sandbags. Your word starts with ${b.startLetter}.';
      button = 'Add a link';
    }
    return _tent(
      'Big Balloon',
      line,
      full: false,
      foot: balloonFeedLine(table),
      start: ChunkyButton(
        key: const ValueKey('balloon-open'),
        label: button,
        kind: kind,
        expand: true,
        onPressed: () => _open(const BalloonScreen()),
      ),
    );
  }

  /// The Picture Post card: a post to spell, a result to see, one waiting for
  /// someone else to spell, or Send a post.
  _TentTile _postTent(FairData fair) {
    final table = ref.watch(postTableProvider);
    final claimed = fair.claimed.toSet();
    Post? incoming, result, draft, outgoing;
    for (final who in table.partners) {
      incoming ??= table.incoming(who);
      result ??= table.result(who, claimed);
      draft ??= table.draft(who);
      outgoing ??= table.outgoing(who);
    }
    final String line;
    final String button;
    var kind = ChunkyKind.primary;
    VoidCallback? open;
    if (incoming != null) {
      line = '${table.nameOf(incoming.from)} sent you a post.';
      button = 'Open it';
      final id = incoming.id;
      open = () => _open(PostScreen(postId: id));
    } else if (result != null) {
      final other = table.nameOf(result.from == table.me ? result.to : result.from);
      line = result.spelled ? 'Your post with $other is spelled! See it.' : 'The post with $other opened. See it.';
      button = 'See it';
      final id = result.id;
      open = () => _open(PostScreen(postId: id));
    } else if (draft != null) {
      line = 'Pick pictures for ${table.nameOf(draft.to)}.';
      button = 'Pick pictures';
      final id = draft.id;
      open = () => _open(PostScreen(postId: id));
    } else if (outgoing != null) {
      line = 'Waiting for ${table.nameOf(outgoing.to)} to spell it.';
      button = 'Look';
      kind = ChunkyKind.secondary;
      final id = outgoing.id;
      open = () => _open(PostScreen(postId: id));
    } else {
      line = 'Send a picture clue to someone.';
      button = 'Send a post';
      final free = [
        for (final who in table.partners)
          if (table.draft(who) == null && table.outgoing(who) == null) who,
      ];
      if (free.length <= 1) {
        final who = free.isEmpty ? kPostMrW : free.first;
        open = () => _open(PostScreen(partnerId: who));
      } else {
        open = () async {
          final choice = await _choose(
            'Send a post to',
            'post-start',
            [
              for (final who in free)
                if (who != kPostMrW) Player(id: who, name: table.nameOf(who), colorIndex: 0)
            ],
            mrW: free.contains(kPostMrW),
          );
          if (choice == null || !mounted) return;
          await _open(PostScreen(partnerId: choice.id.isEmpty ? kPostMrW : choice.id));
        };
      }
    }
    final stars = fair.postStars.values.fold<int>(0, (a, b) => a + b);
    return _tent(
      'Picture Post',
      line,
      full: false,
      start: ChunkyButton(
        key: const ValueKey('post-open'),
        label: button,
        kind: kind,
        expand: true,
        onPressed: open,
      ),
      foot: stars > 0 ? 'Stars together: $stars' : null,
    );
  }

  /// The Bottle Words card: Open it, or how today's went.
  _TentTile _bottleTent(FairData fair) {
    final today = fair.bottle?.day == utcDayKey(DateTime.now()) ? fair.bottle : null;
    final done = today != null && today.done;
    final line = !done
        ? "Gulp brought today's bottle."
        : today.found
            ? 'Opened in ${today.guesses.length}. Next one tomorrow.'
            : 'The bottle opened itself. Next one tomorrow.';
    return _tent(
      'Bottle Words',
      line,
      full: false,
      start: ChunkyButton(
        key: const ValueKey('bottle-open'),
        label: done ? 'Look again' : (today != null && today.guesses.isNotEmpty ? 'Keep going' : 'Open it'),
        kind: done ? ChunkyKind.secondary : ChunkyKind.primary,
        expand: true,
        onPressed: () => _open(const BottleScreen()),
      ),
      foot: fair.bottlesOpened > 0 ? 'Bottles opened: ${fair.bottlesOpened}' : null,
    );
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) {
      _closeSheet();
      await _collect();
    }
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
      receiveOnlineBottles(ref);
      final u = next.account?.uid;
      if (u == null || !_onTop) return;
      final claimed = ref.read(fairProvider).claimed;
      if (next.bridges.any((b) => b.game.done && b.has(u) && !claimed.contains(b.id)) ||
          next.tugs.any((t) => t.game.done && t.has(u) && !claimed.contains(tugClaimKey(t.id)))) {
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
    final mrWTugs = [
      for (final g in fair.mrWTugs)
        if (!g.done) g
    ];
    final phoneTugs = [
      for (final t in ref.watch(fairPhoneTugProvider))
        if (!t.game.done && t.has(me) && players.byId(t.partnerOf(me)) != null) t,
    ];
    final rows = <_Row>[
      for (final b in mrW)
        _Row(
            game: 'bridge',
            partner: null,
            line: _bridgeLine('Mr. W', b.game),
            yourTurn: b.game.turn == 0,
            open: () => _open(WordBridgeScreen(bridgeId: b.id))),
      for (final b in phone)
        _Row(
          game: 'bridge',
          partner: players.byId(b.partnerOf(me)),
          line: _bridgeLine(players.byId(b.partnerOf(me))!.name, b.game),
          yourTurn: b.game.turn == b.seatOf(me),
          open: () => _open(WordBridgeScreen(bridgeId: b.id, kind: BridgeWith.phone)),
          canPass: true,
        ),
      for (final b in onlineOpen)
        _Row(
          game: 'bridge',
          partner: _asPlayer(online.family?.member(b.partnerOf(uid!))),
          line: _bridgeLine(_asPlayer(online.family?.member(b.partnerOf(uid!))).name, b.game),
          yourTurn: b.game.turn == b.seatOf(uid!),
          open: () => _open(WordBridgeScreen(bridgeId: b.id, kind: BridgeWith.online)),
        ),
      for (final g in mrWTugs)
        _Row(
            game: 'tug',
            partner: null,
            line: _tugLine('Mr. W', g, 0, mrW: true),
            yourTurn: g.roundOf == 0,
            open: () => _open(TugScreen(tugId: g.id)),
            // Left while it was his turn: looking in lets him play.
            canLook: true),
      for (final t in phoneTugs)
        _Row(
          game: 'tug',
          partner: players.byId(t.partnerOf(me)),
          line: _tugLine(players.byId(t.partnerOf(me))!.name, t.game, t.game.seatOf(me)),
          yourTurn: t.game.roundOf == t.game.seatOf(me),
          open: () => _open(TugScreen(tugId: t.id, kind: TugWith.phone)),
          canPass: true,
        ),
      if (uid != null)
        for (final t in online.tugs)
          if (!t.game.done && t.has(uid))
            _Row(
              game: 'tug',
              partner: _asPlayer(online.family?.member(t.partnerOf(uid))),
              line: _tugLine(_asPlayer(online.family?.member(t.partnerOf(uid))).name, t.game, t.seatOf(uid)),
              yourTurn: t.game.roundOf == t.seatOf(uid),
              open: () => _open(TugScreen(tugId: t.id, kind: TugWith.online)),
              // The words so far, and Mr. W's help after a day.
              canLook: true,
            ),
    ]..sort((a, b) => (b.yourTurn ? 1 : 0) - (a.yourTurn ? 1 : 0));
    final full = rows.length >= kMaxOpenFairGames;
    final anyOther = _bridgePartners().isNotEmpty;
    final canStartMrW = mrW.isEmpty;
    final choosing = players.isFamily || _inOnlineFamily(online);
    final now = DateTime.now();
    final (slideLine, slideButton) = _slideLine(fair);
    final tents = <String, _TentTile>{
      'bridge': _tent(
        'Word Bridge',
        'Build one word across the river, taking turns.',
        full: full,
        quick: canStartMrW
            ? ChunkyButton(
                key: const ValueKey('bridge-quick'),
                label: 'Quick bridge with Mr. W',
                kind: ChunkyKind.secondary,
                expand: true,
                onPressed: () async {
                  await openBridgeWithMrW(context, ref, quick: true);
                  if (mounted) {
                    _closeSheet();
                    await _collect();
                  }
                },
              )
            : null,
        start: choosing && (anyOther || canStartMrW)
            ? ChunkyButton(
                key: const ValueKey('fair-start'),
                label: 'Start a bridge',
                expand: true,
                onPressed: _start,
              )
            : canStartMrW
                ? ChunkyButton(
                    key: const ValueKey('fair-start-mrw'),
                    label: 'Start a bridge with Mr. W',
                    expand: true,
                    onPressed: () async {
                      await openBridgeWithMrW(context, ref);
                      if (mounted) {
                        _closeSheet();
                        await _collect();
                      }
                    },
                  )
                : null,
      ),
      'tug': _tent(
        'Tug of Words',
        switch (rows.where((r) => r.game == 'tug' && r.yourTurn).firstOrNull) {
          final r? => '${r.partner?.name ?? 'Mr. W'} is waiting for you.',
          null => 'Spell words to pull the rope.',
        },
        full: false,
      ),
      'pond': _pondTent(fair),
      'skelter': _tent('Helter Skelter', slideLine, full: false),
      'balloon': _balloonTent(fair),
      'post': _postTent(fair),
      'bottle': _bottleTent(fair),
    };
    _tents = tents;
    _rows = rows;
    _going = {for (final r in rows.reversed) r.game: r.open}; // yours to play wins
    int yourTurns(String game) => rows.where((r) => r.game == game && r.yourTurn).length;
    final waiting = <String, int>{
      'bridge': yourTurns('bridge'),
      'tug': yourTurns('tug'),
      'pond': ref.watch(pondWaitingProvider),
      'skelter': ref.watch(slideWaitingProvider),
      'balloon': ref.watch(balloonWaitingProvider),
      'post': ref.watch(postWaitingProvider),
      'bottle': ref.watch(bottleWaitingProvider),
    };
    const cardColors = {
      'bridge': WColors.skyTint,
      'tug': WColors.coralTint,
      'pond': WColors.sunTint,
      'post': Color(0xFFE6D5F5),
      'skelter': WColors.lilacTint,
      'balloon': WColors.sunTint,
      'bottle': WColors.skyTint,
    };
    final used = fair.coinsDay == utcDayKey(now) ? fair.coinsCount : 0;
    final left = ref.watch(fairLeftoversProvider);
    final going = <Widget>[
      // (Matches of Tug of Words are in its own list.)
      for (final r in rows)
        if (r.game != 'tug')
          Padding(
            padding: const EdgeInsets.only(bottom: WSize.gap2),
            child: _GameRow(
              partner: r.partner?.name ?? 'Mr. W',
              line: r.line,
              yourTurn: r.yourTurn,
              onPlay: r.open,
              onLook: !r.canLook || r.yourTurn ? null : r.open,
              onPass: !r.canPass || r.yourTurn
                  ? null
                  : () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => PassPhoneScreen(player: r.partner!))),
            ),
          ),
      for (final b in fair.fromFamily)
        Padding(
          padding: const EdgeInsets.only(bottom: WSize.gap2),
          child: ChunkyCard(
            key: ValueKey('bottle-from-${b.id}'),
            color: WColors.sunTint,
            child: Row(children: [
              Expanded(
                child: Text('A bottle from ${b.fromName}', style: WText.bodyBold),
              ),
              ChunkyButton(
                label: 'Open',
                size: ChunkySize.small,
                onPressed: () => _open(BottleScreen(familyId: b.id)),
              ),
            ]),
          ),
        ),
      // A hidden game still going, until it is finished.
      for (final e in tents.entries)
        if (left.contains(_homeOf[e.key]))
          Padding(
            padding: const EdgeInsets.only(bottom: WSize.gap2),
            child: ChunkyCard(
              key: ValueKey('left-${e.key}'),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(e.value.title, style: WText.bodyBold),
                    Text(e.value.line, style: WText.body),
                  ]),
                ),
                const SizedBox(width: WSize.gap2),
                ChunkyButton(
                  key: ValueKey('left-open-${e.key}'),
                  label: 'Open',
                  size: ChunkySize.small,
                  onPressed: e.value.start?.onPressed,
                ),
              ]),
            ),
          ),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: const Color(0xFF4AA8E0),
        body: Stack(
          fit: StackFit.expand,
          children: [
            FairIsland(
              prizesUsed: used,
              prizesPerDay: kPaidBridgesPerDay,
              going: going,
              onGame: (g) => g == FairGame.tug ? _playTug() : _open(const SkelterScreen()),
              cards: [
                for (final e in tents.entries)
                  if (_homeOf[e.key]!.isOpen)
                    FairCard(
                      id: e.key,
                      title: e.value.title,
                      line: e.value.line,
                      picture: _homeOf[e.key]!.art,
                      color: cardColors[e.key]!,
                      waiting: waiting[e.key] ?? 0,
                      button: e.key == 'skelter' ? slideButton : (e.value.start?.label == 'Look' ? 'Look' : 'Play'),
                      onPlay: () => _play(e.key, e.value),
                      onTap: () => _kPlainGames.contains(e.key) ? _play(e.key, e.value) : _showSheet(e.key, e.value),
                    ),
                // For the whole family, once there are three of you.
                if (ref.watch(roundTableProvider).enough)
                  for (final kind in RoundKind.values) _roundCard(kind),
                // Hide the hen and Draw it need somebody to play with.
                if (ref.watch(playTableProvider).people.isNotEmpty)
                  for (final kind in PlayKind.values) _playCard(kind),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(WSize.screenPadding),
                  child: Row(children: [
                    ChunkyIconButton(
                      icon: Icons.arrow_back,
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('Carnival', maxLines: 1, style: WText.heading.copyWith(fontSize: 28, color: WColors.ink)),
                        Text('Pick a game', maxLines: 1, style: WText.bodyBold.copyWith(fontSize: 17, height: 1)),
                      ]),
                    ),
                    const SizedBox(width: WSize.tapTarget),
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  FairCard _playCard(PlayKind kind) {
    final hen = kind == PlayKind.hen, table = ref.watch(playTableProvider);
    final waits = [for (final t in ref.watch(playWaitingProvider)) if (t.kind == kind) t];
    final first = waits.firstOrNull;
    final news = first == null ? null : PlayNews(turn: first, partner: table.who(first.partnerOf(table.me.id)));
    void go() => playKind(context, ref, kind);
    return FairCard(
      id: kind.name,
      title: kind.title,
      line: news?.headline ?? (hen ? 'Hide her for someone to find.' : 'Draw a word. They guess it.'),
      art: hen ? const HenPicture(size: 84) : const DrawPicture(size: 84),
      color: hen ? WColors.leafTint : WColors.skyTint,
      waiting: waits.length,
      button: 'Play',
      onPlay: go,
      onTap: go,
    );
  }

  FairCard _roundCard(RoundKind kind) {
    final pass = kind == RoundKind.pass, table = ref.watch(roundTableProvider), now = DateTime.now();
    final waits = table.waitingIn(kind), open = table.open(kind);
    final news = waits == null ? null : roundNews([waits], table.me.id, now, table.play.who).firstOrNull;
    final going = open != null && waits == null && !open.stuck(now);
    void go() => _open(roundScreenFor(kind));
    return FairCard(
      id: kind.name,
      title: kind.title,
      line: news?.headline ??
          (going
              ? (pass ? 'It is going round the family.' : 'The others are answering.')
              : (pass ? 'Draw, guess, draw, guess...' : 'Guess who gave which answer.')),
      art: pass ? const PassPicture() : WhoPicture(people: table.play.people.take(2).toList()),
      color: pass ? WColors.sunTint : WColors.lilacTint,
      waiting: waits == null ? 0 : 1,
      button: going ? 'Look' : 'Play',
      onPlay: go,
      onTap: go,
    );
  }

  // ── spec-37: a game's sheet over the island ──────────────────────────────

  bool _sheetUp = false;

  void _closeSheet() {
    if (!_sheetUp || !mounted) return;
    _sheetUp = false;
    Navigator.of(context).popUntil((r) => r == ModalRoute.of(context));
  }

  /// The two open games go straight on. For the others the sheet comes first the first time (how to play),
  /// and when there is a choice to make or nothing to start.
  Future<void> _play(String id, _TentTile t) async {
    if (id == 'tug') return _playTug();
    if (id == 'skelter') return _open(const SkelterScreen());
    // Nothing to start (one match with Mr. W at a time): the one going on.
    if (t.start == null && _going[id] != null) return _going[id]!();
    final go = t.start?.onPressed;
    final played = (await loadFairHomes()).played.containsKey(_homeOf[id]?.name);
    if (!mounted || _sheetUp) return;
    if (!played || t.full || t.quick != null || go == null) return _showSheet(id, t);
    go();
  }

  Future<void> _showSheet(String id, _TentTile t) async {
    final played = (await loadFairHomes()).played.containsKey(_homeOf[id]?.name);
    if (!mounted || _sheetUp) return;
    _sheetUp = true;
    await showFairSheet(
      context,
      FairGameSheet(
        title: t.title,
        howToOpen: !played,
        howTo: _howTo[id]!,
        prize: _prize[id]!,
        status: t.full ? 'Six games going. Finish one to start another.' : t.line,
        foot: t.foot,
        home: switch (_homeOf[id]) {
          final g? => FairHomeLine(game: g),
          null => null,
        },
        actions: [
          if (t.start == null && _going[id] != null)
            ChunkyButton(
              key: const ValueKey('fair-go-on'),
              label: 'Go to your match',
              expand: true,
              onPressed: _going[id],
            ),
          if (!t.full && t.start != null) t.start!,
          if (!t.full && t.quick != null) t.quick!
        ],
      ),
    );
    _sheetUp = false;
  }
}

/// spec-44 B: each tent's game, for its home building.
const _homeOf = <String, FairGame>{
  'bridge': FairGame.bridge,
  'tug': FairGame.tug,
  'pond': FairGame.pond,
  'skelter': FairGame.slide,
  'balloon': FairGame.balloon,
  'post': FairGame.post,
  'bottle': FairGame.bottle,
};

/// Played with one tap, with no sheet in between.
const _kPlainGames = {'tug', 'skelter'};

const _howTo = <String, List<String>>{
  'bridge': ['You share one secret word.', 'Take turns laying 1 to 3 letters.', 'Any real word that fits wins.'],
  'pond': ['Tap ducks to spell a word.', 'Keep three words.', 'A word only you found is gold.'],
  'balloon': ['Add one word a day.', 'It starts with the last letter.', 'Enough words and it lifts off.'],
  'post': ['Send pictures as a clue.', 'Your friend spells the word.'],
  'bottle': ['Guess the secret word.', 'Green: right. Yellow: wrong place.'],
};

const _prize = <String, String>{
  'bridge': '10 coins, or 5 with Mr. W',
  'pond': '10 coins, once a day',
  'balloon': '15 coins each at lift-off',
  'post': 'Up to 3 stars',
  'bottle': '10 coins, once a day',
};

/// A game's name, where it stands and its buttons (shown in its sheet).
class _TentTile {
  const _TentTile({required this.title, required this.line, required this.full, this.start, this.quick, this.foot});

  final String title;
  final String line;
  final bool full;
  final ChunkyButton? start;

  /// A short game with Mr. W (Word Bridge, Helter Skelter).
  final Widget? quick;
  final String? foot;
}

Player _asPlayer(OnlineMember? m) => m == null
    ? const Player(id: '', name: 'Someone', colorIndex: 0)
    : Player(id: m.uid, name: m.name, colorIndex: m.colorIndex, look: m.look);

/// "Bridge with Sam · PLAN _ _".
String _bridgeLine(String partner, BridgeGame g) =>
    'Bridge with $partner · ${[g.word, for (var i = g.planks.length; i < g.length; i++) '_'].join(' ').trim()}';

/// "Tug with Sam · Sam has played", "· your round" or "· Sam's round".
String _tugLine(String partner, TugGame g, int seat, {bool mrW = false}) {
  final what = g.roundOf != seat
      ? "$partner's round"
      : g.finished[1 - seat] && !mrW
          ? '$partner has played'
          : 'your round';
  return 'Tug with $partner · $what';
}

class _Row {
  _Row(
      {required this.game,
      required this.partner,
      required this.line,
      required this.yourTurn,
      required this.open,
      this.canPass = false,
      this.canLook = false});
  final String game; // bridge or tug
  final Player? partner; // null: Mr. W
  final String line;
  final bool yourTurn;
  final VoidCallback open;

  /// A player of this phone: the phone can be passed to them.
  final bool canPass;

  /// Can be opened while it isn't your turn.
  final bool canLook;
}

/// One game: who with, how far it is, and Play (your turn), Pass (a player of
/// this phone's turn) or Look.
class _GameRow extends StatelessWidget {
  const _GameRow(
      {required this.partner,
      required this.line,
      required this.yourTurn,
      required this.onPlay,
      this.onPass,
      this.onLook});

  final String partner;
  final String line;
  final bool yourTurn;
  final VoidCallback onPlay;
  final VoidCallback? onPass;
  final VoidCallback? onLook;

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      color: yourTurn ? WColors.sunTint : WColors.card,
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(yourTurn ? 'Your turn' : "$partner's turn", style: WText.bodyBold),
              Text(line, style: WText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        if (yourTurn)
          ChunkyButton(label: 'Play', size: ChunkySize.small, onPressed: onPlay)
        else if (onPass != null)
          ChunkyButton(label: 'Pass', size: ChunkySize.small, kind: ChunkyKind.secondary, onPressed: onPass)
        else if (onLook != null)
          ChunkyButton(label: 'Look', size: ChunkySize.small, kind: ChunkyKind.secondary, onPressed: onLook),
      ]),
    );
  }
}
