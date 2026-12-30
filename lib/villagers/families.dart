import '../daily/daily_seed.dart';
import '../village/block_homes.dart';
import 'town_story.dart';
import 'village_book.dart';
import 'villager_look.dart';
import 'villager_names.dart';

// Villager families (Ryan, 2026-12-27). Two good friends move in together, and
// later their laughter calls a little one home out of the Hush, who takes an
// empty house for a playhouse. Both take many days (town_story.dart). A child
// asks for nothing: no wishes, no jobs.

/// Most children two villagers can have.
const kMaxKids = 2;

/// Hearts both need before they start going on dates, and before a couple
/// thinks of a little one.
const kPairHearts = 3;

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

/// [book], everyone in it a boy or a girl (Ryan, 2026-12-29; villages from
/// before then have neither). They keep their look: their name says what they
/// are, else their hair. Two who live together or go on dates are one of each.
VillagerBook withBoysAndGirls(VillagerBook book, int harbor) {
  if (book.villagers.every((v) => v.known)) return book;
  final girl = <String, bool>{};
  final looks = {for (final v in book.villagers) v.id: v.look ?? VillagerLook.before(v.id, harbor: harbor).key};
  bool guess(Villager v) =>
      girlByName(v.name) ??
      switch (VillagerLook.parse(looks[v.id])?.hair) {
        VillagerHair.long || VillagerHair.bun || VillagerHair.pigtails || VillagerHair.bow => true,
        VillagerHair.strawHat || VillagerHair.beanie || null => bornGirl(v.id, harbor: harbor),
        _ => false,
      };
  for (final v in book.villagers) {
    if (girl.containsKey(v.id)) continue;
    final story = book.story;
    final other = book.byId(v.partner ?? (story != null && !story.kid && story.about(v.id) ? (story.a == v.id ? story.b : story.a) : ''));
    if (v.known) {
      girl[v.id] = v.girl;
    } else if (other == null) {
      girl[v.id] = guess(v);
    } else {
      // Whoever has a telling name decides for both.
      girl[v.id] = other.known
          ? !other.girl
          : girlByName(v.name) ?? switch (girlByName(other.name)) { final o? => !o, null => guess(v) };
      girl[other.id] = other.known ? other.girl : !girl[v.id]!;
    }
  }
  return VillagerBook([for (final v in book.villagers) v.copyWith(girl: girl[v.id], look: looks[v.id])], book.notes);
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

  /// A boy and a girl, both good friends of yours, who still live apart: two
  /// you made friends of each other come first ([TownNotes.pals]). Another day,
  /// another two: if you said "not yet" to these, someone else may ask.
  (Villager, Villager)? nextCouple(DateTime now) {
    final alone = [for (final v in grownUps) if (v.partner == null && v.hearts >= kPairHearts) v];
    final all = [
      for (final a in alone)
        for (final b in alone)
          if (!a.girl && b.girl) (a, b),
    ];
    final close = [for (final p in all) if (notes.arePals(p.$1.id, p.$2.id)) p];
    final of = close.isEmpty ? all : close;
    if (of.isEmpty) return null;
    final day = dayNumber(now);
    final (a, b) = of[day % of.length];
    return day.isEven ? (a, b) : (b, a);
  }

  /// The couple with room for a child: the one with the fewest.
  (Villager, Villager)? get nextParents {
    (Villager, Villager)? best;
    var least = kMaxKids;
    for (final a in grownUps) {
      final b = a.partner == null ? null : byId(a.partner!);
      if (b == null || a.id.compareTo(b.id) > 0) continue;
      final kids = kidsOf(a.id).length;
      if (kids >= least || a.hearts < kPairHearts || b.hearts < kPairHearts) continue;
      least = kids;
      best = (a, b);
    }
    return best;
  }

  /// The id of [a]'s and [b]'s next child.
  String nextKidId(String a, String b) => kidId(kidsOf(a).length, a, b);

  /// [a] and [b] live together from [now] on.
  VillagerBook pair(String a, String b, DateTime now) => VillagerBook([
        for (final v in villagers)
          if (v.id == a || v.id == b) v.copyWith(partner: v.id == a ? b : a, since: dailyDateKey(now)) else v,
      ], notes);

  /// Their child [id] comes home, called [name].
  VillagerBook addKid(String id, String name, DateTime now) {
    final (a, _) = parentsOf(id)!;
    return moveIn(Villager(id: id, name: name, cell: byId(a)!.cell, since: dailyDateKey(now)));
  }

  /// Everyone's home (see [whoLivesWhere]).
  Map<String, BlockHome> homesIn(List<BlockHome> homes) =>
      whoLivesWhere(homes, [for (final v in villagers) (id: v.id, cell: v.cell)],
          partners: partners,
          chosen: {for (final v in villagers) if (v.house != null) v.id: v.house!},
          waiting: switch (notes.want) {
            final want? => (
                people: [want.a, want.b, for (final k in kidsOf(want.a)) k.id],
                kind: want.kind,
                had: want.had,
              ),
            _ => null,
          });

  /// Squares of houses that others chose, outside [family]: no spot for a new house
  /// is marked over their home.
  Set<int> chosenByOthers(Set<String> family, Map<String, BlockHome> livesIn) => {
        for (final v in villagers)
          if (v.house != null && !family.contains(v.id)) ...?livesIn[v.id]?.cells,
      };

  /// [a] and [b] choose [home] for the two of them.
  VillagerBook settleIn(String a, String b, BlockHome home) => VillagerBook(
      [for (final v in villagers) v.id == a || v.id == b ? v.copyWith(house: home.cell) : v], notes);

  /// Whether [home] is big enough for [a], [b] and their children, and with
  /// [kid] for one more, beside everyone else who lives there.
  bool fits(BlockHome home, String a, String b, Map<String, BlockHome> livesIn, {bool kid = false}) {
    final own = {a, b, for (final k in kidsOf(a)) k.id};
    final others = livesIn.entries.where((e) => e.value == home && !own.contains(e.key)).length;
    return home.kind.room - others >= own.length + (kid ? 1 : 0);
  }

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
