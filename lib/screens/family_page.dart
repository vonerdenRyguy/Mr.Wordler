import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily/daily_challenge_controller.dart';
import '../daily/daily_seed.dart' show dailyDateKey;
import '../daily/word_of_the_day.dart';
import '../explore/explore_rules.dart' show minLength;
import '../explore/island_map.dart' show IslandMap;
import '../fair/carnival.dart' show kRaftPicture;
import '../fair/fair_controller.dart' show fairWaitingGamesProvider, fairWaitingProvider, playTogetherLine;
import '../fair/fair_screen.dart' show FairScreen;
import '../fair/turn_news.dart' show PlayNews, roundNews;
import '../game/letter_tile.dart';
import '../letterra/planet.dart' show Band;
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../online/family_page_lines.dart';
import '../online/family_step.dart';
import '../online/family_villages.dart';
import '../people/person_view.dart';
import '../play/play_screens.dart' show newPlayScreen, playScreen;
import '../play/play_turn.dart' show PlayKind, playIdea;
import '../play/plays.dart' show playTableProvider, playWaitingProvider;
import '../play/round_game.dart' show RoundKind;
import '../play/round_screens.dart' show roundScreen, roundScreenFor;
import '../play/round_widgets.dart' show PassPicture, WhoPicture;
import '../play/rounds.dart' show roundTableProvider;
import '../players/family_widgets.dart';
import '../players/family_word.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../settings/settings_controller.dart';
import '../talk/talk_screen.dart' show TalkScreen;
import '../ui/chunky_button.dart';
import '../ui/next_card.dart';
import '../ui/picture_tile.dart';
import '../ui/tokens.dart';
import 'climb_view.dart';
import 'family_online_screens.dart' show FamilyCodeScreen, FamilyOnlineScreen;
import 'family_screens.dart' show FamilyScreen, FamilyWordScreen, VisitVillageScreen;
import 'family_word_online_screens.dart' show PlotScreen;
import 'helping_screens.dart' show FromFamilyScreen, sendLetter;
import 'goal_screen.dart';
import 'lantern_screens.dart' show LanternScreen;

// The Family tab (Ryan, 2026-12-28: easy enough for kids and grandparents, as
// if they are handed what to do next). One screen, nothing to scroll: everyone
// on their mountain (tap someone to visit or cheer them), one card with the
// one thing to do next and its button, and three big pictures for the rest.
// What the card says comes from family_step.dart.

class FamilyPageView extends ConsumerStatefulWidget {
  const FamilyPageView({super.key, required this.onOpen, required this.onGoToPane, required this.onBuild});

  /// Opens a screen from Home, which looks at the village again afterwards.
  final Future<void> Function(Widget screen) onOpen;

  /// The Lantern asked for a pane's square to be shown in the village.
  final ValueChanged<int> onGoToPane;

  /// The goal's button: to the village, to help with it.
  final VoidCallback onBuild;

  @override
  ConsumerState<FamilyPageView> createState() => _FamilyPageViewState();
}

class _FamilyPageViewState extends ConsumerState<FamilyPageView> {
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
  Future<void> _open(Widget screen) async {
    await widget.onOpen(screen);
    if (mounted) await _readPlayers();
  }

  Future<void> _openGoal() async {
    final build = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => const GoalScreen()));
    if (build == true) widget.onBuild();
  }

  Future<void> _openLantern() async {
    final slot = ref.read(familyOnlineProvider).mySlot ?? 0;
    final cell =
        await Navigator.of(context).push<int>(MaterialPageRoute<int>(builder: (_) => LanternScreen(mySlot: slot)));
    if (cell != null) widget.onGoToPane(cell);
  }

  /// Hide the hen, Draw it or a round of the whole family: the one that waits
  /// for you.
  FamilyStep? _answer() {
    final table = ref.watch(playTableProvider), turn = ref.watch(playWaitingProvider).firstOrNull;
    if (turn == null) {
      final rounds = ref.watch(roundTableProvider);
      final news = roundNews(rounds.waiting, table.me.id, DateTime.now(), table.who).firstOrNull;
      return news == null ? null : FamilyStep(FamilyDo.answer, news.headline, news.line, news.now, uid: news.partner.id);
    }
    final who = turn.partnerOf(table.me.id), news = PlayNews(turn: turn, partner: table.who(who));
    return FamilyStep(FamilyDo.answer, news.headline, news.line, news.now, uid: who);
  }

  static const _startPass = 'Start', _startWho = 'Ask';

  /// Or one to start for somebody.
  FamilyStep? _make(DateTime now, bool Function(String who) hasVillage) {
    final table = ref.watch(playTableProvider);
    final idea = playIdea(
        me: table.me.id, people: [for (final p in table.people) p.id], turns: table.turns, now: now, hasVillage: hasVillage);
    if (idea == null) {
      final rounds = ref.watch(roundTableProvider);
      if (!rounds.enough) return null;
      final kind = RoundKind.values.where((k) => rounds.open(k) == null).firstOrNull;
      return switch (kind) {
        null => null,
        RoundKind.pass => const FamilyStep(FamilyDo.make, 'Play Pass it on', 'Draw something. Everyone gets a turn.', _startPass),
        RoundKind.who => const FamilyStep(FamilyDo.make, 'Play Who said it?', 'One silly question for everyone.', _startWho),
      };
    }
    final name = table.who(idea.who).name;
    return idea.kind == PlayKind.hen
        ? FamilyStep(FamilyDo.make, 'Hide the hen from $name', '$name has to find her in their village.', 'Hide her', uid: idea.who)
        : FamilyStep(FamilyDo.make, 'Draw something for $name', '$name has to guess what it is.', 'Draw', uid: idea.who);
  }

  /// Opens what [_answer] or [_make] said.
  Future<void> _playStep(FamilyStep step) async {
    final turn = ref.read(playWaitingProvider).firstOrNull;
    if (step.what == FamilyDo.answer) {
      if (turn != null) return _open(playScreen(turn));
      final round = ref.read(roundTableProvider).waiting.firstOrNull;
      if (round != null) await _open(roundScreen(round));
      return;
    }
    if (step.uid == null) return _open(roundScreenFor(step.button == _startPass ? RoundKind.pass : RoundKind.who));
    final kind = step.button == 'Hide her' ? PlayKind.hen : PlayKind.draw;
    await _open(newPlayScreen(kind, ref.read(playTableProvider).who(step.uid!)));
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(familyOnlineProvider);
    ref.watch(dailyChallengeProvider);
    final now = DateTime.now();
    final words = ref.watch(wordsOfTheDayProvider).valueOrNull;
    final word = (words == null || words.isEmpty) ? null : familyWordFor(now, words).word;
    final family = online.stage == OnlineStage.member ? online.family : null;
    final me = online.account?.uid;
    if (family == null || me == null) return _onePhone(now, word);

    final day = online.day ?? const FamilyDay(), dayKey = dailyDateKey(now);
    final planet = online.planet ?? const PlanetState();
    final regions = <String, Band?>{for (final land in online.lands.values) land.uid: landRegion(land)};
    final lines = familyLines(
      me: me,
      members: family.members,
      regions: regions,
      notes: online.notes,
      seen: online.seenNotes,
      day: day,
      dayKey: dayKey,
      playedHere: ref.read(dailyChallengeProvider.notifier).hasPlayedToday(now),
    );
    final lantern = lanternCard(
        me: me, members: family.members, roads: online.roads, planet: planet, regions: regions, now: now);
    final card = word == null
        ? null
        : familyWordCard(
            solved: day.solved, guessesLeft: day.guessesLeft(me), found: day.revealed.length, total: word.length);
    final waiting = ref.watch(fairWaitingProvider), turns = waiting - ref.watch(playWaitingProvider).length - ref.watch(roundTableProvider).waiting.length;
    final week = online.week, unread = online.talkWaiting;
    final step = familyStep(
      me: me,
      lines: lines,
      join: joinLine([for (final r in family.requests) r.name]),
      answer: _answer(),
      make: _make(now, (uid) => online.lands[uid]?.letters.isNotEmpty ?? false),
      turns: turns,
      turnLine: playTogetherLine(ref.watch(fairWaitingGamesProvider), turns),
      // Only once you are up there: until then there is nothing you can do.
      paneDark: planet.wallOpen && !planet.panes.containsKey(me) && hasReached(regions[me], Band.cloudCap),
      word: card,
      voteOpen: week != null && week.goal == null && !week.picks.containsKey(me),
      cheered: {
        for (final n in online.notes)
          if (n.from == me && n.kind == NoteKind.cheer && n.day == dayKey) n.to,
      },
    );
    return _page(
      meId: me,
      title: family.name,
      streak: day.solved ? day.streak : 0,
      lanternLit: family.members.isEmpty
          ? 0
          : planet.lanternLit
              ? 1
              : planet.panes.length / family.members.length,
      onLantern: _openLantern,
      lanternLine: lantern == null ? null : '${lantern.title}. ${lantern.line}',
      lines: lines,
      playerOf: (uid) => familyPlayer(online, uid),
      onPerson: (uid) => _open(PlotScreen(uid: uid)),
      step: step,
      word: word,
      shown: day.revealed,
      solved: day.solved,
      waiting: waiting,
      first: PictureTile(
        key: const ValueKey('family-talk'),
        label: 'Talk',
        says: unread == 0 ? 'Talk with your family' : 'Talk with your family, $unread new',
        waiting: unread,
        picture: const Icon(Icons.forum_rounded, size: 44, color: WColors.sky),
        onTap: () => _open(const TalkScreen()),
      ),
      last: PictureTile(
        key: const ValueKey('family-goal'),
        label: 'Our goal',
        says: week?.goal == null
            ? 'Our goal: pick one for this week'
            : 'Our goal: ${goalTitle(week!.goal!, week.target)}, ${week.done ? 'done' : '${week.total} of ${week.target}'}',
        done: week?.done ?? false,
        fill: week?.goal == null || week!.target == 0 ? null : week.total / week.target,
        picture: const Icon(Icons.flag_rounded, size: 44, color: WColors.brick),
        onTap: week == null ? null : _openGoal,
      ),
      onStep: () {
        switch (step.what) {
          case FamilyDo.join:
            _open(const FamilyOnlineScreen());
          case FamilyDo.invite:
            _open(const FamilyCodeScreen());
          case FamilyDo.open:
            _open(const FromFamilyScreen());
          case FamilyDo.answer || FamilyDo.make:
            _playStep(step);
          case FamilyDo.turn || FamilyDo.play:
            _open(const FairScreen());
          case FamilyDo.pane:
            _openLantern();
          case FamilyDo.send:
            final to = family.member(step.uid!);
            if (to != null) sendLetter(context, ref, to, step.letter!);
          case FamilyDo.word || FamilyDo.pass:
            _open(const FamilyWordScreen());
          case FamilyDo.vote:
            _openGoal();
          case FamilyDo.hello:
            _open(PlotScreen(uid: step.uid!));
        }
      },
    );
  }

  /// A family sharing this phone.
  Widget _onePhone(DateTime now, String? word) {
    final players = ref.watch(playersProvider);
    ref.watch(familyWordProvider);
    final data = ref.read(familyWordProvider.notifier).today(now);
    final me = players.currentId;
    final lines = [
      for (final p in [players.current, ...players.players.where((p) => p.id != me)])
        personLine(
          uid: p.id,
          isMe: p.id == me,
          name: p.name,
          region: _summaries[p.id]?.region,
          played: (data.guesses[p.id] ?? 0) > 0,
        ),
    ];
    Player playerOf(String id) => players.byId(id) ?? players.current;
    final waiting = ref.watch(fairWaitingProvider), turns = waiting - ref.watch(playWaitingProvider).length - ref.watch(roundTableProvider).waiting.length;
    void pass() => ref.read(playerPickedProvider.notifier).state = false;
    // Handing it on only helps while someone still has a guess.
    final guessers = players.players.any((p) => data.guessesLeft(p.id) > 0);
    final card = word == null
        ? null
        : familyWordCard(
            solved: data.solved,
            guessesLeft: data.guessesLeft(me),
            found: data.revealed.length,
            total: word.length,
            onePhone: guessers,
          );
    final step = familyStep(
      me: me,
      lines: lines,
      answer: _answer(),
      make: _make(now, (id) => _summaries[id]?.region != null),
      turns: turns,
      turnLine: playTogetherLine(ref.watch(fairWaitingGamesProvider), turns),
      word: card,
      onePhone: true,
    );
    return _page(
      meId: me,
      title: 'Our family',
      streak: data.solved ? data.streak : 0,
      lines: lines,
      playerOf: playerOf,
      // Yourself: The family. Anyone else: their village.
      onPerson: (uid) => _open(uid == me ? const FamilyScreen() : VisitVillageScreen(player: playerOf(uid))),
      step: step,
      word: word,
      shown: data.revealed,
      solved: data.solved,
      waiting: waiting,
      last: PictureTile(
        key: const ValueKey('family-pass'),
        label: 'Pass phone',
        says: 'Pass the phone to someone else',
        picture: const Icon(Icons.phonelink_ring_rounded, size: 44, color: WColors.grass),
        onTap: pass,
      ),
      onStep: () {
        switch (step.what) {
          case FamilyDo.pass:
            pass();
          case FamilyDo.answer || FamilyDo.make:
            _playStep(step);
          case FamilyDo.word:
            _open(const FamilyWordScreen());
          default:
            _open(const FairScreen());
        }
      },
    );
  }

  Widget _page({
    required String meId,
    required String title,
    required int streak,
    double lanternLit = 0,
    VoidCallback? onLantern,
    String? lanternLine,
    required List<PersonLine> lines,
    required Player Function(String uid) playerOf,
    required ValueChanged<String> onPerson,
    required FamilyStep step,
    required String? word,
    required Set<int> shown,
    required bool solved,
    required int waiting,
    Widget? first,
    required Widget last,
    required VoidCallback onStep,
  }) {
    final pad = MediaQuery.paddingOf(context);
    return LayoutBuilder(builder: (context, box) {
      final free = box.maxHeight - pad.vertical;
      return Column(children: [
        // Everyone on the mountain, in all the room the rest leaves.
        Expanded(
          child: ClimbHero(
            title: title,
            topPadding: pad.top,
            streak: streak,
            lanternLit: lanternLit,
            reduceMotion: ref.watch(settingsProvider.select((s) => s.reduceMotion)),
            people: [
              for (final (i, l) in lines.indexed)
                ClimbPerson(
                  uid: l.uid,
                  name: l.uid == meId ? 'You' : l.name,
                  color: _colors[i % _colors.length],
                  look: playerOf(l.uid).person,
                  letter: playerOf(l.uid).initial,
                  band: l.region,
                  played: l.played,
                  me: l.uid == meId,
                ),
            ],
            onPerson: onPerson,
            onLantern: onLantern,
            layerLine: (band) => (band == Band.cloudCap || band == Band.northPeak) && lanternLine != null
                ? lanternLine
                : _wordsFor(band),
          ),
        ),
        ConstrainedBox(
          // With very large text this part scrolls, so the mountain stays.
          constraints: BoxConstraints(maxHeight: free * .76),
          child: NotificationListener<Notification>(
            onNotification: (_) => true,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(WSize.screenPadding, 6, WSize.screenPadding, pad.bottom + 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                NextCard(
                  key: const ValueKey('family-next'),
                  picture: _picture(step, playerOf),
                  title: step.title,
                  text: step.text,
                  below: step.what == FamilyDo.word && word != null ? _WordTiles(word: word, shown: shown) : null,
                  button: ChunkyButton(
                    key: const ValueKey('family-do'),
                    label: step.button,
                    kind: ChunkyKind.mode,
                    modeColor: WColors.sun,
                    size: ChunkySize.big,
                    expand: true,
                    onPressed: onStep,
                  ),
                ),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (first != null) ...[Expanded(child: first), const SizedBox(width: 10)],
                    Expanded(
                      child: PictureTile(
                        key: const ValueKey('family-word-card'),
                        label: 'Our word',
                        says: word == null
                            ? 'Our word'
                            : solved
                                ? 'Our word, found: $word'
                                : 'Our word: ${shown.length} of ${word.length} letters found',
                        done: solved,
                        fill: word == null ? null : shown.length / word.length,
                        picture: const _TwoTiles(),
                        onTap: () => _open(const FamilyWordScreen()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PictureTile(
                        key: const ValueKey('play-together'),
                        label: 'Games',
                        says: waiting == 0 ? 'Games' : 'Games, $waiting waiting for you',
                        waiting: waiting,
                        picture: Image.asset(kRaftPicture, height: 54, cacheHeight: 216),
                        onTap: () => _open(const FairScreen()),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: last),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]);
    });
  }

  Widget _picture(FamilyStep step, Player Function(String uid) playerOf) {
    Widget icon(IconData icon, Color color) => Icon(icon, size: 50, color: color);
    if (step.uid case final uid?) {
      final who = playerOf(uid);
      return PersonFace(look: who.person, letter: who.initial, size: 68);
    }
    return switch (step.what) {
      FamilyDo.join || FamilyDo.invite => icon(Icons.group_add_rounded, WColors.grass),
      FamilyDo.pane => icon(Icons.wb_incandescent, WColors.sun),
      FamilyDo.word => const _TwoTiles(),
      FamilyDo.pass => icon(Icons.phonelink_ring_rounded, WColors.grass),
      FamilyDo.vote => icon(Icons.flag_rounded, WColors.brick),
      FamilyDo.make => step.button == _startPass ? const PassPicture(size: 54) : const WhoPicture(size: 54),
      _ => Image.asset(kRaftPicture, cacheHeight: 272),
    };
  }

  /// The words a layer of the mountain asks for, at your word level.
  String _wordsFor(Band band) {
    if (band == Band.sunnyShore) return 'Where every village starts';
    if (band == Band.cloudCap) return 'Opens when the family is joined';
    if (band == Band.northPeak) return 'The Great Lantern';
    final len = minLength(IslandMap.ringForBand(band), ref.read(settingsProvider).wordLevel);
    return '$len-letter words';
  }
}

/// Everyone's colour on the mountain, in the order they are listed.
const _colors = [
  WColors.sun,
  WColors.sky,
  WColors.coral,
  WColors.lilac,
  WColors.leaf,
  Color(0xFFF4A9D8),
  Color(0xFFFFB74D),
  Color(0xFF80CBC4),
];

/// The family word so far: its letters, and an empty box for each still hidden.
class _WordTiles extends StatelessWidget {
  const _WordTiles({required this.word, required this.shown});

  final String word;
  final Set<int> shown;

  @override
  Widget build(BuildContext context) => Semantics(
        label: [for (var i = 0; i < word.length; i++) shown.contains(i) ? word[i] : 'hidden'].join(', '),
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < word.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: SizedBox.square(
                  dimension: 28,
                  child: shown.contains(i)
                      ? LetterTile(letter: word[i], fontSize: 18)
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            color: WColors.white,
                            border: Border.all(color: WColors.muted, width: 1.5),
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                ),
              ),
          ]),
        ),
      );
}

/// Two letter tiles, one still a question: the family word.
class _TwoTiles extends StatelessWidget {
  const _TwoTiles();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 62,
        height: 50,
        child: Stack(children: [
          Positioned(
              left: 0,
              top: 2,
              child: Transform.rotate(
                  angle: -.12, child: const SizedBox.square(dimension: 34, child: LetterTile(letter: 'W', fontSize: 22)))),
          Positioned(
              right: 0,
              bottom: 0,
              child: Transform.rotate(
                  angle: .1, child: const SizedBox.square(dimension: 34, child: LetterTile(letter: '?', fontSize: 22)))),
        ]),
      );
}
