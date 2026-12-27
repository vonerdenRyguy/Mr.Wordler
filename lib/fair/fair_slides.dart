part of 'fair_controller.dart';

// Helter Skelter (spec-28): where the slide lives (with Mr. W, on this phone,
// or with your family online), whose turn it is, and how a step is saved.

/// The seat Mr. W steps from.
const String kMrWSeat = 'mrw';

/// Who a slide is shared with. Alone, you and Mr. W take turns.
enum SkelterMode { mrW, phone, online }

/// The words of each length (3 and 4): everyday words, every real word, and
/// the words a slide may start and end on.
class SkelterData {
  SkelterData({required this.graphs, required this.ends});
  final Map<int, SkelterGraph> graphs;
  final Map<int, List<String>> ends;
  SkelterGraph graph(int letters) => graphs[letters]!;
}

/// Loaded once. Tests override it with a small graph.
final skelterDataProvider = FutureProvider<SkelterData>((ref) async {
  final words = await loadWordList();
  final json = jsonDecode(await rootBundle.loadString('assets/words/skelter_words.json')) as Map<String, dynamic>;
  final graphs = <int, SkelterGraph>{};
  final ends = <int, List<String>>{};
  for (final n in [3, 4]) {
    final e = json['$n'] as Map<String, dynamic>;
    graphs[n] = SkelterGraph(
      letters: n,
      everyday: (e['everyday'] as List).cast<String>(),
      all: words.where((w) => w.length == n),
    );
    ends[n] = (e['ends'] as List).cast<String>();
  }
  return SkelterData(graphs: graphs, ends: ends);
});

/// The slide in play as you see it.
class SkelterTable {
  const SkelterTable({
    required this.mode,
    required this.slide,
    required this.me,
    this.names = const {},
    this.recent = const [],
  });
  final SkelterMode mode;
  final Slide? slide;

  /// Your seat on the slide (a player id; a uid online).
  final String me;
  final Map<String, String> names;

  /// "TOP-BOTTOM" pairs used lately (so a new slide differs).
  final List<String> recent;

  bool get withMrW => mode == SkelterMode.mrW;
  String nameOf(String who) => names[who] ?? 'Someone';
}

/// The one slide shared by the players of this phone, saved once for the
/// phone (`fairPhoneSlide`), with the last 100 pairs used.
class PhoneSlide {
  const PhoneSlide({this.slide, this.recent = const []});
  final Slide? slide;
  final List<String> recent;

  Map<String, dynamic> toJson() => {if (slide != null) 'slide': slide!.toJson(), 'recent': recent};

  static PhoneSlide fromJson(Object? j) {
    if (j is! Map) return const PhoneSlide();
    return PhoneSlide(
      slide: j['slide'] is Map ? _readSlide(j['slide']) : null,
      recent: [for (final r in (j['recent'] as List? ?? const [])) r as String],
    );
  }
}

class FairPhoneSlideController extends SavedController<PhoneSlide> {
  FairPhoneSlideController() : super(const PhoneSlide(), saveKey: prefsKey);

  static const prefsKey = 'fairPhoneSlide';

  @override
  PhoneSlide fromSaved(Object? json) => PhoneSlide.fromJson(json);

  @override
  Object toSaved(PhoneSlide state) => state.toJson();

  /// Keeps the slide after a step.
  Future<void> step(Slide next) async {
    await ready;
    await change(PhoneSlide(slide: next, recent: state.recent));
  }

  /// Starts [fresh]. An open slide is kept unless this is "Next slide" after
  /// a finished one (several players on a phone may all press Next).
  Future<void> startNext(Slide fresh) async {
    await ready;
    final open = state.slide;
    if (open != null && !open.done) return;
    await change(PhoneSlide(slide: fresh, recent: rememberPair(state.recent, pairKey(fresh))));
  }
}

final fairPhoneSlideProvider =
    StateNotifierProvider<FairPhoneSlideController, PhoneSlide>((ref) => FairPhoneSlideController());

/// Whether you are in an online family of two or more (they share a slide on
/// the server). A family of one plays with Mr. W.
bool _onlineFamily(FamilyOnlineState online) =>
    online.stage == OnlineStage.member && online.family != null && online.family!.members.length >= 2;

/// Whether the players of one phone share a slide (2+ players, no online family).
bool _phoneFamily(PlayersState players, FamilyOnlineState online) =>
    players.isFamily && !(online.stage == OnlineStage.member && online.family != null);

/// The colour of everyone you may play with: their own.
final pinColorsProvider = Provider<Map<String, Color>>((ref) => {
      for (final p in ref.watch(playersProvider).players) p.id: p.color,
      for (final m in ref.watch(familyOnlineProvider).family?.members ?? const <OnlineMember>[])
        m.uid: Player(id: m.uid, name: m.name, colorIndex: m.colorIndex).color,
    });

final skelterTableProvider = Provider<SkelterTable>((ref) {
  final fair = ref.watch(fairProvider);
  final players = ref.watch(playersProvider);
  final online = ref.watch(familyOnlineProvider);
  if (_onlineFamily(online)) {
    final slides = online.slides;
    return SkelterTable(
      mode: SkelterMode.online,
      slide: slides.isEmpty ? null : slides.last,
      me: online.account?.uid ?? '',
      names: {for (final m in online.family!.members) m.uid: m.name},
      recent: [for (final s in slides) pairKey(s)],
    );
  }
  if (_phoneFamily(players, online)) {
    final phone = ref.watch(fairPhoneSlideProvider);
    return SkelterTable(
      mode: SkelterMode.phone,
      slide: phone.slide,
      me: players.currentId,
      names: {for (final p in players.players) p.id: p.name},
      recent: phone.recent,
    );
  }
  return SkelterTable(
    mode: SkelterMode.mrW,
    slide: fair.mrWSlide,
    me: players.currentId,
    names: {players.currentId: players.current.name, kMrWSeat: 'Mr. W'},
    recent: fair.mrWSlidePairs,
  );
});

/// Saves a step, or starts the next slide, in whichever place the slide lives.
abstract class SkelterActions {
  /// A new slide's id (online they count up: `s1`, `s2`...).
  String newId();

  /// Saves [next] (the slide with your new step). False: somebody else
  /// stepped first, so nothing changed.
  Future<bool> step(Slide next);
  Future<void> startNext(Slide fresh);
}

String _localSlideId() => 'k${DateTime.now().millisecondsSinceEpoch}';

class _MrWSkelterActions implements SkelterActions {
  _MrWSkelterActions(this._fair);
  final FairController _fair;

  @override
  String newId() => _localSlideId();

  @override
  Future<bool> step(Slide next) async {
    await _fair.saveMrWSlide(next);
    return true;
  }

  @override
  Future<void> startNext(Slide fresh) => _fair.startMrWSlide(fresh, force: true);
}

class _PhoneSkelterActions implements SkelterActions {
  _PhoneSkelterActions(this._phone);
  final FairPhoneSlideController _phone;

  @override
  String newId() => _localSlideId();

  @override
  Future<bool> step(Slide next) async {
    await _phone.step(next);
    return true;
  }

  @override
  Future<void> startNext(Slide fresh) => _phone.startNext(fresh);
}

class _OnlineSkelterActions implements SkelterActions {
  _OnlineSkelterActions(this._ref);
  final Ref _ref;

  @override
  String newId() {
    final there = [
      for (final s in _ref.read(familyOnlineProvider).slides)
        int.tryParse(s.id.startsWith('s') ? s.id.substring(1) : s.id) ?? 0,
    ];
    return 's${nextGameNumber(there, DateTime.now())}';
  }

  @override
  Future<bool> step(Slide next) =>
      _ref.read(familyOnlineProvider.notifier).addSlideStep(next.id, next.steps.last, next.steps.length - 1);

  @override
  Future<void> startNext(Slide fresh) => _ref.read(familyOnlineProvider.notifier).startSlide(fresh);
}

final skelterActionsProvider = Provider<SkelterActions>((ref) {
  final table = ref.watch(skelterTableProvider);
  if (table.mode == SkelterMode.online) return _OnlineSkelterActions(ref);
  if (table.mode == SkelterMode.phone) return _PhoneSkelterActions(ref.read(fairPhoneSlideProvider.notifier));
  return _MrWSkelterActions(ref.read(fairProvider.notifier));
});

/// Helter Skelter waiting: a slide to start, your turn on an open one, or a
/// finished one you haven't looked at.
final slideWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final table = ref.watch(skelterTableProvider);
  final fair = ref.watch(fairProvider);
  final s = table.slide;
  // (Nobody waits on a slide that hasn't been started.)
  if (s == null) return 0;
  if (s.done) return fair.slidesSeen.contains(s.id) ? 0 : 1;
  return s.canStep(table.me, DateTime.now()) ? 1 : 0;
});

/// Whether you can play the slide now: a new one, or your turn on this one.
final slideReadyProvider = Provider<bool>((ref) {
  ref.watch(todayKeyProvider);
  final table = ref.watch(skelterTableProvider);
  final s = table.slide;
  return s == null || s.done || s.canStep(table.me, DateTime.now());
});
