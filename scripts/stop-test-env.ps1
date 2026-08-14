$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$adb = Join-Path $projectRoot '.tools\android-sdk\platform-tools\adb.exe'

if (-not (Test-Path -LiteralPath $adb)) {
  throw 'ADB was not found.'
}

$runningEmulator = (& $adb devices) -match 'emulator-\d+\s+device'
if ($runningEmulator) {
  & $adb emu kill | Out-Host
  Write-Host 'The Android test emulator has been stopped.'
} else {
  Write-Host 'No Android test emulator is currently running.'
}
