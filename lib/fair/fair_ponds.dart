part of 'fair_controller.dart';

// Duck Pond (spec-27): who picked what today.

/// Who else picked in today's Duck Pond, by id and name, and how many people
/// are expected to (everyone in the family; 0 when playing alone).
class PondCrowd {
  const PondCrowd({this.others = const [], this.names = const {}, this.expected = 0});
  final List<PondPick> others;
  final Map<String, String> names;
  final int expected;
}

/// Today's kept words of the players of this phone, saved once for the phone
/// under its own key (`fairPhonePonds`): `{day, picks: {playerId: {words,
/// level}}}`. Only today's are kept.
class PhonePonds {
  const PhonePonds({this.day = -1, this.picks = const {}});
  final int day;
  final Map<String, ({List<String> words, WordLevel level})> picks;

  Map<String, Object> toJson() => {
        'day': day,
        'picks': {
          for (final e in picks.entries) e.key: {'words': e.value.words, 'level': e.value.level.index},
        },
      };

  static PhonePonds fromJson(Object? j) {
    if (j is! Map || j['day'] is! int) return const PhonePonds();
    final raw = j['picks'];
    return PhonePonds(day: j['day'] as int, picks: {
      if (raw is Map)
        for (final e in raw.entries)
          if (e.value is Map && (e.value as Map)['words'] is List && (e.value as Map)['level'] is int)
            e.key as String: (
              words: [for (final w in (e.value as Map)['words'] as List) w as String],
              level: WordLevel.values[((e.value as Map)['level'] as int).clamp(0, WordLevel.values.length - 1)],
            ),
    });
  }
}

class FairPhonePondController extends SavedController<PhonePonds> {
  FairPhonePondController() : super(const PhonePonds(), saveKey: prefsKey);

  static const prefsKey = 'fairPhonePonds';

  @override
  PhonePonds fromSaved(Object? json) => PhonePonds.fromJson(json);

  @override
  Object toSaved(PhonePonds state) => state.toJson();

  /// [playerId] is done with [words]; a new day starts the list afresh.
  Future<void> record(int day, String playerId, List<String> words, WordLevel level) async {
    await ready;
    final base = state.day == day ? state.picks : const <String, ({List<String> words, WordLevel level})>{};
    await change(PhonePonds(day: day, picks: {...base, playerId: (words: words, level: level)}));
  }
}

final fairPhonePondProvider =
    StateNotifierProvider<FairPhonePondController, PhonePonds>((ref) => FairPhonePondController());

/// The family's picks for today's pond. Alone it is empty; the one-phone
/// family reads the phone's list, an online family the server's.
final pondCrowdProvider = Provider<PondCrowd>((ref) {
  ref.watch(todayKeyProvider);
  final players = ref.watch(playersProvider);
  final me = ref.watch(currentPlayerIdProvider);
  final online = ref.watch(familyOnlineProvider);
  final family = online.family;
  final uid = online.account?.uid;
  if (online.stage == OnlineStage.member && family != null && uid != null) {
    // A family of one is alone: Mr. W picks with them.
    if (family.members.length < 2) return const PondCrowd();
    return PondCrowd(
      others: [
        for (final e in online.pond.entries)
          if (e.key != uid) PondPick(player: e.key, level: e.value.level, words: e.value.words, doneAt: e.value.at),
      ]..sort((a, b) => a.doneAt.compareTo(b.doneAt)),
      names: {for (final m in family.members) m.uid: m.name},
      expected: family.members.length,
    );
  }
  if (players.isFamily) {
    final phone = ref.watch(fairPhonePondProvider);
    final today = pondDayNumber(DateTime.now());
    return PondCrowd(
      others: [
        if (phone.day == today)
          for (final p in players.players)
            if (p.id != me && phone.picks[p.id] != null)
              PondPick(player: p.id, level: phone.picks[p.id]!.level, words: phone.picks[p.id]!.words),
      ],
      names: {for (final p in players.players) p.id: p.name},
      expected: players.players.length,
    );
  }
  return const PondCrowd();
});

/// Duck Pond waiting: today's pond until you are done, then 1 again when
/// someone new has picked since you last looked.
final pondWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final fair = ref.watch(fairProvider);
  final crowd = ref.watch(pondCrowdProvider);
  final today = fair.pond?.day == pondDayNumber(DateTime.now()) ? fair.pond : null;
  if (today == null || !today.done) return 1;
  return crowd.others.length > fair.pondSeen ? 1 : 0;
});

/// Every word a pond may be spelled with. Tests override it.
final pondWordsProvider = FutureProvider<Set<String>>((ref) => loadWordList());

/// The 400 ponds, loaded once. Tests override it.
final pondsProvider = FutureProvider<List<Pond>>((ref) async {
  final json = jsonDecode(await rootBundle.loadString('assets/words/duck_ponds.json')) as List;
  return [for (final p in json) Pond.fromJson(p as Map<String, dynamic>)];
});
