import '../util/format.dart';

// Wordle-style copy/paste-able result summary. Deliberately never
// includes the secret word itself -- only the theme and whether it was
// found -- so sharing a result doesn't spoil the puzzle for people who
// haven't played yet.
String buildDailyShareText({
  required String dateKey,
  required bool completed,
  required int timeSeconds,
  required int streak,
  required bool bonusWordFound,
  String? themeName,
  int cluesUsed = 0,
}) {
  final buffer = StringBuffer()
    ..writeln('Mr. Wordler \u{2014} Daily puzzle')
    ..writeln(dateKey);
  if (themeName != null) buffer.writeln('Theme: $themeName');

  final days = '\u{1F525} $streak day${streak == 1 ? '' : 's'}';
  if (!completed) {
    buffer.write('\u{274C} Gave up today   $days');
    return buffer.toString();
  }

  buffer.writeln('\u{23F1}\u{FE0F} ${formatSeconds(timeSeconds)}   $days');
  if (bonusWordFound) {
    buffer.write('\u{2728} Secret word found!${cluesUsed == 0 ? ' (no clues)' : ''}');
  }
  return buffer.toString().trim();
}
