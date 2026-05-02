param(
  [ValidateSet('debug','profile','release')]
  [string]$mode = 'release'
)

# Move to project root (one level above scripts)
$projectRoot = Split-Path -Parent $PSScriptRoot
Push-Location $projectRoot

Write-Host "Building Flutter APK ($mode)..." -ForegroundColor Cyan

# Run the flutter build command
$exit = & flutter build apk --$mode
if ($LASTEXITCODE -ne 0) {
  Write-Host "flutter build failed (exit $LASTEXITCODE). See output above." -ForegroundColor Red
  Pop-Location
  exit $LASTEXITCODE
}

$apkDir = Join-Path $projectRoot "build\app\outputs\flutter-apk"
if (-Not (Test-Path $apkDir)) {
  Write-Host "Build output directory not found: $apkDir" -ForegroundColor Yellow
  Pop-Location
  exit 1
}

# Save APKs to the project-local 'kaleab' folder (Android target)
$dest = Join-Path $projectRoot "kaleab"
if (-Not (Test-Path $dest)) { New-Item -ItemType Directory -Path $dest | Out-Null }

switch ($mode) {
  'release' { $apkName = 'app-release.apk' }
  'debug'   { $apkName = 'app-debug.apk' }
  'profile' { $apkName = 'app-profile.apk' }
}

$src = Join-Path $apkDir $apkName
if (-Not (Test-Path $src)) {
  Write-Host "Expected APK not found: $src" -ForegroundColor Yellow
  Pop-Location
  exit 2
}

$destName = switch ($mode) { 'release' { 'kaleab-release.apk' } 'debug' { 'kaleab-debug.apk' } 'profile' { 'kaleab-profile.apk' } Default { 'kaleab-release.apk' } }
$destPath = Join-Path $dest $destName
Copy-Item -Path $src -Destination $destPath -Force

Write-Host "APK (Android) saved to: $destPath" -ForegroundColor Green
Pop-Location
exit 0
