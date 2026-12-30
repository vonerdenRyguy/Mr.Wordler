import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/globe_art.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/sprite_picture.dart';
import '../online/family_online_controller.dart';
import '../online/family_villages.dart' show familyPlayer;
import '../screens/homes_screens.dart' show HomePicture;
import '../story/story_art.dart' show paintMrW;
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_dialog.dart';
import '../ui/wordler_scaffold.dart';
import '../village/block_homes.dart' show HomeKind;
import 'reminder_backend.dart';
import 'reminder_controller.dart';
import 'reminders.dart';

/// Who writes a note: the same picture the phone shows beside it.
class FacePicture extends StatelessWidget {
  const FacePicture(this.face, {super.key, this.size = 56});

  final ReminderFace face;
  final double size;

  @override
  Widget build(BuildContext context) {
    Widget sprite(GlobeSprite s, IconData icon, Rect crop) =>
        SpritePicture(s, crop: crop, fallback: Icon(icon, size: size * 0.6, color: WColors.ink));
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: switch (face) {
          ReminderFace.mrw => CustomPaint(painter: _MrWPainter()),
          ReminderFace.lantern => sprite(GlobeSprite.lantern, Icons.light_mode_rounded, const Rect.fromLTWH(27, 40, 330, 330)),
          ReminderFace.inky => sprite(GlobeSprite.octopus, Icons.waves_rounded, const Rect.fromLTWH(67, 134, 250, 250)),
          ReminderFace.gulp => sprite(GlobeSprite.whale, Icons.waves_rounded, const Rect.fromLTWH(21, 104, 280, 280)),
          ReminderFace.lamp => CustomPaint(painter: _LampPainter()),
          ReminderFace.cottage => const HomePicture(kind: HomeKind.cottage, band: Band.sunnyShore),
        },
      ),
    );
  }
}

/// The streak lamp: a little storm lantern with its flame alight.
class _LampPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    canvas.scale(s);
    final ink = Paint()
      ..color = WColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    // Its glow.
    canvas.drawCircle(
        const Offset(50, 56),
        46,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xAAFFE08A), Color(0x00FFE08A)])
              .createShader(Rect.fromCircle(center: const Offset(50, 56), radius: 46)));
    canvas.drawArc(const Rect.fromLTRB(32, 5, 68, 43), 3.3, 2.82, false, ink);
    final glass = RRect.fromLTRBR(29, 33, 71, 78, const Radius.circular(15));
    canvas.drawRRect(glass, Paint()..color = const Color(0xFFFFF4CF));
    // The flame, with a paler heart.
    Path flame(double k) => Path()
      ..moveTo(50, 72 - 31 * k)
      ..cubicTo(50 + 5 * k, 72 - 21 * k, 50 + 13 * k, 72 - 16 * k, 50 + 12 * k, 72 - 9 * k)
      ..cubicTo(50 + 11 * k, 72 + 2 * k, 50 - 11 * k, 72 + 2 * k, 50 - 12 * k, 72 - 9 * k)
      ..cubicTo(50 - 12 * k, 72 - 15 * k, 50 - 3 * k, 72 - 19 * k, 50, 72 - 31 * k);
    canvas.drawPath(flame(1), Paint()..color = WColors.flame);
    canvas.drawPath(flame(0.58), Paint()..color = WColors.sun);
    canvas.drawRRect(glass, ink);
    void brass(RRect r) {
      canvas.drawRRect(r, Paint()..color = WColors.sun);
      canvas.drawRRect(r, ink);
    }

    brass(RRect.fromLTRBR(34, 23, 66, 34, const Radius.circular(5)));
    brass(RRect.fromLTRBR(23, 77, 77, 93, const Radius.circular(6)));
  }

  @override
  bool shouldRepaint(_LampPainter old) => false;
}

class _MrWPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      paintMrW(canvas, size, Offset(size.width * 0.5, size.height * 0.96), size.width * 0.5, raised: true);

  @override
  bool shouldRepaint(_MrWPainter old) => false;
}

/// Mr. W's question, once, after a Daily: may he send notes?
Future<void> askAboutReminders(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(reminderProvider.notifier);
  await controller.ready;
  if (!context.mounted || ref.read(reminderProvider).asked) return;
  var yes = false;
  await showWordlerDialog<void>(
    context,
    title: 'Shall I send word?',
    icon: const FacePicture(ReminderFace.mrw, size: 72),
    barrierDismissible: false,
    bodyText: 'New letters wash ashore every day. I can send a short note when they do, '
        'when the Lantern has a new word, or when a villager is thinking of you.\n\n'
        'Two a day at most. You can change it in Settings.',
    actions: [
      WordlerDialogAction('Yes, send word', () => yes = true),
      WordlerDialogAction('No, thank you', () {}, kind: ChunkyKind.secondary),
    ],
  );
  final ok = await controller.setOn(yes);
  if (!context.mounted || !yes) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok
          ? 'Lovely. The first note comes ${await _firstNote(ref)}.'
          : 'Your phone said no to notes. You can switch them on in Settings.')));
}

/// Asked once, after your first game with someone in the family: shall the
/// phone say when they answer?
Future<void> askAboutGames(BuildContext context, WidgetRef ref) async {
  final controller = ref.read(reminderProvider.notifier);
  await controller.ready;
  if (!context.mounted) return;
  final choices = ref.read(reminderProvider), online = ref.read(familyOnlineProvider);
  final uid = online.account?.uid;
  if (choices.games != null || choices.gamesOn || uid == null) return;
  final partner = [
    for (final t in online.tugs) if (t.has(uid)) t.partnerOf(uid),
    for (final b in online.bridges) if (b.has(uid)) b.partnerOf(uid),
    for (final p in online.posts) if (p.has(uid)) p.partnerOf(uid),
  ].firstWhere((id) => online.family?.member(id) != null, orElse: () => '');
  if (partner.isEmpty) return;
  final who = familyPlayer(online, partner);
  var yes = false;
  await showWordlerDialog<void>(
    context,
    title: 'Hear when ${who.name} plays?',
    icon: const FacePicture(ReminderFace.mrw, size: 72),
    barrierDismissible: false,
    bodyText: 'Your phone can tell you when someone in your family starts a game with you or answers your turn.\n\n'
        'You can change it in Settings.',
    actions: [
      WordlerDialogAction('Yes, tell me', () => yes = true),
      WordlerDialogAction('No, thank you', () {}, kind: ChunkyKind.secondary),
    ],
  );
  final ok = await controller.setGames(yes);
  if (!context.mounted || !yes || ok) return;
  ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your phone said no to notes. You can switch them on in Settings.')));
}

Future<String> _firstNote(WidgetRef ref) async {
  final week = await ref.read(reminderProvider.notifier).notes();
  return week.isEmpty ? 'soon' : whenLine(week.first.at, DateTime.now());
}

/// Settings > Reminders.
class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  bool _refused = false;

  Future<void> _setOn(bool value) async {
    final ok = await ref.read(reminderProvider.notifier).setOn(value);
    if (mounted) setState(() => _refused = !ok);
  }

  Future<void> _setGames(bool value) async {
    final ok = await ref.read(reminderProvider.notifier).setGames(value);
    if (mounted) setState(() => _refused = !ok);
  }

  @override
  Widget build(BuildContext context) {
    final choices = ref.watch(reminderProvider);
    final controller = ref.read(reminderProvider.notifier);
    final on = choices.on ?? false;
    final title = WText.heading.copyWith(fontSize: 22);
    final muted = WText.body.copyWith(color: WColors.muted);
    return WordlerScaffold(
      title: 'Reminders',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, WSize.gap2, WSize.screenPadding, 32),
        children: [
          if (_refused) ...[
            Container(
              key: const ValueKey('reminders-refused'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: WColors.sunTint,
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(WSize.radiusCard),
              ),
              child: const Text(
                "Your phone isn't letting notes through. Open the phone's Settings, then Apps, Mr. Wordler, "
                'Notifications, switch them on, and try again here.',
                style: WText.body,
              ),
            ),
            const SizedBox(height: WSize.gap2),
          ],
          ChunkyCard(
            child: Row(children: [
              const FacePicture(ReminderFace.mrw, size: 76),
              const SizedBox(width: WSize.gap2),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Letters from Letterra', style: title),
                  Text('Short notes from your friends. Two a day at most, and none once you have been away a week.',
                      style: muted),
                ]),
              ),
              Switch(key: const ValueKey('reminders-on'), value: on, onChanged: _setOn),
            ]),
          ),
          // Only a family on different phones has anyone to hear from. iPhones can't
          // look at the games while the app is closed, so they get no switch.
          if (Theme.of(context).platform != TargetPlatform.iOS &&
              ref.watch(familyOnlineProvider.select((s) => s.family != null))) ...[
            const SizedBox(height: WSize.gap2),
            ChunkyCard(
              child: Row(children: [
                const Icon(Icons.sports_esports_rounded, size: 44, color: WColors.grass),
                const SizedBox(width: WSize.gap2),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Family games', style: title),
                    Text('When someone starts a game with you or answers your turn.', style: muted),
                  ]),
                ),
                Switch(key: const ValueKey('reminders-games'), value: choices.gamesOn, onChanged: _setGames),
              ]),
            ),
          ],
          if (on) ...[
            const SizedBox(height: WSize.gap3),
            _NextNote(choices: choices),
            const SizedBox(height: WSize.gap3),
            Text('When', style: title),
            const SizedBox(height: WSize.gap2),
            for (final t in ReminderTime.values) ...[
              ChunkyCard(
                key: ValueKey('reminder-time-${t.name}'),
                color: t == choices.time ? WColors.sun : WColors.card,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onTap: () => controller.setTime(t),
                child: Semantics(
                  selected: t == choices.time,
                  child: Row(children: [
                    Icon(
                        switch (t) {
                          ReminderTime.morning => Icons.wb_twilight_rounded,
                          ReminderTime.afternoon => Icons.wb_sunny_rounded,
                          ReminderTime.evening => Icons.nightlight_round,
                        },
                        color: WColors.ink),
                    const SizedBox(width: 12),
                    Expanded(child: Text(t.label, style: WText.button)),
                    Text(clockLine(t.first), style: WText.bodyBold),
                  ]),
                ),
              ),
              const SizedBox(height: WSize.gap2),
            ],
            const SizedBox(height: WSize.gap2),
            Text('Who may write', style: title),
            const SizedBox(height: WSize.gap2),
            for (final k in ReminderKind.values) ...[
              ChunkyCard(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Row(children: [
                  FacePicture(_faceOf(k)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(k.title, style: WText.button),
                      Text(k.about, style: WText.label),
                    ]),
                  ),
                  Switch(
                    key: ValueKey('reminder-kind-${k.name}'),
                    value: choices.kinds.contains(k),
                    onChanged: (v) => controller.setKind(k, v),
                  ),
                ]),
              ),
              const SizedBox(height: WSize.gap2),
            ],
          ],
        ],
      ),
    );
  }
}

ReminderFace _faceOf(ReminderKind k) => switch (k) {
      ReminderKind.daily => ReminderFace.mrw,
      ReminderKind.word => ReminderFace.lantern,
      ReminderKind.streak => ReminderFace.lamp,
      ReminderKind.friends => ReminderFace.cottage,
    };

/// The next note as it will look, and a button to see one now.
class _NextNote extends ConsumerWidget {
  const _NextNote({required this.choices});

  final ReminderChoices choices;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<List<Reminder>>(
        // Asked again whenever the choices change.
        key: ValueKey((choices.time, choices.kinds.map((k) => k.name).join())),
        future: ref.read(reminderProvider.notifier).notes(),
        builder: (context, week) {
          final next = week.data?.firstOrNull;
          if (next == null) {
            return Text(week.hasData ? 'Nobody is writing just now. Switch someone on below.' : '', style: WText.body);
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Next, ${whenLine(next.at, DateTime.now())}:', style: WText.bodyBold),
            const SizedBox(height: WSize.gap1),
            Container(
              key: const ValueKey('next-note'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WColors.white,
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(WSize.radiusCard),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(next.title, style: WText.bodyBold),
                    const SizedBox(height: 2),
                    Text(next.body, style: WText.body),
                  ]),
                ),
                const SizedBox(width: 8),
                FacePicture(next.face),
              ]),
            ),
            const SizedBox(height: WSize.gap2),
            ChunkyButton(
              key: const ValueKey('reminder-try'),
              label: 'Show me one now',
              icon: Icons.mail_rounded,
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => ref.read(reminderBackendProvider).showNow(next),
            ),
          ]);
        },
      );
}
