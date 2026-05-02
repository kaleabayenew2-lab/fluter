param(
  [ValidateSet('debug','profile','release')]
  [string]$mode = 'release'
)

# Build Android APK end-to-end from terminal and copy it to ./kaleab
$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $projectRoot

Write-Host "Ensuring Android platform exists..." -ForegroundColor Cyan
& .\scripts\ensure_android.ps1
if ($LASTEXITCODE -ne 0) {
  Write-Host "ensure_android failed. Please fix and re-run." -ForegroundColor Red
  Pop-Location
  exit $LASTEXITCODE
}

Write-Host "Checking Flutter availability..." -ForegroundColor Cyan
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
if ($flutterCmd -eq $null) {
  Write-Host "ERROR: 'flutter' not found in your PATH. Please install Flutter and add it to PATH." -ForegroundColor Red
  Pop-Location
  exit 1
}

Write-Host "Flutter found:"
flutter --version

Write-Host "Fetching Flutter dependencies..." -ForegroundColor Cyan
flutter pub get
if ($LASTEXITCODE -ne 0) {
  Write-Host "flutter pub get failed." -ForegroundColor Red
  Pop-Location
  exit $LASTEXITCODE
}

Write-Host "Building Android APK ($mode) and logging to scripts\last_build.log..." -ForegroundColor Cyan
$logFile = Join-Path $PSScriptRoot 'last_build.log'
& flutter build apk --$mode *> $logFile 2>&1
if ($LASTEXITCODE -ne 0) {
  Write-Host "flutter build failed. See scripts\last_build.log for details." -ForegroundColor Red
  Get-Content $logFile -Tail 200
  Pop-Location
  exit $LASTEXITCODE
}
Write-Host "flutter build completed. Full log: scripts\last_build.log" -ForegroundColor Green
Get-Content $logFile -Tail 200

$apkDir = Join-Path $projectRoot "build\app\outputs\flutter-apk"
$apkName = switch ($mode) { 'release' { 'app-release.apk' } 'debug' { 'app-debug.apk' } 'profile' { 'app-profile.apk' } Default { 'app-release.apk' } }
$src = Join-Path $apkDir $apkName
if (-Not (Test-Path $src)) {
  Write-Host "Expected APK not found: $src" -ForegroundColor Yellow
  Pop-Location
  exit 2
}

$destFolder = Join-Path $projectRoot "kaleab"
if (-Not (Test-Path $destFolder)) { New-Item -ItemType Directory -Path $destFolder | Out-Null }
$destName = switch ($mode) { 'release' { 'kaleab-release.apk' } 'debug' { 'kaleab-debug.apk' } 'profile' { 'kaleab-profile.apk' } Default { 'kaleab-release.apk' } }
$dest = Join-Path $destFolder $destName
Copy-Item -Path $src -Destination $dest -Force
Write-Host "APK (Android) saved to: $dest" -ForegroundColor Green
Pop-Location
exit 0
