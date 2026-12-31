import 'dart:ui';

// Written by tool/story_art/make_keepers.py: do not edit.

/// Pixels to one unit; a person made of a letter tile is about 3 units tall.
const kStoryUnit = 210.0;

/// Everyone in assets/story/: their layers in the picture, and where each goes
/// from the point they stand on. [at] is a shoulder, or where a light shines.
const kStorySheet = <String, ({Offset? at, Map<String, (Rect, Offset)> layers})>{
  'cow': (at: null, layers: {'blink': (Rect.fromLTWH(0, 0, 168, 55), Offset(89.5, -420.7)), 'body': (Rect.fromLTWH(170, 0, 689, 566), Offset(-322.5, -549.7)), 'rest': (Rect.fromLTWH(861, 0, 168, 73), Offset(89.5, -438.7))}),
  'echo': (at: null, layers: {'blink': (Rect.fromLTWH(0, 0, 335, 223), Offset(-209.5, -458.7)), 'body': (Rect.fromLTWH(337, 0, 989, 895), Offset(-483.5, -845.7)), 'rest': (Rect.fromLTWH(1328, 0, 335, 223), Offset(-209.5, -458.7)), 'talk': (Rect.fromLTWH(1665, 0, 335, 251), Offset(-209.5, -458.7))}),
  'lamp': (at: null, layers: {'body': (Rect.fromLTWH(0, 0, 294, 481), Offset(-147.5, -461.7))}),
  'lantern': (at: null, layers: {'body': (Rect.fromLTWH(0, 0, 858, 949), Offset(-429.5, -920.7))}),
  'missm': (at: Offset(161.2, -264.4), layers: {'arm': (Rect.fromLTWH(0, 0, 153, 186), Offset(135.5, -424.7)), 'blink': (Rect.fromLTWH(155, 0, 262, 105), Offset(-153.5, -443.7)), 'body': (Rect.fromLTWH(419, 0, 490, 705), Offset(-265.5, -691.7)), 'rest': (Rect.fromLTWH(911, 0, 262, 105), Offset(-153.5, -443.7)), 'talk': (Rect.fromLTWH(1175, 0, 262, 110), Offset(-153.5, -443.7))}),
  'mossback': (at: null, layers: {'blink': (Rect.fromLTWH(0, 0, 178, 152), Offset(138.5, -424.7)), 'body': (Rect.fromLTWH(180, 0, 744, 535), Offset(-391.5, -505.7)), 'rest': (Rect.fromLTWH(926, 0, 178, 152), Offset(138.5, -424.7)), 'talk': (Rect.fromLTWH(1106, 0, 178, 158), Offset(138.5, -424.7))}),
  'mrw': (at: Offset(161.2, -264.5), layers: {'arm': (Rect.fromLTWH(0, 0, 153, 186), Offset(136.0, -425.0)), 'blink': (Rect.fromLTWH(155, 0, 262, 64), Offset(-153.0, -403.0)), 'body': (Rect.fromLTWH(419, 0, 449, 641), Offset(-265.0, -628.0)), 'rest': (Rect.fromLTWH(870, 0, 262, 87), Offset(-153.0, -426.0)), 'talk': (Rect.fromLTWH(1134, 0, 262, 92), Offset(-153.0, -426.0))}),
  'nimbus': (at: null, layers: {'blink': (Rect.fromLTWH(0, 0, 284, 90), Offset(-169.5, -247.7)), 'body': (Rect.fromLTWH(286, 0, 772, 500), Offset(-371.5, -517.7)), 'rest': (Rect.fromLTWH(1060, 0, 284, 115), Offset(-169.5, -272.7)), 'talk': (Rect.fromLTWH(1346, 0, 284, 125), Offset(-169.5, -272.7))}),
  'oak': (at: null, layers: {'blink': (Rect.fromLTWH(0, 0, 284, 236), Offset(-159.5, -423.7)), 'body': (Rect.fromLTWH(286, 0, 905, 1101), Offset(-454.5, -1070.7)), 'rest': (Rect.fromLTWH(1193, 0, 284, 236), Offset(-159.5, -423.7)), 'sad': (Rect.fromLTWH(1479, 0, 284, 233), Offset(-159.5, -424.7)), 'talk': (Rect.fromLTWH(1765, 0, 284, 247), Offset(-159.5, -423.7))}),
  'peak': (at: Offset(0.0, -814.6), layers: {'body': (Rect.fromLTWH(0, 0, 955, 962), Offset(-461.5, -911.7))}),
  'ruins': (at: null, layers: {'body': (Rect.fromLTWH(0, 0, 909, 651), Offset(-473.5, -622.7))}),
};
