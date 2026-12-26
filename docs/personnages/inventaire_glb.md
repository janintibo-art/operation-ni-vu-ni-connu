# Inventaire des personnages GLB

Généré par `tools/inventaire_personnages.gd` le 2026-12-25, sur les fichiers importés par Godot. Chiffres lus, pas estimés. Ne dit rien de la qualité artistique (sculpture, déformations, expressions) : elle se juge sur captures et en casque.

| | julo | boulon | kranz | enzo | magasinier | ada | olek | pappel | kessel | piston |
|---|---|---|---|---|---|---|---|---|---|---|
| Fichier | 19.5 Mo | 17.7 Mo | 18.1 Mo | 17.1 Mo | 19.9 Mo | 14.8 Mo | 14.3 Mo | 13.6 Mo | 13.7 Mo | 13.2 Mo |
| Triangles | 45230 | 45229 | 45236 | 30257 | 30177 | 7863 | 7307 | 8223 | 9274 | 6728 |
| Surfaces | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 1 |
| Matériaux | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 2 | 1 |
| Textures | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 | albedo 2048x2048<br>normal 2048x2048<br>roughness 2048x2048<br>metallic 2048x2048 |
| Os | 52 | 28 | 52 | 52 | 52 | 52 | 52 | 52 | 52 | 28 |
| Os de doigts | 30 | 6 | 30 | 30 | 30 | 30 | 30 | 30 | 30 | 0 |
| Os du visage (mâchoire, yeux…) | aucun | aucun | aucun | aucun | aucun | aucun | aucun | aucun | aucun | aucun |
| Formes du visage (blend shapes) | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | parler, cligner, sourire, serieux, sourcils_hauts, sourcils_fronces, mecontent | aucune |
| Animations | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s), Running (0.5 s), Walking (0.8 s) | Idle (8.0 s) |
| LOD Godot | 2 niveaux (11282, 8128 tris)<br>2 niveaux (25, 14 tris) | 2 niveaux (11282, 7117 tris)<br>2 niveaux (25, 14 tris) | 2 niveaux (11284, 8329 tris)<br>2 niveaux (25, 14 tris) | 3 niveaux (7539, 3555, 645 tris)<br>2 niveaux (25, 14 tris) | 2 niveaux (7519, 3407 tris)<br>2 niveaux (25, 14 tris) | 4 niveaux (1928, 963, 481, 349 tris)<br>1 niveaux (14 tris) | 3 niveaux (1789, 894, 536 tris)<br>1 niveaux (14 tris) | 3 niveaux (2018, 1008, 503 tris)<br>1 niveaux (26 tris) | 4 niveaux (2281, 1140, 569, 300 tris)<br>1 niveaux (14 tris) | 2 niveaux (1682, 1260 tris) |

## Défauts constatés (à reprendre avant validation G2/G3)

- Aucun os de visage. Visages (v25 Julo, v26 les autres, v40 Ada, Olek, Pappel et Kessel, `tools/blender/visage_meshy.py`) : formes calculées (bouche qui s'ouvre, clignement, sourire, sérieux, sourcils, mécontent) sur les 9 personnages humains, repères mesurés à la main dans tools/blender/visages.json. Les yeux ne suivent pas (iris peints).
- Mouvements (v24, `AnimationRepos` + `Gestes`) : Idle, Walking sur trajet, 17 gestes animés par script sur le squelette (data/gestes.json), regard vers le joueur. Running n'est pas joué. Gestes moins fins qu'une capture de mouvement.
- Boulon : un seul doigt par main (chaîne « Middle », moufle) au lieu de 5 : ses mains ne peuvent ni pointer ni saisir. Rig à reprendre.
- Un seul matériau par personnage (atlas 2K), plus un fond de bouche sombre : bon pour les appels de dessin, mais yeux, dents et cheveux n'ont pas de matériau propre (pas de dents visibles quand ils parlent).
- Ada, Olek, Pappel, Kessel (v37) : modèles légers exportés par Tibo (3 500 à 4 700 triangles) ; le relief tient à la carte de normales, les contours (cheveux, mâchoire) restent anguleux de près. v40 : visage redécoupé autour de la bouche et des sourcils pour les formes (7 300 à 9 300 triangles), paupières fermées en aplat de peau.
- M. Piston (v37) : squelette d'animal de Meshy (28 os, renommés par rôle) sans animation : Idle d'oie fait par script (tools/blender/preparer_meshy.py --squelette oie), pas de marche.
- Validation artistique non automatique : comparer les captures 12 à 16 et 17-18 (Kranz en dialogue) aux références de face, et 129 à 135 pour les modèles de la v37 (planches de visage de la v40 : tools/planche_visage.gd).
