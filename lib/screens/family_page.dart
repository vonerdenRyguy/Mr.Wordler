import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily/daily_challenge_controller.dart';
import '../daily/daily_seed.dart' show dailyDateKey;
import '../daily/word_of_the_day.dart';
import '../fair/fair_controller.dart' show fairWaitingGamesProvider, playTogetherLine;
import '../fair/fair_screen.dart' show FairScreen;
import '../letterra/planet.dart' show Band;
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../online/family_page_lines.dart';
import '../online/family_villages.dart';
import '../players/family_widgets.dart';
import '../players/family_word.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/home_rows.dart';
import '../ui/tokens.dart';
import 'family_online_screens.dart' show FamilyCodeScreen, FamilyOnlineScreen;
import 'family_screens.dart' show FamilyScreen, FamilyWordScreen, VisitVillageScreen;
import 'family_word_online_screens.dart' show PlotScreen;
import 'helping_screens.dart' show FromFamilyScreen, sendLetter;
import 'lantern_screens.dart' show GoalVoteScreen, LanternScreen;

// spec-24: the plain Family tab. No pictures (Home puts the letter wallpaper
// behind it since 2026-12-10): a title, today's
// family word, the way into the Letter Fair (spec-25), one line for each
// person, then (online) this week's goal and the card that grows toward the
// Lantern. A family on one phone gets the same page without those last two.
// The words come from family_page_lines.

class FamilyPageView extends ConsumerStatefulWidget {
  const FamilyPageView({super.key, required this.onOpen, required this.onPlay, required this.onGoToPane});

  /// Opens a screen from Home, which looks at the village again afterwards.
  final Future<void> Function(Widget screen) onOpen;

  /// Starts today's Daily.
  final VoidCallback onPlay;

  /// The Lantern asked for a pane's square to be shown in the village.
  final ValueChanged<int> onGoToPane;

  @override
  ConsumerState<FamilyPageView> createState() => _FamilyPageViewState();
}

class _FamilyPageViewState extends ConsumerState<FamilyPageView> {
  final _scroll = ScrollController();

  /// What the page showed when one person per line didn't fit it.
  String? _tooTall;

  /// On one phone: each player's saves (they may not be the one holding it).
  Map<String, PlayerSummary> _summaries = const {};

  @override
  void initState() {
    super.initState();
    _readPlayers();
  }

  Future<void> _readPlayers() async {
    // An online family's lines come from the server instead.
    if (ref.read(familyOnlineProvider).stage == OnlineStage.member) return;
    final out = <String, PlayerSummary>{};
    for (final p in ref.read(playersProvider).players) {
      out[p.id] = await PlayerSummary.load(p, DateTime.now());
    }
    if (mounted) setState(() => _summaries = out);
  }

  // Coming back, a village or a Daily may have changed.
  Future<void> _openThenRead(Widget screen) async {
    await widget.onOpen(screen);
    if (mounted) await _readPlayers();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(familyOnlineProvider);
    ref.watch(dailyChallengeProvider);
    final now = DateTime.now();
    final played = ref.read(dailyChallengeProvider.notifier).hasPlayedToday(now);
    final words = ref.watch(wordsOfTheDayProvider).valueOrNull;
    final entry = (words == null || words.isEmpty) ? null : familyWordFor(now, words);
    final family = online.stage == OnlineStage.member ? online.family : null;
    final me = online.account?.uid;
    if (family == null || me == null) return _onePhone(context, now: now, played: played, word: entry?.word);
    final day = online.day ?? const FamilyDay();
    final regions = <String, Band?>{for (final land in online.lands.values) land.uid: landRegion(land)};

    final join = joinLine([for (final r in family.requests) r.name]);
    final lines = familyLines(
      me: me,
      members: family.members,
      regions: regions,
      notes: online.notes,
      seen: online.seenNotes,
      day: day,
      dayKey: dailyDateKey(now),
      playedHere: played,
    );
    final lantern = lanternCard(
      me: me,
      members: family.members,
      roads: online.roads,
      planet: online.planet ?? const PlanetState(),
      regions: regions,
      now: now,
    );

    Future<void> openLantern() async {
      final cell = await Navigator.of(context)
          .push<int>(MaterialPageRoute<int>(builder: (_) => LanternScreen(mySlot: online.mySlot ?? 0)));
      if (cell != null) widget.onGoToPane(cell);
    }

    void openPerson(PersonLine line) => widget.onOpen(PlotScreen(uid: line.uid));
    final word = entry == null
        ? null
        : _Word(
            word: entry.word,
            revealed: day.revealed,
            solved: day.solved,
            card: familyWordCard(
              solved: day.solved,
              guessesLeft: day.guessesLeft(me),
              found: day.revealed.length,
              total: entry.word.length,
            ),
          );

    return _page(
      context,
      join: join,
      onLook: () => widget.onOpen(const FamilyOnlineScreen()),
      title: family.name,
      streak: day.solved ? day.streak : 0,
      word: word,
      lines: lines,
      playerOf: (uid) => familyPlayer(online, uid),
      onPerson: openPerson,
      // Where two share a line, a red dot leads to what is waiting.
      onSharedPerson: (line) => line.waiting ? widget.onOpen(const FromFamilyScreen()) : openPerson(line),
      onButton: (line) {
        if (line.button == PersonButton.open) {
          widget.onOpen(const FromFamilyScreen());
          return;
        }
        final to = family.member(line.uid);
        final letter = line.letter;
        if (to != null && letter != null) sendLetter(context, ref, to, letter);
      },
      onInvite: lines.length == 1 ? () => widget.onOpen(const FamilyCodeScreen()) : null,
      below: [
        FamilyWeekCard(
          week: online.week,
          me: me,
          members: [for (final m in family.members) m.uid],
          onTap: () => widget.onOpen(const GoalVoteScreen()),
        ),
        if (lantern != null) _TowardCard(card: lantern, onTap: openLantern),
      ],
      belowKey: '${online.week?.toData()} ${lantern?.title} ${lantern?.line}',
    );
  }

  /// A family sharing this phone.
  Widget _onePhone(BuildContext context, {required DateTime now, required bool played, required String? word}) {
    final players = ref.watch(playersProvider);
    ref.watch(familyWordProvider);
    final data = ref.read(familyWordProvider.notifier).today(now);
    final me = players.currentId;
    bool playedBy(String id) => (data.guesses[id] ?? 0) > 0;
    final lines = [
      for (final p in [players.current, ...players.players.where((p) => p.id != me)])
        personLine(
          uid: p.id,
          isMe: p.id == me,
          name: p.name,
          region: _summaries[p.id]?.region,
          played: playedBy(p.id),
        ),
    ];
    Player playerOf(String id) => players.byId(id) ?? players.current;
    // Your own line goes to The family; anyone else's, to look at their village.
    void open(PersonLine line) => _openThenRead(
        line.uid == me ? const FamilyScreen() : VisitVillageScreen(player: playerOf(line.uid)));
    return _page(
      context,
      title: 'Our family',
      streak: data.solved ? data.streak : 0,
      word: word == null
          ? null
          : _Word(
              word: word,
              revealed: data.revealed,
              solved: data.solved,
              card: familyWordCard(
                solved: data.solved,
                guessesLeft: data.guessesLeft(me),
                found: data.revealed.length,
                total: word.length,
                onePhone: true,
              ),
            ),
      lines: lines,
      playerOf: playerOf,
      onPerson: open,
      onSharedPerson: open,
      onButton: (_) {},
    );
  }

  Widget _page(
    BuildContext context, {
    String? join,
    VoidCallback? onLook,
    required String title,
    required int streak,
    required _Word? word,
    required List<PersonLine> lines,
    required Player Function(String uid) playerOf,
    required ValueChanged<PersonLine> onPerson,
    required ValueChanged<PersonLine> onSharedPerson,
    required ValueChanged<PersonLine> onButton,
    VoidCallback? onInvite,
    List<Widget> below = const [],
    String belowKey = '',
  }) {
    final pad = MediaQuery.paddingOf(context);
    final games = playTogetherLine(ref.watch(fairWaitingGamesProvider));
    // Everything that changes the page's height: when any of it does, one
    // person per line is tried again.
    final shown = [
      MediaQuery.sizeOf(context),
      pad,
      MediaQuery.textScalerOf(context).scale(10),
      join,
      streak >= 2,
      word?.card.line,
      games,
      for (final l in lines) '${l.text} ${l.button.name}',
      belowKey,
    ].join('|');
    final shared = lines.length >= kBigFamily || _tooTall == shown;
    if (!shared && lines.length > 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients || _tooTall == shown) return;
        if (_scroll.position.maxScrollExtent > 0.5) setState(() => _tooTall = shown);
      });
    }
    const gap = SizedBox(height: 12);
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: SingleChildScrollView(
        controller: _scroll,
        // Clear of Home's floating top bar and bottom bars.
        padding: EdgeInsets.fromLTRB(WSize.screenPadding, pad.top + 4, WSize.screenPadding, pad.bottom + 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // One look for every group (2026-12-10, as on Me): the family's
            // name, then today's word and games, the people, and the goals.
            if (join != null) ...[_JoinCard(line: join, onLook: onLook!), const SizedBox(height: 10)],
            _Title(name: title, streak: streak),
            const SizedBox(height: 10),
            GroupCard(children: [
              if (word != null)
                _WordRow(
                  word: word,
                  onTap: () => _openThenRead(const FamilyWordScreen()),
                  onButton: switch (word.card.button) {
                    WordButton.none => null,
                    WordButton.play => widget.onPlay,
                    WordButton.guess => () => widget.onOpen(const FamilyWordScreen()),
                    WordButton.pass => () => ref.read(playerPickedProvider.notifier).state = false,
                  },
                ),
              HomeRow(
                key: const ValueKey('play-together'),
                leading: const RowIcon(icon: Icons.celebration, color: WColors.leafTint),
                title: 'Play a game together',
                subtitle: games,
                onTap: () => _openThenRead(const FairScreen()),
              ),
            ]),
            gap,
            const SectionHeading('OUR FAMILY'),
            _PeopleCard(
              lines: lines,
              shared: shared,
              playerOf: playerOf,
              onPerson: shared ? onSharedPerson : onPerson,
              onButton: onButton,
              onInvite: onInvite,
            ),
            if (below.isNotEmpty) ...[
              gap,
              const SectionHeading('GOALS'),
              GroupCard(children: below),
            ],
          ],
        ),
      ),
    );
  }
}

/// A yellow-or-plain card's small capitals.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: WText.label);
}

final _cardTitle = WText.heading.copyWith(fontSize: 19);
const _cardPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 6);

/// Someone is asking to join (only grown-ups are told).
class _JoinCard extends StatelessWidget {
  const _JoinCard({required this.line, required this.onLook});

  final String line;
  final VoidCallback onLook;

  @override
  Widget build(BuildContext context) => ChunkyCard(
        color: WColors.skyTint,
        padding: _cardPadding,
        child: Row(children: [
          Expanded(child: Text(line, style: _cardTitle)),
          const SizedBox(width: WSize.gap2),
          ChunkyButton(label: 'Look', onPressed: onLook),
        ]),
      );
}

/// The family's name, and the days in a row.
class _Title extends StatelessWidget {
  const _Title({required this.name, required this.streak});

  final String name;
  final int streak;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          Expanded(
            child: Semantics(
              header: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(name, maxLines: 1, style: WText.heading.copyWith(fontSize: 28)),
              ),
            ),
          ),
          if (streak >= 2) ...[
            const SizedBox(width: WSize.gap2),
            RowChip(text: '$streak days in a row', color: WColors.card, icon: Icons.local_fire_department),
          ],
        ]),
      );
}

class _Word {
  const _Word({required this.word, required this.revealed, required this.solved, required this.card});

  final String word;
  final Set<int> revealed;
  final bool solved;
  final ({String line, WordButton button}) card;

  /// "C _ A _ _".
  String get slots => [for (var i = 0; i < word.length; i++) solved || revealed.contains(i) ? word[i] : '_'].join(' ');
}

class _WordRow extends StatelessWidget {
  const _WordRow({required this.word, required this.onTap, required this.onButton});

  final _Word word;
  final VoidCallback onTap;
  final VoidCallback? onButton;

  @override
  Widget build(BuildContext context) {
    final button = onButton;
    return GestureDetector(
      key: const ValueKey('family-word-card'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const _Label("TODAY'S FAMILY WORD"),
          Row(children: [
            Expanded(
              child: Semantics(
                label: word.solved
                    ? 'Family word found: ${word.word}'
                    : 'Family word, ${word.word.length} letters: ${word.slots}',
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(word.slots, maxLines: 1, style: WText.title.copyWith(fontSize: 32, letterSpacing: 4)),
                ),
              ),
            ),
            if (button != null) ...[
              const SizedBox(width: WSize.gap2),
              ChunkyButton(
                label: switch (word.card.button) {
                  WordButton.play => 'Play',
                  WordButton.guess => 'Guess',
                  WordButton.pass => 'Pass',
                  WordButton.none => '',
                },
                onPressed: button,
              ),
            ],
          ]),
          Text(word.card.line, style: HomeRow.subtitleStyle),
        ]),
      ),
    );
  }
}

/// The family: one line each, or two names to a line when there are many.
class _PeopleCard extends StatelessWidget {
  const _PeopleCard({
    required this.lines,
    required this.shared,
    required this.playerOf,
    required this.onPerson,
    required this.onButton,
    this.onInvite,
  });

  final List<PersonLine> lines;
  final bool shared;
  final Player Function(String uid) playerOf;
  final ValueChanged<PersonLine> onPerson;
  final ValueChanged<PersonLine> onButton;

  /// Set when you are alone in the family.
  final VoidCallback? onInvite;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      if (shared)
        for (var i = 0; i < lines.length; i += 2)
          Row(children: [
            for (var j = i; j < i + 2; j++) ...[
              if (j > i) const SizedBox(width: WSize.gap3),
              Expanded(
                child: j < lines.length
                    ? _SharedCell(line: lines[j], player: playerOf(lines[j].uid), onTap: () => onPerson(lines[j]))
                    : const SizedBox.shrink(),
              ),
            ],
          ])
      else
        for (final line in lines)
          _PersonRow(
            line: line,
            player: playerOf(line.uid),
            onTap: () => onPerson(line),
            onButton: () => onButton(line),
          ),
      if (onInvite != null) _InviteRow(onTap: onInvite!),
    ];
    return GroupCard(children: rows);
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.line, required this.player, required this.onTap, required this.onButton});

  final PersonLine line;
  final Player player;
  final VoidCallback onTap;
  final VoidCallback onButton;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: ValueKey('person-${line.uid}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(children: [
            Expanded(
              child: Semantics(
                button: true,
                label: '${line.name}. ${line.text}',
                excludeSemantics: true,
                onTap: onTap,
                child: Row(children: [
                  PlayerAvatar(player: player, size: RowIcon.size),
                  const SizedBox(width: WSize.gap3),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(line.name, style: HomeRow.titleStyle),
                      Text(line.text, style: HomeRow.subtitleStyle),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: WSize.gap2),
            if (line.button == PersonButton.none)
              const Icon(Icons.chevron_right, color: WColors.ink)
            else
              ChunkyButton(
                label: line.button == PersonButton.open ? 'Open' : 'Send',
                kind: ChunkyKind.mode,
                modeColor: WColors.sun,
                onPressed: onButton,
              ),
          ]),
        ),
      ),
    );
  }
}

/// Half a line in a big family: circle, name and a short region.
class _SharedCell extends StatelessWidget {
  const _SharedCell({required this.line, required this.player, required this.onTap});

  final PersonLine line;
  final Player player;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final region = line.region;
    final short = region == null ? null : shortRegionName(region);
    Widget fitted(String text, TextStyle style) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, maxLines: 1, style: style),
        );
    return Semantics(
      button: true,
      label: [line.name, if (short != null) short, if (line.waiting) 'Something is waiting'].join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: ValueKey('person-${line.uid}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: WSize.tapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Stack(clipBehavior: Clip.none, children: [
                PlayerAvatar(player: player, size: 34),
                if (line.waiting)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      key: ValueKey('waiting-${line.uid}'),
                      width: 15,
                      height: 15,
                      decoration: BoxDecoration(
                        color: WColors.brick,
                        shape: BoxShape.circle,
                        border: Border.all(color: WColors.white, width: 2),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(width: WSize.gap2),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    fitted(line.name, WText.heading.copyWith(fontSize: 18)),
                    if (short != null) fitted(short, WText.label.copyWith(height: 1.2)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _InviteRow extends StatelessWidget {
  const _InviteRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(children: [
              Expanded(child: Text('Invite your family', style: _cardTitle)),
              const Icon(Icons.chevron_right, color: WColors.ink),
            ]),
          ),
        ),
      );
}

/// This week's goal, from day one.
class FamilyWeekCard extends StatelessWidget {
  const FamilyWeekCard({super.key, required this.week, required this.me, required this.members, required this.onTap});

  final FamilyWeek? week;
  final String me;
  final List<String> members;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final week = this.week;
    const icon = RowIcon(icon: Icons.flag_rounded, color: WColors.sunTint);
    if (week == null) {
      return const HomeRow(leading: icon, title: 'This week', subtitle: "This week's goal is on its way.");
    }
    final goal = week.goal;
    if (goal == null) {
      final mine = week.picks.containsKey(me);
      final voted = members.where(week.picks.containsKey).length;
      return HomeRow(
        leading: icon,
        title: 'Pick our family goal',
        subtitle: mine ? '$voted of ${members.length} voted' : '+$kGoalCoins coins each when done',
        // The whole line is the button; the chip says what it does.
        trailing: RowChip(text: mine ? 'Change' : 'Vote', color: mine ? WColors.card : WColors.sun),
        onTap: onTap,
      );
    }
    final total = math.min(week.total, week.target);
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: week.done || week.target == 0 ? 1 : total / week.target,
        minHeight: 10,
        color: WColors.grass,
        backgroundColor: WColors.boardCell,
      ),
    );
    return HomeRow(
      leading: icon,
      title: goalTitle(goal, week.target),
      subtitleWidget: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: week.done
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                bar,
                const SizedBox(height: 2),
                Text('Done! +$kGoalCoins coins each', style: HomeRow.subtitleStyle),
              ])
            : Row(children: [
                Expanded(child: bar),
                const SizedBox(width: WSize.gap2),
                Text('$total of ${week.target}', style: HomeRow.subtitleStyle),
              ]),
      ),
      onTap: onTap,
    );
  }
}

/// The card that grows with the family: roads, the clouds, the Great Lantern.
class _TowardCard extends StatelessWidget {
  const _TowardCard({required this.card, required this.onTap});

  final LanternCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HomeRow(
        key: const ValueKey('toward-the-lantern'),
        leading: const RowIcon(icon: Icons.wb_incandescent, color: WColors.sunTint),
        title: card.title,
        subtitle: card.line,
        onTap: card.opensLantern ? onTap : null,
      );
}
