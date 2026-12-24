extends Node
## Autoload « Jeu » : état de la partie et services partagés par PC et VR.
## Les interactions passent toutes par interagir_avec() : examiner (indices),
## parler (dialogues), p01 (formulaire d'affectation), ranger (paquetage),
## cadran (P02 : tourner un cadran de l'étagère), etagere (l'examiner, puis la pousser),
## sortie (l'échelle de la base : l'examiner, puis monter), trappe (descendre par la trappe de
## surface, une fois la sortie de service connue), prendre et poser (les objets de l'inspection),
## banc (M03, voie B : attendre le créneau public), circulaire (la lire, une fois Pappel d'accord),
## registre (le registre public : le lire, puis remplir sa fiche de comparaison, le puzzle P03) et
## preuves (le tableau des preuves de la Taupinière : l'examiner, y épingler la preuve HN-01, relire
## le bilan du chapitre). Les missions sont aiguillées par Missions (M01, M02, puis M03).

signal indice_note(id_indice: String)
signal message(texte: String)
signal objectif_change(texte: String)
## Ligne de conversation à afficher (dialogue, formulaire P01, fiche P03, tableau des preuves ou bilan
## du chapitre), {} quand c'est fini.
signal conversation_change(ligne: Dictionary)
signal dialogue_termine(id: String)
signal checkpoint_atteint(id: String)
## Un réglage du menu Options a changé (sensibilité, noms des PNJ, rotation VR…).
signal reglages_changes
## P02 : un cadran de l'étagère a tourné (0, 1 ou 2 ; emblème maintenant en haut).
signal cadran_change(i: int, symbole: String)
## P02 réussi : l'étagère du baraquement 6 pivote (une seule fois par partie).
signal base_ouverte
## L'état a été remplacé (nouvelle partie) : le décor qui en dépend se remet à jour.
signal etat_remplace
## Le joueur emprunte un passage (sortie de service) : le niveau le conduit au point nommé.
signal passage_demande(point: String)
## Objet de l'inspection tenu en main (id de QueteM02.OBJETS_INSPECTION, « » : mains libres).
signal en_main_change(id: String)
## Le joueur utilise un objet du décor (E, A, gâchette), hors conversation : le son de l'objet.
signal interaction(objet: Interactif)
## Une fin est annoncée au joueur (« M01 », « M02 », « C01 » : fin de M03 et du chapitre) : petit air.
signal fin_annoncee(id: String)

const SLOT_AUTO := "auto"

var etat := EtatJeu.new()
var donnees := DonneesJeu.charger()
var interactions := ServiceInteraction.new()
var dialogues := ServiceDialogue.charger()
var formulaire := FormulaireP01.new()
var p02 := PuzzleP02Cadrans.new()
var formulaire_p03 := FormulaireP03.new()
## S14 : la page du carnet à épingler sous ORIGINE ?, au tableau des preuves.
var formulaire_preuves := FormulairePreuves.new()
## S15 : le bilan du chapitre 1.
var bilan := FormulaireBilan.new()
## PNJ à qui le joueur parle (id d'entité, ex. « npc_kranz »), vide hors conversation.
var interlocuteur := ""
## Réponse surlignée (manette, VR, molette).
var choix_selectionne := 0
## Objet de l'inspection que le joueur tient (« » : aucun). Pas sauvegardé : au rechargement, l'objet
## est de nouveau là où il traînait.
var en_main := ""
var sauvegardes := ServiceSauvegarde.new()
var reglages := Reglages.charger()
## Faux pendant les tests et captures (lancés avec -s) et les mesures (--mesure, --parcours) : pas d'écriture
## sur le disque du joueur.
var sauvegarde_active := true
## Le bilan ouvert à la fin du chapitre enchaîne sur Boulon et Ada (S15) ; relu au tableau, non.
var _bilan_de_fin := false
## Vrai pendant une interruption demandée par le joueur (Échap…) : la fin d'une conversation
## n'enchaîne alors sur rien d'autre.
var _interruption := false
## Vrai pendant une remise à zéro (nouvelle partie) : rien ne s'enchaîne, aucun message.
var _remise_a_zero := false


func _ready() -> void:
	for e in donnees.erreurs + dialogues.erreurs:
		push_warning("Données : " + e)
	interactions.indice_note.connect(_sur_indice)
	dialogues.ligne_affichee.connect(func(_l: Dictionary) -> void: _signaler_conversation())
	formulaire.termine.connect(_sur_formulaire_termine)
	formulaire_p03.termine.connect(_sur_formulaire_p03_termine)
	formulaire_preuves.termine.connect(_sur_formulaire_preuves_termine)
	bilan.termine.connect(_sur_bilan_termine)
	p02.cadran_tourne.connect(_sur_cadran)
	dialogues.termine.connect(_sur_dialogue_termine)
	dialogues.checkpoint_demande.connect(checkpoint)
	var args := OS.get_cmdline_args()
	sauvegarde_active = not args.has("-s") and not args.has("--script") and Diagnostic.duree_demandee(OS.get_cmdline_user_args()) <= 0.0 \
		and ParcoursMesure.demandes(OS.get_cmdline_user_args()).is_empty()
	# Tests et captures : réglages d'origine, quoi que contienne options.cfg sur cette machine (touches
	# changées, grands textes...), pour des résultats identiques partout.
	if args.has("-s") or args.has("--script"):
		reglages = Reglages.new()
	if sauvegarde_active and not OS.get_cmdline_user_args().has("--nouvelle-partie") and sauvegardes.existe(SLOT_AUTO):
		var charge := sauvegardes.charger(SLOT_AUTO)
		if charge != null:
			etat = charge
	reglages.appliquer_systeme()
	# La taille des textes dépend de celle de la fenêtre (plein écran, fenêtre redimensionnée).
	get_tree().root.size_changed.connect(func() -> void: reglages.appliquer_echelle())


## Repart d'un état neuf (tests, nouvelle partie).
func nouvelle_partie() -> void:
	_remise_a_zero = true
	dialogues.interrompre()
	for f in _formulaires():
		f.interrompre()
	_remise_a_zero = false
	_bilan_de_fin = false
	formulaire = FormulaireP01.new()
	formulaire.termine.connect(_sur_formulaire_termine)
	p02 = PuzzleP02Cadrans.new()
	p02.cadran_tourne.connect(_sur_cadran)
	formulaire_p03 = FormulaireP03.new()
	formulaire_p03.termine.connect(_sur_formulaire_p03_termine)
	formulaire_preuves = FormulairePreuves.new()
	formulaire_preuves.termine.connect(_sur_formulaire_preuves_termine)
	bilan = FormulaireBilan.new()
	bilan.termine.connect(_sur_bilan_termine)
	etat = EtatJeu.new()
	en_main = ""
	en_main_change.emit("")
	etat_remplace.emit()
	objectif_change.emit(objectif())


## Le joueur a changé un réglage : on l'enregistre (hors tests) et on prévient joueurs et PNJ.
func reglages_modifies() -> void:
	if sauvegarde_active:
		reglages.sauver()
	reglages.appliquer_systeme()
	reglages_changes.emit()


## Sauvegarde manuelle (menu de pause) dans l'emplacement automatique. Faux si rien n'a été écrit.
func sauver_partie() -> bool:
	return sauvegarde_active and sauvegardes.sauver(etat, SLOT_AUTO) == OK


## Résumé de la partie enregistrée pour le bouton « Continuer », ou « » s'il n'y en a pas.
func resume_partie() -> String:
	if not sauvegarde_active or not sauvegardes.existe(SLOT_AUTO):
		return ""
	return "%d min de jeu" % int(etat.temps_de_jeu / 60.0)


## Nouvelle partie demandée par le joueur : état neuf et ancienne sauvegarde effacée.
func recommencer() -> void:
	nouvelle_partie()
	if sauvegarde_active:
		sauvegardes.supprimer(SLOT_AUTO)


func objectif() -> String:
	return Missions.objectif(etat)


## Texte affiché quand on vise un objet (l'étagère change d'action une fois examinée).
func libelle(objet: Interactif) -> String:
	match objet.id_action:
		"etagere":
			if etat.a_drapeau("base_open") and not QueteM02.passage_ferme(etat):
				return "Passage ouvert"
			if etat.a_indice(objet.id_indice):
				return "Pousser l'étagère"
		"prendre":
			var o: Dictionary = QueteM02.OBJETS_INSPECTION.get(objet.id_entite, {})
			if not o.is_empty() and QueteM02.inspection_en_cours(etat):
				return "Prendre " + String(o.nom)
		"poser":
			var id := objet.id_entite.trim_prefix("place_")
			var o: Dictionary = QueteM02.OBJETS_INSPECTION.get(id, {})
			if not o.is_empty():
				return ("Poser %s ici" % o.nom) if en_main == id else "Place : " + String(o.titre).to_lower()
		"sortie":
			if etat.a_indice(objet.id_indice):
				return "Monter par la sortie de service"
		"trappe":
			if QueteM02.trappe_connue(etat):
				return "Descendre par la trappe de service"
		"banc":
			if QueteM03.lancee(etat) and not QueteM03.circulaire_accessible(etat):
				return "Attendre le créneau public"
		"circulaire":
			if QueteM03.circulaire_accessible(etat):
				return "Lire la circulaire"
		"registre":
			if QueteM03.circulaire_accessible(etat):
				if not etat.a_indice(objet.id_indice):
					return "Consulter le registre public"
				if QueteM03.peut_ouvrir_p03(etat):
					return "Comparer la circulaire au registre (P03)"
		"preuves":
			if QueteM03.peut_epingler(etat):
				return "Épingler la preuve HN-01 sous ORIGINE"
			if QueteM03.terminee(etat):
				return "Relire le bilan du chapitre 1"
			if QueteM03.epinglee(etat):
				return "Faire le point avec Ada"
	return objet.libelle


func interagir_avec(objet: Interactif) -> bool:
	if not en_conversation():
		interaction.emit(objet)
	match objet.id_action:
		"parler":
			return parler(objet.id_entite)
		"p01":
			if QueteM01.peut_ouvrir_p01(etat):
				if en_conversation():
					return false
				formulaire.demarrer()
				_signaler_conversation()
				return true
			message.emit("Le formulaire de correction. Rien à corriger pour l'instant." if etat.a_drapeau("assignment_valid")
				else "Un formulaire de correction d'affectation. Il faudrait d'abord se présenter à l'accueil.")
			return false
		"ranger":
			message.emit(QueteM01.ranger(etat))
			_apres_progres()
			return etat.a_drapeau("paquetage_range")
		"cadran":
			if QueteM02.passage_ferme(etat) and etat.a_drapeau("base_open"):
				message.emit("Les cadrans ne tournent plus : Ada a bloqué le passage d'en bas, le temps de l'inspection.")
				return false
			if etat.a_drapeau("base_open"):
				message.emit("Le passage est déjà ouvert.")
				return false
			p02.tourner(int(objet.id_entite.trim_prefix("cadran_")) - 1)
			return true
		"etagere":
			# D'abord l'examiner (indice CL_SHELF), ensuite la pousser (P02).
			if objet.id_indice != "" and not etat.a_indice(objet.id_indice):
				return interactions.interagir_avec(objet, etat)
			return pousser_etagere()
		"sortie":
			# D'abord la découvrir (note CL_EXIT), ensuite monter à la trappe.
			if objet.id_indice != "" and not etat.a_indice(objet.id_indice):
				return interactions.interagir_avec(objet, etat)
			passage_demande.emit(QueteM02.POINT_SERVICE_SURFACE)
			return true
		"trappe":
			if not QueteM02.trappe_connue(etat):
				message.emit(QueteM02.TRAPPE_FERMEE)
				return false
			passage_demande.emit(QueteM02.POINT_SERVICE_BASE)
			return true
		"prendre":
			return prendre(objet.id_entite)
		"poser":
			return poser(objet.id_entite.trim_prefix("place_"))
		"banc":
			return attendre_creneau()
		"circulaire":
			if not QueteM03.circulaire_accessible(etat):
				message.emit(QueteM03.CIRCULAIRE_GARDEE)
				return false
			return interactions.interagir_avec(objet, etat)
		"registre":
			return consulter_registre(objet)
		"preuves":
			return tableau_des_preuves(objet)
	return interactions.interagir_avec(objet, etat)


## Inspection (M02.40) : prendre un des trois objets. Une chose à la fois : celle qu'on tenait
## retourne là où elle traînait. Hors inspection, l'objet se regarde seulement.
func prendre(id: String) -> bool:
	var o: Dictionary = QueteM02.OBJETS_INSPECTION.get(id, {})
	if o.is_empty():
		return false
	if not QueteM02.inspection_en_cours(etat):
		message.emit(o.examiner)
		return false
	if QueteM02.est_range(etat, id) or en_main == id:
		return false
	var texte := "Vous prenez %s. Sa place : %s." % [o.nom, o.place]
	if en_main != "":
		texte = String(QueteM02.OBJETS_INSPECTION[en_main].retour) + " " + texte
	en_main = id
	en_main_change.emit(id)
	message.emit(texte)
	return true


## Poser l'objet tenu sur la place de l'objet id (zone place_<id> : étiquette et silhouette).
func poser(id: String) -> bool:
	var o: Dictionary = QueteM02.OBJETS_INSPECTION.get(id, {})
	if o.is_empty() or not QueteM02.inspection_en_cours(etat) or QueteM02.est_range(etat, id):
		return false
	if en_main == "":
		message.emit("L'étiquette dit : « %s ». %s" % [o.titre, o.chercher])
		return false
	if en_main != id:
		message.emit("Pas ici : l'étiquette dit « %s »." % o.titre)
		return false
	etat.definir_drapeau("range_" + id)
	en_main = ""
	en_main_change.emit("")
	var n := QueteM02.objets_ranges(etat)
	var total := QueteM02.OBJETS_INSPECTION.size()
	var texte := "%s (%d/%d)." % [o.range, n, total]
	if n >= total:
		texte += " Tout est en ordre : prévenez le sergent Kranz, à la porte."
	message.emit(texte)
	_apres_progres()
	return true


## M03, voie B : attendre le créneau de consultation publique sur le banc. Un fondu au noir, et le
## joueur se retrouve debout près du banc, face à la table de Pappel : pas d'attente réelle.
func attendre_creneau() -> bool:
	var avant := QueteM03.circulaire_accessible(etat)
	message.emit(QueteM03.attendre(etat))
	if avant or not QueteM03.circulaire_accessible(etat):
		return false
	passage_demande.emit(QueteM03.POINT_BANC)
	_apres_progres()
	return true


## M03 : le registre public, sur la table de Pappel. Gardé tant que la consultation n'est pas ouverte ;
## ensuite, on le lit (CL_HN01_registry), puis sa fiche de comparaison ouvre P03.
func consulter_registre(objet: Interactif) -> bool:
	if not QueteM03.circulaire_accessible(etat):
		message.emit(QueteM03.REGISTRE_GARDE)
		return false
	if objet.id_indice != "" and not etat.a_indice(objet.id_indice):
		return interactions.interagir_avec(objet, etat)
	if not QueteM03.peut_ouvrir_p03(etat):
		message.emit(QueteM03.REGISTRE_TAMPONNE)
		return false
	if en_conversation():
		return false
	formulaire_p03.demarrer()
	_signaler_conversation()
	return true


## Le tableau des preuves de la Taupinière (S14, S15). Avec la preuve HN-01 : choisir la page à épingler
## sous ORIGINE ? ; épinglée, Ada fait le point (m03_point) ; le chapitre fini, le bilan se relit. Sinon,
## on l'examine (note CL_EVIDENCE, au tour de la base de M02).
func tableau_des_preuves(objet: Interactif) -> bool:
	if en_conversation():
		return false
	if QueteM03.peut_epingler(etat):
		formulaire_preuves.demarrer(etat, donnees)
		_signaler_conversation()
		return true
	if QueteM03.terminee(etat):
		_bilan_de_fin = false
		bilan.demarrer(etat, donnees, dialogues)
		_signaler_conversation()
		return true
	if QueteM03.epinglee(etat):
		interlocuteur = "npc_ada"
		return dialogues.demarrer("m03_point", etat)
	return interactions.interagir_avec(objet, etat)


## P02 : pousser l'étagère. Ouvre le passage si les cadrans sont justes (M02 lancée).
func pousser_etagere() -> bool:
	if etat.a_drapeau("base_open") and QueteM02.passage_ferme(etat):
		message.emit(QueteM02.ETAGERE_BLOQUEE)
		return false
	var avant := etat.a_drapeau("base_open")
	message.emit(QueteM02.pousser(etat, p02))
	if etat.a_drapeau("base_open") and not avant:
		base_ouverte.emit()
		checkpoint("CP02A", QueteM02.POINT_B6)
		_apres_progres()
		return true
	return false


func parler(id_pnj: String) -> bool:
	if en_conversation():
		return false
	var id := Missions.dialogue_pour(id_pnj, etat)
	if id == "":
		return false
	interlocuteur = id_pnj
	if dialogues.demarrer(id, etat):
		return true
	interlocuteur = ""
	return false


# --- Conversation (dialogue ou formulaire), mêmes commandes partout ---------

func en_conversation() -> bool:
	return dialogues.en_cours() or _formulaire_ouvert() != null


## Formulaires présentés comme une conversation (mêmes méthodes) : P01, P03, le tableau des preuves et
## le bilan du chapitre.
func _formulaires() -> Array:
	return [formulaire, formulaire_p03, formulaire_preuves, bilan]


## Formulaire en cours, ou null.
func _formulaire_ouvert() -> RefCounted:
	for f: RefCounted in _formulaires():
		if f.call("en_cours"):
			return f
	return null


func ligne_courante() -> Dictionary:
	var f: Variant = _formulaire_ouvert()
	if f != null:
		return f.ligne()
	return dialogues.ligne()


## Bouton principal (E, clic, A, gâchette) : suite, ou réponse surlignée.
func conversation_valider() -> bool:
	var l := ligne_courante()
	if l.is_empty():
		return false
	if l.choix.is_empty():
		return conversation_avancer()
	return conversation_choisir(choix_selectionne)


func conversation_avancer() -> bool:
	var f: Variant = _formulaire_ouvert()
	var ok: bool = f.avancer() if f != null else dialogues.avancer(etat)
	if ok and f != null and f.en_cours():
		_signaler_conversation()
	return ok


func conversation_choisir(i: int) -> bool:
	var f: Variant = _formulaire_ouvert()
	var ok: bool = f.choisir(i) if f != null else dialogues.choisir(i, etat)
	if ok and f != null and f.en_cours():
		_signaler_conversation()
	return ok


## Déplace la réponse surlignée (+1 / -1), en boucle.
func conversation_deplacer(sens: int) -> void:
	var n: int = ligne_courante().get("choix", []).size()
	if n > 0:
		choix_selectionne = posmod(choix_selectionne + sens, n)
		conversation_change.emit(ligne_courante())


func conversation_interrompre() -> void:
	_interruption = true
	for f in _formulaires():
		f.interrompre()
	dialogues.interrompre()
	_interruption = false


func _signaler_conversation() -> void:
	choix_selectionne = 0
	var l := ligne_courante()
	if l.is_empty():
		interlocuteur = ""
	conversation_change.emit(l)


func _sur_formulaire_termine(resolu: bool) -> void:
	if resolu and not etat.a_drapeau("assignment_valid"):
		# P01 réussi : aide la plus forte notée (bilan du chapitre), puis Kranz arrive et le joueur
		# choisit la voie A ou B.
		etat.definir_valeur("aide_P01", formulaire.niveau_aide)
		dialogues.demarrer("p01_voie", etat)
	else:
		_signaler_conversation()


## P03 réussi : Pappel tamponne la fiche (dialogue p03_tampon), preuve HN01 au carnet et CP03A.
## Fiche rendue (abandon) : rien n'est perdu, elle se rouvre au registre avec les réponses déjà données.
func _sur_formulaire_p03_termine(resolu: bool) -> void:
	if not resolu or not QueteM03.valider_p03(etat, formulaire_p03.niveau_aide):
		_signaler_conversation()
		return
	interlocuteur = "npc_pappel"
	dialogues.demarrer("p03_tampon", etat)
	checkpoint("CP03A", QueteM03.POINT_BANC)
	_sur_indice(QueteM03.PREUVE)


## S14 : la preuve HN-01 épinglée sous ORIGINE ? (la fiche apparaît au tableau), puis Ada et Olek font
## le point. Carnet rangé : rien ne change, le tableau se rouvre.
func _sur_formulaire_preuves_termine(epinglee: bool) -> void:
	if not epinglee or _remise_a_zero or not QueteM03.epingler(etat, QueteM03.PREUVE):
		_signaler_conversation()
		return
	_apres_progres()
	interlocuteur = "npc_ada"
	dialogues.demarrer("m03_point", etat)


## Bilan de fin fermé : Boulon et Ada (S15), puis « Chapitre 1 terminé ». Bilan quitté (Échap) : le
## message tout de suite, sans retenir le joueur. Un bilan relu au tableau ne déclenche rien.
func _sur_bilan_termine(ferme: bool) -> void:
	var de_fin := _bilan_de_fin
	_bilan_de_fin = false
	if not de_fin or _remise_a_zero:
		_signaler_conversation()
		return
	if ferme:
		interlocuteur = "npc_boulon"
		if dialogues.demarrer("c01_fin", etat):
			return
	_signaler_conversation()
	_annoncer_fin_du_chapitre()


## Entrée dans une zone (ex. "barracks_06").
func entrer_zone(id_zone: String) -> void:
	match id_zone:
		"chambree_06":
			# Inspection : dès que le joueur est remonté dans la chambrée, Ada referme l'étagère.
			if QueteM02.inspection_en_cours(etat) and not etat.a_drapeau("passage_referme"):
				etat.definir_drapeau("passage_referme")
				message.emit(QueteM02.PASSAGE_REFERME)
				_apres_progres()
			return
		"tableau_public":
			# M03 : en approchant du tableau des avis, on entend Pappel annoncer la circulaire (une fois).
			if QueteM03.lancee(etat) and not etat.a_drapeau("circulaire_annoncee"):
				etat.definir_drapeau("circulaire_annoncee")
				message.emit(QueteM03.ANNONCE_PAPPEL)
			return
		"escalier_base", "base_common":
			# Après la visite, le retour à la Taupinière (escalier, ou trappe derrière un fondu au noir).
			if etat.a_drapeau("M02_done") and not etat.a_drapeau("M02_retour_base"):
				etat.definir_drapeau("M02_retour_base")
				_apres_progres()
	var drapeau: String = {"barracks_06": "entree_B6", "base_common": "entree_base"}.get(id_zone, "")
	if drapeau != "" and not etat.a_drapeau(drapeau):
		etat.definir_drapeau(drapeau)
		if drapeau == "entree_base":
			checkpoint("CP02A", QueteM02.POINT_BASE)
		_apres_progres()


## Écrit le point de reprise et sauvegarde tout de suite (erreur non bloquante).
func checkpoint(id: String, point: String) -> void:
	etat.checkpoint(id, point)
	checkpoint_atteint.emit(id)
	if sauvegarde_active and sauvegardes.sauver(etat, SLOT_AUTO) != OK:
		message.emit("Sauvegarde impossible (%s). La précédente est conservée." % sauvegardes.derniere_erreur)


func _sur_indice(id: String) -> void:
	indice_note.emit(id)
	_apres_progres()


func _sur_cadran(i: int, symbole: String) -> void:
	cadran_change.emit(i, symbole)
	message.emit(PuzzleP02Cadrans.decrire(i, symbole))


func _sur_dialogue_termine(id: String) -> void:
	_signaler_conversation()
	dialogue_termine.emit(id)
	if id == "olek_tableau" and QueteM02.terminee(etat):
		message.emit(QueteM02.FIN_MISSION)
		fin_annoncee.emit("M02")
	_apres_progres()
	if _remise_a_zero:
		return
	match id:
		"m03_point":
			# Fin de M03 et du chapitre (sa dernière réplique) : le bilan, sauf si le joueur a quitté.
			if not QueteM03.terminee(etat):
				return
			if _interruption:
				_annoncer_fin_du_chapitre()
				return
			_bilan_de_fin = true
			bilan.demarrer(etat, donnees, dialogues)
			_signaler_conversation()
		"c01_fin":
			_annoncer_fin_du_chapitre()


func _apres_progres() -> void:
	if QueteM01.verifier_fin(etat):
		checkpoint("CP01C", "spawn_barracks_06")
		message.emit("Mission M01 terminée : vous êtes installé au baraquement 6.")
		fin_annoncee.emit("M01")
	objectif_change.emit(objectif())


## « Mission M03 terminée. Chapitre 1 terminé… » (après le bilan, ou tout de suite si le joueur le quitte).
func _annoncer_fin_du_chapitre() -> void:
	message.emit(QueteM03.FIN_CHAPITRE)
	fin_annoncee.emit("C01")
