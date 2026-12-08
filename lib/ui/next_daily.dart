import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../daily/daily_seed.dart';
import 'tokens.dart';

/// "Next in 3h 12m": how long until the next Daily puzzle (the phone's next
/// midnight). Ticks once a second (not under tests, so none are left pending);
/// when the day turns over the parent rebuilds on its own schedule.
class NextDailyText extends StatefulWidget {
  const NextDailyText({super.key, this.now});

  /// Test hook: the moment to count from. Null means the real clock.
  final DateTime? now;

  @override
  State<NextDailyText> createState() => _NextDailyTextState();
}

class _NextDailyTextState extends State<NextDailyText> {
  Timer? _timer;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    if (widget.now == null && !Platform.environment.containsKey('FLUTTER_TEST')) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = formatUntilNextDaily(timeUntilNextDaily(_now));
    return Semantics(
      label: 'Next daily puzzle in $text',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.schedule, size: 20, color: WColors.muted),
        const SizedBox(width: 3),
        Text('Next in $text',
            key: const ValueKey('next-daily-text'),
            textScaler: TextScaler.noScaling,
            style: WText.label.copyWith(color: WColors.ink)),
      ]),
    );
  }
}
