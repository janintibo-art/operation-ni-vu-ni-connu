# Réponse à l'audit v18 (livrée en v21)

Audit : `docs/audit/v18/` (fait sur le commit d3e5f59). État comparé : v20 (lot 6 du décor) puis v21.
Légende : **FAIT v21**, **DÉJÀ FAIT** (v19/v20), **À FAIRE** (prochains lots), **CASQUE** (demande Tibo et son matériel), **NON MESURÉ**.

## Repris en v21

| Point de l'audit | Réponse |
|---|---|
| Mode diagnostic (version, commit, mode, runtime, résolution, FPS, CPU/GPU, appels, primitives, VRAM, CSV) | **FAIT v21** : autoload `scripts/diagnostic/diagnostic.gd`. F3 = panneau, F4 = enregistrer (CSV dans `user://diagnostic/`). `mesurer_pc.bat` / `mesurer_vr.bat` parcourent les 6 zones du tableau de l'audit (5 s d'attente + 30 s de mesure) et écrivent `mesures_<date>.csv` aux colonnes de `03_Mesures_performances.csv`. Ce qui n'est pas lisible par le jeu est écrit « indisponible » (reprojection, connexion, temps GPU si le pilote ne le donne pas). La sauvegarde est coupée pendant une mesure. Commit : `commit.txt` écrit par la CI avant l'export, sinon `git`, sinon « inconnu ». |
| P01 : exploration obligatoire ou anticipation ? | **FAIT v21**, choix de Tibo (16/12) : guichet **libre** dès la mission lancée, sans indice obligatoire. Test `test_p01_ouvert_sans_indice_une_fois_la_mission_lancee`. |
| Forêt : découpage en cellules, mesurer avant/après, A/B | **FAIT v21** : cellules de 64 m par variante (`par_cellules`, `taille_cellule`), `-- --foret=bloc` pour revenir à l'ancien rendu ; rochers et souches coupés au-delà de 90 m. Mesuré sur la machine de build (rendu logiciel : seuls les comptes sont valables, pas les temps) : primitives −2 à −60 % selon la zone (vue forêt 150 776 → 60 116), mais +150 à +200 appels de dessin. À trancher sur le PC de Tibo avec `mesurer_pc.bat` puis `mesurer_pc.bat --foret=bloc`. |
| Test des triangles : non indexé, transformations, profondeur, toutes variantes | **FAIT v21** : comptage par sommets si pas d'index, boîte englobante avec les transformations des nœuds, profondeur vérifiée, nouveau test sur TOUS les modèles du dossier (budgets : 7 000, coques 30 000, relief 15 000). |
| Inventaire des 3 GLB | **FAIT v21** : `tools/inventaire_personnages.gd` → `docs/personnages/inventaire_glb.md` (chiffres lus dans les fichiers). Constat : 45 000 triangles, 1 matériau 2K PBR, LOD Godot 2 niveaux ; Julo et Kranz 52 os dont 30 de doigts ; **Boulon 28 os, un seul doigt par main** ; **aucun os de visage** (ni mâchoire, ni yeux) ; Walking et Running présents mais jamais joués. |
| Avertissement Node.js 20 dans la CI | **FAIT v21** : `actions/checkout@v5`, `actions/upload-artifact@v6`. |
| Murs CSG, sol, pignons, vallée « à améliorer » | **DÉJÀ FAIT** : v19 (coques Blender des murs, CSG caché mais collisions gardées) et v20 (relief lointain, sol texturé, route, flaques). |

## Reste à faire (proposé dans cet ordre)

1. **CASQUE** : recette `docs/audit/v18/02_Recette_PC_VR_ART.csv` et mesures avec `mesurer_pc.bat` / `mesurer_vr.bat`. Rien n'a été testé en casque à ce jour.
2. **À FAIRE** : menu principal (nouvelle partie, continuer, options, quitter) et vrai menu de pause ; reprise en cours de formulaire non persistée.
3. **À FAIRE** : confort VR (téléportation, vignette, réglages exposés, recentrage, mode assis, carnet et pause sur les manettes, capsule qui suit la tête en room-scale) ; mains en boîtes à remplacer.
4. **À FAIRE** : routeur de missions avant M02 (même état, mêmes services, sauvegardes compatibles).
5. **À FAIRE** : personnages : os de visage et expressions, doigts de Boulon, marche/arrêt branchés (Walking existe), regard ; noms flottants contextuels avec option d'accessibilité ; oie et autres PNJ encore provisoires.
6. **À FAIRE** : M02 puis M03, avec tests et captures par étape. Pas de chapitre 2 sans validation de Tibo.
7. **À FAIRE** : tests par l'interface (pas seulement par les services) et vidéo de parcours sans drapeaux injectés.

## Limites honnêtes

- Les captures 12 à 22 et 23 à 42 injectent des drapeaux ou posent des objets en vitrine : ce sont des preuves d'art, pas de parcours.
- Les temps CPU/GPU de la machine de build (rendu Vulkan logiciel) ne veulent rien dire pour un RTX 4070 ; ils ne sont pas reportés.
- Aucune validation G1-G5 n'est avancée par cette livraison.
