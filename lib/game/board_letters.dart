/// The letters on a board. A board is a list of squares, row by row, where an
/// empty square is null; the village has 250,000 of them and few letters.
extension BoardLetters on List<String?> {
  /// The squares that hold a letter, in board order.
  List<int> get letterCells => [
        for (var i = 0; i < length; i++)
          if (this[i] != null) i,
      ];

  /// Every letter by its square.
  Map<int, String> get letters => {
        for (var i = 0; i < length; i++)
          if (this[i] case final letter?) i: letter,
      };
}
