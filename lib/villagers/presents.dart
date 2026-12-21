import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../players/players.dart';

// Thank-you presents (2026-12-21, boards VL1-VL5). A villager you help
// leaves a present by the building a little later. Tap it and it pops open:
// a letter for your bag, coins, some XP, or a keepsake that stays by the
// building for good. More kinds are added by adding to [PresentKind] and
// [Keepsake]; old saves skip kinds they don't know.

/// How long after helping the present turns up.
const kPresentDelay = Duration(minutes: int.fromEnvironment('PRESENT_DELAY_MINUTES', defaultValue: 20));

/// At most this many keepsakes stand by one building.
const kKeepsakesPerBuilding = 2;

enum PresentKind { letter, coins, xp, keepsake }

/// Things that stay in the village. [file] is under `assets/presents/`.
enum Keepsake {
  pot('Flower pot', 'pot.png'),
  lantern('Lantern', 'lantern.png'),
  bench('Bench', 'bench.png');

  const Keepsake(this.label, this.file);
  final String label;
  final String file;
  String get asset => 'assets/presents/$file';
}

const kPresentAsset = 'assets/presents/present.png';

class Present {
  const Present({
    required this.id,
    required this.from,
    required this.word,
    required this.readyAt,
    required this.kind,
    this.letter,
    this.amount = 0,
    this.keepsake,
  });

  final int id;

  /// The villager who left it.
  final String from;

  /// The building it waits by.
  final String word;
  final DateTime readyAt;
  final PresentKind kind;
  final String? letter;

  /// Coins or XP.
  final int amount;
  final Keepsake? keepsake;

  bool readyBy(DateTime now) => !now.isBefore(readyAt);

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from,
        'word': word,
        'readyAt': readyAt.millisecondsSinceEpoch,
        'kind': kind.name,
        if (letter != null) 'letter': letter,
        if (amount != 0) 'amount': amount,
        if (keepsake != null) 'keepsake': keepsake!.name,
      };

  /// Null for a kind this version doesn't know.
  static Present? fromJson(Map<String, dynamic> j) {
    final kind = PresentKind.values.where((k) => k.name == j['kind']).firstOrNull;
    if (kind == null) return null;
    final keep = Keepsake.values.where((k) => k.name == j['keepsake']).firstOrNull;
    if (kind == PresentKind.keepsake && keep == null) return null;
    return Present(
      id: j['id'] as int,
      from: j['from'] as String,
      word: j['word'] as String,
      readyAt: DateTime.fromMillisecondsSinceEpoch(j['readyAt'] as int),
      kind: kind,
      letter: j['letter'] as String?,
      amount: j['amount'] as int? ?? 0,
      keepsake: keep,
    );
  }
}

/// A keepsake standing by a building for good.
typedef Kept = ({Keepsake what, String from, String word});

class PresentsData {
  const PresentsData({this.waiting = const [], this.kept = const [], this.nextId = 1, this.opened = 0});

  final List<Present> waiting;
  final List<Kept> kept;
  final int nextId;

  /// Presents opened so far (the first one explains itself).
  final int opened;

  List<Present> readyBy(DateTime now) => [for (final p in waiting) if (p.readyBy(now)) p];

  bool waitingFrom(String villager) => waiting.any((p) => p.from == villager);

  /// When the next present still on its way turns up.
  DateTime? nextReadyAfter(DateTime now) {
    DateTime? best;
    for (final p in waiting) {
      if (p.readyBy(now)) continue;
      if (best == null || p.readyAt.isBefore(best)) best = p.readyAt;
    }
    return best;
  }

  /// [from] promises a present by [word], unless one of theirs still waits.
  PresentsData promise(String from, String word, DateTime now, {bool bestFriend = false}) {
    if (waitingFrom(from)) return this;
    final room = kKeepsakesPerBuilding - kept.where((k) => k.word == word).length;
    final p = pickPresent(nextId, from, word, now.add(kPresentDelay), keepsakeRoom: room > 0, bestFriend: bestFriend);
    return PresentsData(waiting: [...waiting, p], kept: kept, nextId: nextId + 1, opened: opened);
  }

  /// Takes present [id] out; a keepsake goes to [kept].
  ({PresentsData data, Present? present}) open(int id) {
    final p = waiting.where((p) => p.id == id).firstOrNull;
    if (p == null) return (data: this, present: null);
    return (
      data: PresentsData(
        waiting: [for (final w in waiting) if (w.id != id) w],
        kept: [...kept, if (p.keepsake case final k?) (what: k, from: p.from, word: p.word)],
        nextId: nextId,
        opened: opened + 1,
      ),
      present: p,
    );
  }

  /// Keepsakes by buildings that no longer stand are put away; a present
  /// waiting by one moves to a building that still stands.
  PresentsData standingOnly(Set<String> words) {
    if (words.isEmpty) return this;
    if (kept.every((k) => words.contains(k.word)) && waiting.every((p) => words.contains(p.word))) return this;
    final to = words.first;
    return PresentsData(
      waiting: [
        for (final p in waiting)
          words.contains(p.word)
              ? p
              : Present(
                  id: p.id,
                  from: p.from,
                  word: to,
                  readyAt: p.readyAt,
                  kind: p.kind,
                  letter: p.letter,
                  amount: p.amount,
                  keepsake: p.keepsake)
      ],
      kept: [for (final k in kept) if (words.contains(k.word)) k],
      nextId: nextId,
      opened: opened,
    );
  }

  Map<String, dynamic> toJson() => {
        'waiting': [for (final p in waiting) p.toJson()],
        'kept': [
          for (final k in kept) {'what': k.what.name, 'from': k.from, 'word': k.word}
        ],
        'nextId': nextId,
        'opened': opened,
      };

  factory PresentsData.fromJson(Map<String, dynamic> j) => PresentsData(
        waiting: [
          for (final raw in (j['waiting'] as List? ?? const []))
            if (Present.fromJson(raw as Map<String, dynamic>) case final p?) p
        ],
        kept: [
          for (final raw in (j['kept'] as List? ?? const []))
            if (Keepsake.values.where((k) => k.name == (raw as Map)['what']).firstOrNull case final what?)
              (what: what, from: raw['from'] as String, word: raw['word'] as String)
        ],
        nextId: j['nextId'] as int? ?? 1,
        opened: j['opened'] as int? ?? 0,
      );
}

// Common letters most of the time, now and then a rare one (worth more XP).
const _kEasyLetters = 'AAEEEIIOOURRSSTTNNLLDHMC';
const _kRareLetters = 'KJXQZVWY';

/// What present number [id] from [from] is. The same every time for the same
/// [id] and [from], so a present never changes while it waits.
Present pickPresent(int id, String from, String word, DateTime readyAt,
    {required bool keepsakeRoom, bool bestFriend = false}) {
  final rnd = math.Random(id * 7919 + from.codeUnits.fold<int>(0, (a, c) => a * 31 + c) % 100003);
  // Weights: letter, coins, xp, keepsake. Best friends give keepsakes more.
  final weights = [35, 30, 15, keepsakeRoom ? (bestFriend ? 40 : 20) : 0];
  var roll = rnd.nextInt(weights.reduce((a, b) => a + b));
  var kind = PresentKind.letter;
  for (final (i, w) in weights.indexed) {
    if (roll < w) {
      kind = PresentKind.values[i];
      break;
    }
    roll -= w;
  }
  return switch (kind) {
    PresentKind.letter => Present(
        id: id,
        from: from,
        word: word,
        readyAt: readyAt,
        kind: kind,
        letter: rnd.nextInt(5) == 0
            ? _kRareLetters[rnd.nextInt(_kRareLetters.length)]
            : _kEasyLetters[rnd.nextInt(_kEasyLetters.length)],
      ),
    PresentKind.coins => Present(id: id, from: from, word: word, readyAt: readyAt, kind: kind, amount: 5 + 5 * rnd.nextInt(3)),
    PresentKind.xp => Present(id: id, from: from, word: word, readyAt: readyAt, kind: kind, amount: 15 + 5 * rnd.nextInt(4)),
    PresentKind.keepsake => Present(
        id: id,
        from: from,
        word: word,
        readyAt: readyAt,
        kind: kind,
        keepsake: Keepsake.values[rnd.nextInt(Keepsake.values.length)],
      ),
  };
}

class PresentsController extends StateNotifier<PresentsData?> {
  PresentsController() : super(null) {
    ready = _load();
  }

  final String _key = PlayerKeys.of('presentsData');
  late final Future<void> ready;
  Timer? _wake;

  @override
  void dispose() {
    _wake?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (!mounted) return;
    try {
      state = raw == null ? const PresentsData() : PresentsData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      state = const PresentsData();
    }
    _plan(DateTime.now());
  }

  // Rebuild everyone watching when the next present turns up.
  void _plan(DateTime now) {
    _wake?.cancel();
    final at = state?.nextReadyAfter(now);
    if (at == null) return;
    _wake = Timer(at.difference(now) + const Duration(seconds: 1), () {
      if (!mounted || state == null) return;
      final s = state!;
      state = PresentsData(waiting: s.waiting, kept: s.kept, nextId: s.nextId, opened: s.opened);
      _plan(DateTime.now());
    });
  }

  Future<void> _set(PresentsData next) async {
    state = next;
    _plan(DateTime.now());
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(next.toJson()));
  }

  /// [from] leaves a present by [word]. True when one was promised.
  Future<bool> promise(String from, String word, DateTime now, {bool bestFriend = false}) async {
    await ready;
    final s = state;
    if (s == null || !mounted) return false;
    final next = s.promise(from, word, now, bestFriend: bestFriend);
    if (identical(next, s)) return false;
    await _set(next);
    return true;
  }

  /// Opens present [id]: null if it is gone (opened on another screen).
  Future<Present?> open(int id) async {
    final s = state;
    if (s == null) return null;
    final r = s.open(id);
    if (r.present == null) return null;
    await _set(r.data);
    return r.present;
  }

  Future<void> tidy(Set<String> standing) async {
    final s = state;
    if (s == null) return;
    final next = s.standingOnly(standing);
    if (!identical(next, s)) await _set(next);
  }
}

final presentsProvider = StateNotifierProvider<PresentsController, PresentsData?>((ref) {
  ref.watch(currentPlayerIdProvider);
  return PresentsController();
});
