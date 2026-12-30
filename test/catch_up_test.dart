// Boys and girls, and the little movies villagers tell the news with (spec-45).
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/villagers/catch_up.dart';
import 'package:namer_app/villagers/catch_up_lines.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/villager_look.dart';
import 'package:namer_app/villagers/villager_names.dart';

final day = DateTime(2026, 12, 29, 12);
Villager boy(String id, {int hearts = 0, String? name}) => Villager(id: id, name: name ?? id.toUpperCase(), cell: 1, hearts: hearts, girl: false);
Villager girl(String id, {int hearts = 0, String? name}) => Villager(id: id, name: name ?? id.toUpperCase(), cell: 1, hearts: hearts, girl: true);
NewsThing thing(String word, {int big = 10}) =>
    NewsThing(key: word, name: word.toLowerCase(), pic: word.toLowerCase(), band: Band.meadow, big: big);

void main() {
  group('boys and girls', () {
    test('about as many of each on every harbor, with hair to match', () {
      for (var h = 0; h < 8; h++) {
        final girls = [for (var i = 0; i < 20; i++) bornGirl('v$i', harbor: h)].where((g) => g).length;
        expect(girls, 10, reason: 'harbor $h');
      }
      for (var i = 0; i < 20; i++) {
        final hair = VillagerLook.of('v$i', harbor: 0).hair;
        const hers = {VillagerHair.long, VillagerHair.bun, VillagerHair.pigtails, VillagerHair.bow};
        expect(hers.contains(hair), bornGirl('v$i', harbor: 0));
      }
    });

    test('ready names are for a boy or for a girl, never both', () {
      expect(kGirlNames.toSet().intersection(kBoyNames.toSet()), isEmpty);
      expect(nameChoicesFor('v3', girl: true).every(kGirlNames.contains), isTrue);
      expect(nameChoicesFor('v3', girl: false).every(kBoyNames.contains), isTrue);
    });

    test('only a boy and a girl go on dates, on any day', () {
      final boys = VillagerBook([boy('v1', hearts: 5), boy('v2', hearts: 5), boy('v3', hearts: 5)]);
      final mixed = VillagerBook([boy('v1', hearts: 5), boy('v2', hearts: 5), girl('v3', hearts: 5), girl('v4', hearts: 4), girl('v5', hearts: 1)]);
      final seen = <String>{};
      for (var d = 0; d < 30; d++) {
        final now = day.add(Duration(days: d));
        expect(boys.nextCouple(now), isNull);
        final (a, b) = mixed.nextCouple(now)!;
        expect(a.girl, isNot(b.girl));
        seen.add(({a.id, b.id}.toList()..sort()).join());
      }
      expect(seen, {'v1v3', 'v1v4', 'v2v3', 'v2v4'});
    });

    test('two you made friends go on a date first', () {
      final book = VillagerBook([boy('v1', hearts: 5), boy('v2', hearts: 5), girl('v3', hearts: 5), girl('v4', hearts: 4)]);
      final close = book.noting(book.notes.copyWith(pals: book.notes.withPals('v4', 'v2')));
      for (var d = 0; d < 6; d++) {
        final (a, b) = close.nextCouple(day.add(Duration(days: d)))!;
        expect({a.id, b.id}, {'v2', 'v4'});
      }
    });

    test('an older village: everyone looks the same, couples are a boy and a girl, once and for all', () {
      final raw = [
        for (final (id, name, partner) in const [('v1', 'Otto', 'v2'), ('v2', 'Finn', 'v1'), ('v3', 'Captain Zed', null), ('v4', 'Mabel', null), ('v5', 'Zz', 'v6'), ('v6', 'Rosie', 'v5')])
          {'id': id, 'name': name, 'cell': 1, 'hearts': 3, if (partner != null) 'partner': partner},
      ];
      final book = VillagerBook.fromJson(raw);
      expect(book.byId('v1')!.girl, isNot(book.byId('v2')!.girl));
      expect(book.byId('v1')!.partner, 'v2');
      expect(book.byId('v4')!.girl, isTrue);
      expect((book.byId('v5')!.girl, book.byId('v6')!.girl), (false, true));
      for (final v in book.villagers) {
        expect(v.known, isTrue);
        expect(v.look, VillagerLook.before(v.id, harbor: 0).key);
      }
      final again = VillagerBook.fromJson(book.toJson());
      expect([for (final v in again.villagers) (v.girl, v.look)], [for (final v in book.villagers) (v.girl, v.look)]);
    });

    test('a boy and a girl: a second child is the other of the first', () {
      expect(bornGirl('k0-v1-v2'), isNot(bornGirl('k1-v1-v2')));
    });
  });

  group('the news', () {
    VillageNews? news(VillagerBook book, {DateTime? now, List<NewsThing> things = const [], List<String> words = const [], Set<String> busy = const {}}) =>
        villageNews(book: book, now: now ?? day, things: things, words: words, busy: busy);
    final two = VillagerBook([boy('v1', name: 'Otto'), girl('v2', name: 'Nova')]);

    test('the first one says how it works, shows the biggest thing and ends with a choice', () {
      final n = news(two, things: [thing('HUT', big: 1), thing('CASTLE', big: 25), thing('MILL', big: 9)])!;
      expect([for (final p in n.pages) p.shot], [NewsShot.hello, NewsShot.thing, NewsShot.ask]);
      expect(n.pages[1].thing!.key, 'CASTLE');
      expect(n.pages[1].text, contains('castle').or(contains('CASTLE')));
      expect(n.to, isNotNull);
      expect((n.two.$1.id, n.two.$2.id), ('flowers', 'fish'));
    });

    test('nothing to tell: no movie', () {
      expect(news(two), isNull);
      expect(news(const VillagerBook(), things: [thing('HUT')]), isNull);
      // Whoever came today doesn't know the village yet.
      final first = VillagerBook([boy('v1')]).came('v1', day);
      expect(news(first, things: [thing('HUT')]), isNull);
      expect(news(first, now: day.add(const Duration(days: 1)), things: [thing('HUT')]), isNotNull);
    });

    test('one a day, and only when something is new', () {
      final things = [thing('HUT')];
      final n = news(two, things: things, words: ['HUT'])!;
      final book = VillagerBook.fromJson(n.seen(two, n.two.$1).toJson());
      expect(book.notes.arePals('v1', 'v2'), isTrue);
      expect(book.notes.palOf('v1'), 'v2');
      expect(news(book, things: [...things, thing('MILL')]), isNull, reason: 'the same day');
      final next = day.add(const Duration(days: 1));
      expect(news(book, now: next, things: things, words: ['HUT']), isNull);
      // Taken down and built again is no news; a second one is.
      expect(news(book, now: next, things: [thing('HUT'), thing('HUT')]), isNotNull);
      // How the present went, and a word you spelled, are enough together.
      final small = news(book, now: next, things: things, words: ['HUT', 'XYZ', 'PIE'])!;
      expect([for (final p in small.pages) p.shot], [NewsShot.after, NewsShot.word, NewsShot.ask]);
      expect(small.pages[1].word, 'PIE');
      expect(small.teller.id, n.teller.id);
    });

    test('someone new is told of, and is who the present is for', () {
      final n = news(two, things: [thing('HUT')])!;
      final book = n.seen(two, null).moveIn(boy('v7', name: 'Gus'));
      final m = news(book, now: day.add(const Duration(days: 1)), things: [thing('HUT')])!;
      expect([for (final p in m.pages) p.shot], [NewsShot.person, NewsShot.ask]);
      expect(m.pages.first.text, contains('Gus'));
      expect(m.to!.id, 'v7');
      expect(m.teller.id, isNot('v7'));
    });

    test('whoever waits for your help does not also have news', () {
      expect(news(two, things: [thing('HUT')], busy: {'v1'})!.teller.id, 'v2');
      expect(news(two, things: [thing('HUT')], busy: {'v2'})!.teller.id, 'v1');
    });

    test('all alone they still have a choice', () {
      final n = news(VillagerBook([boy('v1')]), things: [thing('HUT')])!;
      expect(n.to, isNull);
      expect(n.two.$1.play, isTrue);
      expect(n.seen(VillagerBook([boy('v1')]), n.two.$2).notes.news!.pick!.gift, 'dance');
    });

    test('a hundred days of news: lines are whole, short, and never twice in a row', () {
      var book = VillagerBook([boy('v1', name: 'Bartholomew'), girl('v2', name: 'Nova'), boy('v3', name: 'Gus'), girl('v4', name: 'Tilly')]);
      final things = <NewsThing>[], words = <String>[];
      var last = '', movies = 0;
      for (var d = 0; d < 100; d++) {
        final w = kMagicWords[d % kMagicWords.length].word;
        things.add(thing(w, big: d));
        words.add(const ['PIE', 'DOG', 'ROSE', 'TRAIN', 'WONDERFUL'][d % 5]);
        final n = news(book, now: day.add(Duration(days: d)), things: things, words: words);
        if (n == null) continue;
        movies++;
        expect(n.pages.length, lessThanOrEqualTo(3));
        expect(n.pages.last.shot, NewsShot.ask);
        expect(n.two.$1.id, isNot(n.two.$2.id));
        for (final p in n.pages) {
          expect(p.text, isNot(contains('{')));
          expect(p.text, isNot(contains('  ')));
          expect(p.text.split(' ').length, lessThanOrEqualTo(14), reason: p.text);
          expect(p.text, isNot(last));
          last = p.text;
        }
        book = n.seen(book, d.isEven ? n.two.$1 : n.two.$2);
      }
      expect(movies, 100);
    });

    test('every building has lines of its own, all short', () {
      for (final m in kMagicWords) {
        expect(kThingLines[m.word], isNotNull, reason: m.word);
      }
      for (final l in [
        ...kHelloLines, for (final t in kThingLines.values) ...t, ...kAnyThingLines, ...kHomeLines, ...kPersonLines, //
        ...kWelcomeAsks, ...kVisitAsks, ...kPlayAsks, ...kPlayAloneAsks, for (final t in kWordLines.values) ...t,
        for (final g in [...kNewsGifts, ...kNewsPlays]) ...[...g.thanks, ...g.after],
      ]) {
        expect(l.split(' ').length, lessThanOrEqualTo(13), reason: l);
      }
    });
  });
}

extension on Matcher {
  Matcher or(Matcher other) => anyOf(this, other);
}
