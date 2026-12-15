# C09 — L'heure des comptes (165 min)
**But :** atteindre le relais fictif et préparer les trois panneaux de la finale. **Zones :** observatoire, cour, galerie administrative. **État final :** HN09, accès à la finale. Les dispositifs et procédures sont inventés.

## M25 — La visite guidée (55 min)
**Déclencheur :** le relais organise une visite de démonstration pour les services administratifs ; le groupe possède une invitation de service issue de C06 et C08.
**Déroulement :** (1) rejoindre l'observatoire et découvrir la cour ; (2) choisir une tâche de visiteur autorisé ; (3) identifier trois salles sur le plan public ; (4) faire valider l'accès à la galerie de démonstration. Un guide répète les textes du colonel en inversant les pages.
**Énigme :** plan à trois salles, pictogrammes plume (registre), feuille (archive), cadran (validation) ; les plaques du couloir contredisent deux flèches du guide. Reconstituer la carte avec les plaques et le plan corrigé affiché au guichet. Aucun repérage de site réel.
**Choix :** voie de visite guidée avec questions ou tâche de rangement de prospectus ; le guide donne une correction en cas d'erreur. L'alerte peut imposer une nouvelle demande à l'accueil, non une fuite violente.
**Dialogue :** Guide : « À gauche, vous trouverez la salle de droite. » Olek : « Je refuse de mettre ça sur une carte. »
**Fin :** `M25_done`, `relay_gallery_open`, `HN09_map`. Checkpoints arrivée et accès.

## M26 — Les trois signatures (55 min)
**Déclencheur :** les panneaux de démonstration permettent d'examiner les trois contributions du système ; l'équipe cherche à activer le mode de vérification fictif qui sera utile dans la finale.
**Déroulement :** (1) lire les règles dans les salles accessibles ; (2) aider trois employés à valider des échantillons de démonstration ; (3) réunir les trois jetons de test délivrés par les panneaux ; (4) ouvrir une interface d'exercice et transmettre à Ada les références confirmées. Kranz arrive avec un tampon décoratif dont personne ne veut.
**Énigme :** jetons R, A, V associés à trois formes ; le panneau demande d'abord le registre, puis l'archive et enfin la validation. Le carnet de répétition et les panneaux de démonstration fournissent l'ordre. Une inversion remet seulement le jeton erroné dans le plateau.
**Choix :** collecter les jetons par les tâches des employés ou utiliser les simulations guidées ; les deux approches donnent les mêmes objets de quête. Le joueur ne peut ni les vendre ni les détruire.
**Dialogue :** Kranz : « J'ai trois signatures et quatre tampons. » Enzo : « Vous voilà riche d'un tampon. »
**Fin :** `M26_done`, `tokens_RAV`, checkpoint après chaque jeton et validation. L'équipe connaît les trois contributions, mais doit garantir les confirmations civiles avant la finale.

## M27 — Un dernier café avant minuit (55 min)
**Déclencheur :** Ada annonce que le système sera déclenché dans le récit au prochain rassemblement. Le joueur doit finir les préparatifs avant de lancer volontairement C10.
**Déroulement :** (1) revenir au quartier général ; (2) vérifier avec Mina les confirmations des trois groupes ; (3) compléter la table des preuves HN01 à HN09 ; (4) discuter avec chaque compagnon et choisir une première intention pour l'après-finale. Enzo prépare un café si mauvais que Kranz pourrait l'interdire par décret.
**Énigme :** tableau de synthèse : source, règle, conséquence. Associer HN03 à personnes menacées, HN05 à concordance des références, HN08 à trois contributions et HN09_map à relais. Le carnet donne les quatre descriptions ; la table permet de relire chaque preuve. Les autres preuves enrichissent le dossier transmis.
**Choix :** lancer la finale après confirmation explicite ou continuer à explorer. L'intention « départ » ou « liaison » est révisable en M30. Les trois confirmations civiles sont nécessaires, obtenables dans cette mission si manquantes.
**Dialogue :** Ada : « On n'a pas besoin d'un miracle. On a besoin de vérifier trois choses. » Boulon : « Et éventuellement de réparer la cafetière. »
**Fin :** `M27_done`, `C09_done`, `HN09`, `final_ready=true`. Sauvegarde pré-finale conservée ; C10 n'est déclenché que par le joueur.
