@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT%" goto manque
set "RUNTIME_XR="
for /f "tokens=2,*" %%a in ('reg query "HKLM\SOFTWARE\Khronos\OpenXR\1" /v ActiveRuntime 2^>nul ^| find /i "ActiveRuntime"') do set "RUNTIME_XR=%%b"
if not defined RUNTIME_XR goto sans_runtime
echo Runtime OpenXR actif : %RUNTIME_XR%
echo %RUNTIME_XR%| findstr /i "oculus meta" >nul
if errorlevel 1 echo ATTENTION : ce n'est pas Meta Horizon Link. Avec Link, le definir comme actif dans l'application Meta Horizon Link du PC : Parametres, General, Runtime OpenXR.
goto suite
:sans_runtime
echo ATTENTION : aucun runtime OpenXR actif sur ce PC. Dans l'application Meta Horizon Link du PC :
echo Parametres, General, Runtime OpenXR, le definir comme actif.
:suite
echo.
echo Avant la mesure : casque allume et sur la tete, Quest Link lance (dans le casque : Parametres,
echo Quest Link, Lancer Quest Link), puis attendre d'etre dans l'environnement Link.
echo Si le jeu ne trouve pas le casque, il ne mesure rien : il l'affiche et se ferme.
echo.
echo Import des ressources (nouveaux modeles, scripts) : plusieurs minutes apres une grosse mise a jour...
call "%~dp0_importer.bat"
echo Mesure des performances en mode VR : 3 parcours de 5 minutes (cour, base, passage),
echo environ 17 minutes en tout. Casque sur la tete, regardez devant vous : le joueur avance
echo tout seul par petits sauts, comme la teleportation. Retirer le casque met la mesure en pause :
echo la reprendre avec Reprendre.
echo Le jeu se ferme tout seul a la fin et ouvre le dossier des resultats.
echo Profil 72 Hz : mesurer_vr --hz=72     Un seul parcours : mesurer_vr --parcours=cour
"%GODOT%" --path "%PROJET%." -- --vr --parcours %*
start "" "%APPDATA%\Godot\app_userdata\Operation ni vu ni connu\diagnostic"
exit /b 0

:manque
echo Godot n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
