import '../online/helping.dart' show Sticker, stickerById;

// Family talk (Ryan, 2026-12-31, spec-48): the online family's own texting
// window. One small server document holds the last [kTalkKept] messages; a new
// one pushes out the oldest. Who isn't a grown-up sends ready-made words, until
// a grown-up lets them type. Only the rules are here, no Flutter.

const int kTalkKept = 10;
const int kTalkLetters = 200;

/// What anyone may say. A message keeps only the number, so new ones go at the
/// end and none is ever taken out.
const List<String> kReadyWords = [
  "Let's play!",
  'Your turn!',
  'Look at my village!',
  'That was funny!',
  'Good job!',
  'Thank you!',
  'Good night!',
  'Yes!',
  'Not now',
];

String readyText(int i) => '#$i';
String stickerText(String id) => '*$id';

final _readyMade = RegExp(r'^(#[0-9]{1,2}|\*[a-z]{1,12})$');

/// Whether [text] is ready-made (the same as the server's rule).
bool isReadyMade(String text) => _readyMade.hasMatch(text);

class TalkMessage {
  const TalkMessage({required this.n, required this.by, required this.text});

  /// Counts up in this family, for ever.
  final int n;
  final String by;

  /// Typed, or ready-made: "#2" or "*hug".
  final String text;

  Sticker? get sticker => text.startsWith('*') ? stickerById(text.substring(1)) : null;

  /// In words.
  String get words {
    if (!isReadyMade(text)) return text;
    if (sticker case final s?) return s.word;
    final i = int.tryParse(text.substring(1));
    // (From a newer version of the game.)
    return i == null || i >= kReadyWords.length ? 'Hello!' : kReadyWords[i];
  }

  Map<String, Object> toData() => {'n': n, 'by': by, 'text': text};
}

class Talk {
  const Talk({this.messages = const [], this.last = 0, this.flags = const {}});

  /// The oldest first.
  final List<TalkMessage> messages;

  /// The number of the last message ever.
  final int last;

  /// Messages somebody asked a grown-up to look at: number -> who asked.
  final Map<int, String> flags;

  Talk said(String by, String text) {
    final all = [...messages, TalkMessage(n: last + 1, by: by, text: text)];
    return Talk(messages: all.length > kTalkKept ? all.sublist(all.length - kTalkKept) : all, last: last + 1, flags: flags);
  }

  Talk without(int n) => Talk(messages: [for (final m in messages) if (m.n != n) m], last: last, flags: flags);
  Talk flagged(int n, String by) => Talk(messages: messages, last: last, flags: {...flags, n: by});
  Talk lookedAt(int n) => Talk(messages: messages, last: last, flags: {...flags}..remove(n));

  /// Flagged ones that are still there.
  List<TalkMessage> get toLookAt => [for (final m in messages) if (flags.containsKey(m.n)) m];

  /// Flags on messages that are gone.
  List<int> get staleFlags => [for (final n in flags.keys) if (!messages.any((m) => m.n == n)) n];

  /// The others' messages after [seen].
  List<TalkMessage> unread(String me, int seen) => [for (final m in messages) if (m.n > seen && m.by != me) m];

  Map<String, Object> toData() => {
        'messages': [for (final m in messages) m.toData()],
        'last': last,
        // Who asked -> the messages they asked about.
        'flags': {
          for (final who in flags.values.toSet()) who: [for (final f in flags.entries) if (f.value == who) f.key],
        },
      };

  /// (What doesn't add up is left out.)
  static Talk fromData(Map<String, Object?>? d) {
    final messages = d?['messages'], last = d?['last'], flags = d?['flags'];
    if (messages is! List || last is! int) return const Talk();
    return Talk(
      messages: [
        for (final m in messages)
          if (m case {'n': final int n, 'by': final String by, 'text': final String text})
            if (text.isNotEmpty && text.length <= kTalkLetters) TalkMessage(n: n, by: by, text: text),
      ],
      last: last,
      flags: {
        if (flags is Map)
          for (final f in flags.entries)
            if (f.value case final List all)
              for (final n in all)
                if (n is int) n: '${f.key}',
      },
    );
  }
}

/// Whether [after] is something [who] may make of [before]: the same as
/// firebase/firestore.rules, for the test server.
bool talkStepAllowed(Talk before, Talk after, String who, {required bool adult, required bool mayType}) {
  bool same(Iterable<TalkMessage> a, Iterable<TalkMessage> b) =>
      a.map((m) => '${m.n} ${m.by} ${m.text}').join('\n') == b.map((m) => '${m.n} ${m.by} ${m.text}').join('\n');
  final flags = {...before.flags.keys}, now = {...after.flags.keys};
  if (after.last == before.last + 1) {
    final kept = before.messages.length == kTalkKept ? before.messages.skip(1) : before.messages;
    final m = after.messages.lastOrNull;
    return m != null &&
        same(after.messages.take(after.messages.length - 1), kept) &&
        (m.n, m.by) == (after.last, who) &&
        m.text.isNotEmpty &&
        m.text.length <= kTalkLetters &&
        (mayType || isReadyMade(m.text)) &&
        flags.length == now.length &&
        flags.containsAll(now);
  }
  if (after.last != before.last) return false;
  if (after.messages.length == before.messages.length - 1) {
    final gone = before.messages.where((m) => !after.messages.any((x) => x.n == m.n)).toList();
    return gone.length == 1 && (adult || gone.single.by == who) && same(before.messages.where((m) => m.n != gone.single.n), after.messages);
  }
  if (!same(before.messages, after.messages)) return false;
  final more = now.difference(flags), less = flags.difference(now);
  return more.length == 1 && less.isEmpty && after.flags[more.single] == who || adult && more.isEmpty && less.length == 1;
}

/// Finds words that don't belong in a family's talk
/// (assets/words/talk_filter.txt).
class TalkFilter {
  TalkFilter(String list) {
    for (final line in list.split('\n')) {
      final w = line.trim();
      if (w.isEmpty) continue;
      if (w.startsWith('-')) {
        _fine.add(w.substring(1));
      } else if (w.contains(' ')) {
        _phrases.add(w);
      } else {
        _bad.add(w);
      }
    }
  }

  final Set<String> _bad = {}, _fine = {}, _phrases = {};

  static const _endings = ['s', 'es', 'ed', 'd', 'ing', 'er', 'ers', 'y', 'in'];

  /// Numbers and signs people write for letters.
  static const _stands = {'0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '@': 'a', r'$': 's', '!': 'i'};

  bool rude(String text) {
    final words = text.toLowerCase().split(RegExp(r'\s+'));
    // As written, and with numbers and signs read as letters ("!" at the end
    // of a word is just that).
    final plain = [for (final w in words) ...w.split(RegExp(r"[^a-z']+")).map((p) => p.replaceAll("'", '')).where((p) => p.isNotEmpty)];
    final read = [
      for (final w in words)
        w.replaceAll(RegExp(r'[!.,?]+$'), '').split('').map((c) => _stands[c] ?? c).join().replaceAll(RegExp('[^a-z]'), ''),
    ];
    for (final all in [plain, read]) {
      // (A phrase only counts as whole words.)
      final line = ' ${all.where((w) => w.isNotEmpty).join(' ')} ';
      if (all.any(_badWord) || _phrases.any((p) => line.contains(' $p '))) return true;
      // S p e l l e d out.
      final spelled = StringBuffer();
      for (final w in [...all, '..']) {
        if (w.length == 1) {
          spelled.write(w);
        } else {
          if (spelled.length > 2 && _badWord('$spelled')) return true;
          spelled.clear();
        }
      }
    }
    return false;
  }

  bool _badWord(String w) {
    if (_is(w)) return true;
    // Stretched out: "baaad".
    if (!RegExp(r'(.)\1\1').hasMatch(w)) return false;
    return _is(w.replaceAllMapped(RegExp(r'(.)\1{2,}'), (m) => m[1]!)) ||
        _is(w.replaceAllMapped(RegExp(r'(.)\1{2,}'), (m) => m[1]! * 2));
  }

  bool _is(String w) =>
      _bad.contains(w) ||
      !_fine.contains(w) &&
          _endings.any((e) => w.endsWith(e) && w.length > e.length + 2 && _bad.contains(w.substring(0, w.length - e.length)));
}
