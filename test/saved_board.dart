import 'package:namer_app/village/village_save.dart';

/// The board in a saved village, whichever way that save wrote it down.
List<String?> savedBoard(Map<String, dynamic> save) => VillageSaveData.fromJson(save).boardCells;
