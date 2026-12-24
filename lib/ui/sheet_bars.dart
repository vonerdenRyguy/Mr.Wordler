import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// Round what a bottom sheet shows: sheets are cream, so the phone's own
/// buttons turn dark on them, whatever the page below has at the bottom.
class SheetBars extends StatelessWidget {
  const SheetBars({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      AnnotatedRegion<SystemUiOverlayStyle>(value: wordlerOverlayStyle, child: child);
}
