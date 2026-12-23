import 'dart:io' show Platform;
import 'dart:math';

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

// Text size, Reduce motion and How to play. The Dark Mode switch stays
// hidden until there's a proper dark palette; ThemeNotifier and its saved
// value are kept as they are.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Offset _buttonPosition = const Offset(250, 520);
  final _random = Random();
  static const double _buttonSize = 60.0;

  void _moveButton(BoxConstraints constraints) {
    final maxX = (constraints.maxWidth - _buttonSize).clamp(0.0, double.infinity);
    final maxY = (constraints.maxHeight - _buttonSize).clamp(0.0, double.infinity);
    setState(() {
      _buttonPosition = Offset(
        _random.nextDouble() * maxX,
        _random.nextDouble() * maxY,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return WordlerScaffold(
      title: 'Settings',
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.all(WSize.screenPadding),
                children: [
                  ChunkyCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Text size', style: WText.heading.copyWith(fontSize: 22)),
                        const SizedBox(height: WSize.gap2),
                        _ThreeWayToggle(
                          labels: SettingsData.textSizeLabels,
                          selected: settings.textSizeStep,
                          onSelected: controller.setTextSizeStep,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  // Sprint 1: the Words board's grid.
                  ChunkyCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Board grid', style: WText.heading.copyWith(fontSize: 22)),
                        const SizedBox(height: WSize.gap2),
                        _ThreeWayToggle(
                          key: const ValueKey('settings-grid'),
                          labels: [for (final g in BoardGridStyle.values) g.label],
                          selected: settings.boardGrid.index,
                          semanticPrefix: 'Board grid',
                          onSelected: (i) => controller.setBoardGrid(BoardGridStyle.values[i]),
                        ),
                        const SizedBox(height: WSize.gap2),
                        Text('Lines on the Words board. Region borders always glow softly.',
                            style: WText.body.copyWith(color: WColors.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Reduce motion', style: WText.heading.copyWith(fontSize: 22)),
                              Text('No bouncing tiles. Words still glow.',
                                  style: WText.body.copyWith(color: WColors.muted)),
                            ],
                          ),
                        ),
                        Switch(value: settings.reduceMotion, onChanged: controller.setReduceMotion),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  // Music and sounds (spec-12).
                  _SoundCard(
                    icon: Icons.music_note,
                    title: 'Music',
                    note: 'Soft tunes in your village, the Daily and the Letter Fair.',
                    on: settings.musicOn,
                    volume: settings.musicVolume,
                    onOn: controller.setMusicOn,
                    onVolume: controller.setMusicVolume,
                  ),
                  const SizedBox(height: WSize.gap3),
                  _SoundCard(
                    icon: Icons.notifications_active,
                    title: 'Sounds',
                    note: 'Tiles, words, coins and buildings. Everything still works with sound off.',
                    on: settings.soundsOn,
                    volume: settings.soundsVolume,
                    onOn: controller.setSoundsOn,
                    onVolume: controller.setSoundsVolume,
                    onVolumeEnd: (_) => ref.read(soundProvider).play(Sfx.coin),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    key: const ValueKey('settings-reminders'),
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RemindersScreen())),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Reminders', style: WText.heading.copyWith(fontSize: 22)),
                              Text(
                                  (ref.watch(reminderProvider).on ?? false)
                                      ? 'On. Notes about the Daily puzzle and more.'
                                      : 'Off. Short notes when something is waiting.',
                                  style: WText.body.copyWith(color: WColors.muted)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  // Mr. W's tips on Home (spec-11).
                  ChunkyCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Show tips', style: WText.heading.copyWith(fontSize: 22)),
                              Text('Mr. W helps when you might be stuck.',
                                  style: WText.body.copyWith(color: WColors.muted)),
                            ],
                          ),
                        ),
                        Switch(value: settings.showTips, onChanged: controller.setShowTips),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap2),
                  ChunkyButton(
                    key: const ValueKey('settings-tips-again'),
                    label: 'Show tips again',
                    icon: Icons.replay_rounded,
                    kind: ChunkyKind.secondary,
                    expand: true,
                    onPressed: () async {
                      await ref.read(firstTipsProvider.notifier).reset();
                      await ref.read(hiddenTipsProvider.notifier).showAll();
                      if (!settings.showTips) await controller.setShowTips(true);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Mr. W's tips will show again, one at a time.")));
                    },
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => const WordLevelScreen())),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Word level', style: WText.heading.copyWith(fontSize: 22)),
                              Text('${settings.wordLevel.info.name}: ${settings.wordLevel.info.summary}',
                                  style: WText.body.copyWith(color: WColors.muted)),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StatsScreen())),
                    child: Row(
                      children: [
                        const Icon(Icons.bar_chart, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('My stats', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    onTap: () =>
                        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FamilyScreen())),
                    child: Row(
                      children: [
                        const Icon(Icons.group, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('Players on this phone', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  const FamilyOnlineRow(),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    onTap: () => showHowToPlay(context),
                    child: Row(
                      children: [
                        const Icon(Icons.help_outline, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('How to play', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    key: const ValueKey('settings-watch-story'),
                    onTap: () => OpeningStory.open(context),
                    child: Row(
                      children: [
                        const Icon(Icons.play_circle_outline, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('Watch the story', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    key: const ValueKey('settings-replay-welcome'),
                    onTap: () {
                      ref.read(settingsProvider.notifier).replayWelcome();
                      Navigator.of(context).pop();
                    },
                    child: Row(
                      children: [
                        const Icon(Icons.waving_hand_outlined, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('Replay the welcome', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    key: const ValueKey('settings-feedback'),
                    onTap: () => showFeedbackSheet(context, ref),
                    child: Row(
                      children: [
                        const Icon(Icons.rate_review_outlined, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('Send feedback', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    key: const ValueKey('settings-privacy'),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyScreen())),
                    child: Row(
                      children: [
                        const Icon(Icons.lock_outline, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('Privacy', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap3),
                  ChunkyCard(
                    key: const ValueKey('settings-licenses'),
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Mr. Wordler',
                      applicationVersion: kAppVersion,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.description_outlined, color: WColors.ink, size: 28),
                        const SizedBox(width: WSize.gap3),
                        Expanded(child: Text('Licenses', style: WText.heading.copyWith(fontSize: 22))),
                        const Icon(Icons.chevron_right, color: WColors.ink),
                      ],
                    ),
                  ),
                  const SizedBox(height: WSize.gap5),
                  const Text('Mr. Wordler · version $kAppVersion', style: WText.label, textAlign: TextAlign.center),
                ],
              ),
              // Easter egg: this button runs away when you try to press it.
              Positioned(
                left: _buttonPosition.dx.clamp(0.0, max(0.0, constraints.maxWidth - _buttonSize)),
                top: _buttonPosition.dy.clamp(0.0, max(0.0, constraints.maxHeight - _buttonSize)),
                child: IconButton(
                  iconSize: _buttonSize - 10,
                  icon: const Icon(Icons.accessible_forward_sharp, color: WColors.coral),
                  onPressed: () => _moveButton(constraints),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Music or Sounds: a switch, and a volume slider while it's on.
class _SoundCard extends StatelessWidget {
  const _SoundCard({
    required this.icon,
    required this.title,
    required this.note,
    required this.on,
    required this.volume,
    required this.onOn,
    required this.onVolume,
    this.onVolumeEnd,
  });

  final IconData icon;
  final String title;
  final String note;
  final bool on;
  final double volume;
  final ValueChanged<bool> onOn;
  final ValueChanged<double> onVolume;
  final ValueChanged<double>? onVolumeEnd;

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: WColors.ink, size: 28),
              const SizedBox(width: WSize.gap3),
              Expanded(child: Text(title, style: WText.heading.copyWith(fontSize: 22))),
              Switch(value: on, onChanged: onOn),
            ],
          ),
          if (on)
            Row(
              children: [
                const Icon(Icons.volume_down, color: WColors.muted),
                Expanded(
                  child: Slider(
                    value: volume,
                    onChanged: onVolume,
                    onChangeEnd: onVolumeEnd,
                    semanticFormatterCallback: (v) => '$title volume ${(v * 100).round()} percent',
                  ),
                ),
                const Icon(Icons.volume_up, color: WColors.muted),
              ],
            ),
          Text(note, style: WText.body.copyWith(color: WColors.muted)),
        ],
      ),
    );
  }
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
    ('CAT', 'Drag letters from your rack onto the board.'),
    ('WORD', 'Make real words across or down. Every word must touch another.'),
    ('HUT', 'Magic words like HUT and BOAT become buildings. Each builds in its own region; the Sunny Shore is where you start.'),
    ('TAP', 'Tap any word on the planet, up close, to learn what it means.'),
    ('CLUE', "The Daily puzzle has a theme and a secret word. Tap Clue if you'd like help."),
    ('EASY', 'Pick a word level in Settings to make the Daily puzzle smaller or bigger.'),
    ('COIN', "Words, the Daily and the games earn coins and XP. Spend coins in Mr. W's Shop (Me > Shop)."),
  ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Container(
      decoration: const BoxDecoration(
        color: WColors.card,
        border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(WSize.radiusHero)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(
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
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Container(
      decoration: const BoxDecoration(
        color: WColors.card,
        border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(WSize.radiusHero)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(WSize.screenPadding, WSize.screenPadding, WSize.screenPadding,
              WSize.screenPadding + MediaQuery.of(sheetContext).viewInsets.bottom),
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
    ),
  ).whenComplete(box.dispose);
}
