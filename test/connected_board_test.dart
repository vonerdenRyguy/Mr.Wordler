import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/components/valid_word_check.dart';

// The Daily's Check used to pass a board with a loose letter (or two separate
// groups of words). Every tile must be in a word, and all words must join.
List<String?> board(int w, int h, Map<int, String> tiles) =>
    List<String?>.generate(w * h, (i) => tiles[i]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const w = 7, h = 7;
  int at(int r, int c) => r * w + c;
  Map<int, String> across(int r, int c, String word) =>
      {for (var i = 0; i < word.length; i++) at(r, c + i): word[i]};
  Map<int, String> down(int r, int c, String word) =>
      {for (var i = 0; i < word.length; i++) at(r + i, c): word[i]};

  Future<WordCheckResult> check(Map<int, String> tiles) =>
      WordValidator().findValidWords(board(w, h, tiles), w, h);

  test('one word is fine', () async {
    final r = await check(across(1, 1, 'cats'));
    expect(r.areValid, isTrue);
    expect(r.areConnected, isTrue);
  });

  test('a lone letter away from the words is not connected', () async {
    final r = await check({...across(1, 1, 'cats'), at(5, 5): 'z'});
    expect(r.areValid, isTrue);
    expect(r.areConnected, isFalse);
  });

  test('a lone letter and nothing else is not connected', () async {
    final r = await check({at(3, 3): 'a'});
    expect(r.areConnected, isFalse);
  });

  test('two separate crossing pairs are not connected', () async {
    // CATS across + CAR down, and, far away, DOGS across + DEN down.
    final r = await check({
      ...across(0, 0, 'cats'),
      ...down(0, 0, 'car'),
      ...across(4, 3, 'dogs'),
      ...down(4, 3, 'den'),
    });
    expect(r.areValid, isTrue);
    expect(r.areConnected, isFalse);
  });

  test('words joined by a chain of crossings are connected', () async {
    final r = await check({
      ...across(0, 0, 'cats'),
      ...down(0, 0, 'car'),
      ...across(2, 0, 'rat'),
    });
    expect(r.areValid, isTrue);
    expect(r.areConnected, isTrue);
  });
}
