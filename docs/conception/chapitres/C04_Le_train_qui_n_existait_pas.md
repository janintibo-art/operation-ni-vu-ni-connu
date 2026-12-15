# C04 — Le train qui n'existait pas (155 min)
**But :** comprendre le réseau de circulation des dossiers. **Zones :** dépôt, quai, bureau public. **État final :** preuve HN04, table de suivi des dossiers à la base.

## M10 — Le wagon fantôme (50 min)
**Déclencheur :** les références transmises par Mina citent un train absent du panneau des départs.
**Déroulement :** (1) suivre le trajet autorisé jusqu'au dépôt ; (2) parler au commis, relever les horaires fictifs et examiner les maquettes de wagons ; (3) identifier le dossier fantôme ; (4) obtenir sa référence par une demande de vérification ou avec le commis qui cherche son erreur. Un panneau de départ change de destination quand Pappel tourne une manivelle décorative.
**Énigme :** les fiches A, B, C indiquent respectivement feuille/2, roue/4, lune/6. Le panneau ne comporte que A et C ; le registre indique B comme « convoi administratif », sans transport physique. Comparer les fiches et le panneau, puis présenter B avec le motif roue/4. Les deux sources sont consultables à volonté.
**Choix :** aider le commis à classer ses fiches (confiance, accès au bureau public) ou demander une vérification écrite au guichet (accès depuis le quai). Aucun train réel n'est perturbé.
**Dialogue :** Commis : « Il est arrivé à l'heure, puisqu'il n'est jamais parti. » Olek : « Enfin un train dont les horaires sont exacts. »
**Fin :** `M10_done`, `HN04_B`. Checkpoints dépôt et preuve ; accès permanent au secteur public.

## M11 — Une histoire de caisses (50 min)
**Déclencheur :** la référence B pointe vers une salle de classement d'échantillons fictifs. L'équipe soupçonne un transfert de dossiers, pas des armes.
**Déroulement :** (1) accepter l'aide au rangement du commis ; (2) inspecter les étiquettes des six caisses légères ; (3) ranger quatre caisses sur une étagère à cases, laisser deux doublons de côté ; (4) relever le bordereau de destination et discuter du sceau noir avec Olek. Une caisse de vaisselle porte par erreur la mention « matériel de haute importance ».
**Énigme :** tableau 2×2 : ligne haute = départ, basse = retour ; colonne gauche = papier, droite = matériel. Les quatre étiquettes uniques correspondent aux quatre cases ; les deux doublons portent « annulé ». Le tableau mural et un exemple de rangement fournissent les règles. Mode assis : sélectionner caisse et case sans se pencher.
**Choix :** rangement manuel ou panneau assisté ; possibilité de demander au commis l'origine de l'erreur plutôt que de l'accuser.
**Dialogue :** Enzo : « La vaisselle est classée secret défense. » Jules : « Enfin une bonne raison de ne pas faire la plonge. »
**Fin :** `M11_done`, preuve `HN04_manifest`, checkpoint à l'entrée et après validation. Les dossiers pointent vers des archives du manoir.

## M12 — Le bureau des absents (55 min)
**Déclencheur :** une annexe indique que les dossiers physiques ne sont qu'une façade, tandis qu'un index fictif circule séparément.
**Déroulement :** (1) repérer les trois guichets et leurs panneaux ; (2) choisir l'autorisation temporaire de consultation auprès du commis ou l'index public ; (3) reconstruire le trajet de l'index à partir des tampons symboliques ; (4) transmettre le résultat à Ada et quitter le dépôt. Voss apparaît pour la première fois au loin, exigeant des réponses précises à des questions vagues du colonel.
**Énigme :** flèche simple = envoyer, double = vérifier, cercle = archiver ; sur trois fiches, seule celle de l'index comporte envoyer → vérifier → archiver au manoir. La légende du guichet et un exemple annoté explicitent le chemin.
**Choix :** remettre en ordre le registre pour le commis ou se limiter aux preuves accessibles ; l'accès à la mission suivante reste garanti. En cas de contrôle, le commis propose une sortie officielle.
**Dialogue :** Voss : « Qui a signé cette fiche ? » Kessel : « Quelqu'un de très qualifié. J'ai signé sa qualification. »
**Fin :** `M12_done`, `C04_done`, `HN04`, `records_board_open`. Révélation : l'Horloge est un système de recoupement des identités ; Mina propose un refuge dans la forêt.
