// "Today" is the calendar day on the player's own clock, so every day's
// puzzle (and every daily reward) changes at the player's local midnight, not
// at some other hour. Dates are read by their own year / month / day: a
// `DateTime.now()` gives the local day, and the tests' `DateTime.utc(...)`
// give the day they name.

/// [d] moved by [days] calendar days (never by 24-hour steps, which slip an
/// hour across a clock change).
DateTime addCalendarDays(DateTime d, int days) => DateTime.utc(d.year, d.month, d.day + days);

int dailySeedForDate(DateTime date) {
  final utc = date;
  return utc.year * 10000 + utc.month * 100 + utc.day;
}

String dailyDateKey(DateTime date) {
  final utc = date;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year}-${two(utc.month)}-${two(utc.day)}';
}

// Whole days since 2026-01-01 (UTC). The Daily's themes and the Word of
// the day both walk through their lists in order with this, so they change
// at the same moment as the date key above.
int dayNumber(DateTime date) {
  final utc = date;
  return DateTime.utc(utc.year, utc.month, utc.day).difference(DateTime.utc(2026, 1, 1)).inDays;
}

// True if `previousDateKey` is exactly two days before `date`: one day was
// missed in between (what a streak freeze covers).
bool isOneMissedDay(String? previousDateKey, DateTime date) {
  if (previousDateKey == null) return false;
  return previousDateKey == dailyDateKey(addCalendarDays(date, -2));
}

// True if `previousDateKey` (from dailyDateKey) is the calendar day
// immediately before `date` (in UTC) -- used to decide whether playing
// today continues a streak or resets it.
bool isConsecutiveDay(String? previousDateKey, DateTime date) {
  if (previousDateKey == null) return false;
  return previousDateKey == dailyDateKey(addCalendarDays(date, -1));
}

/// Time left until the next Daily puzzle: the phone's next local midnight.
Duration timeUntilNextDaily(DateTime now) {
  final next = DateTime(now.year, now.month, now.day + 1);
  return next.difference(now);
}

/// "3h 12m" (an hour or more) or "42m 10s" (under an hour), for the Play
/// page; "0m 5s" at the very end.
String formatUntilNextDaily(Duration d) {
  final total = d.isNegative ? 0 : d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final sec = total % 60;
  return h >= 1 ? '${h}h ${m}m' : '${m}m ${sec}s';
}
