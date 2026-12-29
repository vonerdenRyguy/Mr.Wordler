import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'story_scene.dart';
import 'villager_figure.dart';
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
import '../villagers/wish.dart';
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

  void renameVillager(String id, String name);

  /// [id] wears [look] (`VillagerLook.key`) from now on; it is paid for already.
  void dressVillager(String id, String look);

  /// Jumps the village to this villager; the caller closes its own page first.
  void findVillager(String id);

  /// Opens a villager's card (from the page).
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
    message: 'Your word $word set them free. They\'ll walk along your words from now on.',
    picture: MoveInPicture(id: villager.id, name: nameChoices.first, size: 96),
    buttonLabel: 'Meet them',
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
    buttonLabel: 'Meet them',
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
  const NameVillagerDialog({super.key, required this.villager, required this.choices, this.title = 'What\'s their name?'});

  final Villager villager;
  final List<String> choices;
  final String title;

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
    final wish = widget.villager.wish;
    return WordlerDialog(
      title: widget.title,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: VillagerFace(id: widget.villager.id, name: _name, size: 72)),
          const SizedBox(height: WSize.gap3),
          Text('Their name', style: WText.label),
          const SizedBox(height: WSize.gap1),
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
          if (wish != null) ...[
            const SizedBox(height: WSize.gap3),
            Text('$_name\'s first wish', style: WText.label),
            const SizedBox(height: WSize.gap1),
            Text('"${_capitalize(wish.describe())}." Spell it anywhere in your village. No hurry.', style: WText.bodyBold),
          ],
        ],
      ),
      actions: [WordlerDialogAction('Welcome home, $_name!', () => Navigator.of(context).pop(_name))],
    );
  }
}

String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// A single text box to rename a villager.
Future<String?> showRenameVillager(BuildContext context, Villager villager) {
  return showDialog<String>(
    context: context,
    builder: (_) => _RenameDialog(villager: villager),
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.villager});
  final Villager villager;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.villager.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WordlerDialog(
      title: 'Rename ${widget.villager.name}',
      body: TextField(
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
      actions: [
        WordlerDialogAction('Save name', () => Navigator.of(context).pop(cleanVillagerName(_controller.text))),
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

// ── The card (N164) ──────────────────────────────────────────────────────────

/// [onSeeOthers] opens the page of everyone; null when that page is already
/// open underneath.
Future<void> showVillagerCard(BuildContext context, VillagerHost host, String id, {VoidCallback? onSeeOthers}) =>
    showVillageSheet<void>(context, VillagerCard(host: host, id: id, onSeeOthers: onSeeOthers));

class VillagerCard extends ConsumerWidget {
  const VillagerCard({super.key, required this.host, required this.id, this.onSeeOthers});

  final VillagerHost host;
  final String id;
  final VoidCallback? onSeeOthers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ValueListenableBuilder<VillagerBook>(
      valueListenable: host.villagerBook,
      builder: (context, book, _) {
        final v = book.byId(id);
        if (v == null) return const SizedBox.shrink();
        // One request at a time: their wish waits until you have helped them.
        final ask = ref.watch(openAsksProvider)[v.id];
        final wish = ask == null ? v.wish : null;
        final kid = isKid(v.id);
        final thought = switch (host) {
          final VillagerNews h => thoughtOf(Speaker(id: v.id, name: v.name), dayNumber(DateTime.now()),
              news: h.townNews, others: [for (final o in book.villagers) if (o.id != v.id) Speaker(id: o.id, name: o.name)]),
          _ => null,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                VillagerFace(id: v.id, name: v.name, size: 72, happy: v.bestFriend),
                const SizedBox(width: WSize.gap3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(v.name, style: WText.title.copyWith(fontSize: 30), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                          ChunkyButton(
                            label: 'Rename',
                            size: ChunkySize.small,
                            kind: ChunkyKind.secondary,
                            onPressed: () async {
                              final name = await showRenameVillager(context, v);
                              if (name != null) host.renameVillager(v.id, name);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (!kid) ...[
                        Row(children: [
                          Hearts(filled: v.hearts, part: v.filling),
                          const SizedBox(width: 6),
                          Flexible(child: Text(v.friendName, style: WText.label)),
                        ]),
                        const SizedBox(height: 2),
                        Text(
                          v.helpedToday(DateTime.now()) && !v.bestFriend
                              ? 'You helped today. ${v.daysLeft} more ${v.daysLeft == 1 ? 'day' : 'days'} to the next heart.'
                              : nextHeartLine(v),
                          key: const ValueKey('villager-next-heart'),
                          style: WText.label,
                        ),
                      ],
                      if (book.familyLine(v.id) case final line?)
                        Row(key: const ValueKey('villager-family'), children: [
                          const Icon(Icons.favorite, size: 16, color: Color(0xFFE2557A)),
                          const SizedBox(width: 6),
                          Flexible(child: Text(line, style: WText.label)),
                        ]),
                      if (host case final VillagerHomes homes)
                        if (homes.homeLine(v.id) case final line?)
                          Row(key: const ValueKey('villager-home'), children: [
                            const Icon(Icons.cottage_rounded, size: 18, color: Color(0xFFB86A0C)),
                            const SizedBox(width: 4),
                            Flexible(child: Text(line, style: WText.label)),
                          ]),
                    ],
                  ),
                ),
              ],
            ),
            if (thought != null) ...[
              const SizedBox(height: WSize.gap3),
              Text('"$thought"',
                  key: const ValueKey('villager-thought'),
                  textAlign: TextAlign.center,
                  style: WText.bodyBold.copyWith(fontStyle: FontStyle.italic)),
            ],
            const SizedBox(height: WSize.gap3),
            if (book.story case final story? when story.about(v.id)) ...[
              StoryCard(book: book, story: story),
              const SizedBox(height: WSize.gap3),
            ],
            if (!kid) ChunkyCard(
              color: WColors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      ask != null
                          ? '${v.name} needs a hand'
                          : wish == null
                              ? '${v.name} is happy!'
                              : '${v.name} wishes for',
                      style: WText.label),
                  const SizedBox(height: 4),
                  if (ask != null) ...[
                    Text('Waiting at the $ask', key: const ValueKey('villager-ask'), style: WText.heading.copyWith(fontSize: 26)),
                    const SizedBox(height: 4),
                    const Text('Look for the ! on the planet.', style: WText.label),
                  ] else if (wish != null) ...[
                    Text(_capitalize(wish.describe()), style: WText.heading.copyWith(fontSize: 26)),
                    const SizedBox(height: 4),
                    Text(
                      wish.kind == WishKind.place && wish.place == Wish.nearMe
                          ? 'Spell it close to where ${v.name} moved in.'
                          : 'Spell it anywhere in your village. It doesn\'t need to touch ${v.name}.',
                      style: WText.label,
                    ),
                  ] else
                    Text('A new wish comes tomorrow.', style: WText.heading.copyWith(fontSize: 22)),
                ],
              ),
            ),
            if (!kid) const SizedBox(height: WSize.gap3),
            ChunkyButton(
              key: const ValueKey('villager-look'),
              label: 'Change their look',
              icon: Icons.checkroom,
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => VillagerMaker(host: host, villager: v))),
            ),
            const SizedBox(height: WSize.gap2),
            if (onSeeOthers case final see?) ...[
              ChunkyButton(
                label: 'See the others',
                icon: Icons.people,
                kind: ChunkyKind.secondary,
                expand: true,
                onPressed: () {
                  Navigator.of(context).pop();
                  see();
                },
              ),
              const SizedBox(height: WSize.gap2),
            ],
            ChunkyButton(
              label: wish == null ? 'OK' : 'OK, I\'ll try!',
              expand: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }
}
