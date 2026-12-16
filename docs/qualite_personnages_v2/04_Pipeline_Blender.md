# Cahier technique Blender — production temps réel

## A. Pipeline et jalons
| Étape | Travail | Preuve avant étape suivante |
|---|---|---|
| A0 | Archiver maquette, fixer version Blender/Godot, identifier rig et scripts actuels | Inventaire et sauvegarde, mesures initiales |
| A1 | Concept HD cohérent et palette | Accord du créateur sur la silhouette et le visage |
| A2 | Blockout anatomique propre | Turnaround gris, silhouettes noires, proportions en mètres |
| A3 | Sculpture high-poly des masses, visage et vêtements | Gros plans neutres et poses, sans textures pour cacher les volumes |
| A4 | Retopologie, UV et bake | Wireframe, compte de triangles, UV et cartes de test |
| A5 | Textures PBR et matériaux | Rendus sous deux lumières et contrôle des coutures |
| A6 | Rig, expressions et animations | Tests articulaires, vidéo et poses extrêmes |
| A7 | LOD et export GLB | Rapport de chaque niveau et import propre |
| A8 | Intégration et profilage PC/VR | Recette complète, comparatifs, validation du créateur |

Le modèle high-poly est une source de détail, il ne doit pas être chargé dans le jeu. Un modèle de qualité construit manuellement, ou un modèle d'origine externe avec licence compatible et retravaillé, sont acceptables. Un script Blender de primitives sert au blockout, pas de preuve de qualité finale. Si Claude ne dispose pas d'outils de sculpture ou de textures adaptés, signaler la limite et remettre un brief pour intervention manuelle plutôt que prétendre avoir obtenu le résultat.

## B. Géométrie, échelle et topologie
- Unités métriques ; taille mesurée du sol au sommet du crâne hors accessoire. Appliquer et vérifier transformations, orientation et échelle après export. Origine cohérente au sol, pose de repos documentée.
- Boucles de déformation autour des yeux, lèvres, épaules, coudes, poignets, hanches, genoux et doigts. Éviter les triangles mal placés dans les zones fortement déformées ; triangulation contrôlée en sortie. Éliminer faces dégénérées, normales inversées, doublons et géométries inutiles. Les ouvertures intentionnelles des vêtements sont documentées, pas interdites indistinctement.
- Les pièces rigides (lunettes, ceinture, outil) sont séparées ou attachées de façon adaptée. Supprimer la géométrie corporelle définitivement masquée uniquement si elle ne sert pas aux variantes de costume. Contrôler les pénétrations aux articulations.
- LOD 0 proposé : 30 000–50 000 triangles par humain principal habillé, accessoires portés inclus. LOD 1 : 15 000–25 000 ; LOD 2 : 5 000–10 000 ; LOD 3 : 1 000–3 000. Ce sont des budgets, pas un minimum de qualité ; moins est acceptable si le rendu et les déformations sont bons. Les meshes de mains FPS et accessoires détachés sont comptés séparément dans le rapport. Oie et foule : budget spécifique selon mesures.
- Cible initiale : 2–4 matériaux opaques par personnage, hors exceptions justifiées (yeux, accessoires modulaires). Rapporter surfaces, meshes et appels de rendu constatés ; ne pas assimiler un matériau à un draw call exact.

## C. UV, bake, textures
Créer UV sans étirement visible ; densité de texels homogène, plus de place au visage et aux mains si nécessaire. Marges adaptées aux mipmaps (point de départ 8–16 pixels sur atlas 2K, à tester). Chevauchements uniquement intentionnels et documentés. Vérifier bake de normales et artefacts de cage, coutures visibles, orientation des normales après import. Sauvegarder sources et exports.

| Carte | Attente |
|---|---|
| Base color | Couleur sans ombre directionnelle peinte, variations localisées, espace couleur sRGB |
| Normal | Coutures, rides, matière ; carte en espace tangent, import non-couleur, vérifier convention et tangentes |
| Roughness | Variations plausibles tissu/peau/cuir/métal ; données linéaires |
| Metallic | Métal réellement exposé ; peau et tissu non métalliques ; données linéaires |
| AO | Occlusion de détail sans noircir excessivement ; données linéaires |

2K pour principaux, 1K pour accessoires si suffisant, 4K seulement après comparaison visuelle en casque et coût VRAM. Packing ORM possible (R occlusion, G roughness, B metallic) avec vérification de l'import. Les matériaux procéduraux complexes de Blender doivent être convertis en textures et matériaux compatibles export ; ne pas présumer que les nodes se transfèrent. Préférer cheveux en masses opaques plutôt que multiples couches transparentes. Vérifier mipmaps et scintillement. Consigner résolution, format, compression et poids disque/VRAM observée si disponible.

## D. Squelette, visage et animation
- Humanoïde : root, bassin, colonne, cou, tête, clavicules, bras/avant-bras, mains, doigts, cuisses, tibias, pieds et orteils si utile. Nommage cohérent et hiérarchie documentée ; réutiliser le standard existant si compatible. IK de travail autorisée ; exporter ou baker les déformations nécessaires et vérifier le résultat dans Godot.
- Poids normalisés ; viser 4 influences par sommet pour la compatibilité et le coût, davantage uniquement si le pipeline cible le supporte et le justifie. Tester doigts et pouces (poing, prise cylindrique, pince), bras levés, coude fléchi, flexion du genou, position assise, torsion du torse. Pas d'effondrement majeur ni d'intersections gênantes visibles en jeu.
- Visage : shape keys/morph targets et/ou os faciaux compatibles avec l'export. Au minimum clignement indépendant ou bilatéral, regard, ouverture mâchoire, sourire, sourcils relevés/froncés, lèvres et joues. Prévoir visèmes utiles au dialogue (ex. A, E/I, O/U, M/B/P, F/V) ; test sur une courte réplique réelle. Le choix de synchronisation labiale reste à définir, pas de promesse de lip-sync automatique.
- Clips communs : idle 8–12 s, marche, départ/arrêt, rotation, parole, écoute, surprise, agacement, rire, prise/remise d'objet. Ajouter 3 gestes signature/personnage. Les durées sont indicatives. Boucles propres, pieds ancrés, cadence cohérente ; distinguer animation in-place et root motion selon contrôleur existant. Tester blend de marche/idle et transition de dialogue. Aucune animation imposée de la tête du joueur VR.
- LOD animés : mêmes points d'attache et proportions ; conserver les expressions nécessaires aux distances où elles sont visibles. Simplifier os/morphs uniquement si compatible avec le rig importé et après validation. L'oie a son squelette propre.

## E. Fichiers à remettre
`characters/julo/source/julo.blend`, textures source, `export/julo_lod0.glb` à `julo_lod3.glb` (ou convention existante documentée), dossier animations si séparées, fiche matériau/rig/LOD, licence et captures. Les noms sont exemples adaptables. Inclure les sources nécessaires sans chemins absolus fragiles. Vérifier réouverture sur une autre machine, export sans high-poly ni objets de travail. Réutiliser les scènes et scripts existants par adaptateur si besoin, ne pas casser IDs de quêtes ou sauvegardes. Export glTF/GLB : inspecter les matériaux, axes, skin, morphs, clips et attaches dans le moteur, pas seulement la présence du fichier.
