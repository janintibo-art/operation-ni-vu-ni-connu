@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT%" goto manque
start "" "%GODOT%" --path "%PROJET%." --editor
exit /b 0

:manque
echo Godot n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
