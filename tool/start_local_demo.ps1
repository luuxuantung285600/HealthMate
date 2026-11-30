param([switch]$PrepareOnly)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $projectRoot
$demoLogs = Join-Path $projectRoot 'build\local-demo'
New-Item -ItemType Directory -Path $demoLogs -Force | Out-Null
$javaBin = 'C:\Program Files\Android\Android Studio\jbr\bin'
if (Test-Path -LiteralPath (Join-Path $javaBin 'java.exe')) { $env:PATH = "$javaBin;$env:PATH" }
$firebaseCli = Join-Path $env:APPDATA 'npm\node_modules\firebase-tools\lib\bin\firebase.js'
$node = (Get-Command node.exe -ErrorAction Stop).Source
$authReady = Get-NetTCPConnection -LocalPort 9098 -State Listen -ErrorAction SilentlyContinue
$dbReady = Get-NetTCPConnection -LocalPort 8092 -State Listen -ErrorAction SilentlyContinue
if (-not $authReady -and -not $dbReady) {
  $firebaseArgument = '"' + $firebaseCli + '"'
  $emulatorArguments = @($firebaseArgument, 'emulators:start', '--config', 'firebase.admin-emulators.json', '--only', 'auth,firestore', '--project', 'demo-healthmate-admin', '--export-on-exit', '.firebase/local-demo')
  if (Test-Path -LiteralPath '.firebase/local-demo/firebase-export-metadata.json') { $emulatorArguments += @('--import', '.firebase/local-demo') }
  $process = Start-Process -FilePath $node -ArgumentList $emulatorArguments -WorkingDirectory $projectRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $demoLogs 'emulators.stdout.log') -RedirectStandardError (Join-Path $demoLogs 'emulators.stderr.log')
  $process.Id | Set-Content -LiteralPath (Join-Path $demoLogs 'emulators.pid')
} elseif (-not $authReady -or -not $dbReady) { throw 'Only one emulator port is available. Inspect ports 9098/8092 before restarting.' }
$ready = $false
for ($attempt = 0; $attempt -lt 100; $attempt++) {
  try {
    $null = Invoke-RestMethod -Uri 'http://127.0.0.1:9098/emulator/v1/projects/demo-healthmate-admin/config' -TimeoutSec 1
    $null = Invoke-RestMethod -Uri 'http://127.0.0.1:8092/' -TimeoutSec 1
    $ready = $true
    break
  } catch { Start-Sleep -Milliseconds 300 }
}
if (-not $ready) { throw "Emulators did not become ready. See $demoLogs" }
& $node tool/seed_local_demo.mjs
if ($LASTEXITCODE -ne 0) { throw 'Local demo seed failed.' }
Write-Output 'Local Auth/Firestore are ready. Keep this computer running during the Android demo.'
if ($PrepareOnly) { exit 0 }
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
$connected = @(& $adb devices | Select-String '^\S+\s+device$' | ForEach-Object { ($_.Line -split '\s+')[0] })
if ($connected.Count -ne 1) { throw 'Connect and authorize exactly one Android phone over USB, then rerun this script.' }
$serial = $connected[0]
& $adb -s $serial reverse tcp:9098 tcp:9098
& $adb -s $serial reverse tcp:8092 tcp:8092
$flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source
if (-not $flutter) { $flutter = 'D:\Flutter\flutter\bin\flutter.bat' }
& $flutter run --debug --no-pub -d $serial -t lib/main_local_demo.dart
exit $LASTEXITCODE
