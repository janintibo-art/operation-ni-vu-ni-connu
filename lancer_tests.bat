@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT_CONSOLE%" goto manque
if not exist "%~dp0addons\gut\plugin.cfg" goto manque

"%GODOT_CONSOLE%" --headless --path "%PROJET%." --import >nul 2>&1
"%GODOT_CONSOLE%" --headless --path "%PROJET%." -s addons/gut/gut_cmdln.gd -gexit
set "RESULTAT=%ERRORLEVEL%"
echo.
if "%RESULTAT%"=="0" (echo ===== TOUS LES TESTS PASSENT =====) else (echo ===== DES TESTS ECHOUENT : voir ci-dessus =====)
pause
exit /b %RESULTAT%

:manque
echo Godot ou GUT n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
