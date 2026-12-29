import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/board_grid.dart';
import '../reminders/reminder_controller.dart';
import '../reminders/reminder_screens.dart';
import '../game/letter_tile.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../sound/sound_service.dart';
import '../story/opening_story.dart';
import '../village/village_cards.dart';
import 'family_online_screens.dart';
import 'family_screens.dart';
import 'privacy_screen.dart';
import 'stats_screen.dart';
import 'word_level_screen.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../tips/first_tips.dart';
import 'home_tips.dart';

// One screen of what people really change (2026-12-28): sound, looks, who
// plays, help. Everything about finding your way, and the small print, is one
// tap further, in Help.
//
// The Dark Mode switch stays hidden until there's a proper dark palette;
// ThemeNotifier and its saved value are kept as they are.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final reminders = ref.watch(reminderProvider);
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    return WordlerScaffold(
      title: 'Settings',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, WSize.gap2, WSize.screenPadding, WSize.screenPadding),
        children: [
          _Rows([
            _SoundRow(
              icon: Icons.music_note,
              title: 'Music',
              on: settings.musicOn,
              volume: settings.musicVolume,
              onOn: controller.setMusicOn,
              onVolume: controller.setMusicVolume,
            ),
            _SoundRow(
              icon: Icons.notifications_active,
              title: 'Sounds',
              on: settings.soundsOn,
              volume: settings.soundsVolume,
              onOn: controller.setSoundsOn,
              onVolume: controller.setSoundsVolume,
              onVolumeEnd: (_) => ref.read(soundProvider).play(Sfx.coin),
            ),
          ]),
          const SizedBox(height: WSize.gap3),
          _Rows([
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const _RowTitle(icon: Icons.text_fields_rounded, title: 'Text size'),
                const SizedBox(height: WSize.gap2),
                _ThreeWayToggle(
                  labels: SettingsData.textSizeLabels,
                  selected: settings.textSizeStep,
                  onSelected: controller.setTextSizeStep,
                ),
              ]),
            ),
            _SwitchRow(
              icon: Icons.motion_photos_off_outlined,
              title: 'Reduce motion',
              value: settings.reduceMotion,
              onChanged: controller.setReduceMotion,
            ),
          ]),
          const SizedBox(height: WSize.gap3),
          _Rows([
            _LinkRow(
              icon: Icons.menu_book_outlined,
              title: 'Word level',
              note: settings.wordLevel.info.name,
              onTap: () => open(const WordLevelScreen()),
            ),
            _LinkRow(
              key: const ValueKey('settings-reminders'),
              icon: Icons.alarm,
              title: 'Reminders',
              note: (reminders.on ?? false)
                  ? 'On'
                  : reminders.gamesOn
                      ? 'Games only'
                      : 'Off',
              onTap: () => open(const RemindersScreen()),
            ),
            _LinkRow(icon: Icons.group, title: 'Players on this phone', onTap: () => open(const FamilyScreen())),
            const FamilyOnlineRow(),
          ]),
          const SizedBox(height: WSize.gap3),
          _Rows([
            _LinkRow(icon: Icons.bar_chart, title: 'My stats', onTap: () => open(const StatsScreen())),
            _LinkRow(
              key: const ValueKey('settings-help'),
              icon: Icons.help_outline,
              title: 'Help',
              onTap: () => open(const HelpScreen()),
            ),
          ]),
        ],
      ),
    );
  }
}

/// How to play, the story, the tour, feedback and the small print.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  // Every tip again, and the look round Home, from the start.
  Future<void> _tour(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(settingsProvider.notifier);
    await ref.read(firstTipsProvider.notifier).reset();
    await ref.read(hiddenTipsProvider.notifier).showAll();
    await settings.setShowTips(true);
    await settings.replayWelcome();
    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return WordlerScaffold(
      title: 'Help',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, WSize.gap2, WSize.screenPadding, WSize.screenPadding),
        children: [
          _Rows([
            _LinkRow(icon: Icons.lightbulb_outline, title: 'How to play', onTap: () => showHowToPlay(context)),
            _LinkRow(
              key: const ValueKey('settings-watch-story'),
              icon: Icons.play_circle_outline,
              title: 'Watch the story',
              onTap: () => OpeningStory.open(context),
            ),
            _LinkRow(
              key: const ValueKey('settings-replay-welcome'),
              icon: Icons.waving_hand_outlined,
              title: 'Show me around again',
              onTap: () => _tour(context, ref),
            ),
            _LinkRow(
              key: const ValueKey('settings-feedback'),
              icon: Icons.rate_review_outlined,
              title: 'Send feedback',
              onTap: () => showFeedbackSheet(context, ref),
            ),
          ]),
          const SizedBox(height: WSize.gap3),
          _Rows([
            // Mr. W's tips (spec-11).
            _SwitchRow(
              icon: Icons.tips_and_updates_outlined,
              title: "Mr. W's tips",
              value: settings.showTips,
              onChanged: controller.setShowTips,
            ),
            // Sprint 1: the Words board's grid.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const _RowTitle(icon: Icons.grid_on, title: 'Lines on the board'),
                const SizedBox(height: WSize.gap2),
                _ThreeWayToggle(
                  key: const ValueKey('settings-grid'),
                  labels: [for (final g in BoardGridStyle.values) g.label],
                  selected: settings.boardGrid.index,
                  semanticPrefix: 'Lines on the board',
                  onSelected: (i) => controller.setBoardGrid(BoardGridStyle.values[i]),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: WSize.gap3),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            TextButton(
              key: const ValueKey('settings-privacy'),
              style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyScreen())),
              child: const Text('Privacy', style: WText.bodyBold),
            ),
            TextButton(
              key: const ValueKey('settings-licenses'),
              style: TextButton.styleFrom(minimumSize: const Size(88, 48)),
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Mr. Wordler',
                applicationVersion: kAppVersion,
              ),
              child: const Text('Licenses', style: WText.bodyBold),
            ),
          ]),
          const Text('Mr. Wordler · version $kAppVersion', style: WText.label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// A row's picture and name; the names can take a second line in big text.
class _RowTitle extends StatelessWidget {
  const _RowTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: WColors.ink, size: 26),
        const SizedBox(width: WSize.gap3),
        Expanded(child: Text(title, style: WText.heading.copyWith(fontSize: 20))),
      ]);
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.icon, required this.title, required this.value, required this.onChanged});
  final IconData icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Row(children: [
          Expanded(child: _RowTitle(icon: icon, title: title)),
          Switch(value: value, onChanged: onChanged),
        ]),
      );
}

/// Several short rows in one card, a line between them.
class _Rows extends StatelessWidget {
  const _Rows(this.rows);
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => ChunkyCard(
        padding: const EdgeInsets.symmetric(horizontal: WSize.gap4, vertical: 4),
        child: Column(children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: WColors.boardCell),
            ConstrainedBox(constraints: const BoxConstraints(minHeight: 54), child: Center(child: row)),
          ],
        ]),
      );
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({super.key, required this.icon, required this.title, this.note, required this.onTap});
  final IconData icon;
  final String title;
  final String? note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(children: [
              Icon(icon, color: WColors.ink, size: 26),
              const SizedBox(width: WSize.gap3),
              // In big text the note goes under the name.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: WSize.gap2,
                  children: [
                    Text(title, style: WText.heading.copyWith(fontSize: 20)),
                    if (note != null) Text(note!, style: WText.body.copyWith(color: WColors.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: WColors.ink),
            ]),
          ),
        ),
      );
}

/// Music or Sounds on one line: a switch, and how loud while it's on.
class _SoundRow extends StatelessWidget {
  const _SoundRow({
    required this.icon,
    required this.title,
    required this.on,
    required this.volume,
    required this.onOn,
    required this.onVolume,
    this.onVolumeEnd,
  });

  final IconData icon;
  final String title;
  final bool on;
  final double volume;
  final ValueChanged<bool> onOn;
  final ValueChanged<double> onVolume;
  final ValueChanged<double>? onVolumeEnd;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: WColors.ink, size: 26),
        const SizedBox(width: WSize.gap3),
        // The two sliders start under each other.
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(68),
          child: Text(title, maxLines: 1, softWrap: false, style: WText.heading.copyWith(fontSize: 20)),
        ),
        Expanded(
          child: on
              ? Slider(
                  value: volume,
                  inactiveColor: WColors.boardBed,
                  onChanged: onVolume,
                  onChangeEnd: onVolumeEnd,
                  semanticFormatterCallback: (v) => '$title volume ${(v * 100).round()} percent',
                )
              : const SizedBox.shrink(),
        ),
        Semantics(label: title, child: Switch(value: on, onChanged: onOn)),
      ]);
}

/// A soil track with three choices; the selected one is sun-filled.
class _ThreeWayToggle extends StatelessWidget {
  const _ThreeWayToggle(
      {super.key, required this.labels, required this.selected, required this.onSelected, this.semanticPrefix = 'Text size'});

  final List<String> labels;
  final String semanticPrefix;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: WSize.tapTarget - WSize.lip),
      margin: const EdgeInsets.only(bottom: WSize.lip),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: WColors.soil,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(14),
        boxShadow: wLip(WSize.lip),
      ),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                label: '$semanticPrefix ${labels[i]}',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? WColors.sun : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: i == selected ? Border.all(color: WColors.ink, width: WSize.outlineSmall) : null,
                    ),
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      style: WText.buttonSmall.copyWith(color: i == selected ? WColors.ink : WColors.tile),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The "How to play" sheet.
Future<void> showHowToPlay(BuildContext context) {
  const steps = [
    ('CAT', 'Tap a letter, then tap a square. You can drag it too.'),
    ('WORD', 'Make real words across or down. Every word must touch another.'),
    ('HUT', 'Some words, like HUT and BOAT, turn into buildings. Each region of the planet has its own. Me shows them all.'),
    ('SWAP', 'Stuck? Swap gives you new letters. One is free every hour. Spare letters wait in your Bag.'),
    ('HELP', 'Spell a word right over someone who is stuck, and they move in the next day. Tap a ! to help a villager. Each day you help fills their heart.'),
    ('HOME', 'Fill a square of 2 by 2 letters with real words and a house grows on it.'),
    ('LOOK', 'Tap Planet to see your village up close. Tap a word there to learn what it means. Build takes you back to your letters.'),
    ('CLUE', "The Daily puzzle has a theme and a secret word. Tap Clue if you'd like help."),
    ('FAIR', 'Tap the planet, then Carnival, to play games with your family. It floats at the very bottom.'),
    ('EASY', 'Pick a word level in Settings for shorter or longer words.'),
    ('COIN', "Words, the Daily and the games earn coins and XP. Tap your coins for Mr. W's Shop: clothes, hats and things for your village."),
  ];
  return showVillageSheet<void>(
    context,
    Builder(
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: const Text('How to play', style: WText.heading)),
          const SizedBox(height: WSize.gap3),
          for (int i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: WSize.gap3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${i + 1}.', style: WText.button),
                  const SizedBox(width: WSize.gap2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: Row(
                            children: [
                              for (final l in steps[i].$1.split(''))
                                Padding(
                                  padding: const EdgeInsets.only(right: 3),
                                  child: SizedBox(width: 28, height: 28, child: LetterTile(letter: l)),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(steps[i].$2, style: WText.body),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ChunkyButton(label: 'Got it', expand: true, onPressed: () => Navigator.of(sheetContext).pop()),
        ],
      ),
    ),
  );
}

/// The note a tester copies and pastes into a message: what is running and
/// how it is set up. Pure, so a test can read it.
String feedbackDetails({
  required String version,
  required String phone,
  required String textSize,
  required String wordLevel,
  required bool reduceMotion,
  String? message,
}) =>
    'Mr. Wordler $version\n'
    'Phone: $phone\n'
    'Text size: $textSize, word level: $wordLevel, reduce motion: ${reduceMotion ? 'on' : 'off'}\n'
    '\n'
    '${message == null ? 'What I was doing:\n\nWhat happened (or what I wish it did):\n' : 'My feedback:\n${message.trim()}\n'}';

/// Opens the phone's share sheet with the note. False when it can't (tests,
/// an old phone), so the caller can copy instead.
Future<bool> shareFeedbackNote(String note) async {
  try {
    final ok = await const MethodChannel('mrwordler/share')
        .invokeMethod<bool>('text', {'subject': 'Mr. Wordler feedback', 'text': note});
    return ok ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// "Send feedback": copies a ready note for the tester to paste to whoever
/// sent them the game. No account, no address, nothing leaves the phone.
Future<void> showFeedbackSheet(BuildContext context, WidgetRef ref) {
  final settings = ref.read(settingsProvider);
  String noteFor(String message) => feedbackDetails(
        version: kAppVersion,
        phone: Platform.operatingSystemVersion,
        textSize: SettingsData.textSizeLabels[settings.textSizeStep],
        wordLevel: settings.wordLevel.name,
        reduceMotion: settings.reduceMotion,
        message: message,
      );
  final box = TextEditingController();
  return showVillageSheet<void>(
    context,
    Builder(
      builder: (sheetContext) => Padding(
        // Clear of the keyboard.
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: const Text('Send feedback', style: WText.heading)),
            const SizedBox(height: WSize.gap3),
            const Text(
              'What did you like, what confused you, what broke? Write it here, then tap Send it to pick how '
              '(a message, email, anything).',
              style: WText.body,
            ),
            const SizedBox(height: WSize.gap3),
            TextField(
              key: const ValueKey('feedback-text'),
              controller: box,
              minLines: 4,
              maxLines: 8,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              style: WText.body,
              decoration: InputDecoration(
                hintText: 'Type your feedback here',
                filled: true,
                fillColor: WColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: WColors.ink, width: WSize.outlineSmall),
                ),
              ),
            ),
            Text(
              'Your version, phone and settings are added for you.',
              style: WText.label,
            ),
            const SizedBox(height: WSize.gap3),
            ChunkyButton(
              key: const ValueKey('feedback-share'),
              label: 'Send it',
              icon: Icons.send_rounded,
              expand: true,
              onPressed: () async {
                final note = noteFor(box.text);
                final shared = await shareFeedbackNote(note);
                if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                if (!shared) {
                  // No share sheet (or it failed): fall back to copying.
                  await Clipboard.setData(ClipboardData(text: note));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('Copied. Paste it into a message.')));
                  }
                }
              },
            ),
            const SizedBox(height: WSize.gap2),
            ChunkyButton(
              key: const ValueKey('feedback-copy'),
              label: 'Copy note',
              icon: Icons.copy,
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: noteFor(box.text)));
                if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Copied. Paste it into a message.')));
                }
              },
            ),
          ],
        ),
      ),
    ),
  ).whenComplete(box.dispose);
}
