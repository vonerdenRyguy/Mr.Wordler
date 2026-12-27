import 'package:flutter/material.dart';

import 'tokens.dart';

/// How a box to type in looks: white, with the app's outline, green while you
/// type. [hint] shows while it is empty.
InputDecoration wordlerTextBox({String? hint, EdgeInsets? padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12)}) {
  OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(WSize.radiusButton),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    counterText: '', // no "3/12" under it
    hintText: hint,
    filled: true,
    fillColor: WColors.white,
    contentPadding: padding,
    enabledBorder: outline(WColors.ink, WSize.outline),
    focusedBorder: outline(WColors.grass, WSize.outline + 1),
  );
}
