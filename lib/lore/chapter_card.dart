import 'package:flutter/material.dart';

import '../ui/tokens.dart';
import 'lore_data.dart';

/// Colour of each region's banner, by reach.
const kRegionColors = <Color>[
  Color(0xFFE8C07A), // Shore
  Color(0xFF7DBF5A), // Meadow
  Color(0xFF3E8E5B), // Woods
  Color(0xFF4FA3D9), // River
  Color(0xFF9A8F7A), // Hills
  Color(0xFF8C9AB5), // Mountains
  Color(0xFFB9D4EE), // Cloud Cap
  Color(0xFFF2C94C), // Peak
];

/// The picture on a region's arrival card (spec-36): a banner in the region's
/// colour, "Chapter N of 8", the Keeper's name and line, and dark shapes of
/// what lives here.
class ChapterBanner extends StatelessWidget {
  const ChapterBanner({super.key, required this.reach, this.shapes = 0});

  final int reach;

  /// Kept for callers; the card's message already says how many wait.
  final int shapes;

  @override
  Widget build(BuildContext context) {
    final i = reach.clamp(0, kKeepers.length - 1);
    final keeper = kKeepers[i];
    final color = kRegionColors[i];
    final dark = ThemeData.estimateBrightnessForColor(color) == Brightness.dark;
    final ink = dark ? Colors.white : const Color(0xFF3B2A1A);
    return Semantics(
      label: 'Chapter ${chapterOf(i)} of $kChapterCount, ${keeper.region}. ${keeper.name}: ${keeper.line}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: ink.withOpacity(0.25), width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('CHAPTER ${chapterOf(i)} OF $kChapterCount',
                style: WText.label.copyWith(color: ink.withOpacity(0.8), letterSpacing: 1.4)),
            const SizedBox(height: 2),
            Text(keeper.region, style: WText.heading.copyWith(color: ink), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text('"${keeper.line}"',
                textAlign: TextAlign.center,
                style: WText.body.copyWith(fontSize: 15, height: 1.15, color: ink, fontStyle: FontStyle.italic)),
            const SizedBox(height: 2),
            Text('- ${keeper.name}', style: WText.label.copyWith(color: ink.withOpacity(0.8))),
          ],
        ),
      ),
    );
  }
}
