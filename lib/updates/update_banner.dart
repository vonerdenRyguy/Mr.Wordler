import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import 'app_update.dart';

/// "A new Mr. Wordler is ready!": a card that slides down over the top of the
/// screen when a newer build is out, and walks the player through it.
class UpdateBanner extends ConsumerStatefulWidget {
  const UpdateBanner({super.key});

  @override
  ConsumerState<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends ConsumerState<UpdateBanner> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) ref.read(appUpdateProvider.notifier).resumed();
  }

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(appUpdateProvider);
    // Never over the opening story or the first tour.
    final started = ref.watch(settingsProvider.select((s) => s.loaded && s.homeIntroSeen && s.storySeen));
    final shown = started && u.stage != UpdateStage.none;
    return Align(
      alignment: Alignment.topCenter,
      child: AnimatedSlide(
        offset: shown ? Offset.zero : const Offset(0, -1.3),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        child: shown ? _card(context, u) : const SizedBox.shrink(),
      ),
    );
  }

  Widget _card(BuildContext context, UpdateState u) {
    final c = ref.read(appUpdateProvider.notifier);
    final (title, line) = switch (u.stage) {
      UpdateStage.allow => (
          'One quick step',
          'Android asks once: turn on the switch for Mr. Wordler, then come back.'
        ),
      UpdateStage.downloading => ('Getting the new version...', 'Your village and coins stay just as they are.'),
      UpdateStage.installing => ('One more tap', 'Tap Update (or Install) when Android asks. Your village and coins stay.'),
      UpdateStage.failed => ('That didn\'t work', 'Check the internet and try again.'),
      _ => (
          'A new Mr. Wordler is ready!',
          u.offer?.notes.isNotEmpty == true
              ? '${u.offer!.notes} Your village and coins stay.'
              : 'Your village and coins stay just as they are.'
        ),
    };
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            key: const ValueKey('update-banner'),
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
            decoration: BoxDecoration(
              color: WColors.card,
              borderRadius: BorderRadius.circular(WSize.radiusCard),
              border: Border.all(color: WColors.ink, width: WSize.outline),
              boxShadow: const [BoxShadow(color: Color(0x553B2A1E), blurRadius: 14, offset: Offset(0, 6))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: WSize.gap3),
                    child: Icon(
                        u.stage == UpdateStage.failed ? Icons.wifi_off_rounded : Icons.system_update_rounded,
                        color: WColors.grass,
                        size: 30),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(title, style: WText.heading.copyWith(fontSize: 21)),
                      ),
                      const SizedBox(height: 2),
                      Text(line, style: WText.body.copyWith(fontSize: 15, color: WColors.muted)),
                    ]),
                  ),
                  if (u.stage != UpdateStage.downloading)
                    IconButton(
                      key: const ValueKey('update-later'),
                      tooltip: 'Not now',
                      onPressed: c.later,
                      icon: const Icon(Icons.close_rounded, color: WColors.muted),
                    ),
                ]),
                const SizedBox(height: WSize.gap3),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: switch (u.stage) {
                    UpdateStage.downloading => ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          key: const ValueKey('update-progress'),
                          value: u.progress <= 0 ? null : u.progress,
                          minHeight: 14,
                          color: WColors.grass,
                          backgroundColor: WColors.boardCell,
                        ),
                      ),
                    UpdateStage.allow => ChunkyButton(
                        key: const ValueKey('update-allow'),
                        label: 'OK',
                        expand: true,
                        onPressed: c.allow,
                      ),
                    UpdateStage.failed => ChunkyButton(
                        key: const ValueKey('update-now'),
                        label: 'Try again',
                        expand: true,
                        onPressed: c.update,
                      ),
                    UpdateStage.installing => ChunkyButton(
                        key: const ValueKey('update-now'),
                        label: 'Open the installer',
                        kind: ChunkyKind.secondary,
                        expand: true,
                        onPressed: c.update,
                      ),
                    _ => ChunkyButton(
                        key: const ValueKey('update-now'),
                        label: 'Update',
                        expand: true,
                        onPressed: c.update,
                      ),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
