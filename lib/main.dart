import 'dart:async' show unawaited;
import 'dart:io' show Platform;

import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
// ChangeNotifierProvider is defined by both riverpod and provider; this
// app uses provider's version for ThemeNotifier, so hide riverpod's.
import 'package:flutter_riverpod/flutter_riverpod.dart' hide ChangeNotifierProvider;
import 'package:namer_app/daily/new_day.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/firebase_family_backend.dart';
import 'package:namer_app/players/family_widgets.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/reminders/game_notes_watch.dart';
import 'package:namer_app/reminders/reminder_controller.dart';
import 'package:namer_app/screens/home_screen.dart';
import 'package:namer_app/screens/players_screens.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/sound/sound_service.dart';
import 'package:namer_app/ui/friendly_error.dart';
import 'package:namer_app/ui/loading_screen.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/updates/update_banner.dart';
import 'package:namer_app/util/perf_log.dart';
import 'package:namer_app/util/theme_notifier.dart';
import 'package:provider/provider.dart' hide Consumer;

void main() async {
  // The pictures in assets/fair/pictures are Microsoft Fluent Emoji (MIT); its
  // notice is kept for the app's licences page.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
        ['Microsoft Fluent Emoji (3D)'], await rootBundle.loadString('assets/fair/pictures/LICENSE.txt'));
  });
  WidgetsFlutterBinding.ensureInitialized();
  if (kPerfLog) startPerfLog();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(wordlerOverlayStyle);
  // The game is drawn for a phone held upright; sideways, the board is a
  // sliver above the letters.
  unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
  // A page that breaks says so kindly instead of turning grey.
  if (kReleaseMode) ErrorWidget.builder = (_) => const FriendlyError();
  final themeNotifier = ThemeNotifier();
  final container = ProviderContainer();
  // None of these needs another, so they run side by side and the first
  // screen comes up sooner.
  await Future.wait([themeNotifier.loadFromPrefs(), _startFirebase(), loadPlayers(container)]);
  if (firebaseReady) _listenForSignInLinks(container);
  runApp(
    // ProviderScope hosts the Riverpod state used by the game-mode engine
    // and the Portfolio/XP meta-layer. ThemeNotifier stays on `provider`
    // (already working, out of scope to migrate) -- the two coexist fine.
    UncontrolledProviderScope(
      container: container,
      child: ChangeNotifierProvider.value(
        value: themeNotifier,
        child: const MyApp(),
      ),
    ),
  );
}

/// Family online (spec-08). A build made without google-services.json can't
/// start Firebase; the app then works as before, offline.
Future<void> _startFirebase() async {
  try {
    await Firebase.initializeApp();
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase not available: $e');
  }
}

/// Reads who is on this phone before the first screen is built. Otherwise the
/// first player's Home starts while "Who's playing?" is still on its way, and
/// can send their village to the family (spec-19).
Future<void> loadPlayers(ProviderContainer container) => container.read(playersProvider.notifier).ready;

/// Emailed sign-in links open the app; hand each one to whoever is
/// holding the phone (the player who asked for it).
void _listenForSignInLinks(ProviderContainer container) {
  final links = AppLinks();
  Future<void> handle(Uri uri) async {
    try {
      await container.read(familyOnlineProvider.notifier).handleLink(uri.toString());
    } catch (e) {
      debugPrint('Sign-in link failed: $e');
    }
  }

  links.getInitialLink().then((uri) {
    if (uri != null) handle(uri);
  });
  links.uriLinkStream.listen(handle);
}

final wordlerTheme = buildWordlerTheme();

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();
    return MaterialApp(
      title: 'Mr. Wordler',
      // One light theme built from the design tokens (lib/ui/tokens.dart).
      // A proper dark palette is a later spec, so dark mode points at the
      // same theme for now; ThemeNotifier's saved value is kept as is.
      theme: wordlerTheme,
      darkTheme: wordlerTheme,
      themeMode: themeNotifier.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => Consumer(builder: (context, ref, _) {
        // The phone's text size times the in-app Text size setting,
        // clamped so nothing gets silly. Tiles draw their letters at a
        // fixed size, so the board and rack always fit. Reduce motion
        // is on if either the phone or the app setting asks for it.
        final settings = ref.watch(settingsProvider);
        final mediaQuery = MediaQuery.of(context);
        final scale = (mediaQuery.textScaler.scale(1.0) * settings.textScale).clamp(0.8, 1.6);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: mediaQuery.disableAnimations || settings.reduceMotion,
          ),
          child: child!,
        );
      }),
      // The village tune plays from the start (spec-12); the Daily and
      // Time Attack bring their own while they're open.
      home: const SoundLifecycle(child: ReminderLifecycle(child: GameNotesWatch(child: MusicScope(track: MusicTrack.village, child: DayWatch(child: AppRoot()))))),
    );
  }
}

/// The first screen: Home, or "Who's playing?" when two or more players
/// share this phone and nobody has said who is holding it yet.
class AppRoot extends ConsumerStatefulWidget {
  const AppRoot({super.key});

  @override
  ConsumerState<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends ConsumerState<AppRoot> {
  // The planet's painted art takes a moment to read. Wait for it here, behind
  // a loading screen, so Home never opens on a bare planet.
  late bool _ready = GlobeArt.loaded != null || Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    if (!_ready) {
      GlobeArt.load().then((_) {}).catchError((_) {}).whenComplete(() {
        if (mounted) setState(() => _ready = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const LoadingScreen();
    final isFamily = ref.watch(playersProvider.select((s) => s.isFamily));
    final picked = ref.watch(playerPickedProvider);
    return Stack(children: [
      if (isFamily && !picked)
        const WhoIsPlayingScreen()
      else
        // Keyed by player so Home starts afresh when the phone changes hands.
        HomeScreen(key: ValueKey(ref.watch(currentPlayerIdProvider))),
      // "A new Mr. Wordler is ready!" (Android, when there is one).
      const Positioned(top: 0, left: 0, right: 0, child: UpdateBanner()),
    ]);
  }
}
