# Family server check

Plays a family of eight against local Firebase test servers, through the app's
real server code and `firebase/firestore.rules`. Run it after changing either.
It uses the project id `demo-mr-wordler`, which only exists on this computer.

Needs: the Android simulator (never a family phone), Node, a Java 21 runtime in
`~/.cache/firebase/java21/`, and
`cloud-firestore-emulator-v1.22.0.jar` in `~/.cache/firebase/emulators/`
(added 2026-11-30).

1. Database server, from the repo folder:
   `java -Djdk.net.unixdomain.tmpdir=<home>/.gradle/sock -jar <jar> --host 127.0.0.1 --port 8089 --rules <full path>/firebase/firestore.rules --project_id demo-mr-wordler`
2. Sign-in server, from a folder whose `firebase.json` is
   `{"emulators":{"auth":{"host":"127.0.0.1","port":9099},"ui":{"enabled":false}}}`:
   `npx firebase-tools emulators:start --only auth --project demo-mr-wordler`
3. Simulator: `emulator -avd Pixel_3a_API_34 -read-only`
4. For this run only, add `<application android:usesCleartextTraffic="true"/>`
   to `android/app/src/debug/AndroidManifest.xml`. Don't commit it.
5. `flutter build apk --debug -t tool/family_server/check.dart --target-platform android-x64`
6. `adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-debug.apk`
   then **delete that apk**: it is not the game, and must never reach a phone.
7. `adb -s emulator-5554 shell am start -n com.wordler.mrwordler/.MainActivity`
   and read `adb -s emulator-5554 logcat -s flutter` for lines starting
   `CHECK`. It ends with `CHECK DONE passed=… failed=…`.

Before a second run, restart the database server and
`adb -s emulator-5554 shell pm clear com.wordler.mrwordler`.

## Two friends on one simulator

`two_phones.dart` is the real game as Ana or as Ben, one family, on the same
local servers: play a turn as one, bring the other app forward, and see what
the friend sees (and which notifications arrive). Servers and simulator as
above, then, for this run only (never commit these):

- step 4's line in the debug manifest;
- rename `android/app/google-services.json` out of the way (put it back!);
- in `android/app/build.gradle`,
  `applicationId = System.getenv("WORDLER_TEST_APP") ?: "com.wordler.mrwordler"`.

Build twice, with `WORDLER_TEST_APP=com.wordler.test.ana` and
`--dart-define=WHO=Ana`, then the same for `ben` / `Ben`, and install both.
Start Ana first: she makes the family and lets Ben in. The check for a closed
app runs about every 15 minutes: `adb shell am kill com.wordler.test.ben`, then
wait.
