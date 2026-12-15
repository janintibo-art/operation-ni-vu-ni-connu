# C01 — Le lit qui grince (120 min)
**But dramatique :** apprendre à se faire passer pour un prisonnier ordinaire, découvrir La Taupinière et gagner la confiance du groupe. **Zones :** camp et salle commune souterraine. **Prérequis :** nouvelle partie. **État final :** base ouverte, première preuve sur l'Horloge Noire, carte locale. L'ouverture laisse le joueur libre de regarder le camp ; aucune caméra imposée en VR.

## M01 — Bienvenue au règlement (35 min)
**Déclencheur :** arrivée au camp, Kranz appelle Jules au bureau. Il confond les numéros de lit et de casier et refuse de reconnaître son erreur.
**Déroulement :** (1) sortir de la zone d'accueil, lire le tableau d'affectation, rencontrer Enzo ; (2) comparer la fiche de Jules à trois plaques de lit et au carnet du magasin ; (3) choisir de montrer la contradiction à Kranz ou de passer par le magasinier et obtenir une fiche corrigée ; (4) rejoindre le baraquement 6, ranger son paquetage, discuter avec Olek puis Ada. Enzo explique que le bruit sous le lit est « un défaut d'architecture très bien entretenu ».
**Énigme :** numéro du lit = 6-2 ; casier = K-12 ; paquetage = P-3. Le formulaire de Kranz les a intervertis. Tableau, plaques et registre apportent chacun un indice ; le joueur présente les trois bonnes associations dans n'importe quel ordre. Une erreur provoque un commentaire, pas une remise à zéro.
**Variantes :** demander une correction discrète (Kranz reste calme) ou mettre en évidence l'incohérence devant Pappel (Kranz vexé, suspicion locale +10 puis décroissance). Enzo donne un indice si demandé. Aucun itinéraire ne nécessite de voler des papiers réels.
**Dialogue :** Kranz : « Ici, chaque homme a un numéro. » Jules : « Et chaque numéro a un homme ? » Kranz : « Ne compliquez pas le système. »
**Fin :** fiche valide, accès B6, `M01_done`. Checkpoints accueil et fiche corrigée ; le paquetage revient au casier si perdu. Récompense : carnet et plan du camp.

## M02 — Une cave qui n'est pas une cave (40 min)
**Déclencheur :** Olek invite Jules à examiner trois anomalies du baraquement pendant que Kranz prépare sa visite.
**Déroulement :** (1) examiner les objets : ventilateur sans fil, étagère numérotée, photo d'équipe ; (2) lire le petit poème d'Enzo et identifier trois emblèmes ; (3) ouvrir le meuble pivotant fictif ; (4) explorer le souterrain, rencontrer Boulon, puis aider Ada à masquer l'activité de la salle avant la visite. La visite est jouée comme une conversation, sans chrono obligatoire.
**Énigme :** cadran décoratif à trois symboles : tasse → plume → clé. Le poème décrit « d'abord on boit, ensuite on écrit, enfin on ferme » ; une photo de la cantine montre les mêmes symboles en ordre. Pour la visite, trois objets visibles doivent rejoindre leurs emplacements légitimes (carnet de service sur bureau, tasse sur table, couverture sur lit), les objets non pertinents restent libres.
**Variantes :** Enzo improvise une discussion sur la soupe si le joueur lui demande ; Olek indique l'itinéraire de maintenance si le passage principal est temporairement occupé. Ni l'un ni l'autre ne réussit le puzzle à la place du joueur sauf aide finale explicitement acceptée.
**Dialogue :** Boulon : « C'est insonorisé. » [un cliquetis] Ada : « C'est donc le silence, mais en pièces détachées. »
**Fin :** `base_open=true`, checkpoint après l'ouverture et après l'inspection, `M02_done`. Le joueur peut revenir en surface par les deux accès ; première décoration disponible.

## M03 — La circulaire à l'encre noire (45 min)
**Déclencheur :** Ada a besoin de comprendre pourquoi les affichages de service changent. Une circulaire anonyme est annoncée au tableau public.
**Déroulement :** (1) voir les trois secteurs d'affichage, entendre Pappel annoncer la livraison ; (2) obtenir une autorisation fictive de distribution auprès d'Enzo ou attendre le créneau public via le banc ; (3) comparer la circulaire aux horaires et relever le symbole de cadran noir ; (4) revenir à la base, classer les indices sur le tableau et assister au premier briefing. Le colonel s'attribue la nouvelle organisation du camp alors qu'il n'en comprend pas le but.
**Énigme :** trois avis indiquent Atelier/Lune, Cuisine/Soleil, Administration/Étoile. La circulaire ne correspond qu'à Administration/Étoile. Le registre accessible précise le même emblème et le numéro fictif HN-01. Sélectionner la preuve concordante, puis l'associer au lieu. Le carnet conserve les données même si l'objet est rendu.
**Variantes :** voie sociale (discuter de l'avis avec Pappel) ou collecte publique (relever les avis et comparer au tableau). Le joueur peut renoncer au contrôle et reprendre depuis le point de rencontre ; aucune entrée privée obligatoire.
**Dialogue :** Kessel : « C'est une initiative de mon initiative ! » Ada, à la base : « Il y a quelque chose derrière ce cadran. Et pour une fois, ce n'est pas Boulon. »
**Fin :** preuve `HN01`, `M03_done`, `C01_done`, atelier annoncé. Sauvegarde de fin et écran de bilan non bloquant. La version C01 doit s'arrêter là avec exploration libre du camp, sans écran promettant une mission non implémentée.
