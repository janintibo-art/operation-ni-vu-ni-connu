# OPÉRATION : NI VU, NI CONNU !
## Dossier de conception narrative — V1.0 — 15 décembre 2026

Jeu PC et PC VR, première personne, aventure d'espionnage burlesque en monde ouvert. Document de travail pour le créateur, Claude (développement) et ChatGPT (relecture et recette).

**Ce paquet ne contient pas de code, d'EXE, d'assets graphiques ni de projet Godot.** C'est un scénario original et un cahier de conception. Les durées et objectifs de performances sont des hypothèses à valider en jeu. Le nom est provisoire et n'a pas fait l'objet d'une recherche de disponibilité commerciale.

## Ordre de lecture
1. `01_Bible_du_jeu.md` : intention, histoire, règles, ton, personnages.
2. `02_Monde_ouvert.md` : carte logique, zones, souterrain, évolution et circulation.
3. `03_Campagne_30_heures.md` : chronologie, missions, dépendances, fins.
4. `chapitres/` : les dix chapitres, dont chacun comprend trois missions avec objectifs, déroulement, énigmes, dialogues, conséquences et reprise après échec.
5. `04_Quetes_secondaires.md` : huit quêtes facultatives.
6. `05_Direction_technique_PC_VR.md` : architecture proposée, ergonomie et budgets de fluidité.
7. `06_Chapitre_01_implementation.md` : découpage directement exploitable, états, scripts narratifs, critères d'acceptation et ordre de travail.
8. `07_Consigne_Claude.md` : message à transmettre à Claude pour lancer la première livraison.
9. `08_Moments_forts_et_mise_en_scene.md` : scènes fortes et variété des interactions.
10. `recette/` : grille de vérification, format de rapport et registre de décisions.

## Méthode de production
- Étape A : prototype technique et vertical slice du chapitre 1, mission M01 uniquement. Ne pas développer trente missions à la fois.
- Étape B : vérifier M01 en PC et PC VR, corriger, puis implémenter M02 et M03.
- Étape C : test complet du chapitre 1 et validation humaine. Envoyer rapport, captures, version/commit et code pertinent pour audit.
- Étape D : autoriser le chapitre 2 seulement lorsque le créateur valide explicitement le chapitre 1. Répéter chapitre par chapitre ; les chapitres ultérieurs sont une base narrative modifiable, pas des spécifications figées.
- Chaque livraison doit avoir une sauvegarde compatible ou une stratégie explicite de migration, un build Windows, des tests reproductibles et une liste honnête des problèmes restants.

## Périmètre
26 heures de trame principale et 4 heures de quêtes facultatives, soit environ 30 heures pour une première partie complète. Le chronométrage se fera sans menus, pauses ou chargements ; aucune attente artificielle pour allonger la durée. Les joueurs rapides pourront finir plus tôt. Un échec ne doit pas obliger à refaire une longue mission.

Le titre, la distribution et les lieux sont originaux ; l'inspiration est l'esprit de la comédie d'espionnage en camp de prisonniers, pas une adaptation de la série. La fiction ne vise pas à reconstituer fidèlement un camp historique. Les personnages victimes sont traités avec respect et l'humour cible le pouvoir nazi, la bureaucratie et les maladresses des héros, jamais les persécutions.
