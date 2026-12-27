import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/settings/settings_controller.dart';
import 'package:namer_app/updates/app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:namer_app/updates/update_banner.dart';

const _latest = {
  'version': '0.1.0',
  'build': 2086,
  'notes': 'Turn scenes for every game.',
  'apks': {
    'arm64': {'code': 4086, 'url': 'https://example.com/MrWordler-arm64.apk'},
    'arm32': {'code': 3086, 'url': 'https://example.com/MrWordler-arm32.apk'},
  },
};

class FakePhone implements UpdatePlatform {
  FakePhone(this.dir, {this.code = 4085, this.allowed = true, this.latest = _latest});
  final String dir;
  int code;
  bool allowed;
  Object? latest;
  bool failDownload = false;
  final log = <String>[];

  @override
  Future<({int code, String abi, String dir})> info() async => (code: code, abi: 'arm64-v8a', dir: dir);
  @override
  Future<Object?> fetchLatest() async => latest;
  @override
  Future<bool> canInstall() async => allowed;
  @override
  Future<void> allowInstalls() async => log.add('allow');
  @override
  Future<void> download(String url, String path, void Function(double) progress) async {
    log.add('download $url');
    if (failDownload) throw const HttpException('no signal');
    progress(0.5);
    File(path).writeAsStringSync('apk');
  }

  @override
  Future<void> install(String path) async => log.add('install ${path.split(RegExp(r'[\\/]')).last}');
}

void main() {
  group('pickUpdate', () {
    test('a newer build for this kind of phone', () {
      final o = pickUpdate(_latest, myCode: 4085, abi: 'arm64-v8a')!;
      expect(o.code, 4086);
      expect(o.url, endsWith('arm64.apk'));
      expect(o.notes, 'Turn scenes for every game.');
      expect(pickUpdate(_latest, myCode: 3001, abi: 'armeabi-v7a')!.code, 3086);
    });

    test('nothing when up to date, an unknown phone, or a broken list', () {
      expect(pickUpdate(_latest, myCode: 4086, abi: 'arm64-v8a'), isNull);
      expect(pickUpdate(_latest, myCode: 9999, abi: 'arm64-v8a'), isNull);
      expect(pickUpdate(_latest, myCode: 1, abi: 'x86_64'), isNull);
      expect(pickUpdate(null, myCode: 1, abi: 'arm64-v8a'), isNull);
      expect(pickUpdate({'apks': 'x'}, myCode: 1, abi: 'arm64-v8a'), isNull);
      expect(pickUpdate({'apks': {'arm64': {'code': '5', 'url': 'u'}}}, myCode: 1, abi: 'arm64-v8a'), isNull);
    });

    test('a phone built from a computer (no split) is still offered the newest', () {
      expect(pickUpdate(_latest, myCode: 2084, abi: 'arm64-v8a')!.code, 4086);
    });
  });

  late Directory dir;
  setUp(() {
    SharedPreferences.setMockInitialValues({SettingsController.homeIntroSeenKey: true});
    dir = Directory.systemTemp.createTempSync('updates');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<ProviderContainer> open(WidgetTester tester, FakePhone phone) async {
    final c = ProviderContainer(overrides: [
      appUpdateProvider.overrideWith((ref) => AppUpdateController(phone, wait: const Duration(milliseconds: 10))),
    ]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(
        home: Scaffold(body: Stack(children: [Positioned(top: 0, left: 0, right: 0, child: UpdateBanner())])),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
  }

  testWidgets('never over the opening story and the first tour', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final c = await open(tester, FakePhone(dir.path));
    expect(find.text('A new Mr. Wordler is ready!'), findsNothing);
    final settings = c.read(settingsProvider.notifier);
    await settings.markStorySeen();
    await settings.markHomeIntroSeen();
    await tester.pumpAndSettle();
    expect(find.text('A new Mr. Wordler is ready!'), findsOneWidget);
  });

  testWidgets('a newer build: the card shows, Update downloads it and opens the installer', (tester) async {
    File('${dir.path}/MrWordler-4000.apk').writeAsStringSync('old');
    final phone = FakePhone(dir.path);
    await open(tester, phone);
    expect(find.text('A new Mr. Wordler is ready!'), findsOneWidget);
    expect(find.textContaining('Your village and coins stay'), findsOneWidget);
    expect(File('${dir.path}/MrWordler-4000.apk').existsSync(), isFalse, reason: 'old downloads are cleared');

    await tap(tester, 'update-now');
    expect(phone.log, ['download https://example.com/MrWordler-arm64.apk', 'install MrWordler-4086.apk']);
    expect(find.text('One more tap'), findsOneWidget);

    // Back without installing: Update again, and it isn't downloaded twice.
    final state = tester.state(find.byType(UpdateBanner)) as WidgetsBindingObserver;
    state.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    expect(find.text('A new Mr. Wordler is ready!'), findsOneWidget);
    await tap(tester, 'update-now');
    expect(phone.log.where((l) => l.startsWith('download')), hasLength(1));
    expect(phone.log.last, 'install MrWordler-4086.apk');
  });

  testWidgets('up to date: nothing shows', (tester) async {
    await open(tester, FakePhone(dir.path, code: 4086));
    expect(find.byKey(const ValueKey('update-banner')), findsNothing);
  });

  testWidgets('Android asks once to allow installs, then it carries on', (tester) async {
    final phone = FakePhone(dir.path, allowed: false);
    await open(tester, phone);
    await tap(tester, 'update-now');
    expect(find.text('One quick step'), findsOneWidget);
    await tap(tester, 'update-allow');
    expect(phone.log, ['allow']);

    phone.allowed = true;
    (tester.state(find.byType(UpdateBanner)) as WidgetsBindingObserver)
        .didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pumpAndSettle();
    expect(phone.log.last, 'install MrWordler-4086.apk');
  });

  testWidgets('no signal: try again; Not now hides it', (tester) async {
    final phone = FakePhone(dir.path)..failDownload = true;
    await open(tester, phone);
    await tap(tester, 'update-now');
    expect(find.text('Try again'), findsOneWidget);
    await tap(tester, 'update-later');
    expect(find.byKey(const ValueKey('update-banner')), findsNothing);
  });

  testWidgets('offline when it checks: nothing shows, nothing breaks', (tester) async {
    await open(tester, FakePhone(dir.path, latest: null));
    expect(find.byKey(const ValueKey('update-banner')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
