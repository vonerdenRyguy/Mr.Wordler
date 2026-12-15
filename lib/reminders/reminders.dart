import '../daily/daily_puzzle.dart';
import '../daily/daily_seed.dart';
import '../daily/word_of_the_day.dart';

// Letters from Letterra: the notes the phone shows while the app is closed.
// The phone makes them itself (no server). Each time the app is put away, the
// next week's notes are worked out afresh and handed to the phone, so
// something already done today is never asked for again.
//
// The rules, all gentle:
//  * two notes a day at most, one a day after the first few days away;
//  * nothing at all after a week away (the last note says there's no hurry);
//  * never a scolding, never "you missed";
//  * titles of about 22 letters: a phone cuts off longer ones.

enum ReminderKind {
  daily('Daily puzzle', 'Fresh letters wash ashore each day'),
  word('Word of the day', 'The word the Lantern remembers'),
  streak('Streak lamp', 'An evening note before your streak ends'),
  friends('Village friends', 'News from your villagers now and then');

  const ReminderKind(this.title, this.about);

  final String title;
  final String about;

  static ReminderKind? byName(String? name) => values.where((k) => k.name == name).firstOrNull;
}

/// Who is on the note: its picture on the phone (`notif_<name>.png`).
enum ReminderFace { mrw, lantern, inky, gulp, lamp, cottage }

/// When the Daily's note comes; the second note of the day follows later.
enum ReminderTime {
  morning('Morning', 9 * 60, 12 * 60 + 30),
  afternoon('Afternoon', 15 * 60 + 30, 17 * 60 + 30),
  evening('Evening', 18 * 60, 19 * 60 + 15);

  const ReminderTime(this.label, this.first, this.second);

  final String label;

  /// Minutes after midnight.
  final int first;
  final int second;
}

/// The streak lamp's note: late enough to matter, well before bed.
const int kStreakMinutes = 19 * 60 + 45;

/// How many days ahead are planned (counting today).
const int kReminderDays = 7;

/// Days away after which only one note a day comes.
const int kBusyDays = 4;

class Reminder {
  const Reminder({required this.id, required this.kind, required this.at, required this.title, required this.body, required this.face});

  /// Its own number on the phone.
  final int id;
  final ReminderKind kind;

  /// On the phone's own clock.
  final DateTime at;
  final String title;
  final String body;
  final ReminderFace face;

  @override
  String toString() => '$at ${kind.name}: $title / $body';
}

/// A villager who may write: their name and, if they have one, the wish they
/// are waiting on ("a word about cats").
typedef NewsFrom = ({String name, String? wish});

/// What the plan needs to know about the player holding the phone.
class ReminderFacts {
  const ReminderFacts({
    this.dailyPlayedToday = false,
    this.wordSpelledToday = false,
    this.streak = 0,
    this.villagers = const [],
    this.words = const [],
    this.name,
  });

  final bool dailyPlayedToday;
  final bool wordSpelledToday;

  /// Days in a row, counted only while it is alive.
  final int streak;
  final List<NewsFrom> villagers;
  final List<WordOfDay> words;

  /// Whose notes they are, when several people share the phone.
  final String? name;
}

/// The notes for the next week, in order, all of them after [now].
List<Reminder> planReminders({
  required ReminderFacts facts,
  required DateTime now,
  required Set<ReminderKind> on,
  ReminderTime time = ReminderTime.evening,
}) {
  final out = <Reminder>[];
  for (var d = 0; d < kReminderDays; d++) {
    DateTime at(int minutes) => DateTime(now.year, now.month, now.day + d, 0, minutes);
    final today = d == 0;
    final day = at(12 * 60);
    final n = dayNumber(day);
    final notes = <Reminder>[];

    if (d == kReminderDays - 1) {
      // The last one before going quiet.
      final kind = on.contains(ReminderKind.daily) ? ReminderKind.daily : on.firstOrNull;
      if (kind != null) {
        notes.add(Reminder(
          id: d * 10,
          kind: kind,
          at: at(time.first),
          title: 'No hurry at all',
          body: 'The lamps stay lit and your village is safe. Come by whenever you fancy a word. From Mr. W',
          face: ReminderFace.mrw,
        ));
      }
    } else {
      if (on.contains(ReminderKind.daily) && !(today && facts.dailyPlayedToday)) {
        final (title, body, face) = _dailyNote(day, n);
        notes.add(Reminder(id: d * 10, kind: ReminderKind.daily, at: at(time.first), title: title, body: body, face: face));
      }
      // The streak's evening: the first day that isn't played yet.
      final streakDay = facts.dailyPlayedToday ? 1 : 0;
      if (on.contains(ReminderKind.streak) && facts.streak >= 2 && d == streakDay) {
        notes.add(Reminder(
          id: d * 10 + 2,
          kind: ReminderKind.streak,
          at: at(kStreakMinutes),
          title: 'Your ${facts.streak}-day lamp glows',
          body: "Finish today's Daily puzzle to keep it lit. Mr. W has the kettle on.",
          face: ReminderFace.lamp,
        ));
      } else if (d < kBusyDays || notes.isEmpty) {
        final second = _secondNote(facts, on, d, n, at(time.second));
        if (second != null) notes.add(second);
      }
    }
    out.addAll(notes.where((r) => r.at.isAfter(now)));
  }
  final name = facts.name;
  if (name == null) return out;
  return [
    for (final r in out)
      Reminder(id: r.id, kind: r.kind, at: r.at, title: r.title, body: 'For $name. ${r.body}', face: r.face),
  ];
}

(String, String, ReminderFace) _dailyNote(DateTime day, int n) {
  final theme = dailyPuzzleFor(day).theme.name.toLowerCase();
  return switch (n % 5) {
    0 => ('Letters on the shore!', "Today's tide brought a puzzle. The theme: $theme.", ReminderFace.mrw),
    1 => ('Inky found letters!', "Eight arms, and a letter in every one. Today's theme: $theme.", ReminderFace.inky),
    2 => ('A secret word', 'It washed in with the tide and hides in the Daily puzzle. One clue for free: $theme.', ReminderFace.mrw),
    3 => ('Gulp has mail for you', "He swam all the way round with today's puzzle. The theme: $theme.", ReminderFace.gulp),
    _ => ('Mr. W saved a seat', "The Daily puzzle is on the table. Today's theme: $theme.", ReminderFace.mrw),
  };
}

Reminder? _secondNote(ReminderFacts facts, Set<ReminderKind> on, int d, int n, DateTime at) {
  final canWord = on.contains(ReminderKind.word) && facts.words.isNotEmpty && !(d == 0 && facts.wordSpelledToday);
  final canFriends = on.contains(ReminderKind.friends) && facts.villagers.isNotEmpty;
  // A villager writes every third day, starting the second day away.
  if (canFriends && d > 0 && d % 3 == 2) {
    final v = facts.villagers[n % facts.villagers.length];
    final wish = v.wish;
    return Reminder(
      id: d * 10 + 1,
      kind: ReminderKind.friends,
      at: at,
      title: 'A note from ${v.name}',
      body: wish == null
          ? '"All is well in the village. I left a lamp on for you."'
          : '"If you pass by, could you spell $wish?"',
      face: ReminderFace.cottage,
    );
  }
  if (!canWord) return null;
  final w = wordOfDayFor(at, facts.words);
  return Reminder(
    id: d * 10 + 1,
    kind: ReminderKind.word,
    at: at,
    title: "Today's word: ${w.word}",
    body: 'The Lantern remembers it. ${w.meaning.trim().replaceFirst(RegExp(r'[.]?$'), '.')} Spell it in your village for +10 coins.',
    face: ReminderFace.lantern,
  );
}

/// "today at 6:00 pm", "tomorrow at 9:00 am", "Friday at 9:00 am".
String whenLine(DateTime at, DateTime now) {
  final days = DateTime.utc(at.year, at.month, at.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  const names = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  final day = switch (days) { 0 => 'today', 1 => 'tomorrow', _ => names[at.weekday - 1] };
  return '$day at ${clockLine(at.hour * 60 + at.minute)}';
}

String clockLine(int minutes) {
  final h = minutes ~/ 60, m = minutes % 60;
  final twelve = h % 12 == 0 ? 12 : h % 12;
  return '$twelve:${m.toString().padLeft(2, '0')} ${h < 12 ? 'am' : 'pm'}';
}
