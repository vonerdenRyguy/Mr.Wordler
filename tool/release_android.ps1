# Sends a new Android version out to everyone: builds it, and publishes it as
# a GitHub release that every installed Mr. Wordler checks when it opens
# ("A new Mr. Wordler is ready!", lib/updates/app_update.dart).
#   powershell -File tool\release_android.ps1 -Build 2086 -Notes "Turn scenes for every game."
# -Build must be higher than the last release's (Android refuses a downgrade).
# -Notes is one short, friendly sentence: it shows on the update card.
# Uses this computer's saved GitHub sign-in (the one git push uses).
# Also leaves the files in Desktop\MrWordlerScreenshots\builds\friends-<version>\
# for anyone who still needs the first install (send the arm64 APK).

param([Parameter(Mandatory)][int]$Build, [string]$Notes = '')

$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
$repo = 'vonerdenRyguy/Mr.Wordler'

if (git status --porcelain -- lib android pubspec.yaml assets) { throw 'lib, android, assets or pubspec.yaml has changes not committed: commit first, so every release is in git.' }

git fetch -q origin
if (-not (git branch -r --contains HEAD)) { throw 'This commit is not on GitHub yet: push it first (a release has to point at a pushed commit).' }

# The GitHub sign-in git already has (never printed).
$env:GCM_INTERACTIVE = 'never'
# Plain text to git: a UTF-8 mark at the start would hide the first field.
$OutputEncoding = [Text.Encoding]::ASCII
$cred = "protocol=https`nhost=github.com`n`n" | git credential fill
$token = ($cred | Where-Object { $_ -like 'password=*' }) -replace '^password=', ''
if (-not $token) { throw 'No saved GitHub sign-in on this computer: push once with git, then try again.' }
$headers = @{ Authorization = "Bearer $token"; Accept = 'application/vnd.github+json' }

$tag = "android-$Build"
try {
    Invoke-RestMethod -Headers $headers "https://api.github.com/repos/$repo/releases/tags/$tag" | Out-Null
    throw "Release $tag is already out: use a higher -Build."
} catch [System.Net.WebException] {
    if ($_.Exception.Response.StatusCode -ne 404) { throw }
}

& powershell -NoProfile -File tool\make_friends_build.ps1 -Build $Build
if ($LASTEXITCODE -ne 0) { throw 'build failed' }

$version = ((Select-String -Path pubspec.yaml -Pattern '^version:\s*(\S+)').Matches[0].Groups[1].Value -split '\+')[0]
$apks = 'build\app\outputs\flutter-apk'
$files = @{
    'MrWordler-arm64.apk' = "$apks\app-arm64-v8a-release.apk"
    'MrWordler-arm32.apk' = "$apks\app-armeabi-v7a-release.apk"
}
$base = "https://github.com/$repo/releases/download/$tag"
# Split APKs add to the build number: arm64 +2000, arm32 +1000.
$latest = [ordered]@{
    version = $version
    build   = $Build
    notes   = $Notes
    apks    = [ordered]@{
        arm64 = [ordered]@{ code = $Build + 2000; url = "$base/MrWordler-arm64.apk" }
        arm32 = [ordered]@{ code = $Build + 1000; url = "$base/MrWordler-arm32.apk" }
    }
}
$json = Join-Path $apks 'latest.json'
[IO.File]::WriteAllText((Resolve-Path $apks).Path + '\latest.json', ($latest | ConvertTo-Json -Depth 5))

$body = @{
    tag_name         = $tag
    target_commitish = (git rev-parse HEAD).Trim()
    name             = "Mr. Wordler $version (build $Build)"
    body             = if ($Notes) { $Notes } else { "Android build $Build." }
    make_latest      = 'true'
} | ConvertTo-Json
$release = Invoke-RestMethod -Method Post -Headers $headers -ContentType 'application/json' -Body $body "https://api.github.com/repos/$repo/releases"

$upload = $release.upload_url -replace '\{.*$', ''
foreach ($name in $files.Keys) {
    Invoke-RestMethod -Method Post -Headers $headers -ContentType 'application/vnd.android.package-archive' -InFile $files[$name] "$upload`?name=$name" | Out-Null
    Write-Host "Uploaded $name"
}
# latest.json last: phones only see the new build once its APKs are there.
Invoke-RestMethod -Method Post -Headers $headers -ContentType 'application/json' -InFile $json "$upload`?name=latest.json" | Out-Null
Write-Host "`nOut: $($release.html_url)"
Write-Host 'Every Mr. Wordler that opens from now on offers this version.'
