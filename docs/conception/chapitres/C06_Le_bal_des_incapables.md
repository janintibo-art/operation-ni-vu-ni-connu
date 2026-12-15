# C06 — Le bal des incapables (155 min)
**But :** infiltrer socialement une soirée officielle et découvrir le relais de l'Horloge. **Zones :** manoir, galerie, cuisine et archives publiques. **État final :** HN06, plan du relais. La tenue de service est fictionnelle et obtenue par une invitation narrative, non par reproduction d'un uniforme réel.

## M16 — L'art de ne pas être soi-même (50 min)
**Déclencheur :** le colonel doit présenter une démonstration au manoir. Des prisonniers sont réquisitionnés pour préparer le décor. Enzo propose de profiter de cette tâche autorisée.
**Déroulement :** (1) ouvrir le vestiaire, parler à Enzo et choisir un rôle parmi décorateur, interprète ou serveur ; (2) répéter les trois questions du responsable dans un espace sûr ; (3) arriver au manoir, rencontrer le responsable et accomplir une petite tâche crédible ; (4) obtenir un accès à la galerie. Enzo imite le colonel, mais refuse de le faire devant Voss.
**Énigme :** trois rôles et accessoires fictifs : décorateur = ruban/plan, interprète = carnet, serveur = plateau. Le responsable demande le lieu, la tâche et l'objet ; les cartons d'invitation et la répétition donnent les réponses. Aucune tenue n'accorde un accès total.
**Choix :** décorateur (puzzle de cadres), interprète (dialogue sur un lexique inventé) ou serveur (classement de plateaux). Chaque tâche donne le même accès et une variante de dialogue. Le rôle peut être changé au vestiaire si le contrôle échoue.
**Dialogue :** Enzo : « La clé d'un déguisement, c'est l'assurance. » Ada : « Et de ne pas porter le pantalon à l'envers. »
**Fin :** `M16_done`, `cover_role`, `manor_gallery_open`. Checkpoints après répétition et entrée.

## M17 — Un banquet presque officiel (50 min)
**Déclencheur :** Kessel veut faire une démonstration de son sens de l'organisation ; la salle de banquet est en plein désordre. Jules doit faire parler les invités sans mettre Mina en danger.
**Déroulement :** (1) examiner le plan de table et rencontrer les trois invités fictifs ; (2) disposer les cartons de quatre places ; (3) profiter des conversations débloquées pour apprendre que trois départements valident l'Horloge ; (4) rejoindre Enzo et choisir comment désamorcer un quiproquo de service. Le colonel prononce deux discours incompatibles sur l'efficacité.
**Énigme :** table de quatre sièges numérotés. La plume est à gauche de la roue (sièges voisins croissants) ; le cadran occupe la place 4 ; la feuille ne peut pas occuper 1. Solution : plume 1, roue 2, feuille 3, cadran 4. Les invités donnent chacun une contrainte, toutes reprises au carnet.
**Choix :** intervenir pour corriger l'erreur de service ou laisser Enzo détourner la conversation. Trois indices sur les départements (registre, archive, validation) restent accessibles même si la réception s'interrompt. Pas de temps réel obligatoire.
**Dialogue :** Kessel : « Tout retard prouve que le planning fonctionne. Sinon nous ne pourrions pas mesurer le retard. »
**Fin :** `M17_done`, `HN06_departments`. Checkpoint après plan de table et conversations.

## M18 — Le tableau qui n'était pas au mur (55 min)
**Déclencheur :** l'exposition administrative présente un plan de la vallée sous forme de trois tableaux. L'équipe cherche la destination des validations.
**Déroulement :** (1) consulter la galerie, retrouver trois panneaux déplacés ; (2) reconstituer leur ordre sur un rail décoratif ; (3) comparer la carte exposée au carnet d'Olek ; (4) relever le relais et quitter le manoir par une sortie officielle. Voss remarque que les visiteurs s'intéressent davantage aux tableaux qu'au discours.
**Énigme :** tableau A possède entrée route et sortie roue ; B entrée roue et sortie étoile ; C entrée étoile et sortie cadran. Assembler A–B–C de manière à relier les motifs identiques, ce que confirme une notice au mur. Le panorama révèle l'observatoire fictif en bordure de vallée, sans détails de sécurité réalistes.
**Choix :** demander une explication au conservateur (voie sociale) ou compléter la reconstitution publique. Si une alerte est déclenchée, la preuve déjà relevée est conservée et la sortie publique reste accessible après dialogue.
**Dialogue :** Voss : « Pourquoi ce visiteur prend-il des notes ? » Enzo : « Il prépare un compte rendu sur les cadres. Ils sont particulièrement bien encadrés. »
**Fin :** `M18_done`, `C06_done`, `HN06`, `relay_location_known`. Voss ordonne une inspection du camp ; retour libre jusqu'au lancement de M19.
