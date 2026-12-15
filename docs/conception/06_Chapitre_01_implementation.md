# C01 — Cahier d'implémentation et de validation
Référence : `chapitres/C01_Le_lit_qui_grince.md`. Cette version est volontairement limitée au camp. Les autres régions restent hors périmètre. Temps cible 120 min après enrichissement des scènes ; le premier prototype pourra être beaucoup plus court. Il n'est pas nécessaire de faire durer la greybox artificiellement.

## Lots
**V0.1 :** démarrage, déplacement PC/VR, interaction, sauvegarde, greybox M01. **V0.2 :** M01 intégrale, PNJ, dialogue, carnet, deux voies de résolution. **V0.3 :** M02, base, meuble, inspection, mode assisté. **V0.4 :** M03, preuves, état monde, fin C01. **V0.5 :** direction artistique, son, profilage, équilibrage, audit. Les numéros peuvent être adaptés par le développeur mais l'ordre est conservé. Pas de changement de chapitre avant acceptation.

## Scènes et objets (IDs stables)
| Secteur | Entités | Besoin |
|---|---|---|
| `camp_arrival` | `spawn_arrival`, `npc_kranz`, `notice_assignment`, `npc_enzo` | Tutoriel non bloquant, plan et première conversation |
| `camp_store` | `npc_storekeeper`, `registry_equipment`, `crate_P3`, `counter_form` | Accès public, registre lisible |
| `barracks_06` | `bed_6_1`, `bed_6_2`, `bed_6_3`, `locker_K12`, `npc_olek`, `npc_ada`, `cabinet_pivot`, `poem_enzo`, `photo_canteen`, `service_book`, `cup`, `blanket` | Lit, casier, meuble, inspection |
| `base_common` | `npc_boulon`, `evidence_board`, `quest_board`, `exit_service`, `safe_spawn_base` | Salle commune, sauvegarde, tableau |
| `camp_notice_zone` | `notice_workshop`, `notice_kitchen`, `notice_admin`, `circular_HN01`, `public_registry`, `npc_pappel`, `bench_wait` | M03 et deux voies d'accès |

Le jeu doit avoir une manière explicite de revenir du souterrain même lorsque le meuble est fermé. Le menu pause offre « revenir au dernier point sûr » avec confirmation. Toutes les portes qui ne sont pas encore implémentées indiquent une restriction diégétique ; pas de chute dans le vide, pas d'objectif affiché hors périmètre.

## États et objectifs
Les identifiants sont des suggestions de contrat commun, à mapper explicitement si Claude utilise d'autres noms. Un objectif actif ne peut être terminé que si ses prérequis sont satisfaits. Les preuves peuvent être collectées avant l'activation d'un objectif ; la transition les réutilise si présentes. L'ordre des indices d'une même étape est libre.

| Étape | Condition de passage | Effet persistant |
|---|---|---|
| M01.10 | conversation Kranz terminée ou lue | `mission_active=M01`, fiche erronée disponible |
| M01.20 | trois indices relevés : `CL_BED`, `CL_LOCKER`, `CL_PACK` | objectif corriger l'affectation |
| M01.30 | puzzle P01 correct, voie choisie | `assignment_valid=true`, checkpoint CP01B |
| M01.40 | entrée B6 puis interactions rangement et Olek/Ada | `M01_done=true`, accès M02 |
| M02.10 | conversation Olek | `M02_active`, énigme meuble proposée |
| M02.20 | puzzle P02 correct | `base_open=true`, CP02A |
| M02.30 | Boulon rencontré, base et sortie de service découvertes | inspection proposée |
| M02.40 | service_book/cup/blanket rangés et dialogue visite terminé | `inspection_c01_done=true`, `M02_done`, CP02B |
| M03.10 | briefing Ada | notices et itinéraires de consultation activés |
| M03.20 | trois avis inspectés + circulaire accessible | `CL_HN01_circular` |
| M03.30 | puzzle P03 correct | `HN01=true`, CP03A |
| M03.40 | associer preuve HN01 au tableau, briefing terminé | `M03_done`, `C01_done`, CP03B |

CP01A après arrivée et lecture des commandes. Chaque CP écrit l'état immédiatement ; sur échec de sauvegarde afficher une erreur non bloquante et conserver le fichier précédent. M02 ne doit pas démarrer avant M01_done ; M03 après M02_done. Un objectif terminé ne peut se réactiver au rechargement. Fin C01 : message « Chapitre 1 terminé », exploration et sauvegarde ; aucune mission C02 active.

## Script de scènes et répliques jouables
Les indications entre crochets sont des actions de jeu ; les dialogues peuvent être doublés plus tard, le texte FR reste indispensable. Les dialogues sont interrompables sauf la validation de choix, qui est immédiate et sauvegardée. Pas de déplacement forcé de caméra.

### M01 — Accueil, 5 séquences
**S01 / 0–5 min :** [Jules apparaît au portail intérieur, carte du camp sur un panneau, tutoriel choix de locomotion et main dominante.] Kranz : « Bienvenue au 47-B. Vous avez le lit K-12, le casier P-3 et le paquetage 6-2. » Jules (choix) : « Je dors donc dans un casier ? » / « Où puis-je vérifier mon affectation ? » Kranz : « Le règlement est clair. C'est l'application qui peut être floue. » Objectif affiché : vérifier l'affectation. Pas de fondu imposant un mouvement.

**S02 / 5–15 min :** [Enzo attend près du tableau.] Enzo : « Vous êtes nouveau ? Ne discutez jamais avec le règlement. Il est toujours plus nombreux que vous. » [Le tableau associe Jules au B6, lit 6-2. La plaque du casier K-12 et le registre P-3 complètent les indices.] À chaque inspection, une entrée de carnet courte et une notification sonore désactivable. Si le joueur passe devant un indice sans le voir, Enzo indique la zone sur demande. Ajouter deux échanges facultatifs : Pappel cherche son harmonica ; un prisonnier se plaint du lit grinçant. Aucun échange facultatif ne verrouille le progrès.

**S03 / 15–25 min :** [Panneau d'association au guichet.] P01 : trois cartes à placer (lit, casier, paquetage), trois valeurs 6-2, K-12, P-3. Valider après association complète. En cas d'erreur, marquer les cartes à vérifier, pas la solution immédiate. Kranz : « Je n'ai pas fait d'erreur, j'ai procédé à une permutation administrative. » Voie A : « Corrigeons-la discrètement » → suspicion 0. Voie B : « Pappel, vous confirmez ? » → suspicion +10 localement, dialogue de contrôle bénin. Le magasinier fournit la voie B sans rendre obligatoire la confrontation ; si l'interface est quittée, les indices restent.

**S04 / 25–30 min :** [Rejoindre B6, déposer le paquetage sur le lit ou utiliser le bouton ranger.] Olek : « Vous êtes sur le bon lit. C'est déjà mieux que l'administration. » [Montrer la sortie, le banc et le casier.] Ada : « Si vous entendez un bruit sous le plancher, c'est l'architecture. Ne posez pas de question devant les gardiens. »

**S05 / 30–35 min :** [Le joueur peut parler librement.] Enzo : « À propos, vous savez garder un secret ? » Choix : « Ça dépend du secret. » / « Je suis régisseur, j'en ai vu d'autres. » Il invite à voir Olek. Fin M01, sauvegarde, aucune minuterie pour M02. Le dialogue de transition peut être repris.

### M02 — Découverte de la base, 5 séquences
**S06 / 0–8 min :** Olek : « Regardez cette pièce comme une carte. Trois choses ne sont pas à leur place. » [Inspecter étagère numérotée, ventilateur décoratif sans fil, photo cantine. Le poème est fixé à l'étagère.] Poème : « Quand vient le matin, je bois ; quand vient le courrier, j'écris ; quand vient la nuit, je ferme. » [Le carnet affiche tasse, plume, clé après inspection.] Enzo : « C'est de la poésie clandestine. La pire sorte de poésie. »

**S07 / 8–16 min :** [P02 : trois cadrans fictifs à sélectionner, chaque cadran possède les mêmes quatre symboles (tasse, plume, clé, roue). La combinaison est tasse/plume/clé. Le meuble se déplace lentement sans collision sur le joueur.] Une mauvaise réponse ne modifie pas l'état du passage. Au premier succès, `base_open` est persistant. [Laisser le joueur entrer librement par la rampe et régler l'éclairage confort.]

**S08 / 16–25 min :** Boulon : « Bienvenue dans mon atelier ! » Ada : « C'est une salle commune. L'atelier, c'est le coin où il y a le moins de fumée. » [Visiter le tableau, le coffre, le plan, la sortie de maintenance ; aucun objet de quête hors de portée.] Ada : « Le colonel prépare une inspection. Le secret le plus difficile à cacher ici, c'est le désordre. »

**S09 / 25–35 min :** [Remonter au baraquement, ranger trois objets identifiés. Chaque zone de pose a une étiquette écrite, une silhouette et un large volume d'accroche. En mode PC/VR assisté : sélectionner objet puis emplacement.] Kranz frappe et attend que le joueur déclare être prêt. Enzo propose de parler de la soupe. Si un objet critique manque, le carnet indique sa place ou son râtelier de récupération. Kranz : « Je note : ordre satisfaisant. » Enzo : « Ce sera affiché dans la cuisine. »

**S10 / 35–40 min :** [Retour libre en base.] Ada : « Nous récoltons des renseignements. Notre priorité, c'est d'aider les gens, pas de jouer les héros. » Jules choisit une réponse. Olek montre le tableau. Fin M02 et invitation à M03.

### M03 — Premier renseignement, 5 séquences
**S11 / 0–8 min :** Ada : « Quelqu'un modifie le service du camp. Trois avis ont été remplacés ce matin. Nous devons savoir lequel a déclenché le changement. » [Carnet : examiner cuisine, atelier, administration. Enzo propose une autorisation fictive.] Ajouter un gag sur un avis de cantine qui impose de compter les cuillères deux fois.

**S12 / 8–20 min :** [Les trois avis sont accessibles depuis des espaces publics. Atelier/Lune, Cuisine/Soleil, Administration/Étoile. Pappel annonce la circulaire noire.] Voie A : Enzo donne un bon de consultation de jeu, Pappel pose une question sur le secteur ; voie B : utiliser le banc pour passer au créneau de consultation public. Les deux voies conduisent au même registre, sans attendre réellement. En cas de mauvaise réponse, Pappel renvoie vers le tableau des avis.

**S13 / 20–30 min :** [Inspecter la circulaire : emblème Étoile, code HN-01, pictogramme de cadran noir. P03 : sélectionner l'avis correspondant et le registre HN-01.] Indice secondaire : registre Administration, code HN-01. Kessel passe dans la cour : « Vous constaterez que l'initiative est de moi. » Pappel : « Oui, mon colonel, on l'a écrit sur les trois avis. » Le joueur peut poursuivre sans attendre la fin de leur scène.

**S14 / 30–40 min :** [Retour à la base par l'accès connu. Placer l'entrée de carnet HN01 dans l'emplacement « origine » de la table des preuves.] Ada : « Un cadran noir, une circulaire, et quelqu'un de très pressé. C'est peu, mais c'est un début. » Olek : « Le prochain document devrait nous dire d'où elle vient. »

**S15 / 40–45 min :** [Bilan interactif : preuves, choix de dialogue, objectifs et aides utilisées, sans note punitive.] Boulon : « Je peux nous fabriquer un lecteur de documents ! » Ada : « Commencez par une lampe qui s'allume. » `C01_done`, sauvegarde et liberté de déplacement. Pas de bande-annonce de contenu inexistant.

## Spécifications puzzles et reprise
- P01 : permutations de trois associations. Valider uniquement les bonnes valeurs aux bonnes clés ; six permutations possibles. P02 : trois positions, quatre symboles ; une solution parmi 64. P03 : associer administration/étoile et HN-01 ; comparer l'identifiant de preuve, pas un texte traduit.
- Chaque puzzle propose A1 = rappeler l'indice, A2 = montrer l'objet/ligne du carnet, A3 = expliquer la solution et proposer de la valider explicitement. Les options n'affectent pas l'histoire ni les fins.
- Retour sûr : tentative abandonnée → panneau interactif réinitialisable, conserver indices et objets critiques ; si déjà résolu → état lu depuis la sauvegarde, aucune récompense supplémentaire. Les objets de quête perdus reviennent au râtelier ou à l'emplacement d'origine via « récupérer ». Une erreur n'efface aucun indice.
- Test critique : résoudre M01 en voie A, recharger puis tenter la voie B ; l'état final reste unique. Ouvrir le meuble plusieurs fois, recharger depuis l'intérieur et depuis la cour. Quitter en pleine inspection : reprise au dernier CP ou reprise cohérente au dialogue, jamais blocage.

## Priorités de production
P0 : crash, contrôle VR, collision, quête bloquée, sauvegarde perdue, accessibilité de la progression. P1 : lisibilité, confort, performances, cohérence des PNJ, puzzle et audio. P2 : décor, animations secondaires, variations de blagues et objets inspectables. Toute P0 ouverte bloque la livraison de chapitre. Les P1 sont évaluées en recette ; les problèmes connus ne sont pas masqués. Une version en CI verte n'est pas une preuve de confort VR ou de qualité du scénario.
