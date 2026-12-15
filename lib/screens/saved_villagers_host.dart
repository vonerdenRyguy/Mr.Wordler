import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../explore/island_map.dart';
import '../settings/word_level.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../villagers/village_book.dart';
import '../villagers/wish.dart';
import 'villagers_screens.dart';

import '../villagers/villager_look.dart' show ownVillagerHarbor;

/// Lets the Villager Album open straight from Home, without opening the
/// village first: the villagers are read from the saved village and a rename
/// or a different wish is written back to it.
class SavedVillagersHost implements VillagerHost, VillagerHomes {
  SavedVillagersHost({
    required VillageSaveData save,
    required this.level,
    required this.context,
    required this.onFind,
  })  : _save = (() {
          ownVillagerHarbor = save.planetSlot ?? 0;
          return save;
        })(),
        _map = IslandMap.letterra(seed: save.mapSeed, slot: save.planetSlot ?? 0),
        _book = ValueNotifier(save.villagers),
        _cells = {
          for (final v in migrateVillageSave(save, rackSize: 10, planetSlot: save.planetSlot ?? 0).villagers.villagers) v.id: v.cell,
        };

  VillageSaveData _save;
  final WordLevel level;
  final BuildContext context;

  /// Opens the village centred on a board cell (the cell as the village shows it).
  final void Function(int cell) onFind;
  final IslandMap _map;
  final ValueNotifier<VillagerBook> _book;
  final Map<String, int> _cells;

  // Which homes stand now is only known inside the village.
  @override
  String? homeLine(String id) => null;

  @override
  List<int> get homesSoFar => _save.homesPaid ?? const [];

  @override
  ValueListenable<VillagerBook> get villagerBook => _book;

  @override
  WordLevel get wordLevel => level;

  @override
  IslandMap get islandMap => _map;

  void _set(VillagerBook book) {
    _book.value = book;
    _save = _save.copyWith(villagers: book);
    unawaited(VillageSaveController().save(_save));
  }

  @override
  void renameVillager(String id, String name) => _set(_book.value.rename(id, name));

  @override
  void differentWish(String id) {
    final v = _book.value.byId(id);
    if (v == null || v.wish == null) return;
    _set(_book.value.swapWish(id, chooseWish(level, math.Random(), previous: v.wish)));
  }

  @override
  void findVillager(String id) {
    final cell = _cells[id] ?? _book.value.byId(id)?.cell;
    if (cell != null) onFind(cell);
  }

  @override
  void openVillagerCard(String id) => showVillagerCard(context, this, id);
}
