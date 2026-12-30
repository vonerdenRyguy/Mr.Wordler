import 'dart:math' as math;

import '../daily/daily_seed.dart';
import '../letterra/planet.dart' show Band;
import 'catch_up_lines.dart';
import 'families.dart';
import 'topic_words.dart';
import 'village_book.dart';
import 'villager_scenes.dart' show kRideWords;

// "What happened while you were away" (spec-45; Ryan, 2026-12-29): when enough
// did, one villager has a speech bubble over their head. Tap them and a little
// movie plays: what you built, who moved in, a word you spelled. It ends with
// one choice you make for them, and next time you hear how it went.
//
// This file works out what there is to tell; screens/village_news.dart plays it.

/// A building or a home that stands in the village.
class NewsThing {
  const NewsThing({required this.key, required this.name, required this.pic, required this.band, required this.big, this.run, this.home});

  /// What it is remembered by: a building's word, "#manor" for a home.
  final String key;

  /// As one says it: "castle".
  final String name;

  /// Its picture (life_sheet.dart) and the region it stands in.
  final String pic;
  final Band band;

  /// The biggest news is told.
  final int big;

  /// Where it is: its place in the village's buildings, or a home's first square.
  final int? run, home;

  bool get isHome => key.startsWith('#');
}

/// Something to bring a friend, or to do together.
class NewsGift {
  const NewsGift(this.id, this.label, this.pic, {required this.thanks, required this.after, this.play = false});

  final String id, label, pic;

  /// What the friend says to it, and what is told the next time.
  final List<String> thanks, after;

  /// Something to do rather than something to give.
  final bool play;
}

const kNewsGifts = <NewsGift>[
  NewsGift('flowers', 'Flowers', 'bunch',
      thanks: ['For me? They smell like Sunday!', 'Oh! I will put them in my best boot.', 'So pretty! One has a bee. Hello, bee!'],
      after: ['{b} still has my flowers! They live in a boot.', '{b} sleeps next to the flowers now.']),
  NewsGift('fish', 'A fish', 'fishy',
      thanks: ['A fish! I will call him Steve.', 'Wow. He is looking at me. I love him.', 'A fish! Does he like cuddles?'],
      after: ['{b} named the fish Steve. Steve has a hat now.', '{b} and the fish go for walks. In a bucket.']),
  NewsGift('shell', 'A shell', 'shellet',
      thanks: ['A shell! It says "whoosh". So wise.', 'I can hear the sea in it! And lunch!', 'Ooh, shiny! I will wear it as a hat.'],
      after: ['{b} listens to the shell every night.', '{b} wears the shell as a hat. It suits {him}.']),
  NewsGift('toast', 'Toast', 'toast',
      thanks: ['Toast! Still warm! You are the best.', 'Mmm! Crunch. Thank you. Crunch.', 'You made this? For ME? Crunch!'],
      after: ['{b} wants toast every day now. Oh no.', 'I found {b} teaching a bird to make toast.']),
  NewsGift('carrot', 'A carrot', 'carrot',
      thanks: ['A carrot! It looks like my uncle.', 'Crunchy! Now I can see in the dark.', 'I will plant it! Wait. It is already grown.'],
      after: ['{b} planted the carrot. Now there are nine.', '{b} did not eat the carrot. They are friends.']),
  NewsGift('egg', 'An egg', 'egg',
      thanks: ['An egg! I will sit on it.', 'Is someone in there? Hello?', 'I will keep it warm in my hat!'],
      after: ['The egg opened! {b} is so proud. Cheep!', '{b} still sits on the egg. Shh.']),
  NewsGift('log', 'A log', 'log',
      thanks: ['A log! How did you know?!', 'Finally, a chair that is also a tree!', 'It is perfect. I will never let go.'],
      after: ['{b} painted a face on the log. It is smiling.', '{b} takes the log everywhere. It is heavy.']),
  NewsGift('gem', 'A gem', 'gem',
      thanks: ['So sparkly! I need sunglasses.', 'A gem! I feel like a pirate. Arrr!', 'It winked at me! Did you see?'],
      after: ['{b} looks at the gem and says "ooh". All day.', '{b} hid the gem and forgot where. It is in the soup.']),
];

const kNewsPlays = <NewsGift>[
  NewsGift('picnic', 'A picnic', 'd_picnic',
      play: true,
      thanks: ['Best picnic ever! An ant took my cake.', 'Mmm! Can we do this every day?', 'I brought nine sandwiches. For me.'],
      after: ['{b} and I had a picnic. The ants said thank you.', 'I am still full from the picnic with {b}.']),
  NewsGift('dance', 'A dance', 'b_music',
      play: true,
      thanks: ['Look at my feet go! Wheee!', 'I do not know the steps. That IS my dance!', 'Spin me! Not so fast! Faster!'],
      after: ['{b} and I danced till my shoes fell off.', '{b} is still dancing. Someone tell {him} to stop.']),
];

NewsGift? newsGiftById(String id) => [...kNewsGifts, ...kNewsPlays].where((g) => g.id == id).firstOrNull;

/// What you chose the last time.
class NewsPick {
  const NewsPick({required this.by, this.to, required this.gift, required this.on});

  /// Who asked, for whom (null: they were alone), and what it was.
  final String by;
  final String? to;
  final String gift;
  final String on;

  Map<String, dynamic> toJson() => {'by': by, if (to != null) 'to': to, 'gift': gift, 'on': on};

  static NewsPick? fromJson(Object? raw) => switch (raw) {
        {'by': final String by, 'gift': final String gift, 'on': final String on} =>
          NewsPick(by: by, to: raw['to'] as String?, gift: gift, on: on),
        _ => null,
      };
}

/// What you have been told already. Saved with the villagers (TownNotes).
class NewsMemory {
  const NewsMemory({required this.on, this.teller, this.things = const {}, this.people = const {}, this.words = 0, this.said = const [], this.pick});

  /// The day of the last movie, and who told it.
  final String on;
  final String? teller;

  /// How many of each building and home there were, who lived here, and how
  /// many different words you had spelled.
  final Map<String, int> things;
  final Set<String> people;
  final int words;

  /// The latest lines, so none comes twice in a row.
  final List<int> said;
  final NewsPick? pick;

  NewsMemory picked(NewsPick pick) =>
      NewsMemory(on: on, teller: teller, things: things, people: people, words: words, said: said, pick: pick);

  Map<String, dynamic> toJson() => {
        'on': on,
        if (teller != null) 'teller': teller,
        'things': things,
        'people': people.toList(),
        'words': words,
        if (said.isNotEmpty) 'said': said,
        if (pick != null) 'pick': pick!.toJson(),
      };

  static NewsMemory? fromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return NewsMemory(
        on: raw['on'] as String,
        teller: raw['teller'] as String?,
        things: {for (final e in (raw['things'] as Map).entries) e.key as String: e.value as int},
        people: {for (final p in raw['people'] as List) p as String},
        words: raw['words'] as int,
        said: [for (final s in raw['said'] as List? ?? const []) s as int],
        pick: NewsPick.fromJson(raw['pick']),
      );
    } catch (_) {
      return null;
    }
  }
}

/// What a picture of the movie shows.
enum NewsShot { hello, after, thing, person, word, ask }

class NewsPage {
  const NewsPage(this.shot, this.text, {this.thing, this.other, this.word, this.gift});

  final NewsShot shot;
  final String text;
  final NewsThing? thing;

  /// Who it is about, besides the one telling it.
  final Villager? other;
  final String? word;
  final NewsGift? gift;
}

/// Something [teller] has a speech bubble for: the news, or a story of two of
/// them (story_movies.dart). They wait by building [run] or home [home].
abstract class VillagerTale {
  Villager get teller;
  int? get run;
  int? get home;
}

/// One little movie: a few pictures, the last of them a choice between [two].
class VillageNews implements VillagerTale {
  const VillageNews({required this.teller, required this.pages, required this.two, this.to, this.thing, required this.after});

  @override
  final Villager teller;
  @override
  int? get run => thing?.run;
  @override
  int? get home => thing?.home;
  final List<NewsPage> pages;
  final (NewsGift, NewsGift) two;

  /// Who the choice is for; null: the teller alone.
  final Villager? to;

  /// The newest thing, where they wait for you.
  final NewsThing? thing;

  /// What is remembered once it has been watched.
  final NewsMemory after;

  /// What the friend (or the teller, alone) says to [gift].
  String thanksFor(NewsGift gift) => gift.thanks[(after.on.hashCode ^ teller.id.hashCode).abs() % gift.thanks.length];

  /// [book] once you have watched it and chosen [gift] (null: you left early).
  VillagerBook seen(VillagerBook book, NewsGift? gift) {
    final notes = book.notes;
    if (gift == null) return book.noting(notes.copyWith(news: after));
    return book.noting(notes.copyWith(
      news: after.picked(NewsPick(by: teller.id, to: to?.id, gift: gift.id, on: after.on)),
      pals: to == null ? null : notes.withPals(teller.id, to!.id),
    ));
  }
}

// The same for a line on every phone and every day.
int _mark(String line) {
  var h = 17;
  for (final c in line.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

/// [line] with its holes filled: about [b], at [place], with [word].
String newsLine(String line, {Villager? b, String? place, String? word}) {
  String cap(String s) => s[0].toUpperCase() + s.substring(1);
  return line.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) {
    final value = switch (m[1]!.toLowerCase()) {
      'b' => b?.name,
      'he' => b?.he,
      'him' => b?.him,
      'his' => b?.his,
      'place' => place,
      'word' => word,
      _ => null,
    };
    if (value == null) return '';
    return m[1]![0] == m[1]![0].toUpperCase() ? cap(value) : value;
  });
}

/// The news of the village, or null when not enough has happened, you had some
/// today, or there is nobody to tell it.
///
/// [things] is what stands now, [words] every word you ever spelled, the oldest
/// first, and [busy] whoever waits for your help already (one thing at a time).
VillageNews? villageNews({
  required VillagerBook book,
  required DateTime now,
  required List<NewsThing> things,
  required List<String> words,
  Set<String> busy = const {},
}) {
  final today = dailyDateKey(now), had = book.notes.news;
  if (had != null && had.on.compareTo(today) >= 0) return null;
  final grown = [...book.grownUps];
  if (grown.isEmpty) return null;

  // Who is new, and who knows the village well enough to tell of it.
  final fresh = had == null
      ? [if (book.notes.cameOn == today) grown.last]
      : [for (final v in grown) if (!had.people.contains(v.id)) v];
  final old = [for (final v in grown) if (!fresh.any((f) => f.id == v.id)) v];
  if (old.isEmpty) return null;

  // What is new, the biggest first.
  final count = <String, int>{};
  final newThings = <NewsThing>[];
  for (final t in things) {
    final n = count[t.key] = (count[t.key] ?? 0) + 1;
    if (n > (had?.things[t.key] ?? 0)) newThings.add(t);
  }
  newThings.sort((a, b) => b.big.compareTo(a.big));
  final thing = newThings.firstOrNull, person = had == null ? null : fresh.lastOrNull;
  final newWord = had == null ? null : _wordToTell(words.skip(had.words));
  final pick = had?.pick;
  final pickGift = pick == null ? null : newsGiftById(pick.gift);
  final pickBy = book.byId(pick?.by ?? ''), pickTo = book.byId(pick?.to ?? '');
  final follow = pickGift != null && pickBy != null && pickTo != null;

  // Enough for a movie? Something new, or two small things.
  if (had == null ? thing == null : thing == null && person == null && (newWord == null || !follow)) return null;

  final day = dayNumber(now), rnd = math.Random(day * 7919 + grown.length);
  // Yesterday's asker tells how it went; else whoever is free, in turn.
  final free = [for (final v in old) if (!busy.contains(v.id)) v];
  final of = free.isEmpty ? old : free;
  final others = [for (final v in of) if (v.id != had?.teller) v];
  final usesFollow = follow && (thing == null || person == null) && of.any((v) => v.id == pickBy.id);
  final teller = usesFollow ? pickBy : (others.isEmpty ? of : others)[day % (others.isEmpty ? of : others).length];

  final said = [...?had?.said];
  String say(List<String> lines, {Villager? b, String? place, String? word}) {
    final left = [for (final l in lines) if (!said.contains(_mark(l))) l];
    final line = (left.isEmpty ? lines : left)[rnd.nextInt((left.isEmpty ? lines : left).length)];
    said.add(_mark(line));
    return newsLine(line, b: b, place: place, word: word);
  }

  final pages = <NewsPage>[
    if (had == null) NewsPage(NewsShot.hello, say(kHelloLines)),
    if (usesFollow) NewsPage(NewsShot.after, say(pickGift.after, b: pickTo), other: pickTo, gift: pickGift),
    if (thing != null)
      NewsPage(
        NewsShot.thing,
        say(
          thing.isHome
              ? [...kHomeLines, ...kAnyThingLines]
              : [
                  for (final l in kThingLines[thing.key] ?? const <String>[])
                    if (!said.contains(_mark(l))) l,
                ].ifEmpty(kAnyThingLines),
          place: thing.name,
        ),
        thing: thing,
      ),
    if (person != null) NewsPage(NewsShot.person, say(kPersonLines, b: person), other: person),
  ];
  if (newWord != null && pages.length < 2) {
    pages.add(NewsPage(NewsShot.word, say(kWordLines[newWord.$2]!, word: newWord.$1), word: newWord.$1));
  }

  // The choice: for the new neighbour, else for someone they don't know well
  // yet, a boy for a girl and a girl for a boy first (they may fall in love).
  final around = [for (final v in grown) if (v.id != teller.id && v.id != teller.partner) v];
  int close(Villager v) =>
      (book.notes.arePals(teller.id, v.id) ? 0 : 4) + (v.girl != teller.girl && v.partner == null && teller.partner == null ? 2 : 0);
  Villager? to = person;
  if (to == null && around.isNotEmpty) {
    final best = around.map(close).reduce(math.max);
    final top = [for (final v in around) if (close(v) == best) v];
    to = top[rnd.nextInt(top.length)];
  }
  to ??= book.byId(teller.partner ?? '');
  final play = to == null || (person == null && thing != null && rnd.nextInt(3) == 0);
  final (NewsGift, NewsGift) two;
  final String ask;
  if (play) {
    two = (kNewsPlays[0], kNewsPlays[1]);
    ask = to == null
        ? say(thing == null ? const ['I feel like having fun! What should I do?'] : kPlayAloneAsks, place: thing?.name)
        : say(kPlayAsks, b: to, place: thing?.name);
  } else {
    final gifts = [for (final g in kNewsGifts) if (g.id != pick?.gift) g]..shuffle(rnd);
    // The first choice ever is the easiest one to picture.
    two = had == null ? (kNewsGifts[0], kNewsGifts[1]) : (gifts[0], gifts[1]);
    ask = say(person == null ? kVisitAsks : kWelcomeAsks, b: to);
  }
  pages.add(NewsPage(NewsShot.ask, ask, other: to));

  final most = {...?had?.things};
  for (final e in count.entries) {
    if (e.value > (most[e.key] ?? 0)) most[e.key] = e.value;
  }
  return VillageNews(
    teller: teller,
    pages: pages,
    two: two,
    to: to,
    thing: thing,
    after: NewsMemory(
      on: today,
      teller: teller.id,
      things: most,
      people: {for (final v in book.villagers) v.id},
      words: words.length,
      said: said.length > 30 ? said.sublist(said.length - 30) : said,
    ),
  );
}

extension<T> on List<T> {
  List<T> ifEmpty(List<T> other) => isEmpty ? other : this;
}

// The newest word worth a picture: something to eat, an animal, a plant,
// something that moves, or a long one.
(String, String)? _wordToTell(Iterable<String> words) {
  for (final w in words.toList().reversed) {
    final word = w.toUpperCase();
    if (word.length < 3 || word.length > 10) continue;
    for (final topic in const ['food', 'animals', 'plants', 'move']) {
      if (topic == 'move' && !kRideWords.contains(word.toLowerCase())) continue;
      if (topicById(topic).words.contains(word)) return (word, topic);
    }
    if (word.length >= 7) return (word, 'long');
  }
  return null;
}
