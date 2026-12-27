import 'package:flutter/material.dart';

import 'tokens.dart';

/// Asks the player to pick one of [choices], from the bottom of the screen.
/// Each choice closes the sheet itself, with `Navigator.of(sheet).pop(picked)`.
/// Null when they close it without picking.
Future<T?> showChooseSheet<T>(
  BuildContext context, {
  required String title,
  required List<Widget> Function(BuildContext sheet) choices,
}) =>
    showModalBottomSheet<T>(
      context: context,
      backgroundColor: WColors.paper,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: WText.heading.copyWith(fontSize: 22), textAlign: TextAlign.center),
              const SizedBox(height: WSize.gap3),
              for (final choice in choices(sheet)) ...[choice, const SizedBox(height: WSize.gap2)],
            ],
          ),
        ),
      ),
    );
