// Movies about two villagers: which one there is, what your choice does, and
// the house they ask for (spec-45 part 2).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/village/house_plot.dart';
import 'package:namer_app/village/magic_word.dart' show kMagicWords;
import 'package:namer_app/villagers/catch_up.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/story_lines.dart';
import 'package:namer_app/villagers/story_movies.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/villagers/village_book.dart';

const _at = 455 * kPlanetBoard + 250;

Villager who(String id, {int cell = _at, bool? girl}) =>
    Villager(id: id, name: id.toUpperCase(), cell: cell, hearts: 3, girl: girl ?? id == 'v2');
BlockHome home(int row, int rows, int cols, {int col = 250}) =>
    BlockHome(cell: row * kPlanetBoard + col, rows: rows, cols: cols);

void main() {
  final day = DateTime(2026, 12, 30);
  DateTime later(int days) => DateTime(2026, 12, 30 + days);
  final cot = home(455, 2, 2), far = home(470, 2, 2), long = home(480, 2, 3);
  final two = VillagerBook([who('v1'), who('v2', cell: 471 * kPlanetBoard + 250)]);
  VillagerBook again(VillagerBook b) => VillagerBook.fromJson(b.toJson());
  StoryTale? tale(VillagerBook book, List<BlockHome> homes, DateTime now) =>
      storyTale(book: book, now: now, homes: homes, livesIn: book.homesIn(homes));
  VillagerBook dated(VillagerBook book) =>
      book.begin(const TownStory(a: 'v1', b: 'v2', need: kDates, steps: kDates, told: kDates, on: '2026-12-29'));

  test('"Shall I ask?": yes starts the dates, not yet asks another day', () {
    final ask = tale(two, [cot], day)!;
    expect(ask.kind, TaleKind.ask);
    expect(ask.seen(two, 'yes').story!.need, kDates);
    for (final left in ['no', null]) {
      final book = again(ask.seen(two, left));
      expect(book.story, isNull);
      expect(tale(book, [cot], day), isNull);
      expect(tale(book, [cot], later(1))!.kind, TaleKind.ask);
    }
  });

  test('the big question comes the day after the last date, and they live in the house you pick', () {
    expect(tale(dated(two), [cot, far], DateTime(2026, 12, 29)), isNull);
    final move = tale(dated(two), [cot, far], day)!;
    expect(move.kind, TaleKind.moveIn);
    final movie = move.movie();
    expect([movie.two!.$1.label, movie.two!.$2.label], ["V1's house", "V2's house"]);
    for (final (choice, at) in [('home0', cot), ('home1', far), (null, cot)]) {
      final book = again(move.seen(dated(two), choice));
      expect(book.story, isNull);
      expect(book.byId('v1')!.partner, 'v2');
      final lives = book.homesIn([cot, far]);
      expect([lives['v1'], lives['v2']], [at, at], reason: '$choice');
    }
    // One house: nothing to pick.
    expect(tale(dated(two), [cot], day)!.movie().two, isNull);
  });

  test('no house for two: they ask for one, and move in when it stands', () {
    final need = tale(dated(two), [], day)!;
    expect((need.kind, need.need), (TaleKind.needHouse, HomeKind.cottage));
    var book = again(need.seen(dated(two), 'later', plot: far));
    expect(book.notes.want!.plot, far);
    expect(tale(book, [], later(5)), isNull, reason: 'asked once');
    final got = tale(book, [cot], later(5))!;
    expect(got.kind, TaleKind.gotHouse);
    book = again(got.seen(book, null));
    expect(book.notes.want, isNull);
    expect(book.story, isNull);
    expect(book.homesIn([cot])['v2'], cot);
  });

  test('a cottage is too small for a child: the bigger house, then getting ready, then the little one', () {
    var book = two.pair('v1', 'v2', day).settleIn('v1', 'v2', cot);
    final need = tale(book, [cot, far], day)!;
    expect((need.kind, need.need, need.small), (TaleKind.needHouse, HomeKind.longhouse, cot));
    book = again(need.seen(book, 'build'));
    // Their own house grew, with the same first square.
    final grown = home(455, 2, 3);
    final got = tale(book, [grown, far], later(1))!;
    expect(got.homes, [grown]);
    // "Not yet": they keep the house and ask another day.
    final wait = got.seen(book, 'no');
    expect(wait.story, isNull);
    expect(tale(wait, [grown], later(2))!.kind, TaleKind.nest);
    book = again(got.seen(book, 'yes'));
    expect((book.story!.kid, book.story!.need), (true, kNestDays.first));
    for (var d = 1; d <= kNestDays.first; d++) {
      expect(tale(book, [grown, far], later(d)), isNull);
      book = book.thank('v1', later(d)).book.told();
    }
    final little = tale(book, [grown, far], later(8))!;
    expect(little.kind, TaleKind.littleOne);
    book = again(little.seen(book, null));
    final kid = book.kids.single;
    expect(kid.girl, little.baby!.girl);
    // They sleep at home, though a house stands empty.
    expect(book.homesIn([grown, far])[kid.id], grown);
    // The next one needs a manor.
    expect(tale(book, [grown, far], later(9))!.need, HomeKind.manor);
  });

  test('someone else in the house leaves no room', () {
    final book = VillagerBook([who('v1'), who('v2'), who('v3', girl: false)]);
    final lives = {'v1': cot, 'v3': cot, 'v2': far};
    expect(book.fits(cot, 'v1', 'v2', lives), isFalse);
    expect(book.fits(far, 'v1', 'v2', lives), isTrue);
    expect(book.fits(long, 'v1', 'v2', lives, kid: true), isTrue);
  });

  test('the new house goes to the couple who asked, not to a neighbour without a home', () {
    // (Someone without a home, who moved in before them.)
    var book = VillagerBook([who('v3', girl: false), who('v1'), who('v2'), who('v4', girl: false)])
        .pair('v1', 'v2', day)
        .settleIn('v1', 'v2', cot);
    final need = tale(book, [cot], day)!;
    expect(need.kind, TaleKind.needHouse);
    book = again(need.seen(book, 'build'));
    // Nothing changes until it stands.
    expect(book.homesIn([cot])['v1'], cot);
    final got = tale(book, [cot, long], later(1))!;
    expect((got.kind, got.homes.single), (TaleKind.gotHouse, long));
    book = again(got.seen(book, 'yes'));
    final lives = book.homesIn([cot, long]);
    expect([lives['v1'], lives['v2']], [long, long]);
    // Their old house is free for the others.
    expect([lives['v3'], lives['v4']], [cot, cot]);
  });

  test('older villages: everyone stays where they were', () {
    final book = two.pair('v1', 'v2', day).addKid(kidId(0, 'v1', 'v2'), 'Dot', day);
    final lives = book.homesIn([cot, far]);
    expect(lives['v1'], cot);
    expect(lives[book.kids.single.id], far);
  });

  test('every line is whole and short, and each day has two different things to do', () {
    NewsThing place(String w) => NewsThing(key: w, name: w.toLowerCase(), pic: w.toLowerCase(), band: Band.meadow, big: 1);
    final places = [for (final m in kMagicWords) place(m.word)];
    expect(kPlaceLines.keys.toSet(), containsAll({for (final m in kMagicWords) m.word}));
    void check(StoryMovie m) {
      final pages = [...m.pages, if (m.two case (final x, final y)) ...[...m.after!(x), ...m.after!(y)]];
      if (m.two case (final x, final y)) expect(x.id, isNot(y.id));
      for (final p in pages) {
        expect(p.text, isNot(contains('{')));
        expect(p.text.split(' ').length, lessThanOrEqualTo(12), reason: p.text);
        expect(p.text.trim(), isNotEmpty);
      }
    }

    for (var d = 0; d < 12; d++) {
      for (final homes in [<BlockHome>[], [cot], [cot, far], [long]]) {
        for (final book in [
          two,
          dated(two),
          two.pair('v1', 'v2', day),
          two.begin(const TownStory(a: 'v1', b: 'v2', kid: true, need: 7, steps: 7, told: 7, on: '2026-12-01')),
        ]) {
          if (tale(book, homes, later(d)) case final t?) {
            check(t.movie());
            check(t.movie(plot: true));
          }
        }
      }
      for (final kid in [false, true]) {
        for (var n = 1; n <= (kid ? 10 : 5); n++) {
          for (final at in [places, places.take(1).toList(), <NewsThing>[]]) {
            check(stepMovie(TownStory(a: 'v1', b: 'v2', kid: kid, need: kid ? 10 : 5, steps: n), two.byId('v1')!, two.byId('v2')!,
                later(d), places: at, band: Band.meadow));
          }
        }
      }
    }
  });

  group('a spot for the bigger house', () {
    final words = {for (final l in File('assets/words/words.txt').readAsLinesSync()) l.trim()};
    List<String?> board(Map<(int, int), String> rows) {
      final b = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
      for (final e in rows.entries) {
        for (var i = 0; i < e.value.length; i++) {
          b[e.key.$1 * kPlanetBoard + e.key.$2 + i] = e.value[i];
        }
      }
      return b;
    }

    for (final turn in [0, 1, 2, 3]) {
      test('next to letters, and real words fill it (turn $turn)', () {
        // A square that reads the same both ways: "to" over "on".
        final b = turn == 2 ? board({(455, 250): 'NO', (456, 250): 'OT'}) : board({(455, 250): 'TO', (456, 250): 'ON'});
        final plot = housePlot(board: b, words: words, kind: HomeKind.longhouse, near: _at, open: (_) => true, turn: turn)!;
        expect(plot.rows * plot.cols, 6);
        expect(plot.cells.where((i) => b[i] != null), isNotEmpty);
        // Some letters really do it.
        final empty = [for (final i in plot.cells) if (b[i] == null) i];
        var found = false;
        void fill(int n) {
          if (found) return;
          if (n == empty.length) {
            found = letterLines(b, kPlanetBoard).every((l) => words.contains(runInTurn(b, l.cells, l.isRow, turn).word.toLowerCase()));
            return;
          }
          for (final l in 'EAOISTRNLDHUCMPYGBWFKV'.split('')) {
            b[empty[n]] = l;
            fill(n + 1);
            if (found) return;
          }
          b[empty[n]] = null;
        }

        if (empty.length <= 2) {
          fill(0);
          expect(found, isTrue);
        }
      });
    }

    test('real villages always have a spot, never on closed ground or over a neighbour', () {
      final real = jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
      for (final MapEntry(key: name, value: letters) in real.entries) {
        final b = board({});
        for (final MapEntry(:key, :value) in (letters as Map<String, dynamic>).entries) {
          b[int.parse(key)] = value as String;
        }
        final near = int.parse(letters.keys.first);
        for (final kind in HomeKind.values.take(3)) {
          final plot = housePlot(board: b, words: words, kind: kind, near: near, open: (_) => true);
          expect(plot, isNotNull, reason: '$name ${kind.name}');
          expect(plot!.kind, kind);
          final other = housePlot(board: b, words: words, kind: kind, near: near, open: (_) => true, avoid: {...plot.cells});
          expect(other?.cells.any(plot.contains) ?? false, isFalse);
        }
        expect(housePlot(board: b, words: words, kind: HomeKind.cottage, near: near, open: (_) => false), isNull);
      }
      expect(housePlot(board: board({}), words: words, kind: HomeKind.cottage, near: _at, open: (_) => true), isNull);
    });
  });
}
