import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fair/fair_controller.dart';
import '../online/family_online_controller.dart';
import '../online/family_villages.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../sound/sound_service.dart';
import '../ui/tokens.dart';
import 'game_check.dart';
import 'game_notes.dart';
import 'reminder_backend.dart';
import 'reminder_controller.dart';

/// Counts the pages where the family's games are already in view: nothing is
/// announced over them.
class FairOpen extends StatefulWidget {
  const FairOpen({super.key, required this.child});
  final Widget child;

  static int _open = 0;
  static void enter() => _open++;
  static void leave() => _open--;
  static bool get now => _open > 0;

  @override
  State<FairOpen> createState() => _FairOpenState();
}

class _FairOpenState extends State<FairOpen> {
  @override
  void initState() {
    super.initState();
    FairOpen.enter();
  }

  @override
  void dispose() {
    FairOpen.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Tells you when someone in the family starts a game with you or answers
/// your turn: a small banner while you play, a phone notification while the
/// app is put away. (On Home, a turn plays as a scene instead.)
class GameNotesWatch extends ConsumerStatefulWidget {
  const GameNotesWatch({super.key, required this.child, this.settle = const Duration(seconds: 3)});

  final Widget child;

  /// How long news waits before it is told, so Home can play it first.
  final Duration settle;

  @override
  ConsumerState<GameNotesWatch> createState() => _GameNotesWatchState();
}

class _GameNotesWatchState extends ConsumerState<GameNotesWatch> {
  late final AppLifecycleListener _listener;
  final _port = ReceivePort();
  Timer? _wait;
  OverlayEntry? _banner;
  bool _away = false;
  bool _looking = false, _lookAgain = false;
  String? _savedNames;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onHide: _hidden, onShow: _shown);
    _shown();
    unawaited(ref.read(reminderProvider.notifier).ready.then((_) {
      if (mounted && ref.read(reminderProvider).gamesOn) unawaited(ref.read(reminderBackendProvider).watchGames(true));
    }));
  }

  @override
  void dispose() {
    IsolateNameServer.removePortNameMapping(kAppOpenName);
    _port.close();
    _listener.dispose();
    _wait?.cancel();
    _banner?.remove();
    super.dispose();
  }

  void _shown() {
    _away = false;
    IsolateNameServer.removePortNameMapping(kAppOpenName);
    IsolateNameServer.registerPortWithName(_port.sendPort, kAppOpenName);
    // Whatever they said is on the screen now, or on the Games button.
    unawaited(ref.read(reminderBackendProvider).clearGames());
    _soon();
  }

  void _hidden() {
    _away = true;
    IsolateNameServer.removePortNameMapping(kAppOpenName);
    _wait?.cancel();
    _banner?.remove();
    _banner = null;
  }

  void _soon() {
    _wait?.cancel();
    _wait = Timer(_away ? const Duration(milliseconds: 300) : widget.settle, _look);
  }

  Future<void> _look() async {
    if (_looking) {
      _lookAgain = true;
      return;
    }
    _looking = true;
    try {
      await _tell();
    } catch (e) {
      debugPrint('Family games: $e');
    } finally {
      _looking = false;
      if (_lookAgain && mounted) {
        _lookAgain = false;
        _soon();
      }
    }
  }

  Future<void> _tell() async {
    await ref.read(fairProvider.notifier).ready;
    await ref.read(reminderProvider.notifier).ready;
    if (!mounted) return;
    final online = ref.read(familyOnlineProvider), uid = online.account?.uid, family = online.family;
    if (uid == null || family == null) return;
    final me = ref.read(playersProvider).current;
    final names = familyNames([for (final m in family.members) familyPlayer(online, m.uid)]);
    if (names != _savedNames) {
      _savedNames = names;
      await saveFamilyNames(me.prefix, names);
    }
    final notes = gameNotes(
      uid: uid,
      now: GamesNow(
        tugs: online.tugs,
        bridges: online.bridges,
        posts: online.posts,
        plays: online.plays,
        rounds: online.rounds,
        talk: online.talk,
        bottles: online.bottles,
        slides: online.slides,
        asks: family.requests,
      ),
      claimed: ref.read(fairProvider).claimed,
      member: (id) => family.member(id) == null ? null : familyPlayer(online, id),
      talkSeen: online.talkSeen,
    );
    final told = ToldNotes(me.prefix);
    final fresh = await told.fresh(notes);
    if (fresh.isEmpty || !mounted || ref.read(currentPlayerIdProvider) != me.id) return;
    if (_away) {
      if (!ref.read(reminderProvider).gamesOn) return;
      final many = ref.read(playersProvider).isFamily;
      for (final n in fresh) {
        await ref.read(reminderBackendProvider).showGame(n, forWhom: many ? me.name : null);
      }
      return told.tell(fresh);
    }
    // Everything on the fair's own pages is already in view.
    if (FairOpen.now) return told.tell(fresh);
    // Home plays a turn as a scene, as soon as it is calm; it has none for a
    // bottle.
    final home = ModalRoute.of(context)?.isCurrent ?? true;
    final here = [for (final n in fresh) if (!home || !n.scene) n];
    if (here.isEmpty) return;
    await told.tell(here);
    if (mounted && !_away) _show(here.last);
  }

  void _show(GameNote note) {
    final overlay = Navigator.maybeOf(context)?.overlay;
    if (overlay == null) return;
    _banner?.remove();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _GameBanner(
        note: note,
        onDone: () {
          if (_banner == entry) {
            entry.remove();
            _banner = null;
          }
        },
      ),
    );
    _banner = entry;
    overlay.insert(entry);
    playSfx(context, Sfx.whoosh);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
        familyOnlineProvider
            .select((s) => (s.account, s.family, s.tugs, s.bridges, s.posts, s.bottles, s.slides)),
        (_, __) => _soon());
    return widget.child;
  }
}

/// Slides in under the status bar, stays a few seconds, and goes (a tap sends
/// it away sooner). It never opens anything: you may be in the middle of a word.
class _GameBanner extends StatefulWidget {
  const _GameBanner({required this.note, required this.onDone});
  final GameNote note;
  final VoidCallback onDone;

  @override
  State<_GameBanner> createState() => _GameBannerState();
}

class _GameBannerState extends State<_GameBanner> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 380));
  Timer? _stay;

  @override
  void initState() {
    super.initState();
    _in.forward();
    _stay = Timer(const Duration(seconds: 5), _leave);
  }

  Future<void> _leave() async {
    _stay?.cancel();
    if (!mounted) return;
    if (!MediaQuery.of(context).disableAnimations) await _in.reverse();
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _stay?.cancel();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    final card = Semantics(
      liveRegion: true,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          key: const ValueKey('game-banner'),
          onTap: _leave,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            decoration: BoxDecoration(
              color: WColors.card,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              borderRadius: BorderRadius.circular(WSize.radiusCard),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: Row(children: [
              PlayerAvatar(player: widget.note.who, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.note.title, style: WText.bodyBold),
                  Text(widget.note.where, style: WText.label),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    return Positioned(
      left: WSize.screenPadding,
      right: WSize.screenPadding,
      top: MediaQuery.of(context).padding.top + 8,
      child: still
          ? card
          : SlideTransition(
              position: Tween(begin: const Offset(0, -1.8), end: Offset.zero)
                  .animate(CurvedAnimation(parent: _in, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn)),
              child: card,
            ),
    );
  }
}
