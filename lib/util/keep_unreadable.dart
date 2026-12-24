import 'package:shared_preferences/shared_preferences.dart';

/// A save the game can't read is set aside before a fresh one is written over
/// it, so a village or its coins can still be rescued. The first copy is kept:
/// it is the one with the real progress in it.
Future<void> keepUnreadable(SharedPreferences prefs, String key, String raw) async {
  final aside = '${key}_unreadable';
  if (prefs.getString(aside) == null) await prefs.setString(aside, raw);
}
