import '../daily/daily_seed.dart' show dailyDateKey;

// spec-19: the family's goal for the week. On Monday (UTC) the family votes for
// one of three; everyone's play counts towards it; when it's done everyone gets
// coins. Saved on the server as families/{fid}/week/{weekKey} and changed only
// in transactions with the pure functions below.

enum GoalKind {
  fog,
  buildings,
  words;

  static GoalKind? named(Object? name) => GoalKind.values.where((k) => k.name == name).firstOrNull;
}

/// Coins each when the week's goal is done.
const int kGoalCoins = 20;

/// How much of [kind] a family of [members] aims for.
int goalTarget(GoalKind kind, int members) => switch (kind) {
      GoalKind.fog => 100 * members,
      GoalKind.buildings => members + 1,
      GoalKind.words => 7 * members,
    };

String goalTitle(GoalKind kind, int target) => switch (kind) {
      GoalKind.fog => 'Clear $target squares of fog',
      GoalKind.buildings => 'Build $target buildings',
      GoalKind.words => 'Spell $target words of 4+ letters',
    };

String goalNote(GoalKind kind) => switch (kind) {
      GoalKind.fog => 'Any words, anywhere',
      GoalKind.buildings => 'Any region',
      GoalKind.words => "Everyone's words count",
    };

/// The week a goal belongs to: the date key of that week's Monday (UTC).
String weekKeyFor(DateTime now) {
  final utc = now.toUtc();
  final day = DateTime.utc(utc.year, utc.month, utc.day);
  return dailyDateKey(day.subtract(Duration(days: day.weekday - DateTime.monday)));
}

class FamilyWeek {
  const FamilyWeek({
    required this.week,
    this.picks = const {},
    this.firstPick = const {},
    this.goal,
    this.target = 0,
    this.progress = const {},
    this.done = false,
  });

  final String week;

  /// uid -> the goal they voted for.
  final Map<String, GoalKind> picks;

  /// goal -> when it was first picked (ms), for breaking a tie.
  final Map<GoalKind, int> firstPick;

  /// The goal the family chose; null while the vote is open.
  final GoalKind? goal;
  final int target;

  /// uid -> what they have done this week of each kind (counted from Monday,
  /// whichever goal wins).
  final Map<String, Map<GoalKind, int>> progress;
  final bool done;

  static const choices = GoalKind.values;

  bool get voting => goal == null;

  int votesFor(GoalKind kind) => picks.values.where((p) => p == kind).length;

  /// Most votes wins; a tie goes to the one picked first; with no votes, the
  /// first choice.
  GoalKind get winner {
    var best = choices.first;
    var bestVotes = 0;
    var bestTime = 0;
    for (final kind in choices) {
      final votes = votesFor(kind);
      final time = firstPick[kind] ?? 0;
      if (votes > bestVotes || (votes == bestVotes && votes > 0 && time < bestTime)) {
        best = kind;
        bestVotes = votes;
        bestTime = time;
      }
    }
    return best;
  }

  /// What [uid] has added to [kind] (the chosen goal by default).
  int progressOf(String uid, [GoalKind? kind]) => progress[uid]?[kind ?? goal] ?? 0;

  /// What the family has done towards the chosen goal.
  int get total => goal == null ? 0 : progress.keys.fold(0, (sum, uid) => sum + progressOf(uid));

  FamilyWeek copyWith({
    Map<String, GoalKind>? picks,
    Map<GoalKind, int>? firstPick,
    GoalKind? goal,
    int? target,
    Map<String, Map<GoalKind, int>>? progress,
    bool? done,
  }) =>
      FamilyWeek(
        week: week,
        picks: picks ?? this.picks,
        firstPick: firstPick ?? this.firstPick,
        goal: goal ?? this.goal,
        target: target ?? this.target,
        progress: progress ?? this.progress,
        done: done ?? this.done,
      );

  Map<String, Object?> toData() => {
        'choices': [for (final k in choices) k.name],
        'picks': {for (final e in picks.entries) e.key: e.value.name},
        'firstPick': {for (final e in firstPick.entries) e.key.name: e.value},
        if (goal != null) 'goal': goal!.name,
        'target': target,
        'progress': {
          for (final e in progress.entries) e.key: {for (final p in e.value.entries) p.key.name: p.value},
        },
        'done': done,
      };

  static FamilyWeek fromData(String week, Map<String, Object?>? d) {
    if (d == null) return FamilyWeek(week: week);
    return FamilyWeek(
      week: week,
      picks: {
        for (final e in (d['picks'] as Map? ?? const {}).entries)
          if (GoalKind.named(e.value) case final kind?) e.key as String: kind,
      },
      firstPick: {
        for (final e in (d['firstPick'] as Map? ?? const {}).entries)
          if (GoalKind.named(e.key) case final kind?) kind: (e.value as num).toInt(),
      },
      goal: GoalKind.named(d['goal']),
      target: (d['target'] as num?)?.toInt() ?? 0,
      progress: {
        for (final e in (d['progress'] as Map? ?? const {}).entries)
          e.key as String: {
            for (final p in (e.value as Map).entries)
              if (GoalKind.named(p.key) case final kind?) kind: (p.value as num).toInt(),
          },
      },
      done: d['done'] == true,
    );
  }
}

/// Closes the vote once everyone has voted, or once Monday is over and someone
/// has, and marks the goal done once it is reached. A week nobody has voted in
/// stays open, so it is never decided before anyone saw it. Unchanged (the same
/// object) when nothing is due.
FamilyWeek settleWeek(FamilyWeek w, {required List<String> memberUids, required DateTime now}) {
  var out = w;
  if (out.goal == null && out.picks.isNotEmpty) {
    final everyone = memberUids.every(out.picks.containsKey);
    final overMonday = weekKeyFor(now) != out.week || now.toUtc().weekday != DateTime.monday;
    if (everyone || overMonday) {
      final goal = out.winner;
      out = out.copyWith(goal: goal, target: goalTarget(goal, memberUids.length));
    }
  }
  if (out.goal != null && !out.done && out.total >= out.target) out = out.copyWith(done: true);
  return out;
}

/// [uid] votes for [kind] (changing their mind is fine). Nothing happens once
/// the vote has closed.
FamilyWeek pickGoal(FamilyWeek w, String uid, GoalKind kind,
    {required List<String> memberUids, required DateTime now}) {
  if (w.goal != null) return w;
  return settleWeek(
    w.copyWith(
      picks: {...w.picks, uid: kind},
      firstPick: {...w.firstPick, if (!w.firstPick.containsKey(kind)) kind: now.millisecondsSinceEpoch},
    ),
    memberUids: memberUids,
    now: now,
  );
}

/// Adds what [uid] has just done.
FamilyWeek addProgress(FamilyWeek w, String uid, Map<GoalKind, int> done,
    {required List<String> memberUids, required DateTime now}) {
  final mine = {...?w.progress[uid]};
  for (final e in done.entries) {
    if (e.value > 0) mine[e.key] = (mine[e.key] ?? 0) + e.value;
  }
  return settleWeek(w.copyWith(progress: {...w.progress, uid: mine}), memberUids: memberUids, now: now);
}
