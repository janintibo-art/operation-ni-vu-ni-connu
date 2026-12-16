# Audit visuel de la version actuelle

Les quatre images jointes montrent trois personnages dans le camp et trois turnarounds (face, trois-quarts, profil, dos). Elles démontrent l'existence d'une première base visuelle. Elles ne démontrent ni la qualité du rig ni l'optimisation, ni le nombre de triangles, ni l'utilisation de PBR. Ne pas déduire ces éléments des images.

| Observation | Impact | Correction demandée | Priorité |
|---|---|---|---|
| Corps aux formes lisses, membres tubulaires, silhouettes très similaires | Aspect figurine générique, personnages difficiles à distinguer | Redessiner les masses anatomiques, les proportions et les postures propres à chacun | P0 |
| Visages petits et simples, yeux peu expressifs, bouche peu lisible | Humour et émotions insuffisants à courte distance | Sculpture du crâne, arcades, paupières, nez, lèvres, joues ; expressions asymétriques | P0 |
| Mains semblables à des moufles | Gestuelle et prise d'objets peu crédibles | Cinq doigts, phalanges, pouces opposables, ongles stylisés, rig et prises | P0 |
| Vestes et pantalons uniformes avec peu de relief visible | Vêtements semblant moulés dans le plastique | Épaisseur des bords, assemblages, poches, plis de tension, coutures et usure localisée | P0 |
| Chaussures arrondies et très simplifiées | Pieds sans caractère ni structure | Semelles, talons, tiges, empeignes, coutures et volumes crédibles | P1 |
| Couleurs mates assez uniformes et peu de variations de matière visibles | Lecture faible du tissu, du cuir, du métal et de la peau | Cartes PBR, variations contrôlées et éclairage comparatif | P0 |
| Accessoires rudimentaires (lunettes, ceinture, outils) | Métiers et personnalités sous-exploités | Accessoires distinctifs fonctionnels, proportions réalistes, matériaux différenciés | P1 |
| Pose A identique, expression neutre dans la cour | Pas d'évidence du potentiel comique | Poses de personnalité et animation idle, marche, dialogue, réactions | P0 |
| Camp visuellement simple, grandes surfaces plates et éclairage dur sur la capture | Présentation ne valorisant pas les modèles | Une petite scène vitrine avec bois, sol, lumière et ombres travaillés ; éviter de refaire tout le monde | P1 |

P0 = indispensable avant validation ; P1 = à traiter avant intégration finale ou dérogation écrite. Garder les maquettes comme placeholders et références de positionnement. Ne pas juger la topologie, les UV, le rig ou les performances sans fichiers ni mesures.

## Comparaison obligatoire
Reproduire la même pose A, le même cadrage, l'échelle et la lumière neutre en avant/après. Ajouter des portraits en gros plan et des vues à 1 m, 3 m et 8 m dans Godot. Ne pas masquer les défauts sous un éclairage sombre ou une profondeur de champ. Inclure un wireframe, un aperçu des UV et un rapport de matériaux. La capture groupée doit revenir après validation individuelle de Julo, Boulon et Kranz.
