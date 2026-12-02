// Bottle Words saves (spec-26), kept inside the fair's own save (`fairData`).

/// Today's own bottle: the day it is for, its length, the guesses so far, and
/// whether it is open (found, or out of tries) and its coins paid.
class BottleSave {
  const BottleSave({
    required this.day,
    required this.letters,
    this.guesses = const [],
    this.done = false,
    this.found = false,
    this.paid = false,
  });

  final String day;
  final int letters;
  final List<String> guesses;
  final bool done;
  final bool found;
  final bool paid;

  BottleSave copyWith({List<String>? guesses, bool? done, bool? found, bool? paid}) => BottleSave(
        day: day,
        letters: letters,
        guesses: guesses ?? this.guesses,
        done: done ?? this.done,
        found: found ?? this.found,
        paid: paid ?? this.paid,
      );

  Map<String, Object> toJson() =>
      {'day': day, 'letters': letters, 'guesses': guesses, 'done': done, 'found': found, 'paid': paid};

  factory BottleSave.fromJson(Map<String, dynamic> j) => BottleSave(
        day: j['day'] as String,
        letters: j['letters'] as int,
        guesses: [for (final g in (j['guesses'] as List? ?? const [])) g as String],
        done: j['done'] as bool? ?? false,
        found: j['found'] as bool? ?? false,
        paid: j['paid'] as bool? ?? false,
      );
}

/// A bottle someone sent: it waits until opened and never expires.
class FamilyBottle {
  const FamilyBottle({
    required this.id,
    required this.from,
    required this.fromName,
    required this.word,
    this.guesses = const [],
    this.done = false,
    this.found = false,
  });

  final String id;

  /// Who sent it (a player id on this phone, or a member's uid online).
  final String from;
  final String fromName;
  final String word; // capitals
  final List<String> guesses;
  final bool done;
  final bool found;

  FamilyBottle copyWith({List<String>? guesses, bool? done, bool? found}) => FamilyBottle(
        id: id,
        from: from,
        fromName: fromName,
        word: word,
        guesses: guesses ?? this.guesses,
        done: done ?? this.done,
        found: found ?? this.found,
      );

  Map<String, Object> toJson() => {
        'id': id,
        'from': from,
        'fromName': fromName,
        'word': word,
        'guesses': guesses,
        'done': done,
        'found': found,
      };

  factory FamilyBottle.fromJson(Map<String, dynamic> j) => FamilyBottle(
        id: j['id'] as String,
        from: j['from'] as String,
        fromName: j['fromName'] as String? ?? 'Someone',
        word: j['word'] as String,
        guesses: [for (final g in (j['guesses'] as List? ?? const [])) g as String],
        done: j['done'] as bool? ?? false,
        found: j['found'] as bool? ?? false,
      );
}
