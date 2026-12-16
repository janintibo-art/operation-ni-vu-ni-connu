# Intégration Godot et qualité PC VR

Cible : Windows PC et PC VR via Quest 3 connecté, RTX 4070, i9 14e génération, 32 Go DDR5 (configuration de référence communiquée). Pas d'APK Quest autonome demandé. Vérifier version stable du moteur et runtime OpenXR du projet, ne pas changer de version sans raison. Les valeurs sont des objectifs initiaux, non des performances constatées.

## 1. Intégration
Importer GLB dans une scène enveloppe réutilisable ; séparer mesh/rig/animation, collisions, navigation, logique PNJ et interactions. Préserver IDs, signaux, dialogues et progression existante. Ne pas modifier le scénario pour contourner un souci de modèle. Contrôler proportions 1:1, axes, position des pieds, matériaux, clips, morphs, éclairage, accessoires et collisions simples. Les collisions ne doivent pas dépendre du maillage high-poly. Tester remplacement d'asset et sauvegarde/rechargement d'une quête impliquant le PNJ. Garder une option de retour à la maquette tant que la recette n'est pas validée.

## 2. Scène de référence obligatoire
Petite cour existante + baraquement + pièce de la Taupinière, réutilisables pour les tests. Pas de reconstruction intégrale du camp pendant le pilote. Éclairage jour et ambiance souterraine, textures crédibles sur quelques surfaces, caméra de référence. Cas A : Julo seul en rendu de présentation et interaction avec un PNJ si disponible. Cas B : les trois pilotes une fois terminés. Cas C : charge progressive de 1, 3, 8 et 12 personnages actifs (instances de test autorisées, clairement identifiées ; ne pas prétendre avoir produit 12 modèles uniques). Ajouter une mesure de scène sans personnages pour estimer leur coût. Observer à 1 m, 3 m, 8 m et plus loin. Ne pas forcer une caméra VR ni maintenir le joueur dans un mouvement inconfortable.

## 3. Budgets et réglages
| Domaine | Cible initiale |
|---|---|
| PC VR natif | 90 Hz, période 11,11 ms/image ; cible CPU et GPU chacun p95 <= 10 ms pour marge |
| Profil confort | 72 Hz, période 13,89 ms ; cible p95 CPU/GPU <= 12,5 ms ; dérogation au 90 Hz à valider |
| PC écran | 60 fps stables, 1080p puis 1440p ; p95 CPU/GPU idéalement <= 16,67 ms |
| PNJ proches | 8–12 actifs à éprouver, animation et IA simplifiées à distance |
| LOD | seuils de départ 4–6 m, 10–15 m, 25–35 m, à adapter à la taille apparente et à la VR |
| Textures | 2K principaux, 1K accessoires, 4K sur justification |
| Éclairage | Majoritairement statique/précalculé si adapté au monde ; ombres dynamiques limitées ; pas de lumière par PNJ |

Les distances LOD sont des hypothèses : privilégier la taille projetée, éviter les bascules répétées, vérifier les transitions des deux yeux en casque et maintenir la silhouette. Ne pas désactiver brutalement un PNJ visible : réduire la fréquence d'animation/IA à distance selon les besoins et ne jamais suspendre un état de quête critique. Employer occlusion/culling, mipmaps, compression et niveaux de détail selon profilage réel. Réduire transparence, surcoût des ombres, effets plein écran lourds et matériaux complexes avant de baisser aveuglément la résolution. Un rendu Blender avec beaucoup de lumière et de subdivisions ne représente pas un résultat en jeu.

## 4. Protocole reproductible
1. Noter version du jeu, commit, OS, pilote GPU, version moteur, renderer, runtime XR, mode Link/Air Link, fréquence, résolution de rendu par œil, échelle de rendu, AA, ombres, réglage reprojection et paramètres streaming. Noter également la résolution écran du miroir ou du test PC. Conserver les mêmes réglages pour avant/après.
2. Établir le baseline des maquettes et de la scène vide. Préchauffer 60 s au minimum, noter les à-coups de premier chargement séparément.
3. Faire trois parcours reproductibles de cinq minutes par configuration retenue (cour avec marche et PNJ, dialogue/interaction proche, base/passage avec changement d'éclairage et chargement). Pour la montée 1/3/8/12, commencer par un test court de 60 s et confirmer sur les scénarios représentatifs. Si une mesure est inaccessible, inscrire NON MESURÉ.
4. Recueillir p50/p95/p99 et maximum des temps CPU/GPU si disponibles, FPS d'application, fréquence casque, taux d'images manquées et reprojetées, VRAM/RAM, pics, observations de confort et chargements. Distinguer jeu, compositeur et transport réseau ; utiliser les outils de profilage disponibles et consigner leur nom. Ne pas additionner CPU et GPU mécaniquement. 90 Hz affichés ne prouvent pas 90 images natives calculées par le jeu.
5. Critère projet proposé : sur les trois parcours du profil 90 Hz, cible p95 CPU/GPU <= 10 ms, p99 proche de 11,11 ms ou inférieur, moins de 1 % d'images manquées/reprojetées selon métriques distinctes du runtime, aucun à-coup récurrent. Si les compteurs ne distinguent pas ces valeurs ou que des données manquent, le signaler. Le p99 n'est pas une garantie d'absence de pics. Toute dérogation nécessite mesures et accord. Ne pas présenter ces seuils comme des normes universelles.
6. Comparer aux maquettes, isoler les goulots (rendu, animation, physique, IA, chargement, transport). Modifier un groupe de paramètres à la fois, enregistrer avant/après. Un CI vert signifie compilation réussie, pas fluidité validée.
7. Confort : mouvement libre et téléportation selon options existantes, aucun tremblement ajouté, clignement et gestes sans scintillement visible, pas de tête de personnage qui traverse la caméra. Arrêter un essai dès l'apparition de malaise et noter les conditions ; pas de durée imposée au joueur.

## 5. Rapport à transmettre
Remplir 09_Mesures_PC_VR.csv (une ligne par exécution, copier les lignes pour les configurations supplémentaires), joindre captures des réglages, logs ou exports de profilage, vidéo courte du rendu réel et observations. Si Claude ne peut pas exécuter le casque ou mesurer la machine, laisser la colonne concernée NON MESURÉ et donner une procédure à l'utilisateur. Aucune mesure inventée. Le passage à l'étape suivante nécessite notre audit et l'accord du créateur.
