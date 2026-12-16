# OPÉRATION : NI VU, NI CONNU ! — Cahier qualité personnages V2
**Destinataires : Claude (développement / Blender), créateur du jeu (validation), ChatGPT (audit).**

Ce dossier complète le book V1 et la direction technique de la campagne V1. Il ne remplace ni le scénario ni les scènes existantes. Les quatre captures originales fournies par le créateur sont jointes dans `references/`. Ce sont des maquettes actuelles, pas des références de qualité finale. Aucun fichier Blender ni code du jeu n'a été examiné : les constats sont visuels et les budgets sont des propositions à mesurer.

## Objectif non négociable
Créer des personnages de comédie d'espionnage 1944, semi-réalistes stylisés, expressifs, crédibles de près, cohérents dans Godot et fluides en PC VR. Le détail doit être perceptible dans le casque, pas seulement sur un rendu Blender. La qualité d'un film d'animation est une ambition artistique, pas une promesse de rendu précalculé en temps réel.

## Ordre de travail
1. Lire 01 (audit), 02 (direction), 03 (personnages), 04 (production Blender), 05 (intégration et performance).
2. Sauvegarder la version actuelle et mesurer son fonctionnement. Isoler les changements d'assets.
3. Produire **Julo seul** en priorité : concept HD à valider, puis modèle, textures, rig, animations, export et tests.
4. Rendre les preuves demandées dans 06, remplir les CSV. Ne pas passer à Boulon sans accord explicite du créateur. Ensuite Boulon, puis Kranz, puis test collectif. Les huit autres personnages attendent cette validation.
5. En cas de blocage, exposer les options et leurs limites. Ne pas remplacer un travail de sculpture par une accumulation de primitives ou un simple changement de couleur.

## Contenu
- 01_Audit_captures.md : défauts observés et ordre de correction.
- 02_Exigences_artistiques.md : critères visuels et concept art.
- 03_Fiches_personnages.md : exigences détaillées, trois pilotes et huit suivants.
- 04_Pipeline_Blender.md : fabrication, rig, textures, LOD, exports.
- 05_Godot_PC_VR.md : intégration, scène de référence, budgets et protocole.
- 06_Validation_et_livrables.md : contrôles bloquants, preuves et règles d'acceptation.
- 07_Consigne_Claude.md : message prêt à transmettre.
- 08_Recette_personnage.csv et 09_Mesures_PC_VR.csv : formulaires à compléter, pas de tests préremplis.
- references/ : captures de la maquette fournies par le créateur et briefs du book V1.

Le titre, les objectifs chiffrés et les choix de détail proposés restent soumis à validation. Aucun modèle, concept HD définitif ni build exécutable n'est inclus dans cette livraison.
