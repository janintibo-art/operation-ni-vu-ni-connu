@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%OUTILS%" mkdir "%OUTILS%"

if exist "%GODOT%" goto gut
echo Telechargement de Godot %GODOT_VERSION% (environ 85 Mo)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; Invoke-WebRequest -Uri 'https://github.com/godotengine/godot/releases/download/%GODOT_VERSION%-stable/Godot_v%GODOT_VERSION%-stable_win64.exe.zip' -OutFile '%OUTILS%\godot.zip'; Expand-Archive -Force '%OUTILS%\godot.zip' '%OUTILS%\godot'; Remove-Item '%OUTILS%\godot.zip'"
if not exist "%GODOT%" goto erreur

:gut
if exist "%~dp0addons\gut\plugin.cfg" goto import
echo Telechargement de GUT %GUT_VERSION%...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$ProgressPreference='SilentlyContinue'; $t='%OUTILS%\gut_tmp'; Invoke-WebRequest -Uri 'https://github.com/bitwes/Gut/archive/refs/tags/v%GUT_VERSION%.zip' -OutFile '%OUTILS%\gut.zip'; Expand-Archive -Force '%OUTILS%\gut.zip' $t; $src = Get-ChildItem $t -Directory | Select-Object -First 1; New-Item -ItemType Directory -Force '%~dp0addons' | Out-Null; Copy-Item -Recurse -Force (Join-Path $src.FullName 'addons\gut') '%~dp0addons\'; Remove-Item -Recurse -Force $t; Remove-Item '%OUTILS%\gut.zip'"
if not exist "%~dp0addons\gut\plugin.cfg" goto erreur

:import
echo Import du projet dans Godot...
"%GODOT_CONSOLE%" --headless --path "%PROJET%." --import
echo.
echo Installation terminee. Lancez maintenant lancer_tests.bat
pause
exit /b 0

:erreur
echo.
echo ECHEC du telechargement. Verifiez la connexion Internet et relancez installer.bat
pause
exit /b 1
