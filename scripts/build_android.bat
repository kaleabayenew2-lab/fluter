@echo off
setlocal

rem ---------------------------
rem Set build mode (release/debug/profile)
rem ---------------------------
set "mode=%1"
if "%mode%"=="" set "mode=release"

pushd "%~dp0\.."

rem ---------------------------
rem Ensure Android platform exists
rem ---------------------------
echo Ensuring Android platform exists...
call scripts\ensure_android.bat
if errorlevel 1 (
    echo [ERROR] ensure_android failed. Please fix and re-run.
    popd
    exit /b 1
)

rem ---------------------------
rem Check Flutter availability
rem ---------------------------
echo Checking Flutter availability...
where flutter >nul 2>&1
if errorlevel 1 (
    echo [ERROR] 'flutter' not found in PATH. Please add Flutter to your PATH and restart the shell.
    popd
    exit /b 1
)
echo Flutter found:
call flutter --version

rem ---------------------------
rem Fetch Flutter dependencies
rem ---------------------------
echo Fetching Flutter dependencies...
call flutter pub get
if errorlevel 1 (
    echo [ERROR] flutter pub get failed.
    popd
    exit /b 1
)

rem ---------------------------
rem Build APK
rem ---------------------------
echo Building Android APK (%mode%)...
echo (Logging build output to scripts\last_build.log)
call flutter build apk --%mode% >"%~dp0\last_build.log" 2>&1
if errorlevel 1 (
    echo [ERROR] flutter build failed. See scripts\last_build.log for details.
    type "%~dp0\last_build.log"
    popd
    exit /b 1
)
echo Flutter build completed. See scripts\last_build.log
type "%~dp0\last_build.log"

rem ---------------------------
rem Locate build output
rem ---------------------------
set "apkDir=%~dp0\..\build\app\outputs\flutter-apk"
if not exist "%apkDir%" (
    echo [ERROR] Build output not found: %apkDir%
    popd
    exit /b 2
)

rem ---------------------------
rem Determine APK and destination names
rem ---------------------------
if /I "%mode%"=="release" set "apkName=app-release.apk" & set "destName=kaleab-release.apk"
if /I "%mode%"=="debug"   set "apkName=app-debug.apk"   & set "destName=kaleab-debug.apk"
if /I "%mode%"=="profile" set "apkName=app-profile.apk" & set "destName=kaleab-profile.apk"

rem ---------------------------
rem Create destination folder
rem ---------------------------
mkdir "%~dp0\..\kaleab" 2>nul

rem ---------------------------
rem Copy APK to destination
rem ---------------------------
copy "%apkDir%\%apkName%" "%~dp0\..\kaleab\%destName%" /Y >nul
if errorlevel 1 (
    echo [ERROR] Failed to copy APK.
    popd
    exit /b 3
)
echo APK copied to %~dp0\..\kaleab\%destName%

popd
exit /b 0
