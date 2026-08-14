$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$toolsRoot = Join-Path $projectRoot '.tools'
$sdkRoot = Join-Path $toolsRoot 'android-sdk'
$avdRoot = Join-Path $toolsRoot 'avd'
$emulator = Join-Path $sdkRoot 'emulator\emulator.exe'
$adb = Join-Path $sdkRoot 'platform-tools\adb.exe'
$apk = Get-ChildItem -LiteralPath $projectRoot -File -Filter '*.apk' |
  Sort-Object LastWriteTime -Descending |
  Select-Object -First 1 -ExpandProperty FullName
$avdName = 'LocalChat_API35'
$packageName = 'com.localarchive.local_chat_archive'

if (-not (Test-Path -LiteralPath $emulator)) {
  throw 'Android Emulator was not found. Install the project test toolchain first.'
}
if (-not $apk -or -not (Test-Path -LiteralPath $apk)) {
  throw 'The Local Chat Archive APK was not found in the project root.'
}

$env:ANDROID_HOME = $sdkRoot
$env:ANDROID_SDK_ROOT = $sdkRoot
$env:ANDROID_AVD_HOME = $avdRoot

& $adb start-server | Out-Null
$deviceReady = (& $adb devices) -match 'emulator-\d+\s+device'

if (-not $deviceReady) {
  Start-Process -FilePath $emulator -ArgumentList @(
    '-avd', $avdName,
    '-no-audio',
    '-no-boot-anim',
    '-gpu', 'swiftshader_indirect',
    '-memory', '2048',
    '-cores', '2',
    '-camera-back', 'none',
    '-camera-front', 'none'
  )

  Write-Host 'Starting the Android emulator...'
  for ($attempt = 0; $attempt -lt 60; $attempt++) {
    Start-Sleep -Seconds 2
    $deviceReady = (& $adb devices) -match 'emulator-\d+\s+device'
    if ($deviceReady) { break }
  }
}

if (-not $deviceReady) {
  throw 'The Android emulator timed out while starting.'
}

$bootCompleted = ''
for ($attempt = 0; $attempt -lt 60; $attempt++) {
  $bootCompleted = (& $adb shell getprop sys.boot_completed 2>$null).Trim()
  if ($bootCompleted -eq '1') { break }
  Start-Sleep -Seconds 2
}

if ($bootCompleted -ne '1') {
  throw 'Android timed out while booting.'
}

& $adb install -r $apk | Out-Host
& $adb shell am force-stop $packageName | Out-Null
& $adb shell monkey -p $packageName -c android.intent.category.LAUNCHER 1 | Out-Null

Write-Host 'Test environment is running and the app is open.'
