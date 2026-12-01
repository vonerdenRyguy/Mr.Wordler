// spec-24: what the plain Family page says. Everything here is worked out from
// data alone (no widgets), so tests can check the words.

import '../explore/fog.dart';
import '../letterra/planet.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import 'family_online_models.dart';
import 'helping.dart';

// ---- How far someone has climbed -------------------------------------------

/// The furthest region (the one nearest the Great Lantern) with fog this person
/// cleared themselves or one of their letters. Null when they have neither.
Band? regionOf({FogMap? fog, Iterable<int> letters = const []}) {
  int? nearest;
  var best = 1 << 30;
  void look(int cell) {
    final dr = cell ~/ kPlanetBoard - kLanternRow, dc = cell % kPlanetBoard - kLanternCol;
    final d = dr * dr + dc * dc;
    if (d < best) {
      best = d;
      nearest = cell;
    }
  }

  letters.forEach(look);
  fog?.clearedCells.forEach(look);
  final cell = nearest;
  if (cell == null) return null;
  final band = bandAt(cell ~/ kPlanetBoard, cell % kPlanetBoard);
  return band == Band.deep ? null : band;
}

final _landRegions = Expando<({Band? band})>();

/// [regionOf] a family member's shared land. Worked out once for each land as
/// it arrives: walking the board on every rebuild would be too slow.
Band? landRegion(FamilyLand land) =>
    (_landRegions[land] ??= (band: regionOf(fog: land.fogMap, letters: land.letters.keys))).band;

/// [regionOf] a village as saved on this phone, read as it will be once it
/// opens (an older save is brought up to date first).
Band? savedRegion(VillageSaveData saved, {required int rackSize}) {
  final village = migrateVillageSave(saved, rackSize: rackSize, planetSlot: saved.planetSlot ?? 0);
  final cleared = village.cleared;
  return regionOf(
    fog: cleared == null ? null : FogMap.fromBase64(cleared),
    letters: [
      for (var i = 0; i < village.boardCells.length; i++)
        if (village.boardCells[i] != null) i,
    ],
  );
}

/// A region's name where two people share a line.
String shortRegionName(Band band) => switch (band) {
      Band.sunnyShore => 'Shore',
      Band.meadow => 'Meadow',
      Band.whisperWoods => 'Woods',
      Band.ribbonRiver => 'River',
      Band.ruinHills => 'Hills',
      Band.echoMountains => 'Mountains',
      Band.cloudCap => 'Cloud Cap',
      Band.northPeak => 'Peak',
      Band.deep => 'Shore',
    };

/// Whether [band] is as far up as [target], or further.
bool hasReached(Band? band, Band target) => band != null && band.index <= target.index;

// ---- One person's line ------------------------------------------------------

/// The button at the right end of a person's line; with none it is an arrow.
enum PersonButton { none, open, send }

class PersonLine {
  const PersonLine({
    required this.uid,
    required this.name,
    required this.text,
    this.region,
    this.button = PersonButton.none,
    this.letter,
    this.waiting = false,
  });

  final String uid;

  /// "Me" on your own line.
  final String name;

  /// The small line under the name.
  final String text;

  /// How far they have climbed; null when nothing says yet.
  final Band? region;

  final PersonButton button;

  /// The letter [PersonButton.send] sends.
  final String? letter;

  /// A gift, a cheer or a request is waiting (the red dot where two people
  /// share a line).
  final bool waiting;
}

/// [news] are the gifts and cheers from them that you haven't looked at yet,
/// and [wants] the letter they (or you) asked for that nobody has sent.
PersonLine personLine({
  required String uid,
  required bool isMe,
  required String name,
  required Band? region,
  required bool played,
  List<FamilyNote> news = const [],
  String? wants,
  bool canSend = true,
}) {
  var status = played ? 'played today' : 'not played yet';
  var button = PersonButton.none;
  var waiting = false;
  if (isMe) {
    if (wants != null) status = 'you asked for ${withArticle(wants)}';
  } else if (news.isNotEmpty) {
    status = news.length > 1
        ? 'sent you ${news.length} things'
        : news.single.kind == NoteKind.gift
            ? 'sent you ${withArticle(news.single.letter ?? '')}'
            : 'cheered you';
    button = PersonButton.open;
    waiting = true;
  } else if (wants != null) {
    status = 'needs ${withArticle(wants)}';
    if (canSend) button = PersonButton.send;
    waiting = true;
  }
  return PersonLine(
    uid: uid,
    name: isMe ? 'Me' : name,
    text: region == null ? '${status[0].toUpperCase()}${status.substring(1)}' : '${region.displayName} · $status',
    region: region,
    button: button,
    letter: button == PersonButton.send ? wants : null,
    waiting: waiting,
  );
}

/// An online family's lines: you first, then the others in the order they
/// joined. [playedHere] is whether you finished today's Daily on this phone.
List<PersonLine> familyLines({
  required String me,
  required List<OnlineMember> members,
  required Map<String, Band?> regions,
  required List<FamilyNote> notes,
  required Set<String> seen,
  required FamilyDay day,
  required String dayKey,
  required bool playedHere,
}) {
  final canSend = giftsLeft(notes, me, dayKey) > 0;
  return [
    for (final m in [...members.where((m) => m.uid == me), ...members.where((m) => m.uid != me)])
      personLine(
        uid: m.uid,
        isMe: m.uid == me,
        name: m.name,
        region: regions[m.uid],
        played: m.playedOn(dayKey) || day.found.containsKey(m.uid) || (m.uid == me && playedHere),
        news: [
          for (final n in notes)
            if (n.to == me && n.from == m.uid && !seen.contains(n.id)) n,
        ],
        wants: openRequest(m, notes, dayKey),
        canSend: canSend,
      ),
  ];
}

// ---- Today's family word -----------------------------------------------------

enum WordButton { none, play, guess, pass }

/// The one line under the family word, and its button. [found] is who has
/// uncovered which letters today; [played] is whether the person holding the
/// phone has played.
({String line, WordButton button}) familyWordCard({
  required bool solved,
  required bool played,
  required Map<String, List<int>> found,
  required String me,
  required String? Function(String id) nameOf,
  bool onePhone = false,
}) {
  if (solved) return (line: 'Found together!', button: WordButton.none);
  if (played) {
    return onePhone
        ? (line: 'Pass the phone on to find more letters.', button: WordButton.pass)
        : (line: 'Waiting for the family to play.', button: WordButton.guess);
  }
  final others = {
    for (final e in found.entries)
      if (e.key != me && e.value.isNotEmpty) e.key: e.value,
  };
  if (others.isEmpty) return (line: 'Play your puzzle to find your letters.', button: WordButton.play);
  final count = {for (final letters in others.values) ...letters}.length;
  final who = (others.length == 1 ? nameOf(others.keys.single) : null) ?? 'Your family';
  return (line: '$who found $count letter${count == 1 ? '' : 's'}. Your turn!', button: WordButton.play);
}

// ---- Someone asking to join --------------------------------------------------

/// The blue card's line; null when nobody is asking. [names] is empty for
/// anyone who isn't a grown-up (only they get requests).
String? joinLine(List<String> names) => switch (names.length) {
      0 => null,
      1 => '${names.single} wants to join',
      final n => '$n people want to join',
    };
