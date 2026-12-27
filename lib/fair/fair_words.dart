part of 'fair_controller.dart';

// The words each fair game plays with, read once and shared.

/// Bottle Words' answers and every word a guess may be (4 and 5 letters),
/// loaded once off the main thread. Tests override it.
final bottleWordsProvider = FutureProvider<BottleWords>((ref) async {
  final guesses = await _wordsOfLength(4, 5);
  final json = jsonDecode(await rootBundle.loadString('assets/words/bottle_words.json')) as Map<String, dynamic>;
  return BottleWords(
    answers: {
      for (final e in json.entries)
        int.parse(e.key): [for (final w in e.value as List) BottleEntry(w['word'] as String, w['meaning'] as String)],
    },
    guesses: guesses,
  );
});

/// The real words [least] to [most] letters long, lowercase.
Future<List<String>> _wordsOfLength(int least, int most) async => [
      for (final word in await loadWordList())
        if (word.length >= least && word.length <= most) word,
    ];

/// The bridge rules with the whole dictionary, loaded once (off the main
/// thread). Tests override it.
final bridgeRulesProvider = FutureProvider<BridgeRules>((ref) async {
  final words = await _wordsOfLength(4, 7);
  final bundled = [
    for (final e in jsonDecode(await rootBundle.loadString('assets/words/bridge_words.json')) as List)
      BridgeWord(e['word'] as String, e['meaning'] as String),
  ];
  return BridgeRules(BridgeWords(words), bundled: bundled, hidden: await loadNotForKids());
});

/// Tug of Words rules with every word a hand could spell, indexed once (off
/// the main thread). Tests override it.
final tugRulesProvider = FutureProvider<TugRules>((ref) async {
  final words = await compute(TugWords.new, await _wordsOfLength(2, kTugHand));
  final everyday = <String>{
    for (final e in jsonDecode(await rootBundle.loadString('assets/words/bridge_words.json')) as List)
      e['word'] as String,
    for (final list in kEasyWords.values)
      for (final e in list) e.word,
  };
  return TugRules(words,
      everyday: everyday, meanings: await loadLocalMeanings(), hidden: await loadNotForKids());
});
