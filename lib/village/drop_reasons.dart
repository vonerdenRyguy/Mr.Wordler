// Sprint 1: short notes for when letters go back to the rack or the bag, so
// the player always knows why. Pure, so the words are tested.

/// Why a letter dropped on a square went back to the rack, or null when the
/// square would take it. Checked in the order Words' drop gate checks.
/// [othersLand] is the land owner's name ('' when not known), or null when
/// the square is not on someone else's land.
String? refusedDropReason({
  required bool fogged,
  required bool sea,
  required bool savedForFriend,
  required bool familyLetter,
  required String? othersLand,
  required bool cloudsClosed,
}) {
  if (fogged) return 'Fog covers that square. Spell words beside it to clear the way.';
  if (sea) return 'That square is sea. Letters need land to stand on.';
  if (savedForFriend) return 'That strip is saved for a friend who might join. Build a little further in.';
  if (familyLetter) return "That square already has a family member's letter.";
  if (othersLand != null) {
    final whose = othersLand.isEmpty ? "someone else's" : "$othersLand's";
    return 'That is $whose land. You build on your own side of the planet.';
  }
  if (cloudsClosed) return 'The clouds are still closed. They open once the whole family is joined by roads.';
  return null;
}

/// What leaving the build area says when letters in no word came back.
String unusedLettersNote(int n) =>
    n == 1 ? '1 unused letter is back in your bag.' : '$n unused letters are back in your bag.';

/// The note on the next visit after loose letters were tidied into the bag
/// (spec-17): what happened and why, in one line. Only letters in no real
/// word at all are tidied; a real word standing apart stays on the board.
String tidiedLettersNote(int n) => n == 1
    ? "Mr. W tidied 1 letter into your bag: it wasn't part of any real word."
    : "Mr. W tidied $n letters into your bag: they weren't part of any real word.";
