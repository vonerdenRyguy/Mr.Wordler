import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dictionary/word_speaker.dart';
import '../game/letter_tile.dart';
import '../players/players.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../ui/chunky_button.dart';
import '../ui/home_nav.dart';
import '../ui/tokens.dart';

// First-time tips (Sprint 1): the first time something new happens, Mr. W
// shows one short card saying what it is and what to do, then never again
// for that player. One card at a time, never two back to back: a tip that
// can't show now simply waits for the next time its moment comes round.

enum FirstTip {
  village,
  planet,
  swap,
  journey,
  villager,
  villagerHome,
  newRegion,
  riddleStone,
  daily,
  loreBook,
  shop,
  family,
  villagerAsk,
  townLife,
  letterBag,
  lantern,
}

class FirstTipInfo {
  const FirstTipInfo({required this.title, required this.text, this.tiles = '', this.block = const [], this.icon});

  final String title;

  /// At most two sentences.
  final String text;

  /// Letters drawn as tiles for the picture ('' to use [icon]).
  final String tiles;

  /// Rows of letters drawn as a block of tiles instead.
  final List<String> block;
  final IconData? icon;
}

extension FirstTipText on FirstTip {
  FirstTipInfo get info => switch (this) {
        FirstTip.village => const FirstTipInfo(
            title: 'Your village',
            text: 'Tap a letter, then tap a square. Your first word goes on the gold star, and every word after it must touch your village.',
            icon: Icons.star_rounded),
        FirstTip.planet => const FirstTipInfo(
            title: 'Your planet, up close',
            text: 'Drag to look around and pinch to zoom. Tap Build to go back to your letters.',
            icon: Icons.public_rounded),
        FirstTip.swap => const FirstTipInfo(
            title: 'Stuck on your letters?',
            text: 'Swap gives you new ones. One is free every hour.',
            icon: Icons.swap_horiz_rounded),
        FirstTip.journey => const FirstTipInfo(
            title: 'What to build next',
            text: 'Every region has its own buildings. Your whole climb is on Me.',
            icon: Icons.map_rounded),
        FirstTip.villager => const FirstTipInfo(
            title: 'A villager moved in!',
            text: 'Villagers move in when a word reaches them. Spell a word they wish for to make them happy.',
            icon: Icons.emoji_people_rounded),
        FirstTip.villagerHome => const FirstTipInfo(
            title: 'Letters remember homes',
            text: 'Fill a 2 by 2 block with real words and a villager home grows on it. Bigger blocks grow grander homes!',
            block: ['TO', 'ON']),
        FirstTip.newRegion => const FirstTipInfo(
            title: 'A new region!',
            text: 'Each new region needs longer words. It has its own building words to find, too.',
            icon: Icons.landscape_rounded),
        FirstTip.riddleStone => const FirstTipInfo(
            title: 'A riddle stone',
            text: 'Tap it to read its riddle. Spell the answer across its square to read a page of the story.',
            icon: Icons.menu_book_rounded),
        FirstTip.daily => const FirstTipInfo(
            title: 'The Daily puzzle',
            text: 'Use every letter in words that join up. One hidden word fits the theme: find it for extra coins.',
            icon: Icons.calendar_today_rounded),
        FirstTip.loreBook => const FirstTipInfo(
            title: 'The Lore Book',
            text: 'Every riddle stone you solve adds a page here. Together they tell the story of Letterra.',
            icon: Icons.auto_stories_rounded),
        FirstTip.shop => const FirstTipInfo(
            title: "Mr. W's Shop",
            text: 'Spend your coins on streak freezes, tile colours and Swap packs. Tap something to buy it.',
            icon: Icons.storefront_rounded),
        FirstTip.family => const FirstTipInfo(
            title: 'Your family',
            text: "Everyone stands on the region they've reached. Tap someone or a layer, and climb together "
                'to the Lantern at the top!',
            icon: Icons.groups_rounded),
        FirstTip.villagerAsk => const FirstTipInfo(
            title: 'Someone needs a hand!',
            text: 'A villager waving by a building needs a word. Tap them to see which word helps.',
            icon: Icons.waving_hand_rounded),
        FirstTip.townLife => const FirstTipInfo(
            title: 'Your town is alive',
            text: 'Zoom in to watch your villagers go about their day. Now and then one tells you what they think!',
            icon: Icons.chat_bubble_rounded),
        FirstTip.letterBag => const FirstTipInfo(
            title: 'Your letter bag',
            text: 'Gifts and extra letters wait in your bag. Tap Bag, then put them straight on the board.',
            icon: Icons.shopping_bag_rounded),
        FirstTip.lantern => const FirstTipInfo(
            title: 'The Great Lantern',
            text: 'Everyone in the family has a pane. Spell a light word on yours to light it, and light them all together!',
            icon: Icons.light_rounded),
      };
}

/// The Daily's tip for [level]: what to do in that player's own puzzle.
String dailyTipFor(WordLevel level) => switch (level) {
      WordLevel.sprout => 'Spell the hidden word! It fits the theme, and there is one box for each letter.',
      WordLevel.explorer =>
        'Use your letters in words that join up. One hidden word fits the theme: find it for extra coins.',
      WordLevel.wordsmith => FirstTip.daily.info.text,
    };

/// The first tips this player has seen. Per player
/// (`PlayerKeys.of('firstTipsSeen')`), so a parent's don't use up a kid's.
class FirstTipsController extends StateNotifier<Set<String>> {
  FirstTipsController() : super(const {}) {
    ready = _load();
  }

  final String _key = PlayerKeys.of('firstTipsSeen');
  late final Future<void> ready;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_key);
    if (ids != null && mounted) state = {...state, ...ids};
  }

  bool seen(FirstTip tip) => state.contains(tip.name);

  Future<void> markSeen(FirstTip tip) async {
    if (seen(tip)) return;
    state = {...state, tip.name};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, state.toList());
  }

  /// Settings > Show tips again.
  Future<void> reset() async {
    state = const {};
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

final firstTipsProvider = StateNotifierProvider<FirstTipsController, Set<String>>((ref) {
  ref.watch(currentPlayerIdProvider);
  return FirstTipsController();
});

/// Off under tests, so the many screens tests open aren't covered by cards;
/// tests about the tips turn it on.
final firstTipsOnProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// Between two first tips: never back to back.
Duration firstTipGap = const Duration(seconds: 20);

bool _tipOpen = false;
DateTime? _lastTipClosed;

/// Forgets the open card and the gap (tests).
@visibleForTesting
void resetFirstTipTimer() {
  _tipOpen = false;
  _lastTipClosed = null;
}

/// Whether [tip] would show now: tips on, not seen yet, and no other card
/// open or just closed.
bool firstTipWanted(WidgetRef ref, FirstTip tip) {
  if (!ref.read(firstTipsOnProvider)) return false;
  if (!ref.read(settingsProvider).showTips) return false;
  if (ref.read(firstTipsProvider.notifier).seen(tip)) return false;
  if (_tipOpen) return false;
  final last = _lastTipClosed;
  if (last != null && DateTime.now().difference(last) < firstTipGap) return false;
  return true;
}

/// Shows [tip] if it is wanted now (see [firstTipWanted]); true if it
/// showed. [text] can replace the tip's usual words for this moment.
Future<bool> showFirstTip(BuildContext context, WidgetRef ref, FirstTip tip, {String? text}) async {
  await ref.read(settingsProvider.notifier).ready;
  if (!context.mounted) return false;
  await ref.read(firstTipsProvider.notifier).ready;
  if (!context.mounted || !firstTipWanted(ref, tip)) return false;
  _tipOpen = true;
  // Marked before it shows: leaving mid-card still counts as seen.
  unawaited(ref.read(firstTipsProvider.notifier).markSeen(tip));
  final sprout = ref.read(settingsProvider).wordLevel == WordLevel.sprout;
  final info = tip.info;
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(WSize.screenPadding),
        child: FirstTipCard(
          info: info,
          text: text ?? info.text,
          onHear: sprout ? () => ref.read(wordSpeakerProvider).speak('${info.title}. ${text ?? info.text}') : null,
          onDone: () => Navigator.of(dialogContext).pop(),
        ),
      ),
    );
  } finally {
    _tipOpen = false;
    _lastTipClosed = DateTime.now();
  }
  return true;
}

/// The card itself: Mr. W, a picture, the words, Got it (and Hear for
/// Sprout players). The same white, ink-edged look as Home's [TipBar].
class FirstTipCard extends StatelessWidget {
  const FirstTipCard({super.key, required this.info, required this.text, required this.onDone, this.onHear});

  final FirstTipInfo info;
  final String text;
  final VoidCallback onDone;
  final VoidCallback? onHear;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: const ValueKey('first-tip'),
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: mrWBoxDecoration(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const MrW(size: 44),
              const SizedBox(width: 12),
              Expanded(child: Text(info.title, style: WText.heading.copyWith(fontSize: 22))),
            ]),
            const SizedBox(height: 12),
            ExcludeSemantics(child: Center(child: _TipPicture(info: info))),
            const SizedBox(height: 12),
            Text(text, style: WText.body.copyWith(fontSize: 17, height: 1.3)),
            const SizedBox(height: 14),
            Row(children: [
              if (onHear != null) ...[
                ChunkyButton(
                  key: const ValueKey('first-tip-hear'),
                  label: 'Hear',
                  icon: Icons.volume_up_rounded,
                  kind: ChunkyKind.secondary,
                  onPressed: onHear,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: ChunkyButton(
                  key: const ValueKey('first-tip-ok'),
                  label: 'Got it',
                  expand: true,
                  onPressed: onDone,
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _TipPicture extends StatelessWidget {
  const _TipPicture({required this.info});

  final FirstTipInfo info;

  @override
  Widget build(BuildContext context) {
    if (info.block.isNotEmpty) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (final row in info.block)
          Row(mainAxisSize: MainAxisSize.min, children: [
            for (final l in row.split(''))
              Padding(
                padding: const EdgeInsets.all(2),
                child: SizedBox(width: 44, height: 44, child: LetterTile(letter: l)),
              ),
          ]),
      ]);
    }
    if (info.tiles.isNotEmpty) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        for (final l in info.tiles.split(''))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: SizedBox(width: 44, height: 44, child: LetterTile(letter: l)),
          ),
      ]);
    }
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(
        color: WColors.sunTint,
        shape: BoxShape.circle,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
      ),
      child: Icon(info.icon ?? Icons.lightbulb_rounded, size: 40, color: WColors.ink),
    );
  }
}

/// Shows [tip] once the first frame of [child] is up (a screen's first
/// visit: the Journey, the Daily, the Lore Book, the Fair, the Shop).
class FirstTipOnOpen extends ConsumerStatefulWidget {
  const FirstTipOnOpen({super.key, required this.tip, required this.child});

  final FirstTip tip;
  final Widget child;

  @override
  ConsumerState<FirstTipOnOpen> createState() => _FirstTipOnOpenState();
}

class _FirstTipOnOpenState extends ConsumerState<FirstTipOnOpen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showFirstTip(context, ref, widget.tip);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
