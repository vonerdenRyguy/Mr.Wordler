import '../letterra/planet.dart';

// spec-19: everyone in an online family has their own harbor, saved on the
// server as families/{fid}/planet/slots (uid -> slot) and only ever changed in
// a transaction.

/// One person per harbor: a family holds at most this many.
const int kFamilySize = kHarborSlots;

/// The family already has a person for every harbor.
class FamilyFull implements Exception {
  const FamilyFull();

  @override
  String toString() => 'This family is full';
}

/// The harbor [uid] should take, given who holds what in [slots] and the
/// family's members in the order they joined: the one they already hold, else
/// the one for their place in the family (neighbours first, see [kSlotOrder]),
/// else the first free one. Null when every harbor is taken.
int? slotToClaim(Map<String, int> slots, {required String uid, required List<String> joinOrder}) {
  final mine = slots[uid];
  if (mine != null) return mine;
  final taken = slots.values.toSet();
  final index = joinOrder.indexOf(uid);
  final preferred = index < 0 ? null : slotForJoinIndex(index);
  if (preferred != null && !taken.contains(preferred)) return preferred;
  for (final s in kSlotOrder) {
    if (!taken.contains(s)) return s;
  }
  return null;
}

/// Reads the slots document, ignoring anything that isn't a harbor.
Map<String, int> slotsFromData(Map<String, Object?>? data) => {
      for (final e in (data ?? const <String, Object?>{}).entries)
        if (e.value case final num v when v >= 0 && v < kHarborSlots) e.key: v.toInt(),
    };
