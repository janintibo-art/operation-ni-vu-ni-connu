# C05 — L'oie et le fantôme (160 min)
**But :** identifier la faiblesse du système fictif, protéger les liaisons civiles. **Zones :** forêt, ravin, refuge. **État final :** HN05, refuge sûr. L'humour se concentre sur le camp ; les scènes de refuge gardent une tonalité plus humaine.

## M13 — L'oie qui en savait trop (50 min)
**Déclencheur :** M. Piston emporte un ruban de repérage destiné à Olek. Une rumeur prétend que la forêt est hantée.
**Déroulement :** (1) suivre les indices visuels laissés par l'oie autour du potager ; (2) parler à Pappel, qui croit avoir vu un fantôme ; (3) localiser l'oie près de la remise et échanger le ruban contre un objet de jeu autorisé ; (4) suivre Olek vers le refuge en résolvant trois repères de promenade. Les bruits mystérieux proviennent d'un vieux panneau grinçant et d'Enzo qui répète un rôle.
**Énigme :** repères en relief arbre, pont, étoile ; le carnet ordonne arbre → pont → étoile, confirmé par trois dessins de Mina. Les bons embranchements sont indiqués au fur et à mesure ; la forêt reste explorée librement, sans se perdre durablement.
**Choix :** raconter au gardien que le fantôme est un panneau ou le laisser inventer sa propre théorie. L'oie n'est jamais saisie de force. Un indicateur d'accessibilité remplace la recherche visuelle si demandé.
**Dialogue :** Pappel : « Il avait une voix d'outre-tombe. » Enzo : « C'était mon imitation du colonel. Je prends ça comme un compliment. »
**Fin :** `forest_open`, `M13_done`, `refuge_known`. Checkpoints remise et refuge.

## M14 — Les cartes ne mentent pas, presque (55 min)
**Déclencheur :** Olek découvre que trois fiches de collecte mélangent deux personnes anonymes et un lieu sans contact. Mina veut vérifier avant de déplacer qui que ce soit.
**Déroulement :** (1) explorer le refuge et discuter des règles de confidentialité ; (2) réunir les trois copies de référence auprès de Mina, Ada (radio) et Olek ; (3) reconstruire les associations sur un panneau de cartes ; (4) signaler l'erreur sans exposer de noms. Le joueur propose un lieu de rendez-vous de secours parmi deux options déjà validées par Mina.
**Énigme :** F-2 possède plume + rond ; F-7 feuille + carré ; R-4 roue + triangle et mention test. La fiche de collecte confond rond et carré. Reconstituer les trois paires à partir de deux sources indépendantes ; toute erreur est surlignée par forme et texte, pas couleur seule.
**Choix :** refuge du ravin ou liaison du moulin pour le rendez-vous de secours ; les deux ont une option de retour sûre et modifieront un dialogue en M23. Le joueur ne désigne jamais un civil comme leurre.
**Dialogue :** Olek : « Une carte n'est pas fausse. Elle est parfois très sûre d'une erreur. » Ada : « Comme notre colonel. »
**Fin :** `M14_done`, `backup_meeting=ravin|moulin`, `HN05_pairs`. Checkpoint après vérification ; choix sauvegardé.

## M15 — Le fantôme de la liste (55 min)
**Déclencheur :** les erreurs de l'index peuvent être propagées lors de la synchronisation finale. Il faut montrer le mécanisme sans risquer les contacts.
**Déroulement :** (1) retourner à la base, construire une maquette de l'index avec Boulon ; (2) tester des fiches de démonstration ; (3) comprendre que l'Horloge exige plusieurs sources concordantes ; (4) aider Mina à isoler les références de test des vraies liaisons et faire un briefing collectif. La maquette déclenche une sonnette de cuisine quand on valide une incohérence.
**Énigme :** trois dossiers de démonstration : A reçoit 3 confirmations, B en reçoit 2 mais l'une est marquée périmée, C en reçoit 2 valides. La règle fictive est « deux confirmations valides ». A et C passent ; B reste bloqué. La notice et les exercices fournissent la règle. Puis sélectionner le dossier de test pour reproduire une divergence sans données personnelles.
**Choix :** partager le rapport complet à l'équipe ou demander une relecture supplémentaire à Ada (confiance +1 possible), même résultat opérationnel. L'aide finale simule le tableau avec le joueur.
**Dialogue :** Boulon : « Ça sonne quand ça ne marche pas. » Enzo : « J'ai donc travaillé toute ma vie avec une cuisine très perfectionnée. »
**Fin :** `M15_done`, `C05_done`, `HN05`, `refuge_safe`, salle de repos ouverte. Une invitation à une démonstration officielle au manoir offre une piste.
