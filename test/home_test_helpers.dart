import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Home's first-time "swipe to look around" card covers the page; tests
/// that aren't about it say it has been seen. Call after
/// `setMockInitialValues` and before pumping the app.
Future<void> skipHomeIntro() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(SettingsController.homeIntroSeenKey, true);
}

/// What opens Today's list on Play: the card's top line until today is done,
/// the slim bar after.
Finder todayOpener() => find.byKey(const ValueKey('today-more')).evaluate().isNotEmpty
    ? find.byKey(const ValueKey('today-more'))
    : find.byKey(const ValueKey('today-bar'));

/// Opens Today's list.
Future<void> openToday(WidgetTester tester) async {
  await goToHomePage(tester, 'Play');
  await tester.tap(todayOpener());
  await tester.pumpAndSettle();
}

/// Opens the Daily puzzle from Today's list (the last match: the card behind it
/// names it too).
Future<void> openDailyFromToday(WidgetTester tester) async {
  await openToday(tester);
  await tester.tap(find.text('Daily puzzle').last);
}

/// Home's pages, by the tab that opens them.
Future<void> goToHomePage(WidgetTester tester, String tab) async {
  // The tab bar is drawn after the pages, so its label is the last match.
  await tester.tap(find.text(tab).last);
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
