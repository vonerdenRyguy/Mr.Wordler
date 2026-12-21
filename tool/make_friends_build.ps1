# Builds the friends' APKs and puts them in one folder, ready to send.
#   powershell -File tool\make_friends_build.ps1 -Build 2042
# -Build is Android's build number: use one higher than any build already on a
# phone (friends' and ours), or Android refuses it as a downgrade. The split
# APKs add to it (arm64 +2000, arm32 +1000): -Build 2042 gives arm64 4042.
# Output: Desktop\MrWordlerScreenshots\builds\friends-<version>\
#   MrWordler-<version>-arm64.apk   (send this one: almost every phone)
#   MrWordler-<version>-arm32.apk   (very old phones only)
#   README.txt                      (install steps to paste along with it)
# Needs google-services.json in android\app (it is not in git), so run it on
# the computer that has it. Never pass test --dart-define flags here.

param([int]$Build = 0)

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

$version = ((Select-String -Path pubspec.yaml -Pattern '^version:\s*(\S+)').Matches[0].Groups[1].Value -split '\+')[0]
$out = Join-Path $env:USERPROFILE "Desktop\MrWordlerScreenshots\builds\friends-$version"
New-Item -ItemType Directory -Force $out | Out-Null

# Gradle needs a socket folder outside Temp on this machine.
$sock = Join-Path $env:USERPROFILE '.gradle\sock'
New-Item -ItemType Directory -Force $sock | Out-Null
$env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=$sock"

# OneDrive leaves stale intermediates behind; a clean build avoids it.
if (Test-Path build) { Remove-Item -Recurse -Force build }

$extra = @(); if ($Build -gt 0) { $extra = @("--build-number=$Build") }
flutter build apk --release --split-per-abi @extra
if ($LASTEXITCODE -ne 0) { throw 'flutter build failed' }

$apks = 'build\app\outputs\flutter-apk'
Copy-Item "$apks\app-arm64-v8a-release.apk"   "$out\MrWordler-$version-arm64.apk" -Force
Copy-Item "$apks\app-armeabi-v7a-release.apk" "$out\MrWordler-$version-arm32.apk" -Force

@"
Mr. Wordler $version (friends test)

1. Download MrWordler-$version-arm64.apk on your Android phone.
   (Only a very old phone needs the arm32 one.)
2. Open it. If Android asks, allow "install unknown apps" for the app you
   opened it from (Chrome, Files, Drive...), then tap Install.
3. If Play Protect says it is unrecognised, tap "Install anyway" - it is a
   test build that is not in the Play Store.
4. Open Mr. Wordler. Settings > Family online, then join with the code Ryan sent.
5. Something wrong? Settings > Send feedback copies a note; paste it to Ryan.
6. You only install it once. When there's a new version, Mr. Wordler says
   "A new Mr. Wordler is ready!": tap Update, then Install. Your village stays.
"@ | Set-Content -Encoding UTF8 "$out\README.txt"

Get-ChildItem $out | Select-Object Name, @{n='MB';e={[math]::Round($_.Length/1MB,1)}}
Write-Host "`nReady: $out"
