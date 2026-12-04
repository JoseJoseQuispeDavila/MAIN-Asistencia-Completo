@echo off
setlocal
pushd "%~dp0" || exit /b 1

where dart >nul 2>&1
if errorlevel 1 (
    echo Dart no esta en el PATH. Agrega la carpeta bin de Flutter.
    pause
    popd
    exit /b 1
)

if /I "%~1"=="--sin-navegador" (
    call dart tool\preview.dart
) else (
    call dart tool\preview.dart --abrir
)
set "demo_result=%errorlevel%"
if not "%demo_result%"=="0" pause
popd
exit /b %demo_result%
