@echo off
setlocal
set "mode=%1"
if "%mode%"=="" set "mode=release"
pushd "%~dp0\.."
echo Ensuring Android platform exists...
call scripts\ensure_android.bat
if errorlevel 1 (
  echo ensure_android failed. Please fix and re-run.
  popd
  exit /b 1
)
echo Building Flutter APK (%mode%)...
flutter build apk --%mode%
if errorlevel 1 (
  echo flutter build failed.
  popd
  exit /b 1
)
set "apkDir=%~dp0\..\build\app\outputs\flutter-apk"
if not exist "%apkDir%" (
  echo Build output not found: %apkDir%
  popd
  exit /b 2
)
mkdir "%~dp0\..\kaleab" 2>nul
if "%mode%"=="release" set "apkName=app-release.apk"
if "%mode%"=="debug" set "apkName=app-debug.apk"
if "%mode%"=="profile" set "apkName=app-profile.apk"
if "%mode%"=="release" set "destName=kaleab-release.apk"
if "%mode%"=="debug" set "destName=kaleab-debug.apk"
if "%mode%"=="profile" set "destName=kaleab-profile.apk"
copy "%apkDir%\%apkName%" "%~dp0\..\build\apks\%destName%" /Y >nul
echo APK copied to %~dp0\..\build\apks\%destName%
popd
exit /b 0
