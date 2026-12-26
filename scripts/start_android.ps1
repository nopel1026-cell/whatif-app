param([switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectDir
. (Join-Path $PSScriptRoot 'setup_environment.ps1')
$flutter = Join-Path $projectDir '.tools\flutter\bin\flutter.bat'
$adb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
$emulator = Join-Path $env:ANDROID_HOME 'emulator\emulator.exe'
foreach ($path in @($flutter, $adb, $emulator, (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
  if (-not (Test-Path -LiteralPath $path)) { throw "Не найден необходимый инструмент: $path. См. README.md." }
}
$targetName = 'WhatIf_Test_API35'
$serial = $null
$devices = & $adb devices
foreach ($line in $devices) {
  if ($line -match '^(emulator-\d+)\s+device') {
    $candidate = $Matches[1]
    $name = (& $adb -s $candidate emu avd name 2>$null | Select-Object -First 1)
    if ($name -eq $targetName) { $serial = $candidate; break }
  }
}
if ($CheckOnly) { Write-Host 'Инструменты доступны.'; exit 0 }
if (-not $serial) {
  $port = 5560
  while ($port -le 5580 -and ($devices -match "^emulator-$port\s")) { $port += 2 }
  if ($port -gt 5580) { throw 'Не найден свободный порт эмулятора. Закройте ненужные эмуляторы и повторите.' }
  $serial = "emulator-$port"
  Write-Host "Запускаю виртуальный телефон $targetName..."
  Start-Process -FilePath $emulator -ArgumentList @('-avd', $targetName, '-port', "$port", '-gpu', 'swiftshader_indirect', '-no-boot-anim', '-no-snapshot-save') | Out-Null
}
Write-Host "Ожидаю загрузку $serial. Первый запуск может занять несколько минут..."
$ready = $false
for ($i = 0; $i -lt 180; $i++) {
  $boot = (& $adb -s $serial shell getprop sys.boot_completed 2>$null | Out-String).Trim()
  if ($boot -eq '1') { $ready = $true; break }
  Start-Sleep -Seconds 2
}
if (-not $ready) { throw 'Телефон не загрузился за 6 минут. Проверьте окно эмулятора и настройки виртуализации.' }
Write-Host 'Запускаю приложение. После изменения кода нажмите r; для выхода нажмите q.'
$node = Get-Command node -ErrorAction SilentlyContinue
$rateArgument = @()
if ($node) {
  $bridgeReady = $false
  try {
    $reply = Invoke-RestMethod 'http://127.0.0.1:18743/rates' -TimeoutSec 2
    $bridgeReady = $reply.result -eq 'success' -and $reply.base_code -eq 'USD'
  } catch { }
  if (-not $bridgeReady) {
    Start-Process -FilePath $node.Source -ArgumentList @('--use-system-ca', 'scripts/dev_rates_bridge.mjs') -WorkingDirectory $projectDir -WindowStyle Hidden
    for ($i = 0; $i -lt 12; $i++) {
      Start-Sleep -Seconds 1
      try {
        $reply = Invoke-RestMethod 'http://127.0.0.1:18743/rates' -TimeoutSec 2
        $bridgeReady = $reply.result -eq 'success' -and $reply.base_code -eq 'USD'
        if ($bridgeReady) { break }
      } catch { }
    }
  }
  if ($bridgeReady) {
    & $adb -s $serial reverse tcp:18743 tcp:18743
    if ($LASTEXITCODE -eq 0) { $rateArgument = @('--dart-define=WHATIF_DEV_RATES_URL=http://127.0.0.1:18743/rates') }
  }
}
if ($rateArgument.Count -eq 0) { Write-Host 'Локальный мост курсов недоступен. Приложение попробует прямое HTTPS-соединение.' }
& $flutter run -d $serial @rateArgument
if ($LASTEXITCODE -ne 0) { throw "Flutter завершился с ошибкой $LASTEXITCODE. Проверьте сообщения выше." }
