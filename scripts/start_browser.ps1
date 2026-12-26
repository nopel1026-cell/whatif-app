param([switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectDir
. (Join-Path $PSScriptRoot 'setup_environment.ps1')
$flutter = Join-Path $projectDir '.tools\flutter\bin\flutter.bat'
if (-not (Test-Path -LiteralPath $flutter)) { throw 'Flutter не найден в .tools. См. README.md.' }
if (-not (Test-Path -LiteralPath 'C:\Program Files\Google\Chrome\Application\chrome.exe')) { throw 'Google Chrome не найден. Установите Chrome или используйте flutter devices.' }
if ($CheckOnly) { Write-Host 'Flutter и Chrome доступны.'; exit 0 }
Write-Host 'Запускаю приложение в Chrome. F12, затем Ctrl+Shift+M — размер телефона.'
Write-Host 'Для обновления после правок нажмите r; для выхода нажмите q.'
& $flutter run -d chrome
if ($LASTEXITCODE -ne 0) { throw "Flutter завершился с ошибкой $LASTEXITCODE. Проверьте сообщения выше." }
