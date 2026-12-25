@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT%" goto manque
echo Import des ressources (nouveaux modeles, scripts) : plusieurs minutes apres une grosse mise a jour...
"%GODOT_CONSOLE%" --headless --path "%PROJET%." --import >nul 2>&1
echo Mesure des performances en mode VR (casque branche, Link ou Air Link actif) :
echo 3 parcours de 5 minutes (cour, base, passage), environ 17 minutes en tout.
echo Casque sur la tete, regardez devant vous : le joueur avance tout seul par petits sauts,
echo comme la teleportation. Retirer le casque met la mesure en pause : la reprendre avec Reprendre.
echo Le jeu se ferme tout seul a la fin et ouvre le dossier des resultats :
echo joindre le fichier rapport.txt du dernier dossier parcours_(date).
echo Profil 72 Hz : mesurer_vr --hz=72     Un seul parcours : mesurer_vr --parcours=cour
"%GODOT%" --path "%PROJET%." -- --parcours %*
start "" "%APPDATA%\Godot\app_userdata\Operation ni vu ni connu\diagnostic"
exit /b 0

:manque
echo Godot n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
