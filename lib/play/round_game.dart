import 'dart:math' as math;

import 'play_turn.dart' show InkText;

// The two games for the whole family, three or more (Ryan, 2026-12-31, spec-48).
// Pass it on: one draws a word, the next guesses, the next draws that guess...
// Who said it?: everybody answers one question, then guesses who gave which
// answer. The family has one round of each at a time. Nobody can hold a round
// up: after [kRoundWait] it goes on without whoever is away. Only the rules are
// here, no Flutter.

enum RoundKind {
  pass('Pass it on'),
  who('Who said it?');

  const RoundKind(this.title);
  final String title;
}

/// What the save remembers a paid round by.
String roundClaimKey(String id) => 'round:$id';

/// The fewest people it takes.
const int kRoundPeople = 3;

/// How long a round waits for somebody.
const Duration kRoundWait = Duration(hours: 20);

/// How long a round can still be looked at.
const Duration kRoundKeep = Duration(days: 7);

/// One round. Never changed in place: each step gives a new one.
sealed class FamilyRound {
  const FamilyRound({required this.id, required this.order, this.at = 0, this.done = false});

  final String id;

  /// Everybody it is for; whoever started it first.
  final List<String> order;

  /// The last change, ms since 1970.
  final int at;
  final bool done;

  RoundKind get kind;
  FamilyRound movedAt(int at);

  /// As it is saved, here and online (families/{fid}/rounds/{id}); the time is
  /// kept beside it.
  Map<String, Object> toData();

  /// It has waited long enough for whoever is next.
  bool waitedLong(DateTime now) => now.millisecondsSinceEpoch - at >= kRoundWait.inMilliseconds;

  /// Something for [who] to do in it (not counting the end).
  bool waitsFor(String who, DateTime now, {bool Function(String id)? here});

  /// It has ended: everybody had a turn, or those left never came.
  bool over(DateTime now);

  /// Nobody joined in: a new one may start beside it.
  bool stuck(DateTime now);

  /// [who] was in it, so the end is theirs to see and the coins theirs to have.
  bool playedBy(String who);

  /// Null for anything that doesn't add up: the phone shows nothing for it.
  static FamilyRound? fromData(String id, Map<String, Object?> d, {required int at}) {
    final order = d['order'];
    if (order is! List || order.length < kRoundPeople || order.any((u) => u is! String)) return null;
    final people = order.cast<String>();
    if (people.toSet().length != people.length) return null;
    return switch (d['kind']) {
      'pass' => PassRound._read(id, people, d, at),
      'who' => WhoRound._read(id, people, d, at),
      _ => null,
    };
  }
}

int roundNumber(String id) => int.tryParse(id.split('_').last) ?? 0;

// ---- Pass it on ----

/// One person's turn: a drawing, or the word they saw in one.
class PassStep {
  const PassStep.drew(this.by, this.ink) : word = '';
  const PassStep.guessed(this.by, this.word) : ink = '';

  final String by, ink, word;
  bool get isDrawing => ink.isNotEmpty;
}

class PassRound extends FamilyRound {
  const PassRound({required super.id, required super.order, required this.word, this.steps = const [], super.at, super.done});

  /// What it started as.
  final String word;

  /// The first is a drawing, then a word, then a drawing...
  final List<PassStep> steps;

  @override
  RoundKind get kind => RoundKind.pass;

  /// Whoever comes next draws (and not guesses).
  bool get drawsNext => steps.length.isEven;

  /// What the next one draws: the last word somebody saw.
  String get lastWord => steps.where((s) => !s.isDrawing).lastOrNull?.word ?? word;

  @override
  bool playedBy(String who) => steps.any((s) => s.by == who);

  /// Whose turn it is; [here] says who is still in the family.
  String? next({bool Function(String id)? here}) =>
      done ? null : order.where((u) => !playedBy(u) && (here?.call(u) ?? true)).firstOrNull;

  /// The next one's turn, or anybody's who had none when that one is away.
  bool canStep(String who, DateTime now, {bool Function(String id)? here}) =>
      !over(now) && order.contains(who) && !playedBy(who) && (next(here: here) == who || waitedLong(now));

  @override
  bool waitsFor(String who, DateTime now, {bool Function(String id)? here}) => canStep(who, now, here: here);

  /// (Once the wait is over anybody may step in; if nobody does, that was it.)
  @override
  bool over(DateTime now) =>
      done || steps.length >= 2 && now.millisecondsSinceEpoch - at >= kRoundWait.inMilliseconds * 2;
  @override
  bool stuck(DateTime now) => !done && steps.length < 2 && waitedLong(now);

  PassRound withStep(PassStep step) =>
      PassRound(id: id, order: order, word: word, steps: [...steps, step], at: at, done: steps.length + 1 == order.length);
  @override
  PassRound movedAt(int at) => PassRound(id: id, order: order, word: word, steps: steps, at: at, done: done);

  @override
  Map<String, Object> toData() => {
        'kind': kind.name,
        'order': order,
        'word': word,
        'by': [for (final s in steps) s.by],
        'steps': [for (final s in steps) s.isDrawing ? s.ink : s.word],
        'done': done,
      };

  static final _wordOk = RegExp(r'^[A-Z]{3,8}$');

  static PassRound? _read(String id, List<String> order, Map<String, Object?> d, int at) {
    final word = d['word'], by = d['by'], steps = d['steps'];
    if (word is! String || !_wordOk.hasMatch(word) || by is! List || steps is! List) return null;
    if (by.length != steps.length || by.isEmpty || by.length > order.length) return null;
    final read = <PassStep>[];
    for (var i = 0; i < by.length; i++) {
      if ((by[i], steps[i]) case (final String who, final String what)) {
        if (what.isEmpty || what.length > InkText.limit || (i.isOdd && !_wordOk.hasMatch(what))) return null;
        read.add(i.isEven ? PassStep.drew(who, what) : PassStep.guessed(who, what));
      } else {
        return null;
      }
    }
    return PassRound(id: id, order: order, word: word, steps: read, at: at, done: d['done'] == true);
  }
}

/// How a finished Pass it on went, in a line.
String passStory(PassRound r) {
  return r.lastWord == r.word ? '${r.word} made it all the way round!' : '${r.word} turned into ${r.lastWord}!';
}

// ---- Who said it? ----

/// A question with some answers to pick from, for whoever would rather not
/// type (and for kids who may not yet).
class WhoQuestion {
  const WhoQuestion(this.ask, this.ideas);
  final String ask;
  final List<String> ideas;
}

/// The longest answer.
const int kAnswerLetters = 60;

/// Answers to pick from are saved as "#2", so a phone that may only pick can
/// send nothing else.
String ideaAnswer(int i) => '#$i';

class WhoRound extends FamilyRound {
  const WhoRound({
    required super.id,
    required super.order,
    required this.ask,
    this.answers = const {},
    this.guesses = const {},
    this.closed = false,
    super.at,
    super.done,
  });

  /// Which question (a place in [kWhoQuestions]).
  final int ask;

  /// Everybody's answer, by who gave it.
  final Map<String, String> answers;

  /// Everybody's guesses: for each guesser, whom they think gave the answer of
  /// each of the others.
  final Map<String, Map<String, String>> guesses;

  /// No more answers: now everybody guesses.
  final bool closed;

  @override
  RoundKind get kind => RoundKind.who;

  WhoQuestion get question => kWhoQuestions[ask % kWhoQuestions.length];

  /// What [who] said, in words.
  String said(String who) {
    final a = answers[who] ?? '';
    final i = a.startsWith('#') ? int.tryParse(a.substring(1)) : null;
    return i == null ? a : question.ideas[i % question.ideas.length];
  }

  bool canAnswer(String who) => !closed && order.contains(who) && !answers.containsKey(who);
  bool canGuess(String who) => closed && answers.containsKey(who) && !guesses.containsKey(who);

  /// Somebody never answered: those who did can start guessing.
  bool canClose(String who, DateTime now) =>
      !closed && answers.length >= kRoundPeople && answers.containsKey(who) && waitedLong(now);

  @override
  bool waitsFor(String who, DateTime now, {bool Function(String id)? here}) =>
      canAnswer(who) || canGuess(who) || canClose(who, now);

  @override
  bool over(DateTime now) => done || guesses.isNotEmpty && waitedLong(now);
  @override
  bool stuck(DateTime now) => !closed && answers.length < kRoundPeople && waitedLong(now);

  /// (You see how it went as soon as you have guessed.)
  @override
  bool playedBy(String who) => guesses.containsKey(who);

  WhoRound answered(String who, String text) =>
      _with(answers: {...answers, who: text}, closed: answers.length + 1 == order.length);
  WhoRound closedNow() => _with(closed: true);
  WhoRound guessed(String who, Map<String, String> g) =>
      _with(guesses: {...guesses, who: g}, done: guesses.length + 1 == answers.length);
  @override
  WhoRound movedAt(int at) => _with(at: at);

  WhoRound _with({Map<String, String>? answers, Map<String, Map<String, String>>? guesses, bool? closed, bool? done, int? at}) =>
      WhoRound(
        id: id,
        order: order,
        ask: ask,
        answers: answers ?? this.answers,
        guesses: guesses ?? this.guesses,
        closed: closed ?? this.closed,
        at: at ?? this.at,
        done: done ?? this.done,
      );

  /// The others' answers for [who] to guess, mixed, the same each time.
  List<String> toGuess(String who) => [for (final u in answers.keys) if (u != who) u]
    ..sort()
    ..shuffle(math.Random(who.codeUnits.fold<int>(roundNumber(id), (h, c) => (h * 31 + c) & 0xFFFFFF)));

  /// Whether [guesser] knew who said what [who] said. (Two people may have
  /// said the same: then either is right.)
  bool knewIt(String guesser, String who) => switch (guesses[guesser]?[who]) {
        null => false,
        final u => u == who || said(u).trim().toLowerCase() == said(who).trim().toLowerCase(),
      };

  /// How many [who] got right.
  int right(String who) => answers.keys.where((u) => u != who && knewIt(who, u)).length;

  /// How many knew the answer of [who], of those who have guessed.
  int knew(String who) => guesses.keys.where((g) => g != who && knewIt(g, who)).length;

  /// Whom most of the others took [who] for; null when that isn't one person.
  String? takenFor(String who) {
    final votes = <String, int>{};
    for (final g in guesses.entries) {
      if (g.key != who && !knewIt(g.key, who)) votes.update(g.value[who] ?? '', (n) => n + 1, ifAbsent: () => 1);
    }
    final by = votes.entries.where((v) => v.key != '').toList()..sort((a, b) => b.value - a.value);
    return by.isEmpty || by.length > 1 && by[0].value == by[1].value || by[0].value < 2 ? null : by[0].key;
  }
  int guessersOf(String who) => guesses.keys.where((g) => g != who).length;

  /// Whom most people were wrong about; null when that is nobody, or a tie.
  String? get fooledMost {
    int fooled(String u) => guessersOf(u) - knew(u);
    final by = answers.keys.toList()..sort((a, b) => fooled(b) - fooled(a));
    if (by.length < 2 || fooled(by[0]) == 0 || fooled(by[0]) == fooled(by[1])) return null;
    return by[0];
  }

  @override
  Map<String, Object> toData() =>
      {'kind': kind.name, 'order': order, 'ask': ask, 'answers': answers, 'guesses': guesses, 'closed': closed, 'done': done};

  static WhoRound? _read(String id, List<String> order, Map<String, Object?> d, int at) {
    final ask = d['ask'], answers = d['answers'], guesses = d['guesses'];
    if (ask is! int || ask < 0 || answers is! Map || answers.isEmpty || guesses is! Map) return null;
    if (answers.entries.any((e) => e.key is! String || e.value is! String || (e.value as String).length > kAnswerLetters)) return null;
    final read = <String, Map<String, String>>{};
    for (final e in guesses.entries) {
      final g = e.value;
      if (g is! Map || g.values.any((v) => v is! String)) return null;
      read['${e.key}'] = {for (final x in g.entries) '${x.key}': x.value as String};
    }
    return WhoRound(
        id: id, order: order, ask: ask, answers: answers.cast<String, String>(), guesses: read, closed: d['closed'] == true, at: at, done: d['done'] == true);
  }
}

/// Questions anybody of six or eighty can answer, silly on purpose.
const List<WhoQuestion> kWhoQuestions = [
  WhoQuestion('What would you do with a pet dragon?',
      ['Toast marshmallows', 'Ride it to school', 'Teach it to knit', 'Hide it in the shed', 'Let it cook dinner', 'Give it a bath']),
  WhoQuestion('You can only eat one thing for a week. What is it?',
      ['Pancakes', 'Pizza, even for breakfast', 'Soup', 'Cheese', 'Grandma\'s cookies', 'Strawberries']),
  WhoQuestion('What is the best thing to find under your pillow?',
      ['A sandwich', 'A map to treasure', 'A sleeping kitten', 'Ten dollars', 'Another pillow', 'A letter from a friend']),
  WhoQuestion('If you were invisible, what would you do first?',
      ['Eat all the cake', 'Scare my family', 'Take a nap', 'Go to the movies', 'Tickle somebody', 'Dance in the street']),
  WhoQuestion('What should a robot do at your house?',
      ['The dishes', 'Tell jokes', 'Play with the dog', 'My homework', 'Find my glasses', 'Nothing, just wave']),
  WhoQuestion('What is the worst name for a boat?',
      ['Leaky', 'The Titanic Two', 'Soggy Socks', 'Rock Finder', 'Uh Oh', 'Bubbles']),
  WhoQuestion('A cow is at your door. What does it want?',
      ['To borrow some milk', 'To use the phone', 'A dance', 'My garden', 'To say sorry', 'Directions to the moon']),
  WhoQuestion('What would you put on top of a mountain?',
      ['A slide', 'A bench', 'An ice cream shop', 'A very big hat', 'My house', 'A sign: well done']),
  WhoQuestion('What sound should your alarm clock make?',
      ['A rooster', 'My mom', 'Drums', 'Bacon in the pan', 'Nothing at all', 'A crowd cheering']),
  WhoQuestion('You are king or queen for a day. What is the first rule?',
      ['No more Mondays', 'Dessert first', 'Everyone wears a hat', 'Naps for all', 'Free ice cream', 'Dogs may vote']),
  WhoQuestion('What is the best thing to do in the rain?',
      ['Jump in puddles', 'Bake something', 'Stay in bed', 'Read a book', 'Sing loudly', 'Watch from the window']),
  WhoQuestion('What would a snowman like for a present?',
      ['A fan', 'A new nose', 'A trip to the beach', 'Ice cubes', 'Boots', 'A friend']),
  WhoQuestion('Which animal would drive a bus best?',
      ['A giraffe', 'A sloth, no hurry', 'An octopus', 'A penguin', 'My cat', 'An elephant']),
  WhoQuestion('What do you say when you drop your toast?',
      ['Oops', 'Five second rule', 'It wanted to go', 'Butter side again!', 'Here, doggy', 'Goodbye, old friend']),
  WhoQuestion('What is in the secret room of your house?',
      ['A swimming pool', 'All the lost socks', 'Snacks', 'A piano', 'A very old uncle', 'A train set']),
  WhoQuestion('What would you sell at a lemonade stand, besides lemonade?',
      ['Hugs', 'Advice', 'My brother', 'Rocks I like', 'Cold pizza', 'Funny hats']),
  WhoQuestion('What is the best thing about getting older?',
      ['More candles', 'Staying up late', 'Knowing everything', 'Better stories', 'More cake', 'Nothing, stay young']),
  WhoQuestion('Your shoes can talk. What do they say?',
      ['Slow down!', 'Wash your feet', 'Where are we going?', 'I miss my box', 'Not the mud again', 'Left is my best friend']),
  WhoQuestion('What would you do with a hundred balloons?',
      ['Fly over town', 'Fill the bathroom', 'Pop them all', 'Give them away', 'Lift the dog', 'Have a party']),
  WhoQuestion('What is the best excuse for being late?',
      ['A duck stole my shoe', 'The bed would not let go', 'I am not late', 'I was saving a turtle', 'Time is a mystery', 'I stopped for donuts']),
  WhoQuestion('What would you name a pet snail?',
      ['Lightning', 'Gary the Second', 'Turbo', 'Mister Slime', 'Sir Slowly', 'Grandpa']),
  WhoQuestion('What should grow on trees?',
      ['Donuts', 'Money', 'Socks', 'Warm bread', 'Kittens', 'Good ideas']),
  WhoQuestion('You find a magic lamp. What is your silliest wish?',
      ['A singing fridge', 'Knees that bend both ways', 'Jelly rain', 'A dog that can cook', 'To be a teapot', 'A second belly button']),
  WhoQuestion('What is the most important thing to pack for a trip?',
      ['Snacks', 'Snacks for the snacks', 'Clean underwear', 'A good book', 'My pillow', 'A bucket']),
  WhoQuestion('What do cats talk about at night?',
      ['Us', 'Dinner', 'World domination', 'The dog', 'Boxes', 'The red dot']),
  WhoQuestion('What would make the dentist more fun?',
      ['A waterslide', 'Puppies', 'Candy, wait, no', 'A trampoline', 'Funny voices', 'Doing it at home']),
  WhoQuestion('What is the best thing to shout from a rooftop?',
      ['Dinner is ready!', 'I am a bird!', 'Hello, neighbors!', 'Who took my ladder?', 'I love you all!', 'Good morning!']),
  WhoQuestion('An alien visits. What do you show it first?',
      ['A toaster', 'My family', 'The ocean', 'A trampoline', 'How to high five', 'The bathroom']),
  WhoQuestion('What would you build with a million blocks?',
      ['A castle', 'A bigger box for the blocks', 'A bridge to my friend', 'A giant duck', 'A maze', 'A chair, finally']),
  WhoQuestion('What is the best smell in the world?',
      ['Fresh bread', 'Rain', 'Old books', 'Popcorn', 'Grass', 'My blanket']),
];

// ---- For both ----

/// The newest round of [kind], if it is still going.
FamilyRound? openRound(Iterable<FamilyRound> rounds, RoundKind kind, DateTime now) {
  final last = rounds.where((r) => r.kind == kind).fold<FamilyRound?>(null, (a, b) => a == null || roundNumber(b.id) > roundNumber(a.id) ? b : a);
  return last == null || last.over(now) ? null : last;
}

/// What waits for [who] in [rounds]: a turn to take, or an end not seen yet
/// ([claimed]: what they were paid for). The oldest first.
List<FamilyRound> roundsWaiting(Iterable<FamilyRound> rounds, String who, bool Function(String id) claimed, DateTime now,
        {bool Function(String id)? here}) =>
    [
      for (final r in rounds)
        if (now.millisecondsSinceEpoch - r.at < kRoundKeep.inMilliseconds)
          if (r.over(now) ? r.playedBy(who) && !claimed(r.id) : r == openRound(rounds, r.kind, now) && r.waitsFor(who, now, here: here)) r,
    ]..sort((a, b) => a.at.compareTo(b.at));

/// Rounds nobody touched for a week can go.
List<String> roundsToTidy(Iterable<FamilyRound> rounds, DateTime now) =>
    [for (final r in rounds) if (now.millisecondsSinceEpoch - r.at >= kRoundKeep.inMilliseconds) r.id];

/// A question for the next round: none of the last ones.
int nextQuestion(Iterable<FamilyRound> rounds, math.Random rng, {Set<int> not = const {}}) {
  final used = {...not, for (final r in rounds) if (r is WhoRound) r.ask};
  final fresh = [for (var i = 0; i < kWhoQuestions.length; i++) if (!used.contains(i)) i];
  return fresh.isEmpty ? rng.nextInt(kWhoQuestions.length) : fresh[rng.nextInt(fresh.length)];
}

/// Whether [after] is something [who] may make of [before]: the same as
/// firebase/firestore.rules, for the test server and one shared phone.
bool roundStepAllowed(FamilyRound? before, FamilyRound after, String who, DateTime now, {bool mayType = true}) {
  bool same(List<String> a, List<String> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);
  bool typed(String text) => mayType || RegExp(r'^#[0-9]$').hasMatch(text);
  if (!after.order.contains(who) || (before != null && (before.done || before.id != after.id || !same(before.order, after.order)))) return false;
  switch ((before, after)) {
    case (null, PassRound a):
      return a.steps.length == 1 && a.steps.single.by == who && !a.done;
    case (PassRound b, PassRound a):
      if (a.word != b.word) return false;
      return a.steps.length == b.steps.length + 1 && a.steps.last.by == who && !b.playedBy(who) && a.done == (a.steps.length == a.order.length);
    case (null, WhoRound a):
      return a.answers.length == 1 && a.answers.containsKey(who) && typed(a.answers[who]!) && a.guesses.isEmpty && !a.closed && !a.done;
    case (WhoRound b, WhoRound a):
      if (a.ask != b.ask) return false;
      if (b.canAnswer(who)) {
        return a.answers.length == b.answers.length + 1 && a.answers.containsKey(who) && typed(a.answers[who]!) && a.guesses.isEmpty && a.closed == (a.answers.length == a.order.length);
      }
      if (!b.closed) return b.canClose(who, now) && a.closed && a.answers.length == b.answers.length;
      return b.canGuess(who) && a.guesses.length == b.guesses.length + 1 && a.guesses.containsKey(who) && a.done == (a.guesses.length == a.answers.length);
    default:
      return false;
  }
}
