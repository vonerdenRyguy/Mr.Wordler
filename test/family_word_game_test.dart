import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/family_online_models.dart';

// spec-38: the family word as a shared guessing game.

void main() {
  const word = 'APPLE';

  test('a right letter fills every slot it belongs in, found by the guesser', () {
    final day = guessLetterOn(const FamilyDay(), uid: 'a', letter: 'p', word: word);
    expect(day.found['a'], [1, 2]);
    expect(day.guesses['a'], 1);
    expect(day.missed, isEmpty);
    expect(day.solved, isFalse);
  });

  test('a wrong letter is listed as missed and costs a guess', () {
    final day = guessLetterOn(const FamilyDay(), uid: 'a', letter: 'Z', word: word);
    expect(day.missed, ['Z']);
    expect(day.found, isEmpty);
    expect(day.guessesLeft('a'), kWordGuessesPerDay - 1);
    expect(day.guessesLeft('b'), kWordGuessesPerDay);
  });

  test('a letter already tried changes nothing and costs nothing', () {
    var day = guessLetterOn(const FamilyDay(), uid: 'a', letter: 'Z', word: word);
    final again = guessLetterOn(day, uid: 'b', letter: 'z', word: word);
    expect(identical(again, day), isTrue);
    day = guessLetterOn(day, uid: 'a', letter: 'A', word: word);
    expect(identical(guessLetterOn(day, uid: 'b', letter: 'A', word: word), day), isTrue);
  });

  test('each person has two guesses a day', () {
    var day = guessLetterOn(const FamilyDay(), uid: 'a', letter: 'Z', word: word);
    day = guessLetterOn(day, uid: 'a', letter: 'Q', word: word);
    expect(day.guessesLeft('a'), 0);
    final third = guessLetterOn(day, uid: 'a', letter: 'A', word: word);
    expect(identical(third, day), isTrue);
    // Someone else still can.
    expect(guessLetterOn(day, uid: 'b', letter: 'A', word: word).found['b'], [0]);
  });

  test('the last letter solves the day and carries the streak', () {
    var day = const FamilyDay();
    final yesterday = const FamilyDay(solved: true, streak: 3);
    day = guessLetterOn(day, uid: 'a', letter: 'A', word: word);
    day = guessLetterOn(day, uid: 'a', letter: 'P', word: word);
    day = guessLetterOn(day, uid: 'b', letter: 'L', word: word);
    expect(day.solved, isFalse);
    day = guessLetterOn(day, uid: 'b', letter: 'E', word: word, yesterday: yesterday);
    expect(day.solved, isTrue);
    expect(day.solvedEarly, isFalse);
    expect(day.solvedBy, 'b');
    expect(day.streak, 4);
  });

  test('guessing the whole word: right solves it early, wrong only uses the guess', () {
    final wrong = guessWordOn(const FamilyDay(), uid: 'a', text: 'grape', word: word);
    expect(wrong.solved, isFalse);
    expect(wrong.guessesLeft('a'), kWordGuessesPerDay - 1);
    final right = guessWordOn(wrong, uid: 'a', text: ' apple ', word: word);
    expect(right.solved, isTrue);
    expect(right.solvedEarly, isTrue);
    expect(right.solvedBy, 'a');
    expect(right.streak, 1);
    expect(right.guesses['a'], 2);
  });

  test('nothing changes once it is solved', () {
    final solved = guessWordOn(const FamilyDay(), uid: 'a', text: word, word: word);
    expect(identical(guessLetterOn(solved, uid: 'b', letter: 'Z', word: word), solved), isTrue);
    expect(identical(guessWordOn(solved, uid: 'b', text: 'x', word: word), solved), isTrue);
  });

  test('missed letters and guesses survive the round trip to the server', () {
    final day = guessLetterOn(const FamilyDay(), uid: 'a', letter: 'Z', word: word);
    final back = FamilyDay.fromData(day.toData());
    expect(back.missed, ['Z']);
    expect(back.guesses, {'a': 1});
    // Old days (no such fields) still read.
    expect(FamilyDay.fromData({'found': {}, 'solved': false, 'streak': 0}).guesses, isEmpty);
  });
}
