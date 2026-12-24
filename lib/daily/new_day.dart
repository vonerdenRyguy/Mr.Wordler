import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../online/family_online_controller.dart';
import 'daily_seed.dart';

/// The phone's clock (tests set their own).
final dayClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today's date key, kept right by [DayWatch]. Watch it wherever something is
/// worked out from "today", so it is worked out again on a new day.
final todayKeyProvider = StateProvider<String>((ref) => dailyDateKey(ref.read(dayClockProvider)()));

/// Phones keep an app open for days. This notices the new day, at midnight or
/// when the player comes back, so the morning never shows yesterday's Daily as
/// done, or yesterday's family word.
class DayWatch extends ConsumerStatefulWidget {
  const DayWatch({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DayWatch> createState() => _DayWatchState();
}

class _DayWatchState extends ConsumerState<DayWatch> with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wait();
  }

  void _wait() {
    _midnight?.cancel();
    final now = ref.read(dayClockProvider)();
    _midnight = Timer(timeUntilNextDaily(now) + const Duration(seconds: 1), _look);
  }

  void _look() {
    if (!mounted) return;
    final key = dailyDateKey(ref.read(dayClockProvider)());
    if (key != ref.read(todayKeyProvider)) {
      ref.read(todayKeyProvider.notifier).state = key;
      ref.read(familyOnlineProvider.notifier).watchToday();
    }
    _wait();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
