# Direction technique et graphique — proposition à valider
Ce document fixe des objectifs, pas des mesures obtenues. Le moteur Godot 4 et OpenXR sont proposés ; Claude doit identifier une version stable compatible avec ses outils et vérifier les API avant de coder. Cible : Windows 64 bits, PC VR via runtime OpenXR compatible Quest 3 connecté (Link/Air Link ou autre runtime compatible), pas d'APK autonome dans V1. PC classique jouable sans casque ni runtime actif. Prévoir une RTX 4070 comme référence de test, sans garantir les résultats.

## Identité visuelle
Style 3D semi-réaliste stylisé : architecture, bois, pierre, tissu et lumière crédibles ; silhouettes humaines légèrement caricaturales, expressions lisibles, décors travaillés, pas de caricature ethnique. Palette : verts sourds et ocres du camp, ambre chaud de la base, brumes bleutées de la vallée ; contrastes plus froids au relais. Les Nazis sont les antagonistes, pas des héros glamour. Les textures doivent apporter du détail sans surcharge géométrique. Les affiches et enseignes sont fictives. Aucun asset repris de la série ; documenter les licences des modèles, textures, sons, polices, voix et musiques.

## Budget de performance (première cible à ajuster)
| Paramètre | Cible initiale |
|---|---|
| PC VR | 90 Hz si stable (11,11 ms par image), profil 72 Hz si nécessaire (13,89 ms) |
| PC classique | 60 fps stables en 1080p/1440p selon réglages |
| Marge VR à 90 Hz | CPU et GPU chacun idéalement sous 9–10 ms en scène de référence ; ne pas additionner mécaniquement les deux |
| Pics | p95 et p99 des temps de rendu CPU/GPU, proportion d'images manquées/reprojetées ; mesurer en casque |
| PNJ actifs proches | cible de départ 8–12 PNJ avec IA complète, profils simplifiés au loin ; à mesurer |
| Textures | 2K héros/éléments proches, 1K accessoires, atlas et compression adaptée ; 4K seulement si bénéfice mesuré |
| Lumières | éclairage majoritairement précalculé, ombres dynamiques limitées ; pas de lumière dynamique sur chaque lampe |
| Physique | objets manipulables actifs dans la zone proche, sommeil et pooling, aucun décor entier en rigid bodies |
| Streaming | secteurs et LOD chargés selon proximité ; préchargement asynchrone quand possible, sans bloquer le thread principal ; profilage des transitions |

Ne pas promettre 90 fps au vu du matériel seul. Mesurer avec le casque, résolution effective et réglages connus, SteamVR/OpenXR et logiciel de liaison configurés, distinguer rendu jeu/compositeur/transport. Faire trois parcours reproductibles de 5 minutes (cour, base, passage), relever p50/p95/p99 si disponibles, pics, images manquées et reprojection, temps de chargement, VRAM/RAM. Comparer exactement la même scène et les mêmes réglages d'une version à l'autre. Le profil de confort doit aussi être testé à 72 Hz si nécessaire. Un relevé sans mesures VR réelles est signalé « non mesuré », pas un succès.

## Architecture
- Une simulation et des données de quête partagées entre PC et VR ; deux adaptateurs d'entrée et deux présentations. Pas de duplication des scripts de progression.
- `GameState` contient les états persistants, `QuestManager` vérifie conditions et transitions, `InteractionService` normalise les actions, `DialogueService` gère les répliques et les choix, `SaveService` gère sauvegarde et migration, `WorldDirector` applique les états de zone, `Accessibility` garde les préférences.
- Exemple de signaux : `interacted(entity_id, action_id)`, `clue_recorded(clue_id)`, `puzzle_solved(puzzle_id)`, `objective_changed(quest_id, step_id)`, `checkpoint_saved(slot_id)`. Transitions idempotentes, validées par état courant. Les signaux ne sont pas un substitut à la sauvegarde des données.
- Données de missions en JSON ou Resources Godot typées avec identifiants stables, clés de localisation FR, pas de textes critiques uniquement dans le code. Écrire un validateur : doublons, objectifs manquants, références inconnues, transitions sans issue, indices inaccessibles. Tests unitaires de logique, tests d'intégration et tests manuels.
- Scènes séparées : `boot`, `main_menu`, `camp_surface`, `barracks_06`, `base_common`, `puzzle_*`. Un monde de type secteurs connectés est préférable à une immense scène monolithique. Éviter les écrans de chargement fréquents ; une transition de couloir reste acceptable.
- Sauvegarde : version de schéma, slot manuel, autosave checkpoints, écriture temporaire puis remplacement atomique si possible, sauvegarde précédente conservée. Sauver les IDs de quêtes, indices, objets critiques, options, état de zone et position sûre. Au chargement, recréer les objets de mission et désactiver les déclencheurs déjà consommés. Tester corruption, interruption et migration. Pas de sauvegarde dépendant de coordonnées d'objet physiques fragiles.

## Commandes et confort
| Action | PC | PC VR |
|---|---|---|
| Déplacement | ZQSD / WASD remappable | stick ou téléportation sur surfaces valides |
| Tourner | souris | snap 30/45° ou rotation continue réglable |
| Interagir | E / clic configurable | rayon ou main proche, gâchette/grip configurable |
| Examiner | clic / touche dédiée | tenir et tourner ou examen assisté |
| Carnet | Tab | bouton configurable / panneau à distance réglable |
| Inventaire | touche configurable | panneau ou emplacement accessible en position assise |
| Pause / quitter | Échap | menu contrôleur / bouton accessible |

Calibrage taille et sol, mode assis/debout, main dominante, vignette optionnelle, vitesse réglable, sous-titres dimensionnables, texte à fort contraste, pas de roulis de caméra, secousses désactivables, aucune cinématique imposant la tête. Éviter les actions exigeant de se pencher au sol, de marcher physiquement ou de maintenir les bras levés. Les saisies à distance et la rotation assistée sont équivalentes. Les objets importants ont une zone de snap généreuse, feedback visuel/sonore/haptique optionnel. Pas de puzzle exclusivement audio/couleur, pas de timer bloquant par défaut. Les contrôles doivent être remappables et les dialogues se poursuivre sans bloquer la tête. Test de confort individuel : tout symptôme de malaise impose l'arrêt du test, pas de contrainte de durée.

## Ordre de fabrication graphique
1. Greybox : proportions humaines, collisions propres, éclairage neutre, parcours lisible.
2. Vertical slice : un baraquement, une cour, un bureau, une petite pièce de base ; quelques personnages avec visages et animations crédibles. Établir la direction artistique avant duplication.
3. Profilage PC VR puis remplacement progressif par assets définitifs. Ne pas cumuler qualité visuelle, streaming et nouvelles zones dans une même version sans possibilité de retour.
4. Comparer captures PC à résolution fixe et captures casque ; pas de visuel conceptuel présenté comme capture réelle. Vérifier les mains, clipping, texte, ombres, flicker, matériaux et silhouette à distance.
