# Parcours de mesure (recette T29 à T32)

Depuis la v36, le jeu joue lui-même trois parcours de 5 minutes et écrit les mesures. Les trajets, les
arrêts et les regards sont toujours les mêmes, d'une machine à l'autre et d'une version à l'autre. Rien
n'est estimé : ce que le jeu ne sait pas mesurer est écrit « non mesuré » dans le rapport.

## Lancer

| Tests | Mode | Commande (dossier du jeu, sur le PC) |
|---|---|---|
| T29, T30, T31 | VR : Quest 3 relié au PC (Link ou Air Link actif) | `mesurer_vr.bat` |
| T32 | PC | `mesurer_pc.bat` |

Avant `mesurer_vr.bat` (v41) :

1. Sur le PC, dans l'application Meta Horizon Link : Paramètres, Général, Runtime OpenXR, définir
   Meta Horizon Link comme actif (une seule fois). Le .bat affiche le runtime OpenXR actif au début.
2. Dans le casque : Paramètres, Quest Link, Lancer Quest Link, puis attendre d'être dans
   l'environnement Link. Le jeu ne trouve le casque qu'au démarrage : Link d'abord, le .bat ensuite.
3. Si le jeu ne trouve pas le casque, il ne mesure rien : il l'affiche 30 secondes, écrit
   `vr_non_detecte_<date>.txt` dans le dossier des résultats et se ferme (le 26/12, une mesure VR
   avait tourné 17 minutes en mode PC sans le dire).

Les .bat importent les ressources en deux passes (`_importer.bat`) : le 26/12, après une grosse mise à
jour, la première passe s'était arrêtée avant la fin et une mesure avait tourné sans les nouveaux
modèles. Le rapport dit toujours le mode (PC ou VR) et le runtime : le vérifier avant de lire les chiffres.

- Environ 17 minutes : 3 parcours de 5 minutes, plus les chargements.
- Ne toucher à rien. Le joueur avance tout seul par sauts de 2,5 m (comme la téléportation, avec le
  même fondu en VR) et tourne le regard par crans de 45°.
- En VR : casque sur la tête, regarder droit devant sans tourner la tête (le jeu tourne le regard
  lui-même ; un mouvement de tête change ce qui est dessiné et donc la mesure).
- Retirer le casque (VR) ou appuyer sur Échap (PC) met la mesure en pause : l'horloge du parcours
  s'arrête et les images de la pause ne comptent pas. « Reprendre » la relance.
- Le jeu prend toujours le même état de partie (M03 en cours, consultation ouverte, Taupinière
  ouverte) et ne touche pas à la sauvegarde.
- À la fin, le jeu se ferme tout seul et le dossier des résultats s'ouvre.
- Sur PC, le jeu passe en plein écran pendant la mesure (comme on joue), sans changer les options.

Options, à écrire après le nom du fichier dans une invite de commandes :

- `--parcours=cour` (ou `base`, `passage`) : un seul parcours.
- `--duree=60` : essai court (60 secondes par parcours au lieu de 300).
- `--hz=72` (VR) : demande 72 Hz au casque ; le rapport dit si le casque l'a accepté.
- `--fenetre` (PC) : garde la fenêtre au lieu du plein écran.
- `--mesure=30` (PC) : l'ancienne mesure par zones de la v21.

## Les trois parcours

- **Cour** (boucle de 84 s, refaite pendant 5 minutes) : départ à l'entrée du camp, tour d'horizon,
  montée par l'est jusqu'au fond de la cour, arrêt face au nord, second tour d'horizon, retour par la
  porte du baraquement 6, le puits et l'allée des lampadaires.
- **Base (Taupinière)** (boucle de 46 s) : tour d'horizon au pied de l'escalier, arrêt devant le tableau
  des preuves (texte à lire), puis près de Boulon, face au mur nord, dans le coin est, et retour.
- **Passage et chargements** (boucle de 99 s) : du baraquement 6, descente par l'escalier dans la base,
  sortie de service (fondu, arrivée en surface), quelques pas dehors, retour par la trappe de service
  (fondu, arrivée dans la base), remontée par l'escalier, retour au point sûr, puis menu principal et
  reprise de la partie (deux chargements), et retour au baraquement 6.

Plans vus de dessus (nord en haut ; un point = un saut ; gros points = passages du jeu) :

![Parcours en surface](parcours/plan_parcours_surface.png)

![Parcours dans la Taupinière](parcours/plan_parcours_base.png)

Les plans se refont avec `tools/plan_parcours.gd` (voir l'en-tête du script) si les trajets changent.

## Ce que le jeu écrit

Dans `%APPDATA%\Godot\app_userdata\Operation ni vu ni connu\diagnostic\parcours_(date)\` :

- `rapport.txt` : le résumé à joindre (matériel, réglages, chaque parcours, passages, chargements, ce
  qui n'est pas mesuré).
- `parcours.csv` : une ligne par parcours (séparateur « ; », s'ouvre dans un tableur).
- `mesures_audit.csv` : les mêmes parcours au format des mesures de la v21.
- `detail_cour.csv`, `detail_base.csv`, `detail_passage.csv` : une ligne par image ; la colonne
  `evenement` marque les passages.

## Mesuré, non mesuré

Mesuré par le jeu :

- temps d'image pris à l'horloge (un chargement compte pour sa vraie durée), médiane, p95, p99 et pire
  image ;
- temps CPU par image, sans l'attente de l'écran (depuis la v38) : la logique (scripts, animations,
  squelettes, du début de l'image au début du rendu) plus le rendu côté CPU (préparation de l'image
  et dessin de la vue), avec le détail des deux ; la physique à part (pire valeur de chaque seconde,
  seule donnée par Godot) ;
- temps GPU quand le pilote le donne (sinon « indisponible ») ;
- images longues (plus de 1,5 fois la période de l'écran ou du casque) et pics de plus de 50 ms ;
- appels de dessin et primitives, VRAM, RAM allouée par Godot ;
- durée du démarrage, du chargement du camp depuis le menu, du menu puis de la reprise ;
- pire image dans la seconde qui suit chaque passage (sortie, trappe, point sûr, menu).

Non mesuré par le jeu, à noter à la main si possible :

- images perdues et reprojection côté casque : outil de performance du runtime (application Meta
  Quest Link ou SteamVR) ;
- liaison (câble Link ou Air Link) et son débit ;
- le ressenti : texte lisible, scintillement, confort des transitions.

## Remplir la recette

| Test | Parcours | Observé à reporter | En plus, à l'œil |
|---|---|---|---|
| T29 | Cour, en VR | image p50/p95/p99, pics, images longues | dégradation visible ou non |
| T30 | Base, en VR | image p50/p95/p99, pics | texte du tableau lisible, pas de scintillement gênant |
| T31 | Passage, en VR | pics aux passages, chargements | transitions confortables |
| T32 | Les trois, sur PC | mêmes valeurs, réglages notés | |

Preuve : `rapport.txt`. Les cibles (fréquence du casque, 60 images par seconde sur PC) restent à
confirmer après les premières mesures.

Avant la v38, la colonne CPU additionnait au rendu CPU la valeur « process » de Godot
(`Performance.TIME_PROCESS`) : c'est la pire valeur de chaque seconde, et elle couvre aussi le rendu et
l'attente de l'écran (vérifié dans `main/main.cpp` de Godot 4.7.2). Elle restait donc au-dessus de la
période de l'écran même quand tout allait bien : les colonnes CPU d'avant la v38 sont à ignorer.
