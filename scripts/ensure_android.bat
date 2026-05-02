@echo off
setlocal
pushd "%~dp0\.."
if exist "android" (
  echo Android folder exists; nothing to do.
  popd
  exit /b 0
)
echo Android folder missing. Running: flutter create -t app .
flutter create -t app .
if errorlevel 1 (
  echo flutter create failed. Please run it yourself and fix any issues.
  popd
  exit /b 1
)

set "kts=%~dp0\..\android\build.gradle.kts"
if exist "%kts%" (
  findstr /C:"Workaround: Ensure Android library modules" "%kts%" >nul 2>&1
  if not errorlevel 1 (
    echo Workaround already present in build.gradle.kts
  ) else (
    echo Inserting AGP namespace workaround into build.gradle.kts
    powershell -Command "(Get-Content -Raw '%kts%') -replace 'tasks.register<Delete>(\"clean\")', [System.Text.StringBuilder]::new().AppendLine('// Workaround: Ensure Android library modules (including some plugins) have a namespace')\
.AppendLine('// specified for newer Android Gradle Plugin versions. Some 3rd-party plugins may still')\
.AppendLine('// omit the `namespace` property which causes a build failure. This sets a sensible')\
.AppendLine('// default (your app\'s namespace) for libraries that don\'t define one.')\
.AppendLine('import com.android.build.gradle.LibraryExtension')\
.AppendLine('')\
.AppendLine('subprojects {')\
.AppendLine('    plugins.withId("com.android.library") {')\
.AppendLine('        extensions.findByType(LibraryExtension::class.java)?.let { libExt ->')\
.AppendLine('            if (libExt.namespace == null || libExt.namespace.isEmpty()) {')\
.AppendLine('                libExt.namespace = "com.example.findmed_mobile"')\
.AppendLine('            }')\
.AppendLine('        }')\
.AppendLine('    }')\
.AppendLine('}')\
.AppendLine('')\
.AppendLine('tasks.register<Delete>("clean")') | Set-Content -Path '%kts%'
  )
) else (
  echo No build.gradle.kts found to patch; skipping workaround.
)

echo Android platform created. Run 'flutter pub get' and then build.
popd
exit /b 0
