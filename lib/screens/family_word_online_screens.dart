
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/town_layer.dart';
import '../daily/daily_seed.dart' show dailyDateKey;
import '../daily/word_of_the_day.dart';
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../online/family_villages.dart' show familyPlayer, notBuiltYet;
import '../play/hung_drawings.dart' show DrawPicture;
import '../play/play_screens.dart' show playWith;
import '../play/play_turn.dart' show PlayKind;
import '../play/play_widgets.dart' show HenPicture;
import '../players/family_widgets.dart';
import '../players/family_word.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/picture_tile.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../village/magic_word.dart';
import 'family_screens.dart' show VisitVillageScreen;
import 'family_word_play.dart';
import 'helping_screens.dart';
import '../ui/loading_screen.dart';

// The family word and the family map online (spec-09). Everyone in an online
// family, on every phone, shares one word a day; each person's finished
// Daily uncovers their own share, in any order, so the whole word needs
// everyone. The map shows each member's plot with their buildings.

Color memberColor(OnlineMember m) => kPlayerColors[m.colorIndex % kPlayerColors.length];

Player _asPlayer(OnlineMember m) => Player(id: m.uid, name: m.name, colorIndex: m.colorIndex, look: m.look);

/// Today's online family word, as the page reads it.
FamilyWordData familyWordDataOf(FamilyDay day) =>
    FamilyWordData(
      found: day.found,
      solved: day.solved,
      solvedEarly: day.solvedEarly,
      streak: day.streak,
      missed: day.missed,
      guesses: day.guesses,
    );

/// Our word for an online family; the page is [FamilyWordPage].
class OnlineFamilyWordScreen extends ConsumerStatefulWidget {
  const OnlineFamilyWordScreen({super.key});

  @override
  ConsumerState<OnlineFamilyWordScreen> createState() => _OnlineFamilyWordScreenState();
}

class _OnlineFamilyWordScreenState extends ConsumerState<OnlineFamilyWordScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(familyOnlineProvider.notifier).watchToday();
      claimFamilyCoins(ref, context);
    });
  }

  /// Runs a guess and pays out if it found the word; null when the family
  /// can't be reached.
  Future<bool?> _try(Future<bool> Function(FamilyOnlineController online) guess) async {
    try {
      final right = await guess(ref.read(familyOnlineProvider.notifier));
      if (mounted && (ref.read(familyOnlineProvider).day?.solved ?? false)) claimFamilyCoins(ref, context);
      return right;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(familyOnlineProvider);
    // The word just got found (here or on another phone): collect the coins.
    ref.listen(familyOnlineProvider.select((s) => s.day?.solved ?? false), (was, now) {
      if (now && was != true) claimFamilyCoins(ref, context);
    });
    final family = online.family;
    final me = online.me;
    final words = ref.watch(wordsOfTheDayProvider).valueOrNull;
    if (family == null || me == null || words == null || words.isEmpty) {
      return const WordlerScaffold(title: 'Our word', body: WordlerLoading());
    }
    final now = DateTime.now();
    final entry = familyWordFor(now, words);
    final word = entry.word;
    final day = online.day ?? const FamilyDay();
    final by = family.member(day.solvedBy ?? '');
    return FamilyWordPage(
      entryWord: word,
      meaning: entry.meaning,
      data: familyWordDataOf(day),
      people: [
        for (final m in [me, ...family.members.where((m) => m.uid != me.uid)])
          WordPerson(player: _asPlayer(m), name: m.uid == me.uid ? 'You' : m.name, guessesLeft: day.guessesLeft(m.uid)),
      ],
      colorOf: (uid) {
        final m = family.member(uid);
        return m == null ? null : memberColor(m);
      },
      foundBy: by == null
          ? null
          : by.uid == me.uid
              ? 'You found it!'
              : '${by.name} found it!',
      onLetter: (letter) => _try((online) async {
        final after = await online.guessLetter(letter: letter, now: DateTime.now(), word: word);
        return after.revealed.any((i) => word[i].toUpperCase() == letter);
      }),
      onWord: (text) => _try((online) => online.guess(text: text, now: DateTime.now(), word: word)),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(WSize.radiusChip),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        child: Text(text, style: WText.buttonSmall.copyWith(color: WColors.ink, fontSize: 15)),
      );
}

// ---- The family map ---------------------------------------------------------

String _displayName(String word) {
  for (final d in kMagicWords) {
    if (d.word == word) return d.displayName;
  }
  return word;
}

class PlotScreen extends ConsumerWidget {
  const PlotScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(familyOnlineProvider);
    final m = online.family?.member(uid);
    if (m == null) {
      return const WordlerScaffold(title: 'Plot', body: SizedBox.shrink());
    }
    final isMe = uid == online.account?.uid;
    final today = dailyDateKey(DateTime.now());
    final fresh = m.newOnDay(today);
    final count = m.buildingCount;
    return WordlerScaffold(
      title: isMe ? 'Your plot' : "${m.name}'s plot",
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          ChunkyCard(
            child: Row(children: [
              PlayerAvatar(player: _asPlayer(m), size: 48),
              const SizedBox(width: WSize.gap3),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, style: WText.heading.copyWith(fontSize: 20)),
                  Text(
                    '$count building${count == 1 ? '' : 's'}${m.playedOn(today) ? ' · played today' : ''}',
                    style: WText.label.copyWith(fontSize: 15),
                  ),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: WSize.gap3),
          // spec-19: their village on the family planet, to look at.
          if (!isMe && (online.lands[m.uid]?.letters.isNotEmpty ?? false)) ...[
            ChunkyButton(
              label: "Visit ${m.name}'s village",
              icon: Icons.public,
              expand: true,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => VisitVillageScreen(player: _asPlayer(m), familyUid: m.uid))),
            ),
            const SizedBox(height: WSize.gap3),
          ],
          // The two games you play with one person.
          if (!isMe) ...[
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final kind in PlayKind.values) ...[
                  if (kind != PlayKind.values.first) const SizedBox(width: 10),
                  Expanded(
                    child: PictureTile(
                      key: ValueKey('plot-${kind.name}'),
                      label: kind.title,
                      says: '${kind.title} with ${m.name}',
                      picture: kind == PlayKind.hen ? const HenPicture(size: 56) : const DrawPicture(size: 54),
                      onTap: () => playWith(context, ref, kind, familyPlayer(online, m.uid)),
                    ),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: WSize.gap3),
          ],
          // Helping each other (spec-10).
          PlotHelp(member: m),
          const SizedBox(height: WSize.gap3),
          if (m.buildings.isEmpty)
            ChunkyCard(
              child: Text(
                isMe
                    ? 'No buildings yet. Spell a magic word in your village to raise one.'
                    : notBuiltYet(online, m.uid)
                        ? "${m.name} hasn't built anything yet. After their first word, you can visit their village here."
                        : 'No buildings yet.',
                style: WText.body,
              ),
            )
          else
            ChunkyCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Column(children: [
                for (final e in m.buildings.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      SizedBox(
                        width: 52,
                        height: 52,
                        child: BuildingPicture(e.key, fallback: const Icon(Icons.home, size: 36, color: WColors.ink)),
                      ),
                      const SizedBox(width: WSize.gap3),
                      Expanded(child: Text(_displayName(e.key), style: WText.heading.copyWith(fontSize: 20))),
                      if (e.value > 1) Text('x${e.value}', style: WText.bodyBold),
                      if (fresh.contains(e.key)) ...[
                        const SizedBox(width: WSize.gap2),
                        const _Pill('new today', WColors.sun),
                      ],
                    ]),
                  ),
              ]),
            ),
          const SizedBox(height: WSize.gap3),
          Text(
            isMe
                ? 'Your family sees your words, buildings and villagers on the planet. Your coins and puzzles stay '
                    'on this phone.'
                : "You share a planet: ${m.name}'s words, buildings and villagers show on it. Coins and puzzles stay "
                    'on their own phone.',
            style: WText.label,
          ),
        ],
      ),
    );
  }
}
