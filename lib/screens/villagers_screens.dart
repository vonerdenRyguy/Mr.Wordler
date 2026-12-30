import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'say_bubble.dart';
import 'story_scene.dart';
import 'villager_figure.dart';
import '../dictionary/word_speaker.dart';
import '../explore/island_map.dart';
import '../daily/daily_seed.dart' show dailyDateKey, dayNumber;
import '../settings/word_level.dart';
import 'villager_maker.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/reward_moment.dart';
import '../ui/tokens.dart';
import '../ui/wordler_dialog.dart';
import '../village/village_cards.dart' show showVillageSheet;
import '../villagers/families.dart';
import '../villagers/heart_tales.dart';
import '../villagers/town_story.dart';
import '../villagers/village_book.dart';
import '../villagers/villager_look.dart';
import '../villagers/villager_names.dart';
import '../villagers/villager_scenes.dart';
import '../villagers/word_asks.dart';

// Everything the player sees about villagers (spec-16): the move-in moment
// and naming sheet (N162), the villager card (N164), the wish-came-true
// moment (N165) and the Your villagers page (N166).

/// What the village screen offers the villager screens. The screen owns the
/// book (it is saved with the village); these widgets only listen to it.
abstract class VillagerHost {
  ValueListenable<VillagerBook> get villagerBook;
  WordLevel get wordLevel;
  IslandMap get islandMap;

  /// [girl]: they are a girl, or a boy, after all (null: as they were).
  void renameVillager(String id, String name, {bool? girl});

  /// [id] wears [look] (`VillagerLook.key`) from now on; it is paid for already.
  void dressVillager(String id, String look);

  /// Jumps the village to this villager; the caller closes its own page first.
  void findVillager(String id);

  /// Opens a villager's card (from the page of all).
  void openVillagerCard(String id);
}

/// Hosts that know what there is to talk about in town.
abstract class VillagerNews {
  TownNews get townNews;
}

/// Hosts that know the villager homes standing now (the village screen).
abstract class VillagerHomes {
  /// "Lives in Stone Cottage", or null with no homes to speak of yet.
  String? homeLine(String id);

  /// How many of each home there have been (see `homesReached`).
  List<int> get homesSoFar;
}

// ── Move-in ──────────────────────────────────────────────────────────────────

/// The "Someone moved in!" moment, then the naming sheet. Returns the name
/// chosen (the ready name if they just press Welcome home).
Future<String> showMoveIn(
  BuildContext context, {
  required Villager villager,
  required String word,
  required List<String> nameChoices,
}) async {
  await showRewardMoment(
    context,
    ribbon: 'Someone moved in!',
    title: 'A new villager!',
    message: 'Your word $word set ${villager.him} free!',
    picture: MoveInPicture(id: villager.id, name: nameChoices.first, size: 96),
    buttonLabel: 'Meet ${villager.him}',
  );
  if (!context.mounted) return nameChoices.first;
  final name = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => NameVillagerDialog(villager: villager, choices: nameChoices),
  );
  return name ?? nameChoices.first;
}

/// Someone was found, and comes tomorrow, or later with others packing already
/// ([ahead]): one a day.
Future<void> showPacking(BuildContext context, String id, String word, {int ahead = 0}) => showRewardMoment(
      context,
      ribbon: 'You found someone!',
      title: 'They are packing a bag',
      message: 'Your word $word set them free. '
          '${ahead == 0 ? 'They will move in tomorrow, so come back and say hello!' : 'One friend moves in each day, and they are next in line!'}',
      picture: StoryScene(StoryPlay.packing, Villager(id: id, name: '', cell: 0)),
      buttonLabel: ahead == 0 ? 'See you tomorrow!' : 'See you soon!',
    );

/// A friend's heart is full, and they tell you something.
Future<void> showNewHeart(BuildContext context, Villager v) => showRewardMoment(
      context,
      ribbon: 'A new heart!',
      title: '${v.name}: ${v.friendName}',
      message: '"${heartTale(v)}"\n\n${nextHeartLine(v)}',
      pictureHeight: 206,
      picture: Column(mainAxisSize: MainAxisSize.min, children: [
        StoryScene(StoryPlay.heart, v),
        const SizedBox(height: 8),
        Hearts(filled: v.hearts, size: 26),
      ]),
      buttonLabel: 'Aww!',
    );

/// How long the next heart takes.
String nextHeartLine(Villager v) => v.bestFriend
    ? 'Best friends, for good.'
    : v.hearts == 0
        ? 'Help them once for their first heart.'
        : v.daysLeft == 1
            ? 'Help them on 1 more day for the next heart.'
            : 'Help them on ${v.daysLeft} more days for the next heart.';

/// Two of them in one picture, a heart between.
class _Together extends StatelessWidget {
  const _Together(this.a, this.b);

  final Villager a, b;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 210,
        height: 104,
        child: Stack(alignment: Alignment.bottomCenter, children: [
          Positioned(left: 22, bottom: 0, child: VillagerFace(id: a.id, name: a.name, size: 92, happy: a.bestFriend)),
          Positioned(right: 22, bottom: 0, child: VillagerFace(id: b.id, name: b.name, size: 92, happy: b.bestFriend)),
          const Positioned(top: 8, child: Icon(Icons.favorite, color: Color(0xFFE2557A), size: 32)),
        ]),
      );
}

/// The days of a story, those done with a heart in them.
class StorySteps extends StatelessWidget {
  const StorySteps(this.story, {super.key, this.size = 22});

  final TownStory story;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: story.count,
        excludeSemantics: true,
        child: Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
          for (var i = 0; i < story.need; i++)
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: i < story.steps ? Hearts.pink : WColors.white,
                shape: BoxShape.circle,
                border: Border.all(color: i < story.steps ? Hearts.pink : WColors.muted, width: 2),
              ),
              child: i < story.steps
                  ? Icon(story.kid ? Icons.cottage_rounded : Icons.favorite, size: size * .58, color: WColors.white)
                  : null,
            ),
        ]),
      );
}

/// Someone asks you to help a story along. True: yes.
Future<bool> showStoryStart(BuildContext context, Villager a, Villager b, TownStory story, {String? home}) async {
  var yes = true;
  await showRewardMoment(
    context,
    ribbon: story.kid ? 'A big idea!' : 'Psst! A secret',
    title: story.kid ? '${a.name} and ${b.name}' : '${a.name} likes ${b.name}',
    message: story.kid
        ? 'The empty ${home ?? 'house'} would be just right for a little one. Shall they get it ready?\n\n'
            'It takes ${story.need} days of helping ${a.name} or ${b.name}. Tap them to see what they need.'
        : 'Shall ${a.name} ask ${b.name} on a date?\n\n'
            'Help one of them and they have a date that day. Tap them to see what they need. After ${story.need} dates they move in together!',
    picture: StoryScene(story.kid ? StoryPlay.idea : StoryPlay.secret, a, b: b),
    buttonLabel: story.kid ? "Yes, let's!" : 'Yes, ask!',
    secondLabel: 'Not yet',
    onSecond: () => yes = false,
  );
  return yes;
}

/// Today's step of the story.
Future<void> showStoryStep(BuildContext context, Villager a, Villager b, TownStory story) => showRewardMoment(
      context,
      ribbon: story.kid ? 'Getting ready' : 'A date!',
      title: '${a.name} and ${b.name}',
      message: 'They ${story.did}.\n\n${storyNext(a, b, story, today: true)}',
      pictureHeight: 206,
      picture: Column(mainAxisSize: MainAxisSize.min, children: [
        StoryScene(StoryPlay.of(story), a, b: b),
        const SizedBox(height: 10),
        StorySteps(story),
      ]),
      buttonLabel: 'Lovely!',
    );

/// What to do for the next step. [today]: today's is done.
String storyNext(Villager a, Villager b, TownStory story, {required bool today}) {
  final left = story.need - story.steps;
  final end = story.kid ? 'a little one comes' : 'they move in together';
  return [
    if (today) 'Help ${a.name} or ${b.name} again tomorrow.' else 'Help ${a.name} or ${b.name} today.',
    left == 1 ? 'Just one more, and $end!' : '$left more, and $end.',
  ].join(' ');
}

/// Two friends moved in together ([home] is where, if they have one).
Future<void> showMovedInTogether(BuildContext context, Villager a, Villager b, {String? home}) => showRewardMoment(
      context,
      ribbon: 'Good news!',
      title: '${a.name} and ${b.name}',
      message: '${a.name} and ${b.name} like it here, and each other.\nThey live together now'
          '${home == null ? '' : ', in $home'}!',
      picture: StoryScene(StoryPlay.together, a, b: b),
      buttonLabel: 'Hooray!',
    );

/// A child of [a] and [b] came home. Returns the name chosen.
Future<String> showLittleOne(BuildContext context, Villager a, Villager b, Villager kid,
    {required String home, required List<String> nameChoices}) async {
  await showRewardMoment(
    context,
    ribbon: 'A little one!',
    title: 'The family grows',
    message: '${a.name} and ${b.name} laughed so loud the Hush heard it, and a little one came running out of the fog.\n'
        'They picked the empty $home to play in.',
    picture: StoryScene(StoryPlay.little, a, b: b, kid: kid),
    buttonLabel: 'Meet ${kid.him}',
  );
  if (!context.mounted) return nameChoices.first;
  final name = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => NameVillagerDialog(villager: kid, choices: nameChoices),
  );
  return name ?? nameChoices.first;
}

/// Pick one of the ready names or type any name (kids can type anything).
class NameVillagerDialog extends StatefulWidget {
  const NameVillagerDialog({super.key, required this.villager, required this.choices});

  final Villager villager;
  final List<String> choices;

  @override
  State<NameVillagerDialog> createState() => _NameVillagerDialogState();
}

class _NameVillagerDialogState extends State<NameVillagerDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.choices.first);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String get _name => cleanVillagerName(_controller.text) ?? widget.choices.first;

  @override
  Widget build(BuildContext context) {
    final v = widget.villager;
    return WordlerDialog(
      title: "It's a ${v.girl ? 'girl' : 'boy'}! What's ${v.his} name?",
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: VillagerFace(id: v.id, name: _name, size: 96)),
          const SizedBox(height: WSize.gap3),
          TextField(
            controller: _controller,
            maxLength: kMaxVillagerNameLength,
            textCapitalization: TextCapitalization.words,
            style: WText.buttonBig,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: WColors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(WSize.radiusButton),
                borderSide: const BorderSide(color: WColors.ink, width: WSize.outline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(WSize.radiusButton),
                borderSide: const BorderSide(color: WColors.ink, width: WSize.outline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(WSize.radiusButton),
                borderSide: const BorderSide(color: WColors.ink, width: WSize.outline + 1),
              ),
            ),
          ),
          const SizedBox(height: WSize.gap2),
          Wrap(
            spacing: WSize.gap2,
            runSpacing: WSize.gap2,
            children: [
              for (final n in widget.choices)
                ChunkyButton(
                  label: n,
                  size: ChunkySize.small,
                  kind: _controller.text == n ? ChunkyKind.mode : ChunkyKind.secondary,
                  modeColor: WColors.sun,
                  onPressed: () => setState(() => _controller.text = n),
                ),
            ],
          ),
        ],
      ),
      actions: [WordlerDialogAction('Welcome home, $_name!', () => Navigator.of(context).pop(_name))],
    );
  }
}

/// Another name for [villager], and with [canTurn] whether they are a boy or a
/// girl ([girl] is null when that stays as it was).
Future<({String name, bool? girl})?> showRenameVillager(BuildContext context, Villager villager, {bool canTurn = false}) =>
    showDialog(context: context, builder: (_) => _RenameDialog(villager: villager, canTurn: canTurn));

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.villager, required this.canTurn});
  final Villager villager;
  final bool canTurn;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.villager.name);
  late bool _girl = widget.villager.girl;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.villager;
    Widget pick(bool girl) => Expanded(
          child: Semantics(
            selected: _girl == girl,
            child: ChunkyButton(
              key: ValueKey(girl ? 'villager-girl' : 'villager-boy'),
              label: girl ? 'Girl' : 'Boy',
              expand: true,
              kind: _girl == girl ? ChunkyKind.mode : ChunkyKind.secondary,
              modeColor: WColors.sun,
              onPressed: () => setState(() => _girl = girl),
            ),
          ),
        );
    return WordlerDialog(
      title: 'Change the name',
      body: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: _controller,
          autofocus: true,
          maxLength: kMaxVillagerNameLength,
          textCapitalization: TextCapitalization.words,
          style: WText.buttonBig,
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: WColors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(WSize.radiusButton),
              borderSide: const BorderSide(color: WColors.ink, width: WSize.outline),
            ),
          ),
        ),
        if (widget.canTurn) ...[
          const SizedBox(height: WSize.gap3),
          Row(children: [pick(true), const SizedBox(width: WSize.gap2), pick(false)]),
        ],
      ]),
      actions: [
        WordlerDialogAction(
            'Save',
            () => Navigator.of(context)
                .pop((name: cleanVillagerName(_controller.text) ?? v.name, girl: _girl == v.girl ? null : _girl))),
        WordlerDialogAction('Cancel', () => Navigator.of(context).pop(), kind: ChunkyKind.secondary),
      ],
    );
  }
}

// ── A wish comes true ────────────────────────────────────────────────────────

/// The reward moment for a wish that came true. The coins must already be
/// paid (the moment's rule); [g] says how many.
Future<void> showWishGranted(BuildContext context, WishGranted g) {
  final v = g.villager;
  final kind = g.kindness, tale = kind.newHeart ? heartTale(v) : null;
  final lines = <String>[
    '${v.name} wished for ${g.wish.describe()}, and ${g.word} did it.',
    if (g.becameBestFriend) '${v.name} is now your best friend and brought a present!',
    if (tale != null) 'A new heart! "$tale"',
    if (kind.gained && !kind.newHeart) nextHeartLine(v),
    if (g.homeBonus > 0) 'A cosy home: +${g.homeBonus} more ${g.homeBonus == 1 ? 'coin' : 'coins'}.',
    '+${g.xp} XP${g.becameBestFriend ? '  ·  +$kBestFriendCoins present' : ''}',
  ];
  return showRewardMoment(
    context,
    ribbon: g.becameBestFriend ? 'Best friends!' : 'Wish came true!',
    title: g.becameBestFriend ? '${v.name} loves your village' : '${v.name} is happy!',
    message: lines.join('\n'),
    coins: g.coins,
    picture: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VillagerFace(id: v.id, name: v.name, size: 80, happy: g.becameBestFriend),
        const SizedBox(height: 6),
        Hearts(filled: v.hearts, part: v.filling, size: 26),
      ],
    ),
    buttonLabel: 'Hooray!',
  );
}

// ── The story going on ───────────────────────────────────────────────────────

/// Who it is about, how far it is, and what to do next.
class StoryCard extends StatelessWidget {
  const StoryCard({super.key, required this.book, required this.story, this.faces = false});

  final VillagerBook book;
  final TownStory story;

  /// Shows the two as well (their own card already has a face).
  final bool faces;

  @override
  Widget build(BuildContext context) {
    final a = book.byId(story.a), b = book.byId(story.b);
    if (a == null || b == null) return const SizedBox.shrink();
    return ChunkyCard(
      key: const ValueKey('town-story'),
      color: const Color(0xFFFFEAF0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (faces) ...[Center(child: _Together(a, b)), const SizedBox(height: 6)],
        Text(
          story.kid ? '${a.name} and ${b.name} are getting a house ready' : '${a.name} and ${b.name} are going on dates',
          textAlign: TextAlign.center,
          style: WText.heading.copyWith(fontSize: 20),
        ),
        const SizedBox(height: 8),
        StorySteps(story),
        const SizedBox(height: 8),
        Text(storyNext(a, b, story, today: story.on == dailyDateKey(DateTime.now())),
            textAlign: TextAlign.center, style: WText.label),
      ]),
    );
  }
}

// ── The card (N164, tidied for spec-45) ──────────────────────────────────────

/// Hosts that can take you to what a villager asks for (the village screen).
abstract class VillagerHelp {
  /// Opens what [id] needs help with.
  Future<void> helpVillager(String id);

  /// To the letters, for the word [id] wishes for.
  void spellFor(String id);
}

/// What [v] says when you tap them: what they want, or something they think.
String villagerLine(Villager v, {String? ask, VillagerBook? book, String? thought}) {
  if (ask != null) return ask == 'GARDEN' ? 'Can you help me in the garden?' : 'Can you help me at the ${ask.toLowerCase()}?';
  if (v.wish case final wish?) return 'Can you spell ${wish.describe()}?';
  if (book?.story case final story? when story.about(v.id)) {
    final other = book!.byId(story.a == v.id ? story.b : story.a);
    if (other != null) return story.kid ? '${other.name} and I are getting a house ready!' : 'I like ${other.name}. Shh!';
  }
  return thought ?? 'Hi! It is so nice here.';
}

Future<void> showVillagerCard(BuildContext context, VillagerHost host, String id) =>
    showVillageSheet<void>(context, VillagerCard(host: host, id: id));

/// Someone's card: who they are, one thing they say, and one big button that
/// does it. Everything else about them is on the page of all villagers.
class VillagerCard extends ConsumerWidget {
  const VillagerCard({super.key, required this.host, required this.id});

  final VillagerHost host;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ValueListenableBuilder<VillagerBook>(
      valueListenable: host.villagerBook,
      builder: (context, book, _) {
        final v = book.byId(id);
        if (v == null) return const SizedBox.shrink();
        // One request at a time: their wish waits until you have helped them.
        final ask = ref.watch(openAsksProvider)[v.id], wish = ask == null ? v.wish : null;
        final help = switch (host) { final VillagerHelp h => h, _ => null };
        final thought = switch (host) {
          final VillagerNews h => thoughtOf(Speaker(id: v.id, name: v.name), dayNumber(DateTime.now()),
              news: h.townNews, others: [for (final o in book.villagers) if (o.id != v.id) Speaker(id: o.id, name: o.name)]),
          _ => null,
        };
        final line = villagerLine(v, ask: ask, book: book, thought: thought);
        final partner = book.byId(v.partner ?? '');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ChunkyIconButton(
                key: const ValueKey('villager-look'),
                icon: Icons.checkroom,
                tooltip: 'New clothes for ${v.name}',
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => VillagerMaker(host: host, villager: v))),
              ),
              Expanded(
                child: SizedBox(
                  height: 132,
                  child: FittedBox(
                    child: partner == null
                        ? VillagerFace(id: v.id, name: v.name, size: 132, happy: v.bestFriend)
                        : Semantics(
                            key: const ValueKey('villager-partner'),
                            label: 'Lives with ${partner.name}',
                            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                              VillagerFace(id: v.id, name: v.name, size: 132, happy: v.bestFriend),
                              const Padding(
                                padding: EdgeInsets.only(bottom: 34),
                                child: Icon(Icons.favorite, color: Hearts.pink, size: 26),
                              ),
                              VillagerFace(id: partner.id, name: partner.name, size: 84, happy: partner.bestFriend),
                            ]),
                          ),
                  ),
                ),
              ),
              ChunkyIconButton(
                key: const ValueKey('villager-rename'),
                icon: Icons.edit_rounded,
                tooltip: 'Change the name',
                onPressed: () async {
                  final to = await showRenameVillager(context, v, canTurn: book.canTurn(v.id));
                  if (to != null) host.renameVillager(v.id, to.name, girl: to.girl);
                },
              ),
            ]),
            const SizedBox(height: 4),
            Semantics(
              header: true,
              child: Text(v.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: WText.title.copyWith(fontSize: 34)),
            ),
            if (!isKid(v.id)) ...[
              const SizedBox(height: 4),
              Center(child: Hearts(filled: v.hearts, part: v.filling, size: 28)),
            ],
            const SizedBox(height: 2),
            SayBubble(by: v, text: line, up: true, showName: false, onSpeak: () => ref.read(wordSpeakerProvider).speak(line)),
            const SizedBox(height: WSize.gap3),
            ChunkyButton(
              key: const ValueKey('villager-go'),
              label: ask != null && help != null
                  ? "Let's go!"
                  : wish != null || ask != null
                      ? "OK, I'll try!"
                      : 'Bye, ${v.name}!',
              size: ChunkySize.big,
              expand: true,
              onPressed: () {
                Navigator.of(context).pop();
                if (ask != null) {
                  help?.helpVillager(v.id);
                } else if (wish != null) {
                  help?.spellFor(v.id);
                }
              },
            ),
          ],
        );
      },
    );
  }
}
