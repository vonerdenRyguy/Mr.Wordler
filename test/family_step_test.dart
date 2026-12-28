// The Family tab's one card: what it says, and what comes first.

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/family_page_lines.dart';
import 'package:namer_app/online/family_step.dart';

const _me = PersonLine(uid: 'me', name: 'Me', text: 'no guess yet');
const _nana = PersonLine(uid: 'n', name: 'Nana', text: 'no guess yet');
const _sam = PersonLine(uid: 's', name: 'Sam', text: 'no guess yet');
const _gift = PersonLine(uid: 'n', name: 'Nana', text: 'sent you an\u00a0R', button: PersonButton.open);
const _needs = PersonLine(uid: 's', name: 'Sam', text: 'needs an\u00a0E', button: PersonButton.send, letter: 'E');
const _guess = (line: '2 guesses left. 0 of 6 letters found.', button: WordButton.guess);
const _found = (line: 'Found together!', button: WordButton.none);

void main() {
  test('the most pressing comes first, one at a time', () {
    // Everything at once; then each thing in turn is done.
    FamilyStep step(int done) => familyStep(
          me: 'me',
          join: done > 0 ? null : 'Pip wants to join',
          lines: [_me, done > 1 ? _nana : _gift, done > 4 ? _sam : _needs],
          turns: done > 2 ? 0 : 1,
          turnLine: 'Sam has played, your turn',
          paneDark: done <= 3,
          word: done > 5 ? _found : _guess,
          voteOpen: done <= 6,
          cheered: {if (done > 7) 'n', if (done > 8) 's'},
        );
    expect([for (var i = 0; i < 10; i++) step(i).what], [
      FamilyDo.join,
      FamilyDo.open,
      FamilyDo.turn,
      FamilyDo.pane,
      FamilyDo.send,
      FamilyDo.word,
      FamilyDo.vote,
      FamilyDo.hello,
      FamilyDo.hello,
      FamilyDo.play,
    ]);
    expect(step(1).title, 'Nana sent you an\u00a0R!');
    expect(step(2).text, 'Sam has played, your turn.');
    expect((step(4).title, step(4).button, step(4).uid, step(4).letter), ('Sam needs an\u00a0E', 'Send an\u00a0E', 's', 'E'));
    expect(step(7).uid, 'n');
    expect(step(8).uid, 's');
  });

  test('alone: invite someone', () {
    expect(familyStep(me: 'me', lines: const [_me], word: _guess).what, FamilyDo.invite);
  });

  test('one phone: guess, then pass it on, then a game', () {
    FamilyDo on(({String line, WordButton button}) word) =>
        familyStep(me: 'me', lines: const [_me, _nana], word: word, onePhone: true).what;
    expect(on(_guess), FamilyDo.word);
    expect(on((line: 'Pass the phone on for more guesses.', button: WordButton.pass)), FamilyDo.pass);
    expect(on(_found), FamilyDo.play);
  });
}
