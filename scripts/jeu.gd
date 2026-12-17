extends Node
## Autoload « Jeu » : état de la partie et services partagés par PC et VR.
## Les interactions passent toutes par interagir_avec() : examiner (indices),
## parler (dialogues), p01 (formulaire d'affectation), ranger (paquetage).

signal indice_note(id_indice: String)
signal message(texte: String)
signal objectif_change(texte: String)
## Ligne de conversation à afficher (dialogue ou formulaire P01), {} quand c'est fini.
signal conversation_change(ligne: Dictionary)
signal dialogue_termine(id: String)
signal checkpoint_atteint(id: String)
## Un réglage du menu Options a changé (sensibilité, noms des PNJ, rotation VR…).
signal reglages_changes

const SLOT_AUTO := "auto"

var etat := EtatJeu.new()
var donnees := DonneesJeu.charger()
var interactions := ServiceInteraction.new()
var dialogues := ServiceDialogue.charger()
var formulaire := FormulaireP01.new()
## PNJ à qui le joueur parle (id d'entité, ex. « npc_kranz »), vide hors conversation.
var interlocuteur := ""
## Réponse surlignée (manette, VR, molette).
var choix_selectionne := 0
var sauvegardes := ServiceSauvegarde.new()
var reglages := Reglages.charger()
## Faux pendant les tests et captures (lancés avec -s) et les mesures (--mesure) : pas d'écriture
## sur le disque du joueur.
var sauvegarde_active := true


func _ready() -> void:
	for e in donnees.erreurs + dialogues.erreurs:
		push_warning("Données : " + e)
	interactions.indice_note.connect(_sur_indice)
	dialogues.ligne_affichee.connect(func(_l: Dictionary) -> void: _signaler_conversation())
	formulaire.termine.connect(_sur_formulaire_termine)
	dialogues.termine.connect(_sur_dialogue_termine)
	dialogues.checkpoint_demande.connect(checkpoint)
	var args := OS.get_cmdline_args()
	sauvegarde_active = not args.has("-s") and not args.has("--script") and Diagnostic.duree_demandee(OS.get_cmdline_user_args()) <= 0.0
	if sauvegarde_active and not OS.get_cmdline_user_args().has("--nouvelle-partie") and sauvegardes.existe(SLOT_AUTO):
		var charge := sauvegardes.charger(SLOT_AUTO)
		if charge != null:
			etat = charge
	reglages.appliquer_systeme()


## Repart d'un état neuf (tests, nouvelle partie).
func nouvelle_partie() -> void:
	dialogues.interrompre()
	formulaire.interrompre()
	formulaire = FormulaireP01.new()
	formulaire.termine.connect(_sur_formulaire_termine)
	etat = EtatJeu.new()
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
	return QueteM01.objectif(etat)


func interagir_avec(objet: Interactif) -> bool:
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
	return interactions.interagir_avec(objet, etat)


func parler(id_pnj: String) -> bool:
	if en_conversation():
		return false
	var id := QueteM01.dialogue_pour(id_pnj, etat)
	if id == "":
		return false
	interlocuteur = id_pnj
	if dialogues.demarrer(id, etat):
		return true
	interlocuteur = ""
	return false


# --- Conversation (dialogue ou formulaire), mêmes commandes partout ---------

func en_conversation() -> bool:
	return dialogues.en_cours() or formulaire.en_cours()


func ligne_courante() -> Dictionary:
	if formulaire.en_cours():
		return formulaire.ligne()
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
	var ok := formulaire.avancer() if formulaire.en_cours() else dialogues.avancer(etat)
	if ok and formulaire.en_cours():
		_signaler_conversation()
	return ok


func conversation_choisir(i: int) -> bool:
	var ok := formulaire.choisir(i) if formulaire.en_cours() else dialogues.choisir(i, etat)
	if ok and formulaire.en_cours():
		_signaler_conversation()
	return ok


## Déplace la réponse surlignée (+1 / -1), en boucle.
func conversation_deplacer(sens: int) -> void:
	var n: int = ligne_courante().get("choix", []).size()
	if n > 0:
		choix_selectionne = posmod(choix_selectionne + sens, n)
		conversation_change.emit(ligne_courante())


func conversation_interrompre() -> void:
	formulaire.interrompre()
	dialogues.interrompre()


func _signaler_conversation() -> void:
	choix_selectionne = 0
	var l := ligne_courante()
	if l.is_empty():
		interlocuteur = ""
	conversation_change.emit(l)


func _sur_formulaire_termine(resolu: bool) -> void:
	if resolu and not etat.a_drapeau("assignment_valid"):
		# P01 réussi : Kranz arrive et le joueur choisit la voie A ou B.
		dialogues.demarrer("p01_voie", etat)
	else:
		_signaler_conversation()


## Entrée dans une zone (ex. "barracks_06").
func entrer_zone(id_zone: String) -> void:
	if id_zone == "barracks_06" and not etat.a_drapeau("entree_B6"):
		etat.definir_drapeau("entree_B6")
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


func _sur_dialogue_termine(id: String) -> void:
	_signaler_conversation()
	dialogue_termine.emit(id)
	_apres_progres()


func _apres_progres() -> void:
	if QueteM01.verifier_fin(etat):
		checkpoint("CP01C", "spawn_barracks_06")
		message.emit("Mission M01 terminée : vous êtes installé au baraquement 6.")
	objectif_change.emit(objectif())
