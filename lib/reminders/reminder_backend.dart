import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

import '../ui/tokens.dart';
import 'reminders.dart';

/// Hands notes to the phone. Nothing here throws: a phone that refuses just
/// shows no notes.
abstract class ReminderBackend {
  /// Gets ready; [onTap] hears which kind of note was tapped, also the one
  /// that started the app.
  Future<void> start(void Function(ReminderKind kind) onTap);

  /// Asks the phone's own question, if it still may. True when notes can show.
  Future<bool> askPermission();

  /// Whether the phone lets notes show right now.
  Future<bool> allowed();

  /// Takes away every planned note (waiting or showing) and puts [notes] in place.
  Future<void> replaceAll(List<Reminder> notes);

  /// Shows [note] at once, so a player can see what they look like.
  Future<void> showNow(Reminder note);
}

/// Does nothing: tests, and phones without notes.
class NoReminders implements ReminderBackend {
  const NoReminders();

  @override
  Future<void> start(void Function(ReminderKind kind) onTap) async {}
  @override
  Future<bool> askPermission() async => false;
  @override
  Future<bool> allowed() async => false;
  @override
  Future<void> replaceAll(List<Reminder> notes) async {}
  @override
  Future<void> showNow(Reminder note) async {}
}

/// For a test build only (`--dart-define=REMINDER_TEST_MINUTES=2`): the notes
/// come this many minutes apart, starting now, instead of on their days.
const int _testMinutes = int.fromEnvironment('REMINDER_TEST_MINUTES');

class PhoneReminders implements ReminderBackend {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// The test note's number, apart from the planned ones.
  static const _testId = 999;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  Future<T> _safely<T>(T otherwise, Future<T> Function() run) async {
    try {
      return await run();
    } catch (e) {
      debugPrint('Reminders: $e');
      return otherwise;
    }
  }

  @override
  Future<void> start(void Function(ReminderKind kind) onTap) => _safely(null, () async {
        void tapped(NotificationResponse? r) {
          final kind = ReminderKind.byName(r?.payload);
          if (kind != null) onTap(kind);
        }

        await _plugin.initialize(
          const InitializationSettings(
            android: AndroidInitializationSettings('ic_stat_wordler'),
            iOS: DarwinInitializationSettings(
                requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
          ),
          onDidReceiveNotificationResponse: tapped,
        );
        final launch = await _plugin.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp ?? false) tapped(launch!.notificationResponse);
      });

  @override
  Future<bool> askPermission() => _safely(
      false,
      () async =>
          await _android?.requestNotificationsPermission() ??
          await _ios?.requestPermissions(alert: true, sound: true) ??
          false);

  @override
  Future<bool> allowed() => _safely(
      false,
      () async =>
          await _android?.areNotificationsEnabled() ?? (await _ios?.checkPermissions())?.isEnabled ?? false);

  // One row in the phone's settings for each kind, so either place can turn
  // one off.
  NotificationDetails _details(Reminder r) => NotificationDetails(
        android: AndroidNotificationDetails(
          'letterra_${r.kind.name}',
          r.kind.title,
          channelDescription: r.kind.about,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          color: WColors.grass,
          largeIcon: DrawableResourceAndroidBitmap('notif_${r.face.name}'),
          styleInformation: BigTextStyleInformation(r.body),
          category: AndroidNotificationCategory.reminder,
        ),
        iOS: const DarwinNotificationDetails(),
      );

  @override
  Future<void> replaceAll(List<Reminder> notes) => _safely(null, () async {
        // Each planned number on its own, so a note the player just asked to
        // see stays when the app is put away.
        for (var d = 0; d < kReminderDays; d++) {
          for (var slot = 0; slot < 3; slot++) {
            await _plugin.cancel(d * 10 + slot);
          }
        }
        for (final (i, r) in notes.indexed) {
          final at = _testMinutes > 0 ? DateTime.now().add(Duration(minutes: _testMinutes * (i + 1))) : r.at;
          await _plugin.zonedSchedule(
            r.id,
            r.title,
            r.body,
            // The exact moment; the phone's own clock worked it out already.
            tz.TZDateTime.from(at, tz.UTC),
            _details(r),
            // A few minutes either way is fine, and needs no extra permission.
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
            payload: r.kind.name,
          );
        }
      });

  @override
  Future<void> showNow(Reminder note) =>
      _safely(null, () => _plugin.show(_testId, note.title, note.body, _details(note), payload: note.kind.name));
}

/// The phone's notes; nothing under tests, which bring their own.
final reminderBackendProvider = Provider<ReminderBackend>((ref) =>
    Platform.environment.containsKey('FLUTTER_TEST') || !(Platform.isAndroid || Platform.isIOS)
        ? const NoReminders()
        : PhoneReminders());
