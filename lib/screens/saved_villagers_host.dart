import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../explore/island_map.dart';
import '../settings/word_level.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../villagers/village_book.dart';
import 'villagers_screens.dart';

import '../villagers/villager_scenes.dart' show TownNews;
import '../villagers/villager_look.dart' show ownVillagerHarbor, setVillagerLooks;

/// Lets the Villager Album open straight from Home, without opening the
/// village first: the villagers are read from the saved village and a rename
/// is written back to it.
class SavedVillagersHost implements VillagerHost, VillagerHomes, VillagerNews, VillagerHelp {
  SavedVillagersHost({
    required VillageSaveData save,
    required this.level,
    required this.context,
    required this.onFind,
    required this.onHelp,
  })  : _save = (() {
          ownVillagerHarbor = save.planetSlot ?? 0;
          setVillagerLooks(save.villagers.looks);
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

  /// Opens the village with what a villager needs help with.
  final void Function(String id) onHelp;
  final IslandMap _map;
  final ValueNotifier<VillagerBook> _book;
  final Map<String, int> _cells;

  // Which homes stand now is only known inside the village.
  @override
  String? homeLine(String id) => null;

  @override
  late final TownNews townNews = TownNews(spelled: _save.everWords);

  @override
  List<int> get homesSoFar => _save.homesPaid ?? const [];

  @override
  ValueListenable<VillagerBook> get villagerBook => _book;

  @override
  WordLevel get wordLevel => level;

  @override
  IslandMap get islandMap => _map;

  void _set(VillagerBook book) {
    setVillagerLooks(book.looks);
    _book.value = book;
    _save = _save.copyWith(villagers: book);
    unawaited(VillageSaveController().save(_save));
  }

  @override
  void renameVillager(String id, String name, {bool? girl}) {
    final book = _book.value.rename(id, name);
    _set(girl == null ? book : book.turn(id, girl: girl));
  }

  @override
  void dressVillager(String id, String look) => _set(_book.value.dress(id, look));

  @override
  void findVillager(String id) {
    final cell = _cells[id] ?? _book.value.byId(id)?.cell;
    if (cell != null) onFind(cell);
  }

  @override
  Future<void> helpVillager(String id) async => onHelp(id);

  @override
  void spellFor(String id) => findVillager(id);

  @override
  void buildHouse() {
    final want = _book.value.notes.want, plot = want?.plot;
    if (plot != null) return onFind(plot.cells[plot.cells.length ~/ 2]);
    if (want != null) findVillager(want.a);
  }

  @override
  void openVillagerCard(String id) => showVillagerCard(context, this, id);
}
