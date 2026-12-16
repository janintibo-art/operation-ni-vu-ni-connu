# Opération : Ni vu, ni connu !

Jeu PC et PC VR (Godot 4.7, OpenXR) : aventure d'espionnage burlesque à la première personne, en 1944, dans un camp de prisonniers fictif. Ruse, énigmes et dialogues, aucun combat obligatoire.

- Mémoire du projet : [`CONTEXTE.md`](CONTEXTE.md) (à lire en premier à chaque session).
- Jouer : onglet **Actions** du dépôt, dernier passage vert, télécharger « operation_ni_vu_ni_connu_windows ».
- Contrôles PC : ZQSD/flèches + souris, ou manette (stick gauche marcher, stick droit regarder, Start pause). Le jeu s'ouvre sur un menu principal (Continuer, Nouvelle partie, Options, Quitter) ; Échap / Start ouvre le menu de pause, bouton menu de la manette gauche en VR. F3 : diagnostic.
- VR : brancher le Quest 3 (Link / Air Link) avec un runtime OpenXR actif avant de lancer le jeu. Stick gauche marcher, stick droit tourner par crans. Sans casque, le jeu démarre en mode PC.
- Le camp (greybox) est généré par `tools/construire_camp.gd` : modifier ce script puis le relancer, plutôt que de retoucher `scenes/camp/camp_c01.tscn` à la main.
- Dossier de conception : [`docs/conception/`](docs/conception/00_LIRE_EN_PREMIER.md).

## Tests

Les tests utilisent [GUT](https://github.com/bitwes/Gut) 9.7.1. La CI GitHub l'installe toute seule à chaque push.

Sur PC Windows : double-cliquer sur `installer.bat` une fois (télécharge Godot et GUT dans le dossier), puis `lancer_tests.bat`. `lancer_jeu.bat`, `ouvrir_editeur.bat` et `captures.bat` servent au reste.

À la main : copier `addons/gut` de GUT 9.7.1 dans le projet (ou l'installer depuis l'AssetLib de Godot), activer le plugin, puis lancer :

```
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```
