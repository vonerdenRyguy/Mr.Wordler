import '../game/word_runs.dart' show WordRun;
import '../letterra/planet.dart' show kPlanetBoard;
import 'family_online_models.dart' show OnlineMember;
import 'land_sync.dart';

// spec-19: roads. When a word of yours uses or touches a family member's
// letter, your two villages are joined: once, and for good.

/// Coins each, the first time two villages are joined.
const int kRoadCoins = 30;

/// Saved on the server as families/{fid}/roads/{a}_{b}; made once, never
/// changed.
class Road {
  const Road({required this.a, required this.b, required this.by, required this.word, this.at = 0});

  /// The road between [by] and [other], made by [word].
  factory Road.made({required String by, required String other, required String word, int at = 0}) {
    final first = by.compareTo(other) < 0;
    return Road(a: first ? by : other, b: first ? other : by, by: by, word: word, at: at);
  }

  /// The two members, the smaller uid first.
  final String a;
  final String b;

  /// Whose word joined them, and the word.
  final String by;
  final String word;

  /// When, in milliseconds since 1970.
  final int at;

  String get id => roadId(a, b);

  bool has(String uid) => a == uid || b == uid;

  /// The other end of the road from [uid].
  String partnerOf(String uid) => a == uid ? b : a;

  Map<String, Object?> toData() => {'a': a, 'b': b, 'by': by, 'word': word, 'at': at};

  static Road? fromData(Map<String, Object?>? d) {
    final a = d?['a'], b = d?['b'], by = d?['by'], word = d?['word'];
    if (a is! String || b is! String || by is! String || word is! String || a == b) return null;
    return Road(a: a, b: b, by: by, word: word, at: (d!['at'] as num?)?.toInt() ?? 0);
  }
}

String roadId(String a, String b) => a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

/// The family members your [runs] reach: uid -> the first word that does,
/// either spelling through one of their letters or standing right beside one.
/// [board] is your own letters; [owners] says whose letter stands on a square.
Map<String, String> roadsMadeBy(
  List<WordRun> runs,
  List<String?> board,
  Map<int, String> owners, {
  int width = kPlanetBoard,
}) {
  final out = <String, String>{};
  if (owners.isEmpty) return out;
  for (final run in runs) {
    for (final p in run.positions) {
      final mine = board[p] != null;
      if (!mine) {
        if (owners[p] case final uid?) out.putIfAbsent(uid, () => run.word);
        continue;
      }
      final c = p % width;
      for (final n in [p - width, p + width, if (c > 0) p - 1, if (c < width - 1) p + 1]) {
        if (n < 0 || n >= board.length || board[n] != null) continue;
        if (owners[n] case final uid?) out.putIfAbsent(uid, () => run.word);
      }
    }
  }
  return out;
}

/// Someone who hasn't played for this many days isn't waited for.
const int kAwayDays = 7;

/// Whole days from the day [day] ("2026-11-30") to [now], in UTC; null when
/// there is no day.
int? daysSince(String? day, DateTime now) {
  final then = day == null ? null : DateTime.tryParse('${day}T00:00:00Z');
  if (then == null) return null;
  final utc = now.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day).difference(then).inDays;
}

/// The members who have played in the last week: the ones waited for.
Set<String> activeMembers(Iterable<OnlineMember> members, DateTime now) => {
      for (final m in members)
        if ([daysSince(m.seenOn, now), daysSince(m.playedDay, now)].any((d) => d != null && d < kAwayDays)) m.uid,
    };

/// Whether the family is one: everyone in [active] reachable from each other
/// along [roads] (any way round, through anyone), with at least one road
/// between them. [members] is the whole family.
bool everyoneJoined(List<String> members, Iterable<Road> roads, Set<String> active) {
  if (members.length < 2 || active.isEmpty) return false;
  final reached = <String>{active.first};
  var grew = true;
  while (grew) {
    grew = false;
    for (final road in roads) {
      if (reached.contains(road.a) == reached.contains(road.b)) continue;
      reached
        ..add(road.a)
        ..add(road.b);
      grew = true;
    }
  }
  // Someone playing alone (everyone else away) still needs a road of their own.
  return reached.length > 1 && reached.containsAll(active);
}

/// Building bonuses shared along [uid]'s roads: whether anyone joined to them
/// has a Farm or a Well. They never stack.
({bool farm, bool well}) sharedBonuses(String uid, Iterable<Road> roads, Map<String, FamilyLand> lands) {
  var farm = false, well = false;
  for (final road in roads) {
    if (!road.has(uid)) continue;
    final land = lands[road.partnerOf(uid)];
    if (land == null) continue;
    farm = farm || land.farm;
    well = well || land.well;
  }
  return (farm: farm, well: well);
}
