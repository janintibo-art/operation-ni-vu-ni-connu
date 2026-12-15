# C07 — La Taupinière à l'envers (160 min)
**But :** faire face à une inspection, préserver la base et rétablir la confiance. **Zones :** camp, souterrain, poste public. **État final :** base sécurisée, HN07. Avertissement avant M19 : trois missions enchaînées avec exploration réduite ; sauvegarde de retour disponible.

## M19 — Inspection surprise, surprise prévue (50 min)
**Déclencheur :** Ada annonce que Voss arrive au camp. L'équipe doit mettre en sûreté ses objets fictifs et éviter de laisser traîner les indices.
**Déroulement :** (1) briefing avec une liste de quatre tâches ; (2) vérifier les objets et déplacer les documents de jeu dans les casiers dédiés ; (3) répartir trois tâches entre les compagnons selon leurs compétences ; (4) gérer l'inspection via dialogue, puis rejoindre la salle commune. L'inspecteur s'attarde sur un diplôme de propreté monté à l'envers.
**Énigme :** trois tâches : registre → Ada, accessoires → Enzo, carte → Olek. Leurs fiches de compétence et leurs réponses expliquent l'association. Un quatrième objet, la cafetière de Boulon, n'est pas à cacher ; le jeu indique explicitement les objets critiques. L'ordre des tâches est libre.
**Choix :** préparer méthodiquement ou déléguer deux tâches en discutant avec les personnages. Le mode urgence peut être désactivé ; pas de compteur fatal. Une erreur entraîne une question de Voss, résolue via le carnet ou une aide.
**Dialogue :** Kessel : « Ici, rien n'est caché ! » Boulon, à voix basse : « Surtout pas son incompétence. »
**Fin :** `M19_done`, `inspection_passed`, checkpoint avant inspection et après. Les preuves restent sûres ; l'accès principal de la base est momentanément indisponible par scénario.

## M20 — La porte du mauvais côté (55 min)
**Déclencheur :** à la suite de l'inspection, une étagère déplacée bloque le meuble pivotant fictif. Boulon a mal repéré ses mécanismes.
**Déroulement :** (1) rejoindre l'accès de maintenance déjà appris en C01 ; (2) examiner les panneaux mécaniques abstraits du souterrain ; (3) remettre les trois secteurs en service et ouvrir la salle d'archives ; (4) aider l'équipe à organiser un nouveau trajet de retour. Une panne de la cafetière fait croire à Boulon qu'il a perdu toute la base.
**Énigme :** trois modules de jeu A, B, C ; A doit être activé avant C, B après A mais avant C. La solution A–B–C est illustrée sur le tableau et les plaques de chaque salle. Un second petit puzzle de portes demande de relier trois motifs sur une carte, sans mécanisme réel de verrouillage.
**Choix :** passer par l'accès de maintenance ou demander à Olek un rendez-vous au refuge puis revenir avec lui. La deuxième option change le dialogue, pas la destination. Si un PNJ manque, sa note sur le tableau donne l'information.
**Dialogue :** Boulon : « Tout est parfaitement réversible. » Ada : « Alors commencez par inverser votre explication. »
**Fin :** `M20_done`, `base_access_restored`, `archives_open`. Sauvegarde après réouverture ; les aménagements précédents sont conservés.

## M21 — Qui a déplacé le dossier ? (55 min)
**Déclencheur :** une copie de travail est mal classée. Enzo accuse le système de Boulon ; Olek redoute une fuite. Il faut établir les faits, pas trouver un coupable à tout prix.
**Déroulement :** (1) recueillir séparément les témoignages ; (2) comparer les marques de dépôt sur trois copies anonymisées ; (3) reconstituer le trajet de la copie ; (4) organiser une réunion et décider d'une règle de double validation pour les futures preuves. Voss, de son côté, interprète un faux indice administratif comme un succès.
**Énigme :** la copie portant triangle + 2 est la copie de test, la vraie porte rond + 2. Boulon les a rangées dans deux dossiers au même numéro ; le registre d'Ada et l'étiquette de l'enveloppe résolvent l'affaire. Les témoignages fournissent le contexte, pas des contradictions insolubles.
**Choix :** expliquer l'erreur sans accuser (confiance Boulon +1) ou demander une procédure collective stricte (confiance Ada +1), sans rupture d'équipe. Une accusation prématurée peut être retirée.
**Dialogue :** Olek : « Ce n'est pas une trahison. C'est un classement alphabétique avec trop de chiffres. »
**Fin :** `M21_done`, `C07_done`, `HN07`, `double_check=true`. Exploration rétablie. Le système fictif de l'Horloge sera confronté à des références de test cohérentes et aux avertissements du réseau.
