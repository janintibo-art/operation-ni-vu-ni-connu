# C03 — Le village qui écoute (150 min)
**But :** rencontrer Mina, gagner une liaison extérieure, découvrir les personnes menacées. **Zones :** village, moulin et radio. **État final :** radio ouverte, preuve HN03. Pas de caricature des civils.

## M07 — Le rendez-vous des horloges (45 min)
**Déclencheur :** l'avis du moulin indique un rendez-vous avec une personne qui ne se présente pas par son nom.
**Déroulement :** (1) arriver au marché, parler à trois commerçants et relever les heures sur trois horloges décoratives ; (2) retrouver l'atelier de Mina à partir de la phrase « celle qui retarde avance » ; (3) répondre à une question sur la roue du moulin ; (4) aider Mina à réconcilier deux commandes de réparations afin de discuter en privé. Elle refuse de communiquer des noms de contacts.
**Énigme :** l'horloge de l'atelier retarde de 10 minutes sur la place, contrairement aux deux autres. Une notice de réparation indique le défaut ; le meunier a noté la même information. Deux commandes portent les mêmes formes mais des dates différentes ; associer chacune à la montre correspondante. Aucun code lié à des horaires réels.
**Choix :** expliquer franchement le but de la visite ou s'appuyer sur le message du moulin ; Mina réagit différemment mais la collaboration reste possible. Si le joueur se trompe, elle propose d'examiner de nouveau le message.
**Dialogue :** Mina : « Vous arrivez en retard. » Jules : « Votre horloge aussi. » Mina : « Voilà. Vous avez donc compris le rendez-vous. »
**Fin :** `Mina_contact`, `M07_done`. Checkpoint place puis entretien ; village ouvert.

## M08 — La radio qui parle trop (50 min)
**Déclencheur :** Mina remet une carte de transmission fictive à Ada, qui a besoin d'un nouvel espace radio.
**Déroulement :** (1) aider Ada à organiser la pièce ; (2) collecter les trois cartes de symboles au moulin, à la base et chez Mina ; (3) composer un message court à partir d'un lexique inventé ; (4) écouter la réponse avec transcription et sélectionner les seules informations autorisées. Boulon capte une émission absurde de cuisine sur un canal fictif.
**Énigme :** carte A : lune = rendez-vous ; carte B : roue = moulin ; carte C : plume = confirmé. Composer lune–roue–plume, puis sélectionner la réponse « dossiers en circulation ». Un exercice préalable et les étiquettes du carnet fournissent les correspondances ; aucun signal réel ni fréquences historiques ne sont utilisés.
**Choix :** mode guidé avec Ada ou autonomie ; le joueur décide d'omettre un détail non vérifié, ce qu'Ada approuve. Une mauvaise combinaison reçoit une réponse fictive de test, pas une alerte automatique.
**Dialogue :** Boulon : « J'ai entendu le mot pommes de terre. » Ada : « Ce n'est pas le quartier général. C'est Enzo. »
**Fin :** `radio_open`, `M08_done`, `HN03_radio`. Checkpoints après installation et test.

## M09 — Les noms derrière les chiffres (55 min)
**Déclencheur :** Mina constate que des codes sur des colis correspondent à des lieux de rendez-vous civils. Une collecte de preuves doit éviter d'exposer les contacts.
**Déroulement :** (1) parcourir marché, mairie et moulin pour examiner trois copies publiques ; (2) retrouver Mina dans un lieu sûr ; (3) comparer les codes anonymisés sur le tableau ; (4) décider avec elle de suspendre deux rendez-vous, transmettre un avertissement fictif, puis revenir à la base. Une patrouille narrative apparaît sur la place, annoncée au carnet ; le joueur peut la contourner par un chemin public.
**Énigme :** trois cartes anonymes F-2, R-4, F-7 ; deux références de collecte correspondent exactement à F-2 et F-7. Associer les paires et écarter R-4, marqué « test ». Les copies et le carnet de Mina comportent des marques de validation distinctes.
**Choix :** transmettre depuis la radio ou demander à Mina de confirmer localement (aucune personne sacrifiée). Ada exige une preuve pour chaque alerte ; le choix de dialogue affecte sa confiance.
**Dialogue :** Ada : « Ce sont des codes. Mais derrière chaque code, il y a quelqu'un. » Enzo : « Alors on ne se trompe pas de recette cette fois. »
**Fin :** `M09_done`, `C03_done`, `HN03`, `civil_warning_early=true`. Mina conserve le contrôle de ses propres rendez-vous. Les codes mentionnent le dépôt ferroviaire.
