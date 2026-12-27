part of 'fair_controller.dart';

// Reading, and giving to, the other players who share this phone.

String _fairKeyOf(Player player) => '${player.prefix}fairData';

/// Another player of this phone's carnival save (null when there is none).
Future<FairData?> _fairDataOf(Player player) =>
    readSaved(_fairKeyOf(player), (json) => FairData.fromJson(json as Map<String, dynamic>));

/// How [player]'s Bottle Words went today, read from their own save (they
/// must have opened it); null if they haven't. The word is worked out from
/// the day, so another length's word can be shown.
Future<BottleResult?> bottleResultOf(Player player, BottleWords words, DateTime now) async {
  final b = (await _fairDataOf(player))?.bottle;
  if (b == null || !b.done || b.day != utcDayKey(now) || !words.answers.containsKey(b.letters)) return null;
  return BottleResult(
    day: b.day,
    letters: b.letters,
    tries: b.guesses.length,
    found: b.found,
    word: bottleWordFor(now, b.letters, words).word,
  );
}

/// Puts a bottle in another player's own save (they open it the next time
/// they open the fair). [BottleSend.full] when they already have
/// [kBottlesWaiting] waiting.
Future<BottleSend> sendPhoneBottle({
  required Player from,
  required Player to,
  required String word,
  required DateTime now,
}) async {
  var data = await _fairDataOf(to) ?? const FairData();
  if (data.fromFamily.where((b) => !b.done).length >= kBottlesWaiting) return BottleSend.full;
  final bottle = FamilyBottle(
    id: 'b${now.millisecondsSinceEpoch}_${from.id}',
    from: from.id,
    fromName: from.name,
    word: word.toUpperCase(),
  );
  data = data.copyWith(fromFamily: [...data.fromFamily, bottle]);
  await writeSaved(_fairKeyOf(to), data.toJson());
  return BottleSend.sent;
}

/// A level saved for [player] on this phone (null if never chosen).
Future<WordLevel?> savedWordLevelOf(Player player) async =>
    wordLevelFromName((await SharedPreferences.getInstance()).getString('${player.prefix}wordLevel'));

/// Footbridges another player of this phone has built (read from their own
/// save; for their village on the planet).
Future<int> footbridgesOf(Player player) async {
  return (await _fairDataOf(player))?.bridgesBuilt ?? 0;
}
