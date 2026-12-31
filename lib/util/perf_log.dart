import 'package:flutter/scheduler.dart';

/// `--dart-define=PERF_LOG=true` prints, every second, how long the frames took
/// (for `adb logcat -s flutter`). Never in friends' builds.
const kPerfLog = bool.fromEnvironment('PERF_LOG');

/// Starts it. [kPerfLog] only.
void startPerfLog() {
  final ui = <int>[], raster = <int>[];
  var from = DateTime.now();
  SchedulerBinding.instance.addTimingsCallback((timings) {
    for (final t in timings) {
      ui.add(t.buildDuration.inMicroseconds);
      raster.add(t.rasterDuration.inMicroseconds);
    }
    if (DateTime.now().difference(from).inMilliseconds < 1000 || ui.isEmpty) return;
    from = DateTime.now();
    String ms(int us) => (us / 1000).toStringAsFixed(1);
    String line(List<int> l) {
      l.sort();
      return 'mid ${ms(l[l.length ~/ 2])} p90 ${ms(l[l.length * 9 ~/ 10])} max ${ms(l.last)}';
    }

    // ignore: avoid_print
    print('PERF ${ui.length} frames  ui ${line(ui)}  raster ${line(raster)}');
    ui.clear();
    raster.clear();
  });
}
