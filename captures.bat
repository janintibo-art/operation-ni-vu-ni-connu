@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT_CONSOLE%" goto manque
if not exist "%~dp0captures\local" mkdir "%~dp0captures\local"
"%GODOT_CONSOLE%" --path "%PROJET%." --resolution 1280x720 -s tools/captures.gd -- "--sortie=%~dp0captures\local"
start "" "%~dp0captures\local"
exit /b 0

:manque
echo Godot n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
