# Julo — porte G1 (concept) et étape A2 (ébauche anatomique)

Cahier de référence : `docs/qualite_personnages_v2/`. Méthode choisie par Tibo le 16/12/2026 : **base libre MakeHuman + Blender**.

## Ce qui est fait (A0 + A2, en gris)

- A0 : les maquettes v10 (formes simples) restent dans le jeu comme placeholders. Rien n'est remplacé dans Godot pour l'instant.
- Outils réellement utilisés : Blender 5.3.1 (module Python `bpy`, sans interface), extension MPFB2 2.0.18 (MakeHuman pour Blender). Base et cibles MakeHuman : licence **CC0** (`LICENSE.ASSETS.md` du dépôt makehumancommunity/mpfb2). Le code MPFB (GPL) sert d'outil et n'est pas livré dans le jeu.
- Script : `tools/blender/julo_base_mpfb.py` (reproductible). Sortie : `julo_base.blend`.
- Corps de Julo : homme de 32 ans, 1,780 m mesuré, athlétique ordinaire ; visage retouché (pommettes, mâchoire nette, nez droit un peu long, yeux légèrement agrandis pour la stylisation).
- Géométrie MakeHuman : 5 doigts, paupières, oreilles, bouche intérieure ; yeux, dents et langue extraits des aides de MakeHuman.
- Squelette « game_engine » : 53 os dont 30 pour les doigts (pas encore d'os de mâchoire ni d'yeux).
- 8 expressions faites avec les unités faciales MakeHuman (clés de forme, les zones de la bouche sont séparées en gauche et droite) : neutre, sourire, rire, inquiétude, surprise, agacement, concentration, sourire en coin (signature).

## Limites connues (à dire avant validation)

- Pas encore de cheveux, sourcils, vêtements, chaussures, textures ni rapiéçages : la tête est chauve, le corps est nu en gris. C'est voulu à ce stade (A2 = masses).
- Pas de concept HD illustré : Claude ne génère pas d'images. Voir les consignes ChatGPT ci-dessous.
- Le visage vient d'une base réaliste retouchée par réglages, pas d'une sculpture à la main : le style « film d'animation » viendra surtout des cheveux, sourcils, matières et proportions de tête ; il restera moins marqué qu'un travail d'artiste.
- Les dents ne suivent pas encore la mâchoire (pas d'os de mâchoire) : visibles en plaque blanche sur « rire » et « surprise ».
- Triangles, UV, textures, LOD, performances : NON MESURÉ à ce stade.

## Consignes pour faire le concept HD avec ChatGPT (images)

Coller une consigne à la fois. Garder le même personnage d'une image à l'autre (redonner l'image précédente en référence).

1. **Pied, pose de personnalité** : « Concept art de personnage, film d'animation 3D stylisé pour adultes, semi-réaliste. Jules « Julo » Varenne, 32 ans, 1,78 m, prisonnier de guerre français en 1944, athlétique ordinaire, épaules souples. Visage légèrement anguleux, pommettes marquées, nez droit, mèche brune rebelle, sourire en coin, un sourcil levé. Veste kaki usée et rapiécée (pièces cousues, bords effilochés), chemise ouverte au col, foulard ocre, pantalon à pinces gris ardoise, bottines lacées en cuir patiné. Poche de poitrine avec un petit carnet. Pose complice, une main dans la poche, regard de côté. Fond neutre gris clair, éclairage doux de studio, pieds et mains entiers dans l'image, 2048 px de haut. Aucun insigne, aucun logo, aucun personnage existant. »
2. **Quatre vues alignées** : « Même personnage, planche de référence orthographique : face, trois-quarts, profil droit, dos, en pose A, même échelle, pieds sur la même ligne de sol, fond gris neutre, lumière plate, aucune perspective. »
3. **Huit expressions** : « Même visage, planche de 8 têtes en trois-quarts : neutre, sourire, rire, inquiétude, surprise, agacement, concentration, sourire en coin asymétrique avec un sourcil levé (expression signature). Même cheveux, même éclairage. »
4. **Détails et matières** : « Même personnage, planche de gros plans : mains (5 doigts, carnet tenu), col et foulard, rapiéçages de la veste, bottines lacées, boutons ; avec la palette (kaki 777c56, ardoise 515e60, ocre bc8053, brun cheveux 49362d, peau d9a782) et une note de matière par zone (toile mate, cuir patiné, coton fin). »

Ces images servent de référence à la modélisation : elles ne prouvent pas qu'un modèle 3D en temps réel peut être identique.

## Prochaines étapes après accord G1

Cheveux en mèches sculptées, sourcils, vêtements modélisés sur le corps (épaisseur aux bords, plis), bottines, textures PBR 2K, os de mâchoire et des yeux, regard, visèmes, animations (repos, marche, parole, prise du carnet), LOD, export GLB, intégration Godot, puis mesures PC et procédure de test casque.
