import '../daily/daily_seed.dart';
import '../village/block_homes.dart';
import 'village_book.dart';

// Villager families (Ryan, 2026-12-27). Two good friends move in together, and
// later their laughter calls a little one home out of the Hush, who takes an
// empty house for a playhouse. A child asks for nothing: no wishes, no jobs.

/// Most children two villagers can have.
const kMaxKids = 2;

/// Days between a family's first child and the next.
const kDaysBetweenKids = 2;

/// Hearts both need before they move in together.
const kPairHearts = 1;

/// The id of the [n]th child of [a] and [b]. The parents are in the id, so
/// anyone who sees it (a family member's phone too) knows whose child it is and
/// who they take after.
String kidId(int n, String a, String b) => 'k$n-$a-$b';

final _kid = RegExp(r'^k\d+-([^-]+)-([^-]+)$');

/// The parents of child [id]; null for a grown-up.
(String, String)? parentsOf(String id) {
  final m = _kid.firstMatch(id);
  return m == null ? null : (m[1]!, m[2]!);
}

bool isKid(String id) => id.startsWith('k') && _kid.hasMatch(id);

/// Whether [a] and [b] are parent and child, either way round.
bool isParentAndKid(String a, String b) {
  bool of(String p, String k) => switch (parentsOf(k)) { (final x, final y) => x == p || y == p, null => false };
  return of(a, b) || of(b, a);
}

extension VillagerFamilies on VillagerBook {
  List<Villager> get grownUps => [for (final v in villagers) if (!isKid(v.id)) v];
  List<Villager> get kids => [for (final v in villagers) if (isKid(v.id)) v];

  List<Villager> kidsOf(String id) => [
        for (final v in villagers)
          if (parentsOf(v.id) case (final a, final b) when a == id || b == id) v,
      ];

  /// Who lives with whom.
  Map<String, String> get partners => {
        for (final v in villagers)
          if (v.partner case final p? when isMet(p)) v.id: p,
      };

  /// The two best friends who still live apart, if both like it here.
  (Villager, Villager)? get nextCouple {
    final alone = [for (final v in grownUps) if (v.partner == null && v.hearts >= kPairHearts) v];
    if (alone.length < 2) return null;
    final order = {for (final (i, v) in alone.indexed) v.id: i};
    alone.sort((a, b) => a.hearts != b.hearts ? b.hearts - a.hearts : order[a.id]! - order[b.id]!);
    return (alone[0], alone[1]);
  }

  /// The couple whose next child can come now, and the child's id. The family
  /// with the fewest goes first.
  (Villager, Villager, String)? nextKid(DateTime now) {
    (Villager, Villager, String)? best;
    var least = kMaxKids;
    final latest = dailyDateKey(addCalendarDays(now, -kDaysBetweenKids));
    for (final a in grownUps) {
      final b = a.partner == null ? null : byId(a.partner!);
      if (b == null || a.id.compareTo(b.id) > 0) continue;
      final kids = kidsOf(a.id);
      if (kids.length >= least || kids.any((k) => (k.since ?? '').compareTo(latest) > 0)) continue;
      least = kids.length;
      best = (a, b, kidId(kids.length, a.id, b.id));
    }
    return best;
  }

  /// [a] and [b] live together from [now] on.
  VillagerBook pair(String a, String b, DateTime now) => VillagerBook([
        for (final v in villagers)
          if (v.id == a || v.id == b) v.copyWith(partner: v.id == a ? b : a, since: dailyDateKey(now)) else v,
      ]);

  /// Their child [id] comes home, called [name].
  VillagerBook addKid(String id, String name, DateTime now) {
    final (a, _) = parentsOf(id)!;
    return moveIn(Villager(id: id, name: name, cell: byId(a)!.cell, since: dailyDateKey(now)));
  }

  /// Everyone's home (see [whoLivesWhere]).
  Map<String, BlockHome> homesIn(List<BlockHome> homes) =>
      whoLivesWhere(homes, [for (final v in villagers) (id: v.id, cell: v.cell)], partners: partners);

  /// "Lives with Moss · parent of Dot", or for a child "Child of Pip and Moss".
  String? familyLine(String id) {
    String? name(String? id) => id == null ? null : byId(id)?.name;
    if (parentsOf(id) case (final a, final b)) {
      return 'Child of ${[name(a), name(b)].whereType<String>().join(' and ')}';
    }
    final partner = name(byId(id)?.partner);
    if (partner == null) return null;
    final kids = [for (final k in kidsOf(id)) k.name];
    return ['Lives with $partner', if (kids.isNotEmpty) 'parent of ${kids.join(' and ')}'].join(' · ');
  }
}
