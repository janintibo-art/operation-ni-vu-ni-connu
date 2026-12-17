# CONTEXTE — Opération : Ni vu, ni connu !

Mémoire du projet. À donner en début de chaque discussion avec `consigne chaude.txt`.
À mettre à jour à chaque livraison (section « État » et « Journal »).

## Le jeu en bref

- Jeu **PC et PC VR**, première personne, aventure d'espionnage burlesque en monde ouvert.
- 1944, Stalag 47-B (camp fictif). Le joueur est **Jules « Julo » Varenne**, régisseur de théâtre prisonnier.
- Réseau souterrain **La Taupinière** sous le baraquement 6. Menace : l'**Horloge Noire**, système fictif de recoupement des identités.
- Piliers : réflexion (indices, énigmes, aide en 3 paliers), monde vivant (routines, chemins alternatifs), comédie d'infiltration.
- **Aucun combat obligatoire.** L'humour vise le pouvoir nazi, la bureaucratie et les maladresses des héros, jamais les victimes.
- Œuvre originale : rien de la série *Papa Schultz* (noms, images, sons).
- Durée visée : ~26 h trame + ~4 h quêtes annexes, 10 chapitres de 3 missions.

## Personnages

| ID | Nom | Rôle |
|---|---|---|
| julo | Jules « Julo » Varenne | Joueur, régisseur |
| ada | Ada Brooks | Radio britannique |
| boulon | Marcel « Boulon » Leduc | Mécanicien belge, inventeur |
| enzo | Enzo Bellini | Cuisinier italien, acteur, déguisements |
| olek | Olek Nowak | Cartographe polonais |
| mina | Mina Weiss | Résistante civile, horlogère |
| kessel | Colonel Friedrich von Kessel | Commandant, obsédé par les tampons |
| kranz | Sergent Otto Kranz | Gardien tatillon, formulaires |
| pappel | Caporal Emil Pappel | Gardien distrait, harmonica |
| voss | Major Herta Voss | Antagoniste principale, renseignement |
| piston | M. Piston | Oie voleuse, mascotte |

Planches et book PDF : hors dépôt (fichiers `book_personnages_v1.zip`, `Book_personnages_v11.pdf`).
Ordre de validation 3D : Julo, Boulon, puis Kranz, avant le reste.

## Choix techniques

- Moteur : **Godot 4.7.2-stable** (4.8 sorti le 10/12/2026, trop récent ; à réévaluer plus tard).
- VR : **OpenXR**, Quest 3 relié au PC (Link / Air Link / SteamVR). Pas d'APK autonome en V1.
- Cible : Windows 64 bits. Le jeu doit marcher sans casque.
- Sur PC : **clavier/souris ET manette** (demande de Tibo). Actions créées par code dans `scripts/input/controles_jeu.gd` (touches physiques : ZQSD en AZERTY = WASD en QWERTY).
- La CI exporte un `.exe` Windows à chaque push (artefact « operation_ni_vu_ni_connu_windows » sur la page Actions, gardé 14 jours).
- Tests : **GUT 9.7.1** dans `test/unit/`, lancés par GitHub Actions (`.github/workflows/tests.yml`).
- `addons/gut/` n'est **pas** versionné : la CI le télécharge.
- Architecture prévue (doc 05) : `GameState`, `QuestManager`, `InteractionService`, `DialogueService`, `SaveService`, `WorldDirector`, `Accessibility`. Une seule logique de quête, deux adaptateurs d'entrée (PC / VR).
- Logique de jeu en scripts purs (`RefCounted`) dès que possible, pour être testable sans scène.
- Personnages 3D : **Blender** (testé avec 4.0.2), tout par script : `tools/blender/creer_personnages.py` (profils, squelette, corps lisse par modificateur Skin, vêtements plaqués sur le corps par lancer de rayon, animation « Idle » de 4 s). Sorties : `assets/personnages/<id>.glb` (utilisé par Godot) et `sources/blender/<id>.blend` (modifiable à la main ; dossier ignoré par Godot via `.gdignore`). Commande : `blender -b -P tools/blender/creer_personnages.py -- --sortie assets/personnages --rendus captures/local/personnages [--seulement julo,kranz]`, puis copier les .blend dans `sources/blender/`. Le .glb regarde vers +Z : `FabriquePersonnage.charger_modele()` le tourne de 180°. Un profil de `data/personnages.json` avec une clé `modele` remplace la silhouette ; sans modèle, silhouette provisoire.
- Les outils qui génèrent une scène (`construire_camp.gd`) ne doivent pas « posséder » l'intérieur d'une scène instanciée (GLB) : sinon tout le modèle est recopié dans le .tscn et les tests bloquent.

## Livraison (rappel de `consigne chaude.txt`)

- Une seule archive `operation_ni_vu_ni_connu_vN.zip`, dossier racine `operation_ni_vu_ni_connu/`, **uniquement les fichiers modifiés**.
- Dossier local : `~/operation_ni_vu_ni_connu` (tiret bas). Dépôt : `janintibo-art/operation-ni-vu-ni-connu` (tiret simple), dépôt **public**.
- Commandes Termux : une par bloc, sans commentaire, valeurs remplies :
  - `bash ~/memo-depot/mise-a-jour.sh operation_ni_vu_ni_connu "message"`
  - `gh run watch -R janintibo-art/operation-ni-vu-ni-connu`
  - en cas d'échec : `gh run view NUMERO -R janintibo-art/operation-ni-vu-ni-connu --log-failed`
- Attention : le dossier de conception s'appelait aussi `operation_ni_vu_ni_connu_v1.zip`. Les livraisons de code commencent donc à **v2**.
- **Captures à chaque livraison** (Tibo n'a pas le PC en journée et valide sur les images) : `tools/captures.gd`, lancé avec Xvfb + Vulkan logiciel (lavapipe), images envoyées dans la discussion.
- **Fichiers .bat sur PC** (Windows, à la racine) : `installer.bat` (télécharge Godot 4.7.2 dans `outils\godot` et GUT dans `addons\gut`, puis importe), `lancer_tests.bat`, `lancer_jeu.bat` (VR si casque prêt), `lancer_jeu_pc.bat` (force PC), `ouvrir_editeur.bat`, `captures.bat` (images dans `captures\local`). Réglages communs dans `_config.bat`. Fichiers en ASCII et fins de ligne CRLF.
- Copie de la mémoire et des tests aussi sur le PC : `Bureau\operation ni vu ni connu`.

## Plan par petites étapes

Règle : une étape = une livraison testée. Pas de chapitre 2 avant validation explicite du chapitre 1 par Tibo.

| Étape | Contenu | Statut |
|---|---|---|
| 0 | Dépôt, mémoire, CI de tests GUT, premier test (puzzle P01) | **livré v2** |
| 1 | Scène `boot` greybox, déplacement PC clavier/souris + manette, build Windows en CI | **livré v3**, tests OK sur le PC de Tibo |
| 1b | Menu principal + options (sensibilité, inversion axe, remappage) | à faire |
| 2 | Activation OpenXR, rig VR (stick, rotation par crans), bascule PC/VR | **livré v5**, à tester avec le Quest 3 |
| 2b | VR confort : téléportation, vignette, réglages (crans 30/45, continu), mode assis, taille | à faire |
| 3 | `EtatJeu` + `ServiceSauvegarde` (version de format, écriture sûre, secours .bak) + tests | **livré v6** (pas encore branché au jeu) |
| 4 | Interactions (PC : visée + E/A ; VR : rayon main droite + gâchette) + carnet (Tab/Back) | **livré v7** |
| 5 | Greybox du camp C01 : arrivée, magasin, baraquement 6, cour, bâtiments fermés (lot V0.1) | **livré v8** |
| 5d | Personnages qualité V2 (cahier `docs/qualite_personnages_v2/`) : Julo d'abord, portes G1 à G5 | **v11 : Julo Meshy dans le jeu** (G1 accepté sur images, G2-G5 à faire) |
| 5c | Personnages 3D avec Blender : Julo, Boulon, Kranz (ordre du book), puis les autres | **v10 : Julo, Boulon, Kranz** ; Kranz en place dans le camp |
| 6 | M01 complète : Kranz/Enzo, 3 indices, P01 avec voie A/B, checkpoints (V0.2) | **livré v14** (PC testé en capture, VR non testée) |
| 7 | M02 : meuble pivotant P02, base, inspection (V0.3) | à faire |
| 8 | M03 : avis, circulaire HN-01, P03, fin C01 (V0.4) | à faire |
| 9 | Direction artistique, son, profilage VR, recette C01 (V0.5) | à faire |

## Identifiants stables (C01)

- Indices M01 : `CL_BED`, `CL_LOCKER`, `CL_PACK`. Solution P01 : lit = 6-2, casier = K-12, paquetage = P-3.
- P02 : 3 cadrans, symboles tasse/plume/clé/roue, solution tasse/plume/clé.
- P03 : avis Administration/Étoile + registre HN-01.
- Checkpoints : CP01A, CP01B, CP02A, CP02B, CP03A, CP03B.
- Le détail complet est dans `docs/conception/06_Chapitre_01_implementation.md`.

## État actuel

- v2 : projet Godot minimal (pas encore de scène), logique pure de P01 (`scripts/puzzles/puzzle_p01_affectation.gd`), 10 tests GUT qui passent avec Godot 4.7.2 + GUT 9.7.1 (vérifié en local headless).
- v3 : salle greybox de test, joueur 1re personne (`scenes/joueur_pc.tscn`, `scripts/joueur/`), manette (sticks, A = interagir, Back = carnet, Start = pause). 27 tests GUT OK et export Windows réussi en local. Pas encore testé à la vraie manette ni sur Windows par Tibo.
- v5 : OpenXR activé (`xr/openxr/enabled`, `startup_alert=false`). Au démarrage `ModeJeu` choisit VR si un casque OpenXR est prêt, sinon PC ; `-- --pc` force le PC (`lancer_jeu_pc.bat`). Joueur VR `scenes/joueur_vr.tscn` : stick gauche = marcher vers le regard, stick droit = crans de 30° (rotation autour de la tête), mains = blocs provisoires. Actions OpenXR = carte par défaut de Godot (`primary` = joystick). 46 tests OK, export OK. **Jamais testé dans un vrai casque.** Le déplacement physique dans la pièce (room-scale) ne pousse pas encore la capsule de collision.
- v6 : `EtatJeu` (drapeaux, valeurs, indices sans doublon, checkpoint, point sûr par ID) et `ServiceSauvegarde` (JSON dans `user://sauvegardes/<slot>.json`, `.tmp` vérifié puis remplacement, ancienne version en `.bak`, reprise du `.bak` si le principal est abîmé, refus d'une version de format plus récente). Attention : en JSON les entiers reviennent en float. Pas encore branché au jeu (autoload à faire avec M01).
- v7 : autoload `Jeu` (`scripts/jeu.gd`) = `etat` (EtatJeu), `donnees` (DonneesJeu, lit `data/c01/indices.json`), `interactions` (ServiceInteraction). Objet interactif = `Interactif` (Area3D, couche 2, `id_entite`, `id_action`, `libelle`, `id_indice`). Le carnet est calculé depuis `etat.indices` + données (rien en double). Un test vérifie que chaque `id_indice` des scènes existe dans les données. `export_presets.cfg` inclut `data/*.json`. Dans `tools/captures.gd` (script SceneTree), utiliser `root.get_node("Jeu")` et non `Jeu`. Interaction VR jamais testée en casque ; pas encore de son de notification.
- v8 : scène de départ = `scenes/camp/camp_c01.tscn`, **générée** par `tools/construire_camp.gd` (`godot --headless --path . -s tools/construire_camp.gd`). Relancer le script écrase la scène : modifier le script, pas la scène, tant qu'on reste en greybox. Nord = -Z. Secteurs : `camp_arrival` (spawn_arrival, accueil + Kranz, tableau CL_BED, Enzo, plan), `camp_store` (comptoir, registre CL_PACK, magasinier, crate_P3), `camp_cour` (mât, puits, bench_wait, Pappel), `barracks_06` (lits bed_6_1..6, casiers K-10..13 dont locker_K12 = CL_LOCKER, table, poêle, cabinet_pivot, Olek, Ada, spawn_barracks_06), `batiments_fermes` (B5, B7, Administration, Cuisine, Atelier : portes fermées avec message), `enceinte` (clôture, portail gardé, miradors). PNJ = capsules + nom, sans dialogue. Logique de niveau commune `scripts/niveau.gd` (joueur PC/VR, interface `scenes/ui/interface.tscn`, apparition au `point_sur` sauvegardé sinon au point par défaut). Ancienne salle de test : `scenes/salle_test.tscn`. Tests de marche : on passe les portes ouvertes, pas les fermées ni la clôture.
- v9 (allure, choix de Tibo avant M01) : matériaux procéduraux maison dans `shaders/` (planches, toit bitumé, sol herbe/terre, bruit commun `bruit.gdshaderinc`), aucun asset externe donc aucune licence à gérer. Bâtiments : soubassement en pierre, toit à deux pentes + pignons, fenêtres encadrées avec volets, plancher, battant de porte ouvert, enseigne sur planche, cheminées, lampes de plafond. Clôture : poteaux + 6 fils (collision par blocs invisibles), portail en bois, miradors détaillés. Vallée : collines, montagnes, forêt de sapins générée au lancement (`scripts/decor/foret.gd`, MultiMesh ; en headless les MultiMesh perdent leurs positions à la sauvegarde, d'où la génération à l'exécution). Personnages : `scripts/decor/fabrique_personnage.gd` + `data/personnages.json` (palettes du book : kranz, pappel, enzo, olek, ada, magasinier) ; oie M. Piston (`piston_oie`) dans la cour. Décor : tonneaux, caisses, corde à linge, tas de bois, flaques, lampadaires, panneau d'avis (futur M03), potager. Ambiance : soleil chaud, SSAO, brume bleutée. Coût VR non mesuré (beaucoup de CSG : à convertir en maillages avant le profilage).
- v10 (personnages Blender) : Julo, Boulon, Kranz modelés dans Blender par script (`tools/blender/creer_personnages.py`), pose A, squelette 19 os, animation de respiration « Idle » jouée en boucle (`scripts/decor/animation_repos.gd`). Kranz (`npc_kranz`) utilise son modèle dans l'accueil ; les autres PNJ gardent la silhouette. Julo et Boulon existent en modèle (Boulon apparaîtra dans `base_common`, M02). Captures 09 (Kranz de près), 12 et 13 (vitrine). Pas encore : visages expressifs, mains à doigts, animations de marche/parole.
- v11 (Julo qualité V2) : Tibo a fait Julo avec **Meshy** (IA 3D) : `sources/meshy/julo_meshy_original.glb` (104 000 triangles, 1 matériau PBR 2K couleur/rugosité-métal/normale, squelette Mixamo 52 os avec doigts, animations Walking et Running, sourire figé dans le visage, pas de clés de forme d'expression). Préparé par `tools/blender/preparer_meshy.py` (Blender 4.0) : taille 1,78 m (échelle sur l'objet squelette pour ne pas fausser les animations), 45 000 triangles (le visage garde sa densité, sinon les coutures d'UV se fendent), animation Idle de 8 s ajoutée. Godot fabrique les LOD à l'import ; il extrait les textures en `assets/personnages/julo_Image_*.png` (ignorées par git, régénérées). Essai MakeHuman (A2) gardé : `tools/blender/julo_base_mpfb.py`, `docs/personnages/julo_G1.md`. Licence : offre Meshy payante de Tibo (confirmé le 16/12), image source faite avec ChatGPT puis Meshy image-vers-3D. Boulon (v12) : même méthode, `sources/meshy/boulon_meshy_original.glb` 87 000 -> 45 000 triangles, 1,66 m ; squelette de 28 os SANS doigts (limite Meshy pour ce modèle). Kranz (v13) : `sources/meshy/kranz_meshy_original.glb` 92 000 -> 45 000 triangles, 1,77 m, squelette 52 os avec doigts ; lunettes rondes (variante permise par le cahier, le book disait rectangulaires). Budget VR : 45 000 triangles max pour Julo et les pilotes, viser 25 000 à 30 000 pour les PNJ secondaires ; LOD automatiques de Godot. Limites : pas d'expressions faciales (visage sculpté souriant), pas d'os de mâchoire/yeux, poids de peau et déformations non testés en jeu, VR NON MESURÉ.

- v14 (M01 jouable) : dialogues dans `data/c01/dialogues.json` (format `{debut, lignes:{id:{locuteur, texte, suivant | choix[{texte, suivant, effets}], effets}}}` ; effets = drapeaux, valeurs, ajouter, checkpoint [id, point]). `ServiceDialogue` (`scripts/dialogue/`) lit et avance ; `QueteM01` (`scripts/quete/`, statique) déduit l'étape UNIQUEMENT des drapeaux (M01_lancee, CL_*, assignment_valid, entree_B6, paquetage_range, parle_olek_M01, parle_ada_M01, M01_done) : rien en double, la sauvegarde reste juste. `FormulaireP01` (`scripts/puzzles/`) présente P01 en questions à choix (lit / casier / paquetage), verdict « Refusé. À vérifier : … », ne redemande que les cases fausses, aide en 3 niveaux. Voie A = `voie_P01=A` ; voie B = `voie_P01=B` + `suspicion_camp` +10. Checkpoints : CP01A (fin Kranz, spawn_arrival), CP01B (formulaire validé, spawn_store), CP01C (paquetage rangé au lit 6-2, spawn_barracks_06) ; sauvegarde immédiate dans le slot `auto`, chargée au lancement sauf `--nouvelle-partie` (désactivée quand Godot tourne avec `-s`, donc tests et captures). Interface : panneau de conversation en bas (`PanneauConversation`), objectif en haut à droite, bulle 3D en VR (`BulleVR`). Commandes : E / A / clic = valider, molette / croix = choisir, 1 à 4 = choix direct, Échap / Start = quitter ; VR : gâchette = valider, stick droit haut/bas = choisir. Zone `zone_barracks_06` (`ZoneJeu`). 108 tests OK, captures 17 à 22. Limites : VR jamais testée en casque, pas de voix ni de sons, PNJ immobiles pendant les dialogues, formulaire non sauvegardé en cours de remplissage.

- v15 (objets Blender, demande de Tibo) : 12 objets modélisés pièce par pièce par `tools/blender/creer_objets.py` (Blender 4.0) : lit superposé, casier, caisse, tonneau, table, banc, poêle, comptoir, étagère, paquetage, bureau, classeur. Arêtes chanfreinées, UV au mètre (le fil du bois suit chaque planche), 8 matériaux PBR partagés (bois brut/ciré/sombre, métal peint, fonte, laine, toile, papier) dont les textures 1024 px sont calculées par `tools/blender/textures_objets.py` (numpy, aucune image externe, aucune licence). Export glTF séparé : `assets/objets/<id>.gltf` + `.bin`, textures communes dans `assets/objets/textures/`. Source : `sources/blender/objets_c01.blend`. De 220 (banc) à 2 464 (comptoir) triangles par objet. Dans le camp, `_objet()` de `construire_camp.gd` pose le modèle (nœud « Modele ») dans un groupe qui garde l'ancien nom (bed_6_2, crate_P3…) avec une collision en boîte. Test `test/unit/test_objets.gd`. 111 tests OK, captures 23 à 26. Limites : textures procédurales (pas de photo ni de peinture à la main), pas d'occlusion ambiante cuite, coût VR NON MESURÉ. Restent en formes simples : bâtiments, tableau, plan, puits, mât, meuble pivotant (M02), clôture.

- v16 (objets, lot 2, « on continue dans cette lignée ») : 14 objets de plus dans `creer_objets.py` : tableau d'affectation, plan du camp, panneau d'avis (papier et texte restent dans Godot), puits (pierre, treuil, seau, toit), mât (socle en pierre, drisse, sans drapeau), abreuvoir, lampadaire, tas de bois (grand et petit), corde à linge (linge suspendu, pinces), meuble à rayonnages `armoire_rayonnages` (= cabinet_pivot, décor seulement avant M02), gamelle, tampon, registre. 4 textures de plus : pierre, tôle, linge, cuir (`textures_objets.py <dossier> [noms…]` ne refait que celles demandées). 26 objets au total, de 188 à 2 552 triangles. 111 tests OK, captures 27 à 30. Restent en formes simples : bâtiments, guérite, clôture, miradors, potager, flaques.

- v17 (objets, lot 3, bâtiments et enceinte) : `mirador` (pieds contreventés, plateforme, garde-corps en planches, toit pyramidal bitumé, projecteur, échelle tournée vers le camp), `cloture_troncon` (poteau + 3 m de 6 fils barbelés + bavolet de 3 fils incliné vers l'intérieur ; posé par tronçons mis à l'échelle de chaque côté) + `cloture_poteau`, `portail` (vantaux en planches avec écharpes, barbelés, lampe ; texte « STALAG 47-B » dans Godot), `toit_<l>x<p>` (6 tailles : voligeage, carton bitumé, liteaux, bandeaux, faîtage), `fenetre` (petits carreaux en verre transparent, appui, volets ouverts), `porte_ouverte` / `porte_fermee` (encadrement, marche, vantail à barres en Z ; la collision de la porte fermée est une boîte `_solide`), `cheminee`, `enseigne`. Les murs restent en CSG (collisions, ouvertures) avec le shader de planches ; les formes simples restantes (soubassements, etc.) utilisent les textures Blender en triplanaire (`_materiau_texture`). 2 textures de plus : bitume, verre. 111 tests OK, captures 31 à 34. Reste en formes simples : murs et pignons (shader), potager, flaques, vallée.

- v18 (objets, lot 4, nature) : `sapin_a/b/c` (tronc + 6 à 9 étages de branches étoilées et retombantes, 224 à 324 triangles), `rocher_a/b` (icosphère déformée), `souche`, `potager` (4 planches de culture, choux, poireaux, tuteurs et ficelle), `arrosoir`, `brouette`. 5 textures de plus : aiguilles, écorce, roche, terre, feuilles. `scripts/decor/foret.gd` prend maintenant les maillages Blender (`Foret.maille_modele(id)`) en un MultiMesh par variante : 500 sapins, 70 rochers, 18 souches (retour aux cônes simples si les modèles manquent). Potager, brouette, arrosoir, rochers et souche posés dans le camp. 112 tests OK, captures 35 à 37. Coût VR de la forêt NON MESURÉ (environ 140 000 triangles de sapins, un seul appel de dessin par variante et par matériau).

- v19 (objets, lot 5, murs) : `coque_<l>x<p>x<h>_<porte>_<murs>` pour les 7 types de bâtiments (`BATIMENTS` dans `creer_objets.py`, mêmes ouvertures que `_batiment()`, décalage de porte nul) : soubassement en moellons, ossature, clins horizontaux de 20 cm en relief (bardage `bois_brut`, `bois_sombre` ou `bois_gris` selon `mat_murs`), lambris intérieur (texture `lambris`), planches d'angle, pignons en planches verticales avec couvre-joints, plafond à poutres. Dans `_batiment()`, si la coque existe : le CSG des murs est CACHÉ mais garde ses collisions (vérifié : un CSG invisible bloque toujours), et les pignons CSG ne sont plus créés. 5 400 à 27 600 triangles par coque (environ 150 000 pour le camp ; LOD automatiques de Godot ; coût VR NON MESURÉ). 113 tests OK. Si un bâtiment change de taille ou d'ouvertures dans `construire_camp.gd`, il faut ajouter la même ligne dans `BATIMENTS` et relancer Blender, sinon il garde l'ancien rendu CSG.

- v20 (décor, lot 6, relief, sol et flaques) : `relief_lointain` (Blender, un seul maillage de 10 560 triangles) : couronne de collines de 140 à 300 m et de montagnes de 270 à 490 m autour du camp, vallée ouverte au sud pour la route (`hauteur_relief()` dans `creer_objets.py`). Couleur par sommet (attribut « Col », exporté en COLOR_0) : teinte du terrain en couleurs linéaires accordées au sol (prés, alpages, roche, neige sur les plus hauts sommets) et part de forêt en alpha, dessinée en houppiers par `shaders/relief.gdshader`. Sans ombre portée. `flaque_a/b/c` (196 triangles chacune, plates) : eau au centre (rouge = 1), auréole de boue qui s'efface (alpha), `shaders/flaque.gdshader` (eau sombre très lisse qui reflète le ciel, petites rides animées). 10 flaques (`FLAQUES` dans `construire_camp.gd`), dont 4 dans les ornières de la route. Le sol (`Sol`, CSG gardé pour la collision) prend `shaders/sol.gdshader` avec 4 textures PBR de plus dans `textures_objets.py` (herbe, terre_battue, gravier, boue) : herbe dehors, terre battue dans le camp, boue dans les creux, et les chemins de gravier (`CHEMINS`) dessinés par le shader (bords irréguliers, ornières boueuses sur la route) à la place des 4 pavés « chemin ». Les matériaux du relief et des flaques sont posés au lancement par `scripts/decor/surcharge_materiau.gd` (un outil ne peut pas enregistrer de réglage dans un glTF instancié). `captures.gd` : option `--vues=01,38`, caméra libre à 1 200 m, vues 38 à 42. 115 tests OK. Coût VR NON MESURÉ : +12 500 triangles environ, mais une quinzaine de sphères et cônes en moins ; le shader du sol lit 9 textures et calcule 4 bruits par pixel sur tout le sol (c'est le point à surveiller en VR).

- v21 (reprise de l'audit v18, `docs/audit/`) : réponse point par point dans `docs/audit/reponse_audit_v18.md`. Mode diagnostic (autoload `Diagnostic`, `scripts/diagnostic/diagnostic.gd`) : F3 panneau, F4 enregistrement CSV dans `user://diagnostic/`, `-- --mesure=30 [--zones=…]` parcourt les 6 zones de l'audit puis quitte (sauvegarde coupée) ; `mesurer_pc.bat`, `mesurer_vr.bat`. Rien d'estimé : « indisponible » sinon. Commit lu dans `commit.txt` (écrit par la CI avant l'export, ignoré par git). P01 libre (décision D08 de Tibo, test). Forêt en cellules de 64 m (`par_cellules`, `-- --foret=bloc` pour comparer), rochers et souches coupés à 90 m : comptes mesurés sur la machine de build, primitives −2 à −60 %, appels de dessin +150 à +200. Test des objets renforcé (non indexé, transformations, profondeur, tous les modèles du dossier). `tools/inventaire_personnages.gd` → `docs/personnages/inventaire_glb.md` (Boulon : un doigt par main ; aucun os de visage ; Walking/Running présents mais non joués). CI : checkout@v5, upload-artifact@v6. Herbe : deuxième lecture de texture pour casser la répétition. 122 tests OK. Capture 43 (panneau diagnostic).

- v22 (menu, pause, options ; point 2 de la réponse à l'audit) : la scène principale devient `scenes/menu_principal.tscn` (`scripts/ui/menu_principal.gd`) : le vrai camp en décor (scène instanciée SANS son script de niveau : ni joueur ni interface), caméra fixe sur la route, menu Continuer (grisé sans sauvegarde, avec minutes de jeu), Nouvelle partie (confirmation, efface l'emplacement auto), Options, Quitter. En VR : panneau de texte devant le regard (stick droit choisir/régler, gâchette valider, B retour). Menu de pause dans `niveau.gd` : Échap / Start (PC), bouton menu de la manette gauche (VR) ; met l'arbre en pause (XROrigin3D en PROCESS_MODE_ALWAYS) ; Reprendre, Carnet, Options, Sauvegarder et revenir au menu, Sauvegarder et quitter (sauvegarde de l'état, sans la position exacte : on reprend au dernier point sûr). Modèle commun `MenuListe` (PC et VR), vue `VueMenu`. Réglages `Reglages` (`user://options.cfg`, à part des sauvegardes) : volume, sensibilité souris (5 = 0,0025 d'origine), inverser l'axe vertical, plein écran, noms au-dessus des PNJ (accessibilité, demandé par l'audit), VR rotation 30/45/60° ou continue ; appliqués via `Jeu.reglages_changes`. `temps_de_jeu` compte enfin. `Diagnostic --mesure` passe du menu au camp tout seul. Captures 44 à 46 (`--scene=menu`, option de vue « pause »). 129 tests OK. VR NON TESTÉE.

- v23 (Enzo et le magasinier Meshy, GLB de Tibo du 17/12) : `sources/meshy/enzo_meshy_original.glb` (102 764 triangles) et `magasinier_meshy_original.glb` (90 510), même format que le trio (squelette Mixamo 52 os avec doigts, Walking + Running, 1 matériau PBR 2K). `preparer_meshy.py` sans changement : Enzo 1,80 m, magasinier 1,72 m (taille du book, casquette comprise), **30 000 triangles** chacun (budget des PNJ secondaires), Idle de 8 s. `data/personnages.json` : clé `modele` pour les deux ; camp régénéré (`npc_enzo` près du tableau d'affectation, `npc_storekeeper` derrière le comptoir). LOD Godot lus : Enzo 7 499 / 3 552 / 645, magasinier 7 499 / 3 706. Le magasinier a des proportions de caricature (grosse tête sous la casquette : os de la tête à 78 % de sa taille), d'où la borne basse du test de taille passée de 0,80 à 0,75. `captures.gd` : option `vitrine_ids`, une seule vitrine à la fois, vues 47 à 52. Les .bat de lancement et de mesure importent d'abord (`--headless --import`) : correctif du 16/12 au soir, refait ici. 129 tests OK. Limites : visages figés, aucun os de visage, PNJ immobiles (Idle seul), coût VR NON MESURÉ.

## Journal

- 2026-12-17 — Tibo envoie les GLB Meshy d'Enzo et du magasinier. v23 : les deux dans le camp (30 000 triangles chacun). 129 tests OK.
- 2026-12-16 — Tibo : « on peut continuer » (v21 poussée). v22 : menu principal, pause, options. 129 tests OK.
- 2026-12-16 — Tibo envoie un audit de la v18 et choisit « P01 libre ». v21 : diagnostic, forêt en cellules, inventaire GLB, CI Node 24. 122 tests OK. Zip cumulatif v19 + v20 + v21.
- 2026-12-16 — v20 : lot 6 (relief lointain, sol texturé, route à ornières, flaques). 115 tests OK. Zip cumulatif v19 + v20.
- 2026-12-16 — v19 : lot 5 (murs des bâtiments en Blender), livré sans retour de Tibo à ce jour (v18 poussée). 113 tests OK.
- 2026-12-16 — Tibo : « impeccable, on peut continuer ». v18 : lot 4 (sapins, rochers, potager). 112 tests OK.
- 2026-12-16 — Tibo : « impeccable, on peut continuer ». v17 : lot 3 (miradors, clôture, portail, toits, fenêtres, portes). 111 tests OK.
- 2026-12-16 — Tibo : « on continue dans cette lignée ». v16 : lot 2 d'objets Blender (cour, affichage, petits objets). 111 tests OK.
- 2026-12-16 — Tibo : « reprendre les objets avec Blender ». v15 : 12 objets Blender (mobilier de M01) avec textures PBR maison. 111 tests OK.
- 2026-12-16 — Tibo choisit « M01 jouable avec le trio ». v14 : dialogues Kranz/Enzo/Olek/Ada/Pappel/magasinier, formulaire P01, voies A/B, checkpoints et sauvegarde branchée. 108 tests OK.
- 2026-12-15 — v2 : création du dépôt, mémoire, CI tests, P01. Godot 4.7.2 choisi.
- 2026-12-15 — Tibo : dépôt public + manette sur PC demandés.
- 2026-12-15 — v3 : étape 1 (greybox, joueur PC clavier/souris/manette, build Windows en CI).
- 2026-12-15 — Tibo : envoyer des captures à chaque mise à jour. Script `tools/captures.gd` ajouté.
- 2026-12-15 — Tibo a choisi la VR comme étape suivante.
- 2026-12-15 — v5 : étape 2, VR OpenXR (stick + crans), choix auto PC/VR, capture 05_vr_mains.
- 2026-12-15 — Tibo sans PC jusqu'au 16 au soir : on avance sur ce qui se teste sans casque.
- 2026-12-15 — v6 : étape 3, sauvegarde (`scripts/etat/`). 61 tests OK. Pas de changement visible, donc pas de nouvelle capture.
- 2026-12-15 — v7 : étape 4, interactions + carnet + 3 indices M01 dans la salle de test. 74 tests OK, captures 06 à 08.
- 2026-12-15 — v8 : étape 5, greybox du camp C01 (scène de départ). `scenes/boot.tscn` et `scripts/boot.gd` supprimés (commande git rm donnée). 84 tests OK, 10 captures.
- 2026-12-15 — Tibo : « bon début, encore beaucoup de travail » ; choisit d'améliorer l'allure du camp avant M01.
- 2026-12-15 — v9 : allure du camp (matériaux, toits, clôture, vallée, personnages aux couleurs du book). 88 tests OK.
- 2026-12-16 — v13 : Kranz Meshy dans le jeu (accueil + vitrine). Trio pilote complet en Meshy.
- 2026-12-16 — v12 : Boulon Meshy dans le jeu (Tibo : offre Meshy payante, attention aux triangles pour la VR).
- 2026-12-16 — Tibo fournit le cahier qualité personnages V2. Essai MakeHuman pour Julo (« plutôt réussi »), ChatGPT ne donne rien de bon, Tibo fait Julo avec Meshy. v11 : Julo Meshy préparé dans Blender et placé dans le jeu. 90 tests OK.
- 2026-12-16 — Tibo : « reprendre les personnages avec Blender ». v10 : script Blender + Julo, Boulon, Kranz (GLB + .blend), Kranz dans l'accueil, vitrine en capture (12, 13). 90 tests OK. À valider sur images avant de faire Enzo, Ada, Olek, Pappel, magasinier.
- 2026-12-15 — v4 : fichiers .bat pour Windows (installer, tests, jeu, éditeur, captures). Non testés sur Windows par Claude.
- 2026-12-15 — Tibo : tests lancés sur son PC Windows avec les .bat, tout est OK.
