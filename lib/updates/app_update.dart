import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

// "A new Mr. Wordler is ready!" (Ryan, 2026-12-21): friends install the
// Android app once; after that, when a newer build is out, the app says so and
// Update downloads it and opens Android's installer (one tap on Install). The
// newest build is a GitHub release of this repo (tool/release_android.ps1);
// its latest.json says which build is newest for each kind of phone.

/// Where the newest release's list is.
const kLatestUpdateUrl = 'https://github.com/vonerdenRyguy/Mr.Wordler/releases/latest/download/latest.json';

/// A newer build for this phone.
@immutable
class UpdateOffer {
  const UpdateOffer({required this.code, required this.url, this.version = '', this.notes = ''});

  /// Android's build number (versionCode) of the new build.
  final int code;
  final String url;
  final String version;

  /// What's new, in a line (may be empty).
  final String notes;
}

/// The kind of APK a phone needs: arm64 for nearly all, arm32 for very old.
String? apkKindFor(String abi) => switch (abi) {
      'arm64-v8a' => 'arm64',
      final a when a.startsWith('armeabi') => 'arm32',
      _ => null,
    };

/// The update in [latest] (latest.json) for a phone on build [myCode], or null
/// if it already has the newest (or there's none for its kind).
UpdateOffer? pickUpdate(Object? latest, {required int myCode, required String abi}) {
  final kind = apkKindFor(abi);
  if (kind == null || latest is! Map) return null;
  final apks = latest['apks'];
  if (apks is! Map) return null;
  final apk = apks[kind];
  if (apk is! Map) return null;
  final code = apk['code'], url = apk['url'];
  if (code is! int || url is! String || code <= myCode) return null;
  return UpdateOffer(
    code: code,
    url: url,
    version: latest['version'] is String ? latest['version'] as String : '',
    notes: latest['notes'] is String ? latest['notes'] as String : '',
  );
}

/// What the phone itself does: its build, Android's "install apps" switch,
/// fetching, and the installer. Tests use a fake.
abstract class UpdatePlatform {
  /// This build's number, the phone's main ABI, and a folder for downloads.
  Future<({int code, String abi, String dir})> info();
  Future<Object?> fetchLatest();
  Future<bool> canInstall();

  /// Opens Android's "Install unknown apps" switch for Mr. Wordler.
  Future<void> allowInstalls();

  /// Downloads [url] to [path], telling [progress] 0..1 as it goes.
  Future<void> download(String url, String path, void Function(double) progress);
  Future<void> install(String path);
}

class AndroidUpdatePlatform implements UpdatePlatform {
  static const _channel = MethodChannel('mrwordler/update');

  @override
  Future<({int code, String abi, String dir})> info() async {
    final m = (await _channel.invokeMapMethod<String, Object?>('info'))!;
    return (code: (m['code'] as num).toInt(), abi: m['abi'] as String, dir: m['dir'] as String);
  }

  @override
  Future<Object?> fetchLatest() async {
    final r = await http.get(Uri.parse(kLatestUpdateUrl)).timeout(const Duration(seconds: 15));
    return r.statusCode == 200 ? jsonDecode(r.body) : null;
  }

  @override
  Future<bool> canInstall() async => await _channel.invokeMethod<bool>('canInstall') ?? false;

  @override
  Future<void> allowInstalls() => _channel.invokeMethod('allowInstalls');

  @override
  Future<void> download(String url, String path, void Function(double) progress) async {
    final client = http.Client();
    final part = File('$path.part');
    try {
      final r = await client.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw HttpException('status ${r.statusCode}');
      final total = r.contentLength ?? 0;
      final sink = part.openWrite();
      var got = 0;
      try {
        await for (final chunk in r.stream) {
          sink.add(chunk);
          got += chunk.length;
          if (total > 0) progress(got / total);
        }
      } finally {
        await sink.close();
      }
      if (total > 0 && got != total) throw const HttpException('cut short');
      await part.rename(path);
    } finally {
      client.close();
    }
  }

  @override
  Future<void> install(String path) => _channel.invokeMethod('install', {'path': path});
}

/// The phone's updater, or null where there's none: tests, debug builds
/// (`flutter run` would otherwise offer to replace itself), and not Android.
final updatePlatformProvider = Provider<UpdatePlatform?>((ref) {
  if (!kReleaseMode || !Platform.isAndroid || Platform.environment.containsKey('FLUTTER_TEST')) return null;
  return AndroidUpdatePlatform();
});

enum UpdateStage {
  /// Nothing to say (up to date, not checked yet, or put off till next time).
  none,

  /// "A new Mr. Wordler is ready!"
  ready,

  /// Android has to be told, once, that Mr. Wordler may install updates.
  allow,
  downloading,

  /// Android's installer is open: tap Install there.
  installing,
  failed,
}

@immutable
class UpdateState {
  const UpdateState({this.stage = UpdateStage.none, this.offer, this.progress = 0});
  final UpdateStage stage;
  final UpdateOffer? offer;
  final double progress;

  UpdateState copyWith({UpdateStage? stage, double? progress}) =>
      UpdateState(stage: stage ?? this.stage, offer: offer, progress: progress ?? this.progress);
}

class AppUpdateController extends StateNotifier<UpdateState> {
  AppUpdateController(this._phone, {Duration wait = const Duration(seconds: 3)}) : super(const UpdateState()) {
    if (_phone != null) _timer = Timer(wait, check);
  }

  final UpdatePlatform? _phone;
  Timer? _timer;
  String? _dir;

  String get _path => '$_dir/MrWordler-${state.offer!.code}.apk';

  /// Looks for a newer build (quietly: no signal, no update, no fuss).
  Future<void> check() async {
    final phone = _phone;
    if (phone == null || state.stage != UpdateStage.none) return;
    try {
      final me = await phone.info();
      _dir = me.dir;
      final offer = pickUpdate(await phone.fetchLatest(), myCode: me.code, abi: me.abi);
      // Old downloads (this build's own included) are no use any more.
      for (final f in Directory(me.dir).existsSync() ? Directory(me.dir).listSync() : const <FileSystemEntity>[]) {
        if (offer == null || !f.path.endsWith('MrWordler-${offer.code}.apk')) f.deleteSync();
      }
      if (offer != null && mounted) state = UpdateState(stage: UpdateStage.ready, offer: offer);
    } catch (_) {
      // Offline, or the release isn't there: try again next time.
    }
  }

  /// Update: download (if not already) and open the installer.
  Future<void> update() async {
    final phone = _phone;
    if (phone == null || state.offer == null) return;
    if (state.stage == UpdateStage.downloading) return;
    if (!await phone.canInstall()) {
      state = state.copyWith(stage: UpdateStage.allow);
      return;
    }
    try {
      if (!File(_path).existsSync()) {
        state = state.copyWith(stage: UpdateStage.downloading, progress: 0);
        await phone.download(state.offer!.url, _path, (p) {
          if (mounted) state = state.copyWith(progress: p);
        });
      }
      if (!mounted) return;
      state = state.copyWith(stage: UpdateStage.installing);
      await phone.install(_path);
    } catch (_) {
      if (mounted) state = state.copyWith(stage: UpdateStage.failed);
    }
  }

  /// OK on "Android will ask once": opens its switch; [resumed] carries on.
  Future<void> allow() async => _phone?.allowInstalls();

  /// The app is back in front: after the switch, go on; after the installer
  /// was closed without installing, offer Update again.
  Future<void> resumed() async {
    final phone = _phone;
    if (phone == null) return;
    if (state.stage == UpdateStage.allow && await phone.canInstall()) {
      await update();
    } else if (state.stage == UpdateStage.installing) {
      state = state.copyWith(stage: UpdateStage.ready);
    }
  }

  /// Not now: hidden until the app is opened again.
  void later() => state = const UpdateState();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final appUpdateProvider = StateNotifierProvider<AppUpdateController, UpdateState>(
    (ref) => AppUpdateController(ref.watch(updatePlatformProvider)));
