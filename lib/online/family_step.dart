import 'family_page_lines.dart';
import 'helping.dart' show withArticle;

// The Family tab's one card (Ryan, 2026-12-28: "like the players are being
// handed what to do next"). Everything here is worked out from data alone, so
// tests can check the order and the words.

/// The things to do on the Family tab, the most pressing first.
enum FamilyDo {
  /// Someone asks to join (only grown-ups are told).
  join,

  /// You are alone in the family.
  invite,

  /// A gift or a cheer came for you.
  open,

  /// It is your turn in a game.
  turn,

  /// The clouds are open and your pane of the Lantern is dark.
  pane,

  /// Someone asked for a letter.
  send,

  /// Guess the family word.
  word,

  /// One phone: someone else still has guesses.
  pass,

  /// Pick this week's goal.
  vote,

  /// Cheer someone you haven't cheered today.
  hello,

  /// Everything is done: a game, for fun.
  play,
}

class FamilyStep {
  const FamilyStep(this.what, this.title, this.text, this.button, {this.uid, this.letter});

  final FamilyDo what;
  final String title, text, button;

  /// Who it is about, and the letter they need.
  final String? uid, letter;
}

/// The one thing to do next. [lines] is everyone, you ([me]) too; [turns] says
/// how many games wait for you, and [turnLine] about them.
FamilyStep familyStep({
  required String me,
  required List<PersonLine> lines,
  String? join,
  int turns = 0,
  String turnLine = '',
  bool paneDark = false,
  ({String line, WordButton button})? word,
  bool voteOpen = false,
  Set<String> cheered = const {},
  bool onePhone = false,
}) {
  if (join != null) return FamilyStep(FamilyDo.join, join, 'A grown-up says yes or no.', 'Look');
  final others = [for (final l in lines) if (l.uid != me) l];
  if (others.isEmpty && !onePhone) {
    return const FamilyStep(FamilyDo.invite, 'Invite your family', 'Send them your family code to play together.', 'Show the code');
  }
  for (final l in others) {
    if (l.button == PersonButton.open) {
      return FamilyStep(FamilyDo.open, '${l.name} ${l.text}!', 'Open it, and say thank you.', 'Open', uid: l.uid);
    }
  }
  if (turns > 0) return FamilyStep(FamilyDo.turn, 'Your turn!', '$turnLine.', 'Play');
  if (paneDark) {
    return const FamilyStep(FamilyDo.pane, 'Light the Lantern', 'Your part of it is still dark.', 'Light it');
  }
  for (final l in others) {
    if (l.button == PersonButton.send) {
      return FamilyStep(FamilyDo.send, '${l.name} ${l.text}', 'Sending one is free.', 'Send ${withArticle(l.letter!)}',
          uid: l.uid, letter: l.letter);
    }
  }
  if (word != null && word.button == WordButton.guess) {
    return FamilyStep(FamilyDo.word, 'Guess the family word', word.line, 'Guess');
  }
  if (word != null && word.button == WordButton.pass) {
    return const FamilyStep(FamilyDo.pass, 'Pass the phone', 'Someone else can guess the family word now.', 'Pass');
  }
  if (voteOpen) {
    return const FamilyStep(FamilyDo.vote, "Pick this week's goal", 'Do it together, and everyone gets coins.', 'Pick');
  }
  if (!onePhone) {
    for (final l in others) {
      if (!cheered.contains(l.uid)) {
        return FamilyStep(FamilyDo.hello, 'Say hi to ${l.name}', 'Send a cheer, or visit their village.', 'Say hi', uid: l.uid);
      }
    }
  }
  return const FamilyStep(FamilyDo.play, 'All done for today!', 'Want to play a game together?', 'Play a game');
}
