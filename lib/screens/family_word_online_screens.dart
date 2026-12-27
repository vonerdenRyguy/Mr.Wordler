
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/town_layer.dart';
import '../daily/daily_seed.dart' show dailyDateKey;
import '../daily/word_of_the_day.dart';
import '../dictionary/word_speaker.dart';
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../players/family_widgets.dart';
import '../players/family_word.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_dialog.dart';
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

/// Today's online family word as the tile row's data.
FamilyWordData familyWordDataOf(FamilyDay day) =>
    FamilyWordData(found: day.found, solved: day.solved, solvedEarly: day.solvedEarly, streak: day.streak);

/// The tile row for the online family word, striped in each finder's color.
class OnlineFamilyWordSlots extends ConsumerWidget {
  const OnlineFamilyWordSlots({super.key, required this.word, required this.day, required this.family, this.tileSize = 42});

  final String word;
  final FamilyDay day;
  final OnlineFamily family;
  final double tileSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FamilyWordSlots(
      word: word,
      data: familyWordDataOf(day),
      players: ref.watch(playersProvider),
      tileSize: tileSize,
      colorOf: (uid) {
        final m = family.member(uid);
        return m == null ? null : memberColor(m);
      },
    );
  }
}

class OnlineFamilyWordScreen extends ConsumerStatefulWidget {
  const OnlineFamilyWordScreen({super.key});

  @override
  ConsumerState<OnlineFamilyWordScreen> createState() => _OnlineFamilyWordScreenState();
}

class _OnlineFamilyWordScreenState extends ConsumerState<OnlineFamilyWordScreen> {
  /// uid -> player id, for members who share this phone.
  Map<String, String> _local = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(familyOnlineProvider.notifier).watchToday();
      claimFamilyCoins(ref, context);
    });
    FamilyOnlineController.localUids(ref.read(playersProvider).players).then((m) {
      if (mounted) setState(() => _local = m);
    });
  }

  void _offline() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Couldn't reach the family just now. Check the internet and try again.")),
    );
  }

  Future<void> _letter(String word, String letter) async {
    try {
      final day = await ref
          .read(familyOnlineProvider.notifier)
          .guessLetter(letter: letter, now: DateTime.now(), word: word);
      if (!mounted) return;
      final hit = day.revealed.any((i) => word[i].toUpperCase() == letter);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(hit ? 'Yes! $letter is in the word.' : 'No $letter this time. The family can see it.')),
      );
      if (day.solved) claimFamilyCoins(ref, context);
    } catch (_) {
      _offline();
    }
  }

  Future<void> _guess(String word) async {
    final guess = await askFamilyWordGuess(context, word);
    if (guess == null || guess.trim().isEmpty || !mounted) return;
    bool right;
    try {
      right = await ref.read(familyOnlineProvider.notifier).guess(text: guess, now: DateTime.now(), word: word);
    } catch (_) {
      _offline();
      return;
    }
    if (!mounted) return;
    if (right) {
      claimFamilyCoins(ref, context);
    } else {
      showWordlerDialog<void>(
        context,
        title: 'Not that one',
        bodyText: 'Good try! That used one of your guesses. The letters you find help everyone.',
        actions: [WordlerDialogAction('OK', () {})],
      );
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
      return const WordlerScaffold(title: "Today's family word", body: WordlerLoading());
    }
    final now = DateTime.now();
    final entry = familyWordFor(now, words);
    final word = entry.word;
    final day = online.day ?? const FamilyDay();
    if (day.solved) return _OnlineFound(entry: entry, day: day, family: family, meUid: me.uid);

    return WordlerScaffold(
      title: "Today's family word",
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          Wrap(spacing: 8, runSpacing: 6, children: [
            _Pill(family.name, WColors.white),
            _Pill('Online: ${family.members.length} ${family.members.length == 1 ? 'person' : 'people'}', WColors.skyTint),
          ]),
          const SizedBox(height: WSize.gap3),
          ChunkyCard(
            color: WColors.skyTint,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('THE HINT', style: WText.label.copyWith(color: WColors.ink)),
                const SizedBox(height: 4),
                Text(entry.meaning, style: WText.heading.copyWith(fontSize: 21)),
                const SizedBox(height: WSize.gap3),
                OnlineFamilyWordSlots(word: word, day: day, family: family),
                const SizedBox(height: WSize.gap2),
                Text(
                  '${day.revealed.length} of ${word.length} letters found. '
                  'The colored edge shows who found each one.',
                  style: WText.bodyBold.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: WSize.gap3),
          ChunkyCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(
              children: [
                for (final m in family.members)
                  _OnlineMemberRow(
                    member: m,
                    isMe: m.uid == me.uid,
                    onThisPhone: m.uid != me.uid && _local.containsKey(m.uid),
                    letters: day.found[m.uid]?.map((i) => word[i]).toList(),
                    played: (day.guesses[m.uid] ?? 0) > 0,
                  ),
              ],
            ),
          ),
          const SizedBox(height: WSize.gap3),
          WordGuessPanel(
            found: {for (final i in day.revealed) word[i].toUpperCase()},
            missed: day.missed,
            guessesLeft: day.guessesLeft(me.uid),
            onLetter: (l) => _letter(word, l),
            onWord: () => _guess(word),
          ),
          const SizedBox(height: WSize.gap3),
          const Text(
            'Everyone has 2 guesses a day: a letter, or the whole word. Right letters show for the whole family. '
            'Guess the word early: +$kFamilyWordEarlyCoins coins each. All letters out: +$kFamilyWordCoins each.',
            style: WText.label,
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(WSize.radiusChip),
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
      ),
      child: Text(text, style: WText.buttonSmall.copyWith(color: WColors.ink, fontSize: 15)),
    );
  }
}

class _OnlineMemberRow extends StatelessWidget {
  const _OnlineMemberRow({
    required this.member,
    required this.isMe,
    required this.onThisPhone,
    required this.letters,
    required this.played,
  });

  final OnlineMember member;
  final bool isMe;
  final bool onThisPhone;
  final List<String>? letters;
  final bool played;

  @override
  Widget build(BuildContext context) {
    final found = letters;
    final String status;
    if (found != null && found.isNotEmpty) {
      status = 'Found ${found.join(' and ')}';
    } else if (found != null || played) {
      status = 'Guessed today';
    } else if (isMe) {
      status = 'Your guesses are waiting';
    } else {
      status = onThisPhone ? 'On this phone: no guess yet' : 'No guess yet';
    }
    final done = found != null || played;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          PlayerAvatar(player: _asPlayer(member)),
          const SizedBox(width: WSize.gap2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isMe ? '${member.name} (you)' : member.name, style: WText.bodyBold),
                Text(status, style: WText.label),
              ],
            ),
          ),
          if (done)
            const Icon(Icons.check_circle, color: WColors.grass, size: 28)
          else
            const _Pill('Any time today', WColors.white),
        ],
      ),
    );
  }
}

class _OnlineFound extends ConsumerWidget {
  const _OnlineFound({required this.entry, required this.day, required this.family, required this.meUid});

  final WordOfDay entry;
  final FamilyDay day;
  final OnlineFamily family;
  final String meUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coins = day.solvedEarly ? kFamilyWordEarlyCoins : kFamilyWordCoins;
    final by = family.member(day.solvedBy ?? '');
    final who = by == null
        ? 'The family found it'
        : by.uid == meUid
            ? (day.solvedEarly ? 'You guessed it' : 'Your letter finished it')
            : (day.solvedEarly ? '${by.name} guessed it' : "${by.name}'s letter finished it");
    return WordlerScaffold(
      title: "Today's family word",
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          ChunkyCard(
            color: WColors.leafTint,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text('FOUND!', style: WText.label.copyWith(color: WColors.ink)),
                const SizedBox(height: WSize.gap2),
                Center(child: OnlineFamilyWordSlots(word: entry.word, day: day, family: family, tileSize: 44)),
                const SizedBox(height: WSize.gap3),
                Text(entry.meaning, style: WText.body.copyWith(fontSize: 18), textAlign: TextAlign.center),
                const SizedBox(height: WSize.gap2),
                Text(who, style: WText.heading.copyWith(fontSize: 20), textAlign: TextAlign.center),
                const SizedBox(height: WSize.gap3),
                ChunkyButton(
                  label: 'Hear the word',
                  icon: Icons.volume_up,
                  kind: ChunkyKind.secondary,
                  expand: true,
                  onPressed: () => ref.read(wordSpeakerProvider).speak(entry.word),
                ),
              ],
            ),
          ),
          const SizedBox(height: WSize.gap3),
          ChunkyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text('+$coins', style: WText.number.copyWith(color: WColors.grass)),
                  const SizedBox(width: WSize.gap3),
                  const Expanded(child: Text('coins for everyone in the family', style: WText.bodyBold)),
                ]),
                const SizedBox(height: 4),
                const Text(
                  'Yours are added on this phone. Everyone else gets theirs the next time they open the app.',
                  style: WText.label,
                ),
              ],
            ),
          ),
          if (day.streak >= 2) ...[
            const SizedBox(height: WSize.gap3),
            ChunkyCard(
              color: WColors.sunTint,
              child: Row(children: [
                const Expanded(child: Text('Family streak', style: WText.heading)),
                _Pill('${day.streak} days', WColors.sun),
              ]),
            ),
          ],
          const SizedBox(height: WSize.gap4),
          const Text('Come back tomorrow for a new family word.', style: WText.label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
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
          // Helping each other (spec-10).
          PlotHelp(member: m),
          const SizedBox(height: WSize.gap3),
          if (m.buildings.isEmpty)
            ChunkyCard(
              child: Text(
                isMe ? 'No buildings yet. Spell a magic word in your village to raise one.' : 'No buildings yet.',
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
