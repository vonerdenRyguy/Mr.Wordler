import 'package:flutter/material.dart';

import 'tokens.dart';

/// Shown for a moment while the planet's pictures load.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: WColors.paper,
        body: Center(
          child: Semantics(
            label: 'Loading Mr. Wordler',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Mr. Wordler', style: WText.title),
                const SizedBox(height: 24),
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(strokeWidth: 5, color: WColors.grass),
                ),
                const SizedBox(height: 16),
                Text('Getting the planet ready...',
                    style: const TextStyle(fontSize: 16, color: WColors.muted)),
              ],
            ),
          ),
        ),
      );
}
