@echo off
setlocal
pushd "%~dp0" || exit /b 1

where flutter >nul 2>&1
if errorlevel 1 (
    echo Flutter no esta en el PATH. Agrega la carpeta bin de Flutter.
    goto :failure
)

call flutter build web --release --no-web-resources-cdn --no-wasm-dry-run
if errorlevel 1 goto :failure

robocopy "build\web" "demo_web" /E /IS /IT /R:2 /W:1 /NFL /NDL /NJH /NJS /NP
if errorlevel 8 goto :failure

echo Demo web actualizada. Abre "Abrir demo web.cmd" o recarga el navegador.
if /I not "%~1"=="--sin-pausa" pause
popd
exit /b 0

:failure
echo No se pudo completar la actualizacion de la demo web.
if /I not "%~1"=="--sin-pausa" pause
popd
exit /b 1
