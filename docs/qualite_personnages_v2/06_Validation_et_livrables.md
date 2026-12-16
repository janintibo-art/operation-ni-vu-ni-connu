# Validation et livrables — conditions de passage

## 1. Ce que Claude doit livrer pour Julo
- Concept HD : quatre vues cohérentes, pose de personnalité, huit expressions, palette et accessoires. Attendre la validation du concept avant sculpture définitive.
- Source Blender éditable avec rig, matériaux, UV, textures et LOD ; exports GLB importables ; inventaire de licences (origine, auteur, lien si applicable, licence, modifications). Pas de dépendance manquante.
- Captures Blender neutres face/profil/dos/3-4, gros plans visage/mains/vêtements, wireframe, UV, matériaux, LOD côte à côte ; comparaison avec la capture de maquette. Séquence de déformation et animation.
- Captures Godot réelles au jour et sous terre, vues proches et éloignées, vidéo 30–60 s par personnage démontrant idle, marche, expression, dialogue et prise d'objet. Les vidéos doivent être celles du moteur, clairement distinguées des concepts et rendus Blender. Pour Julo, scène de présentation plein corps et vérification de la vue joueur si applicable.
- Rapport chiffré : triangles par LOD (avec accessoires), matériaux/surfaces, os, morphs, taille textures et mémoire si mesurée ; temps CPU/GPU et test de casque. Rapport de régression des quêtes et sauvegardes. ZIP versionné avec le CSV rempli.

## 2. Notation visuelle proposée (par personnage)
Attribuer 0 à 5 par axe : 0 absent, 1 maquette, 2 insuffisant, 3 correct mais à améliorer, 4 qualité finale souhaitée, 5 excellent. Le créateur juge les preuves en jeu ; Claude peut s'auto-évaluer séparément. Les notes ne sont pas des mesures objectives.

| Axe | Poids |
|---|---:|
| Silhouette / identité | 15 |
| Anatomie / sculpture | 15 |
| Visage / expressions | 20 |
| Vêtements / accessoires | 15 |
| Matières / textures / lumière | 15 |
| Animation / gestuelle | 15 |
| Cohérence dans le jeu | 5 |

Score = somme (note / 5 × poids). Seuil projet proposé : >= 80/100 et chaque axe >= 4/5. Un total élevé ne compense pas un axe faible. Les performances sont un critère bloquant distinct, pas un bonus graphique. Tout échec P0, test critique NON TESTÉ ou absence de preuves bloque la validation finale, sauf dérogation explicite du créateur documentée (une dérogation ne transforme pas un test non réalisé en test réussi).

## 3. Portes de validation
| Porte | Accord nécessaire |
|---|---|
| G1 concept | Silhouette, visage, tenue, vues alignées acceptés par le créateur |
| G2 modèle | Sculpture, matériaux, rig et LOD avec preuves Blender |
| G3 intégration | Godot PC, rendu réel, animations, interactions, progression inchangée |
| G4 VR | Tests sur PC/Quest 3 avec mesures et confort ; écarts documentés |
| G5 finale | Grille visuelle et tous contrôles critiques acceptés, puis autorisation de lancer le suivant |

Statuts CSV autorisés : OK, KO, NON TESTÉ, NON APPLICABLE (raison obligatoire), BLOQUÉ. Un OK doit référencer une preuve. Un KO doit décrire la correction et sa priorité. Ne pas remplir en OK sur la seule base de génération d'un fichier ou d'une compilation. Enregistrer version et nom du testeur. Le test de charge collective (8–12 PNJ) peut être préparé avec des instances du pilote, puis confirmé avec les trois vrais modèles ; il ne valide pas les huit personnages futurs.

## 4. Priorités en cas de problème
P0 : empêche validation (visage générique, mains absentes, rig non fonctionnel, clipping majeur, crash, régression de quête, performance/confort non conforme, source manquante). P1 : corriger avant intégration finale ou dérogation écrite (petits défauts de texture, accessoires, transitions secondaires). P2 : polish non bloquant si le créateur l'accepte. Chaque correction doit être retestée sur le même scénario.

## 5. Ordre des versions
V2-A : Julo concept. V2-B : Julo sculpture, textures, rig. V2-C : Julo dans Godot, audit PC/VR. V2-D : Boulon selon même cycle après accord. V2-E : Kranz selon même cycle après accord. V2-F : test collectif et verrouillage de la direction artistique. Noms indicatifs, conserver le versionnage réel du dépôt. Ne pas confondre le numéro de ce cahier des charges avec celui du jeu.
