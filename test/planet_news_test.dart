import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/villagers/planet_news.dart';
import 'package:namer_app/villagers/planet_news_phone.dart';
import 'package:namer_app/villagers/planet_news_stories.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_helpers.dart';

// Planet News (spec-46): what goes into a show, and one story with everybody's
// votes for the whole family.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Villager v(String id, String name) => Villager(id: id, name: name, cell: 1);
  VillagerBook book([PlanetNewsMemory? show, int people = 4]) => VillagerBook(
        [v('v1', 'Otto'), v('v2', 'Nova'), v('v4', 'Tilly'), v('v5', 'Finn')].take(people).toList(),
        TownNotes(show: show),
      );
  final sunday = DateTime(2027, 1, 3);
  const mine = NewsPlace(id: 'me', name: 'Ryan', slot: 0, me: true, buildings: [(word: 'WELL', cells: [1, 2, 3, 4])], words: ['WELL', 'EGG'], cleared: 40);
  const max = NewsPlace(id: 'max', name: 'Max', slot: 1, buildings: [(word: 'BARN', cells: [9, 10, 11, 12])], words: ['BARN', 'SOUP'], cleared: 9);

  test('a show runs from Saturday to Friday', () {
    expect(newsSaturday(DateTime(2027, 1, 2)), '2027-01-02');
    expect(newsSaturday(DateTime(2027, 1, 8, 23)), '2027-01-02');
    expect(newsSaturday(DateTime(2027, 1, 9)), '2027-01-09');
    expect(newsSaturday(DateTime(2027, 1, 1)), '2026-12-26');
  });

  test('it needs three villagers, and is on once a week', () {
    expect(planetNews(book: book(null, 2), now: sunday, places: const [mine]), isNull);
    final news = planetNews(book: book(), now: sunday, places: const [mine])!;
    final seen = news.seen(news.week.voting('me', 'a'));
    expect(planetNews(book: book(seen), now: sunday, places: const [mine]), isNull);
    expect(planetNews(book: book(seen), now: DateTime(2027, 1, 9), places: const [mine]), isNotNull);
    // Left halfway, it is still on.
    expect(planetNews(book: book(const PlanetNewsMemory().leaving('2027-01-02')), now: sunday, places: const [mine]), isNotNull);
  });

  test('the camera flies to what the family built, theirs first, and only to what is new', () {
    List<String?> visits(PlanetNews news) => [for (final p in news.pages) if (p.shot == PlanetShot.visit) p.visit?.word];
    final first = planetNews(book: book(), now: sunday, places: const [mine, max])!;
    expect(visits(first), ['BARN', 'WELL']);
    expect(first.pages.where((p) => p.shot == PlanetShot.visit).first.strip, "MAX'S NEW BARN");
    final later = planetNews(book: book(first.seen(first.week.voting('me', 'a'))), now: DateTime(2027, 1, 9), places: const [mine, max])!;
    expect(visits(later), isEmpty);
    expect(later.week.story, isNot(first.week.story));
  });

  test('no line has a hole left in it, whatever the story', () {
    for (final s in kNewsStories) {
      for (final (who, word) in const [('me', 'EGG'), ('max', 'BARN')]) {
        final news = planetNews(
            book: book(), now: sunday, places: const [mine, max], week: NewsWeek(on: '2027-01-02', story: s.id, word: s.id == 'nothing' ? '' : word, who: who))!;
        expect(news.fresh, isFalse);
        for (final p in [...news.pages, for (final e in ['a', 'b']) news.bye(news.week.voting('me', e), e)]) {
          expect('${p.text} ${p.strip}', isNot(matches(RegExp(r'[{}]|  '))), reason: s.id);
          expect(p.text.trim(), isNotEmpty);
        }
      }
    }
  });

  test('votes: the one that leads stands, a tie gives both', () {
    var week = const NewsWeek(on: '2027-01-02', story: 'food', word: 'EGG', who: 'max');
    expect(week.stays, isEmpty);
    week = week.voting('a', 'a');
    expect([for (final s in week.stays) s.end], ['a']);
    week = week.voting('b', 'b');
    expect([for (final s in week.stays) s.end], ['a', 'b']);
    week = week.voting('c', 'b');
    expect([for (final s in week.stays) s.end], ['b']);
    expect(week.stays.single.said, 'The hen still has the egg.');
  });

  test('what you remember survives saving, and nonsense is no crash', () {
    final news = planetNews(book: book(), now: sunday, places: const [mine, max])!;
    final memory = news.seen(news.week.voting('me', 'b'), unsent: news.week.voting('me', 'b'));
    final notes = TownNotes.fromJson(jsonDecode(jsonEncode(TownNotes(show: memory).toJson())));
    expect(jsonEncode(notes.show!.toJson()), jsonEncode(memory.toJson()));
    expect(notes.show!.unsent!.votes, {'me': 'b'});
    expect(PlanetNewsMemory.fromJson({'seen': 3}), isNull);
    expect(NewsWeek.fromJson('2027-01-02', {'story': 'gone', 'word': 'EGG', 'who': 'x', 'votes': {}}), isNull);
    expect(NewsWeek.fromJson('2027-01-02', {'story': 'food', 'word': 'egg!', 'who': 'x', 'votes': {}}), isNull);
  });

  test('on one phone the players share the story and each votes once', () async {
    SharedPreferences.setMockInitialValues({});
    final phone = PhoneNewsController();
    const week = NewsWeek(on: '2027-01-02', story: 'food', word: 'EGG', who: 'p1');
    expect((await phone.claim(week)).word, 'EGG');
    expect((await phone.claim(const NewsWeek(on: '2027-01-02', story: 'nothing'))).story, 'food');
    await phone.vote(week, 'p1', 'a');
    await phone.vote(week, 'p1', 'b');
    await phone.vote(week, 'p2', 'b');
    final again = PhoneNewsController();
    await again.ready;
    expect(again.debugState!.votes, {'p1': 'a', 'p2': 'b'});
    expect((await again.claim(const NewsWeek(on: '2027-01-09', story: 'nothing'))).story, 'nothing');
  });

  group('online', () {
    late FakeFamily f;
    final saturday = newsSaturday(DateTime.now());

    Future<ProviderContainer> phone(int i) async {
      SharedPreferences.setMockInitialValues(savedMember(f, f.members[i], neighboursSeen: true));
      final app = ProviderContainer(overrides: [familyBackendFactoryProvider.overrideWithValue((id) async => f.members[i])]);
      addTearDown(app.dispose);
      app.read(familyOnlineProvider);
      await settle();
      app.read(familyOnlineProvider.notifier).watchToday();
      await settle();
      return app;
    }

    test('the first to watch picks the story; the others get it, and see the votes', () async {
      f = await fakeFamily(2);
      final nana = await phone(0), leo = await phone(1);
      FamilyOnlineController on(ProviderContainer app) => app.read(familyOnlineProvider.notifier);
      final egg = NewsWeek(on: saturday, story: 'food', word: 'EGG', who: f.uid(0));
      final other = NewsWeek(on: saturday, story: 'nothing');
      expect((await on(nana).claimNews(egg))!.story, 'food');
      final got = (await on(leo).claimNews(other))!;
      expect((got.story, got.word), ('food', 'EGG'));
      expect((await on(nana).voteNews(egg, 'a'))!.votes, {f.uid(0): 'a'});
      expect((await on(leo).voteNews(got, 'b'))!.votes, {f.uid(0): 'a', f.uid(1): 'b'});
      await settle();
      expect(nana.read(familyOnlineProvider).news!.leading, ['a', 'b']);
      // Once is once; a vote for another story doesn't count.
      expect((await on(leo).voteNews(got, 'a'))!.votes[f.uid(1)], 'b');
      expect((await on(nana).voteNews(other, 'b'))!.votes.length, 2);
    });
  });
}
