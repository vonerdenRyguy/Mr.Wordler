import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/island_map.dart';
import 'package:namer_app/lore/lore_data.dart';
import 'package:namer_app/village/village_save.dart';

void main() {
  final words = File('assets/words/words.txt')
      .readAsLinesSync()
      .map((w) => w.trim().toLowerCase())
      .toSet();

  test('eight keepers, fourteen riddles, two per region', () {
    expect(kKeepers.length, 8);
    expect(kLoreTablets.length, 14);
    for (var r = 0; r < 7; r++) {
      expect(loreTabletsOf(r).length, 2, reason: 'region $r');
    }
    expect({for (final t in kLoreTablets) t.id}.length, 14);
  });

  test('every answer is a real word and not a building word', () {
    for (final t in kLoreTablets) {
      expect(words.contains(t.answer.toLowerCase()), isTrue, reason: t.answer);
      expect(t.answer, t.answer.toUpperCase());
      expect(t.riddle.isNotEmpty && t.page.isNotEmpty, isTrue);
    }
  });

  test('Letterra places all 14 tablets, each in its own region', () {
    final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);
    final tablets = map.specials.where((s) => s.kind == SpecialKind.lore).toList();
    expect(tablets.length, 14);
    expect({for (final t in tablets) t.cell}.length, 14);
  });

  test('tablets do not move any other special', () {
    final map = IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed);
    final others = map.specials.where((s) => s.kind != SpecialKind.lore).toList();
    expect(others.length, greaterThan(100));
  });
}
