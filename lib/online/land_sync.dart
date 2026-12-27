import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals, setEquals;

import '../explore/fog.dart';
import '../letterra/planet.dart' show kPlanetBoard;

// spec-19: each person's piece of the family planet, saved on the server as
// families/{fid}/land/{uid}: the settled letters of their village, the fog
// they cleared, their buildings and villagers. Only its owner writes it, at
// most once a minute.

/// A building as shared: its word and the squares it stands on.
typedef LandBuilding = ({String word, List<int> cells});

/// A villager as shared: the family draws them strolling in their owner's
/// village (never anyone else's).
typedef LandVillager = ({String id, String name});

class FamilyLand {
  const FamilyLand({
    required this.uid,
    required this.slot,
    this.letters = const {},
    this.fog,
    this.buildings = const [],
    this.villagers = const [],
    this.looks = const {},
    this.farm = false,
    this.well = false,
    this.updated = 0,
    this.tile,
  });

  /// The Shop tile colour they use (an item id, e.g. `tile_sky`); null for the
  /// classic tiles. The family sees their words in it (Ryan, 2026-12-10).
  final String? tile;

  final String uid;

  /// The harbor this village stands on.
  final int slot;

  /// Board cell -> letter. Only settled words; loose letters stay private.
  final Map<int, String> letters;

  /// The fog this person cleared themselves, as [FogMap.toBase64].
  final String? fog;

  final List<LandBuilding> buildings;
  final List<LandVillager> villagers;

  /// The looks given to some of them, by id (`VillagerLook.key`).
  final Map<String, String> looks;

  /// Whether they have a Farm or a Well, shared along a road.
  final bool farm;
  final bool well;

  /// When it was sent, in milliseconds since 1970.
  final int updated;

  FogMap? get fogMap => fog == null ? null : FogMap.fromBase64(fog!);

  FamilyLand sentAt(int ms) => FamilyLand(
      uid: uid,
      slot: slot,
      letters: letters,
      fog: fog,
      buildings: buildings,
      villagers: villagers,
      looks: looks,
      farm: farm,
      well: well,
      updated: ms,
      tile: tile);

  /// Whether [other] shows the same village (when it was sent doesn't matter).
  bool sameLand(FamilyLand other) =>
      other.uid == uid &&
      other.slot == slot &&
      other.fog == fog &&
      other.farm == farm &&
      other.well == well &&
      other.tile == tile &&
      mapEquals(other.letters, letters) &&
      mapEquals(other.looks, looks) &&
      packBuildings(other.buildings) == packBuildings(buildings) &&
      setEquals(other.villagers.toSet(), villagers.toSet());

  Map<String, Object?> toData() => {
        'slot': slot,
        'letters': packLetters(letters),
        'fog': fog ?? '',
        'buildings': packBuildings(buildings),
        'villagers': [
          for (final v in villagers.take(kMaxLandVillagers)) {'id': v.id, 'name': v.name, if (looks[v.id] case final look?) 'look': look},
        ],
        'bonuses': [if (farm) 'farm', if (well) 'well'],
        'updated': updated,
        // Only when set, so a classic-tile land is written just as before.
        if (tile != null) 'tile': tile,
      };

  /// Null when [data] isn't a piece of land.
  static FamilyLand? fromData(String uid, Map<String, Object?>? data) {
    final slot = data?['slot'];
    if (data == null || slot is! num) return null;
    final fog = data['fog'];
    final bonuses = data['bonuses'] as List? ?? const [];
    return FamilyLand(
      uid: uid,
      slot: slot.toInt(),
      letters: unpackLetters(data['letters'] as String? ?? ''),
      fog: fog is String && fog.isNotEmpty && _isFog(fog) ? fog : null,
      buildings: unpackBuildings(data['buildings'] as String? ?? ''),
      villagers: [
        for (final v in (data['villagers'] as List? ?? const []))
          if (v is Map && v['id'] is String && v['name'] is String) (id: v['id'] as String, name: v['name'] as String),
      ],
      looks: {
        for (final v in (data['villagers'] as List? ?? const []))
          if (v is Map && v['id'] is String && v['look'] is String) v['id'] as String: v['look'] as String,
      },
      farm: bonuses.contains('farm'),
      well: bonuses.contains('well'),
      updated: (data['updated'] as num?)?.toInt() ?? 0,
      tile: data['tile'] is String && (data['tile'] as String).isNotEmpty ? data['tile'] as String : null,
    );
  }

  static bool _isFog(String text) {
    try {
      FogMap.fromBase64(text);
      return true;
    } on FormatException {
      return false;
    }
  }
}

/// Kid-sized limits, which the server's rules also keep.
const int kMaxLandVillagers = 40;

bool _onBoard(int cell) => cell >= 0 && cell < kPlanetBoard * kPlanetBoard;

/// "463250:W,463251:E": every square with its letter, in board order.
String packLetters(Map<int, String> letters) =>
    [for (final c in letters.keys.toList()..sort()) '$c:${letters[c]}'].join(',');

Map<int, String> unpackLetters(String text) {
  final out = <int, String>{};
  for (final part in text.split(',')) {
    final at = part.indexOf(':');
    if (at <= 0 || at != part.length - 2) continue;
    final cell = int.tryParse(part.substring(0, at));
    final letter = part.substring(at + 1);
    final code = letter.codeUnitAt(0);
    if (cell == null || !_onBoard(cell) || code < 65 || code > 90) continue;
    out[cell] = letter;
  }
  return out;
}

/// "WELL:10.11.12.13;BARN:...": each building's word and squares.
String packBuildings(List<LandBuilding> buildings) =>
    [for (final b in buildings) '${b.word}:${b.cells.join('.')}'].join(';');

List<LandBuilding> unpackBuildings(String text) {
  final out = <LandBuilding>[];
  for (final part in text.split(';')) {
    final at = part.indexOf(':');
    if (at <= 0) continue;
    final word = part.substring(0, at);
    final cells = [for (final c in part.substring(at + 1).split('.')) int.tryParse(c)];
    if (!RegExp(r'^[A-Z]{2,12}$').hasMatch(word) || cells.any((c) => c == null || !_onBoard(c))) continue;
    out.add((word: word, cells: cells.cast<int>()));
  }
  return out;
}

/// Sends one player's land, at most once every [every]: something newer that
/// arrives too soon waits and is sent when the time is up.
class LandUploader {
  LandUploader(this._send, {DateTime Function()? clock, this.every = const Duration(minutes: 1)})
      : _clock = clock ?? DateTime.now;

  final Future<void> Function(FamilyLand land) _send;
  final DateTime Function() _clock;
  final Duration every;

  FamilyLand? _sent;
  FamilyLand? _waiting;
  DateTime? _lastTry;
  Timer? _timer;
  bool _sending = false;

  /// What is waiting for its turn, if anything.
  FamilyLand? get waiting => _waiting;

  Future<void> share(FamilyLand land) async {
    final sent = _sent;
    if (sent != null && sent.sameLand(land)) {
      _waiting = null;
      return;
    }
    _waiting = land;
    await flush();
  }

  /// Sends what is waiting, if its turn has come.
  Future<void> flush() async {
    final land = _waiting;
    if (land == null || _sending) return;
    final last = _lastTry;
    final now = _clock();
    if (last != null && now.difference(last) < every) {
      _timer ??= Timer(every - now.difference(last), () {
        // The timer has waited out the rest of the minute.
        _timer = null;
        _lastTry = null;
        flush();
      });
      return;
    }
    _timer?.cancel();
    _timer = null;
    _lastTry = now;
    _sending = true;
    try {
      await _send(land.sentAt(now.millisecondsSinceEpoch));
      _sent = land;
      if (identical(_waiting, land)) _waiting = null;
    } catch (_) {
      // Offline: it stays waiting for the next try.
    } finally {
      _sending = false;
    }
    final next = _waiting;
    if (next != null && !identical(next, land)) await flush();
  }

  /// Forgets everything (a new family, or signing out).
  void reset() {
    _timer?.cancel();
    _timer = null;
    _sent = null;
    _waiting = null;
    _lastTry = null;
  }
}
