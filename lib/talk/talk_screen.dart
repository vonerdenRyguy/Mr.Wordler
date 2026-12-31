import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../fair/fair_controller.dart' show fairProvider;
import '../fair/fair_homes.dart' show FairGame;
import '../fair/turn_news.dart';
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../online/family_villages.dart' show familyPlayer;
import '../online/helping.dart' show kStickers;
import '../play/hung_drawings.dart' show DrawPicture;
import '../play/play_turn.dart' show PlayKind, PlayTurn;
import '../play/play_widgets.dart';
import '../play/round_game.dart' show PassRound;
import '../play/round_widgets.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../reminders/game_notes_watch.dart' show FairOpen;
import '../screens/helping_screens.dart' show StickerTile;
import '../sound/sound_service.dart';
import '../ui/choose_sheet.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import 'safety.dart';
import 'talk.dart';

// Family talk (spec-48): what the family says, the turns that wait for you, and
// one line to say something. Whoever may not type taps ready-made words.

class TalkScreen extends ConsumerStatefulWidget {
  const TalkScreen({super.key});

  @override
  ConsumerState<TalkScreen> createState() => _TalkScreenState();
}

class _TalkScreenState extends ConsumerState<TalkScreen> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _wrong;

  @override
  void initState() {
    super.initState();
    // Read while it is open, so nothing here is told as news.
    FairOpen.enter();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _read();
      if (mounted && !await safetyFirst(context, ref) && mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    FairOpen.leave();
    _text.dispose();
    super.dispose();
  }

  void _read() {
    if (mounted) unawaited(ref.read(familyOnlineProvider.notifier).talkRead());
  }

  Future<bool> _say(String text) async {
    if (_busy) return false;
    setState(() => _busy = true);
    final ok = await ref.read(familyOnlineProvider.notifier).say(text);
    if (!mounted) return ok;
    setState(() => _busy = false);
    ok ? playSfx(context, Sfx.whoosh) : _tell("Couldn't send it. Check the internet and try again.");
    return ok;
  }

  Future<void> _sendTyped() async {
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    final filter = await ref.read(talkFilterProvider.future);
    if (!mounted) return;
    // (A typed "#3" would read as ready-made.)
    if (isReadyMade(text)) return setState(() => _wrong = 'Say it with a few more words.');
    if (filter.rude(text)) return setState(() => _wrong = "Let's keep it kind. Try other words.");
    setState(() => _wrong = null);
    if (await _say(text) && mounted) _text.clear();
  }

  void _tell(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _stickers() async {
    FocusScope.of(context).unfocus();
    final id = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: WColors.paper,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: LayoutBuilder(
            builder: (_, box) => Wrap(spacing: 10, runSpacing: 14, children: [
              for (final s in kStickers)
                SizedBox(
                  width: (box.maxWidth - 20) / 3 - .1,
                  child: StickerTile(sticker: s, size: 104, onTap: () => Navigator.of(sheet).pop(s.id)),
                ),
            ]),
          ),
        ),
      ),
    );
    if (id != null && mounted) await _say(stickerText(id));
  }

  /// What you can do with a message.
  Future<void> _open(TalkMessage m) async {
    final online = ref.read(familyOnlineProvider), notifier = ref.read(familyOnlineProvider.notifier);
    final mine = m.by == online.account?.uid, adult = online.me?.adult ?? false, who = familyPlayer(online, m.by).name;
    final asked = online.talk.flags.containsKey(m.n);
    final pick = await showChooseSheet<String>(context, title: mine ? 'Your message' : 'From $who', choices: (sheet) {
      Widget one(String id, String label, [ChunkyKind kind = ChunkyKind.secondary]) => ChunkyButton(
          key: ValueKey('talk-$id'), label: label, kind: kind, expand: true, onPressed: () => Navigator.of(sheet).pop(id));
      return [
        if (mine || adult) one('away', 'Take it away'),
        if (adult && asked) one('fine', 'It is fine'),
        if (!mine && !adult && !asked) one('tell', 'Tell a grown-up', ChunkyKind.primary),
        one('back', 'Go back'),
      ];
    });
    if (!mounted) return;
    final ok = switch (pick) {
      'away' => await notifier.takeAway(m.n),
      'fine' => await notifier.itIsFine(m.n),
      'tell' => await notifier.tellGrownUp(m.n),
      _ => true,
    };
    if (!mounted) return;
    if (!ok) return _tell("Couldn't do it. Check the internet and try again.");
    if (pick == 'tell') _tell('Thank you. A grown-up will look at it.');
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(familyOnlineProvider), me = online.account?.uid;
    ref.watch(fairProvider);
    ref.listen(familyOnlineProvider.select((s) => s.talk.last), (_, __) => _read());
    final filter = ref.watch(talkFilterProvider).valueOrNull;
    final adult = online.me?.adult ?? false;
    // The turns that wait for you: the two newest.
    final turns = turnNews(ref), waiting = turns.length > 2 ? turns.sublist(turns.length - 2) : turns;
    return Scaffold(
      backgroundColor: const Color(0xFFE9F3E2),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              ChunkyIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop()),
              Expanded(
                child: Column(children: [
                  Text('Family talk', style: WText.heading.copyWith(fontSize: 25, color: WColors.ink)),
                  Text('The last $kTalkKept messages stay here',
                      textAlign: TextAlign.center, style: WText.label.copyWith(color: WColors.ink)),
                ]),
              ),
              adult
                  ? ChunkyIconButton(
                      key: const ValueKey('talk-typers'),
                      icon: Icons.keyboard_rounded,
                      tooltip: 'Who can type?',
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TypersScreen())),
                    )
                  : const SizedBox(width: WSize.tapTarget),
            ]),
            Expanded(
              child: online.talk.messages.isEmpty && waiting.isEmpty
                  ? Center(
                      child: Text('Nobody has said anything yet.\nSay hello!',
                          textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 20, color: WColors.ink)),
                    )
                  : ListView(
                      // The newest at the bottom, where you are.
                      reverse: true,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      children: [
                        for (final n in waiting.reversed) _TurnLine(news: n),
                        for (final m in online.talk.messages.reversed)
                          _Bubble(
                            key: ValueKey('talk-message-${m.n}'),
                            message: m,
                            who: familyPlayer(online, m.by),
                            mine: m.by == me,
                            hidden: !isReadyMade(m.text) && (filter?.rude(m.text) ?? false),
                            asked: switch (online.talk.flags[m.n]) {
                              final by? when adult => '${familyPlayer(online, by).name} asks a grown-up to look at this',
                              final by? when by == me => 'You told a grown-up',
                              _ => null,
                            },
                            onTap: () => _open(m),
                          ),
                      ],
                    ),
            ),
            if (online.mayType) _typing() else _picking(),
          ]),
        ),
      ),
    );
  }

  Widget _typing() => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ChunkyIconButton(
            key: const ValueKey('talk-stickers'),
            icon: Icons.emoji_emotions_rounded,
            tooltip: 'Stickers',
            onPressed: _busy ? null : _stickers),
        const SizedBox(width: 8),
        Expanded(
          child: SayBox(
            key: const ValueKey('talk-box'),
            text: _text,
            hint: 'Say something',
            most: kTalkLetters,
            lines: 4,
            error: _wrong,
            onSend: _sendTyped,
          ),
        ),
        const SizedBox(width: 8),
        ChunkyIconButton(
            key: const ValueKey('talk-send'),
            icon: Icons.send_rounded,
            tooltip: 'Send',
            onPressed: _busy ? null : _sendTyped),
      ]);

  Widget _picking() => PlayCard(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Tap what you want to say',
              textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 21, color: WColors.ink)),
          const SizedBox(height: 10),
          // (With very large words these scroll, so the messages stay in view.)
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .36),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 4),
              child: Wrap(alignment: WrapAlignment.center, spacing: 9, runSpacing: 10, children: [
                for (final (i, t) in kReadyWords.indexed)
                  WordChip(key: ValueKey('talk-ready-$i'), text: t, onTap: _busy ? null : () => _say(readyText(i))),
                WordChip(
                    key: const ValueKey('talk-stickers'), text: 'Stickers', color: WColors.sun, onTap: _busy ? null : _stickers),
              ]),
            ),
          ),
        ]),
      );
}

/// What somebody said.
class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.message,
    required this.who,
    required this.mine,
    required this.hidden,
    this.asked,
    required this.onTap,
  });

  final TalkMessage message;
  final Player who;
  final bool mine, hidden;

  /// Somebody wants a grown-up to look at it.
  final String? asked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sticker = hidden ? null : message.sticker;
    final ink = WText.body.copyWith(fontSize: 18, height: 1.25, color: WColors.ink);
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[PlayerAvatar(player: who, size: 42), const SizedBox(width: 7)],
          Flexible(
            child: Semantics(
              button: true,
              label: '${mine ? 'You' : who.name}: ${hidden ? 'hidden' : message.words}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onTap,
                onLongPress: onTap,
                child: Container(
                  margin: EdgeInsets.only(left: mine ? 60 : 0, right: mine ? 0 : 34),
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 9),
                  decoration: BoxDecoration(
                    color: mine ? const Color(0xFFCFEFB6) : WColors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(mine ? 18 : 4),
                      bottomRight: Radius.circular(mine ? 4 : 18),
                    ),
                    border: Border.all(color: asked == null ? WColors.ink : WColors.brick, width: asked == null ? 1.5 : 3),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!mine) Text(who.name, style: WText.label.copyWith(fontSize: 15, color: WColors.muted)),
                    if (sticker != null) Text(sticker.glyph, style: const TextStyle(fontSize: 44, height: 1.2)),
                    hidden
                        ? Text('This message is hidden.', style: ink.copyWith(fontStyle: FontStyle.italic))
                        : Text(message.words, style: ink),
                    if (asked case final a?) Text(a, style: WText.bodyBold.copyWith(fontSize: 15, color: WColors.brick)),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A turn that waits for you, with its button.
class _TurnLine extends StatelessWidget {
  const _TurnLine({required this.news});
  final TurnNews news;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 11),
        child: Container(
          key: ValueKey('talk-${news.key}'),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF0C2),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          ),
          child: Row(children: [
            SizedBox(
              width: 66,
              height: 50,
              child: FittedBox(
                child: switch (news) {
                  PlayNews(turn: PlayTurn(kind: PlayKind.hen)) => const HenPicture(),
                  PlayNews _ => const DrawPicture(),
                  RoundNews(round: PassRound()) => const PassPicture(),
                  RoundNews _ => const WhoPicture(),
                  TugNews _ => Image.asset(FairGame.tug.art, height: 84),
                  SlideNews _ => Image.asset(FairGame.slide.art, height: 84),
                  BridgeNews _ => Image.asset(FairGame.bridge.art, height: 84),
                  PostNews _ => Image.asset(FairGame.post.art, height: 84),
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(news.headline, style: WText.bodyBold.copyWith(fontSize: 17, height: 1.2, color: WColors.ink))),
            const SizedBox(width: 8),
            ChunkyButton(
              label: news.now,
              size: ChunkySize.small,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => news.screen())),
            ),
          ]),
        ),
      );
}

/// Grown-ups decide who may type.
class TypersScreen extends ConsumerWidget {
  const TypersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(familyOnlineProvider);
    final kids = [for (final m in online.family?.members ?? const <OnlineMember>[]) if (!m.adult) m];
    return WordlerScaffold(
      title: 'Who can type?',
      body: ListView(padding: const EdgeInsets.all(WSize.screenPadding), children: [
        Text(
          'Only your family can read the messages. A grown-up decides for everyone under 18.',
          textAlign: TextAlign.center,
          style: WText.body.copyWith(fontSize: 18, height: 1.3),
        ),
        const SizedBox(height: 8),
        if (kids.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text('Everyone in your family is a grown-up, so everyone can type.',
                textAlign: TextAlign.center, style: WText.bodyBold.copyWith(fontSize: 18)),
          ),
        for (final m in kids)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: PlayCard(
              padding: const EdgeInsets.fromLTRB(12, 9, 8, 9),
              child: Row(children: [
                PlayerAvatar(player: familyPlayer(online, m.uid), size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.name, style: WText.heading.copyWith(fontSize: 20)),
                    Text(online.typers.contains(m.uid) ? 'Can type' : 'Ready-made words',
                        style: WText.body.copyWith(fontSize: 16)),
                  ]),
                ),
                Switch(
                  key: ValueKey('may-type-${m.uid}'),
                  value: online.typers.contains(m.uid),
                  activeColor: Colors.white,
                  activeTrackColor: WColors.grass,
                  onChanged: (on) async {
                    final ok = await ref.read(familyOnlineProvider.notifier).letType(m.uid, on);
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Couldn't change it. Check the internet and try again.")));
                    }
                  },
                ),
              ]),
            ),
          ),
        const SizedBox(height: 26),
        Text('Tap a message to take it away. Kids can tap one to tell a grown-up, and you will see it with a red edge.',
            textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 18, height: 1.3)),
      ]),
    );
  }
}
