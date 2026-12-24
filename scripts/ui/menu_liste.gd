class_name MenuListe
extends RefCounted
## Modèle d'un menu, commun au PC (boutons) et à la VR (panneau de texte devant le regard) :
## une liste d'entrées {id, texte, actif, reglage}. Une entrée « reglage » change de valeur avec
## gauche/droite ; les autres se choisissent (Entrée, A, gâchette).

signal change
## Une valeur de réglage a changé (à enregistrer et appliquer).
signal reglage_change

const TITRE_POINT_SUR := "Revenir au dernier point sûr ? Vous y serez ramené tout de suite."

var titre := ""
var entrees: Array[Dictionary] = []
var selection := 0
var reglages: Reglages = null


func ajouter(id: String, texte: String, actif := true) -> MenuListe:
	entrees.append({"id": id, "texte": texte, "actif": actif})
	if selection < entrees.size() and not entrees[selection].actif:
		selection = _prochaine(selection, 1)
	return self


func ajouter_reglage(cle: String) -> MenuListe:
	entrees.append({"id": "reglage:" + cle, "texte": "", "actif": true, "reglage": cle})
	return self


func texte(i: int) -> String:
	var e := entrees[i]
	if e.has("reglage") and reglages:
		return "◀ %s ▶" % reglages.texte(e.reglage)
	return e.texte


func deplacer(sens: int) -> void:
	selection = _prochaine(selection, sens)
	change.emit()


func _prochaine(depart: int, sens: int) -> int:
	for k in range(1, entrees.size() + 1):
		var i := posmod(depart + sens * k, entrees.size())
		if entrees[i].actif:
			return i
	return depart


## Gauche/droite : change la valeur si l'entrée sélectionnée est un réglage. Renvoie vrai si c'est le cas.
func changer_valeur(sens: int) -> bool:
	if entrees.is_empty() or not entrees[selection].has("reglage") or reglages == null:
		return false
	reglages.faire_defiler(entrees[selection].reglage, sens)
	change.emit()
	reglage_change.emit()
	return true


## Valide l'entrée sélectionnée : renvoie son id (un réglage avance d'un cran et renvoie « »).
func valider() -> String:
	if entrees.is_empty() or not entrees[selection].actif:
		return ""
	if changer_valeur(1):
		return ""
	return entrees[selection].id


## Texte complet (VR) : titre puis entrées, la sélection marquée.
func en_texte() -> String:
	var t := titre
	for i in entrees.size():
		var marque := "▶ " if i == selection else "   "
		var ligne := texte(i)
		if not entrees[i].actif:
			ligne = "(%s)" % ligne
		t += "\n" + marque + ligne
	return t


## Les menus du jeu.
static func principal(partie_en_cours: String) -> MenuListe:
	var m := MenuListe.new()
	m.titre = "Opération ni vu ni connu"
	m.ajouter("continuer", "Continuer" + ("  (%s)" % partie_en_cours if partie_en_cours != "" else ""), partie_en_cours != "")
	m.ajouter("nouvelle", "Nouvelle partie")
	m.ajouter("options", "Options")
	m.ajouter("quitter", "Quitter")
	return m


## Cahier C01 : on peut toujours revenir du souterrain, même si le meuble est fermé ; avec confirmation.
static func confirmer_point_sur() -> MenuListe:
	var m := MenuListe.new()
	m.titre = TITRE_POINT_SUR
	m.ajouter("rester", "Non, rester ici")
	m.ajouter("aller_point_sur", "Oui, y retourner")
	return m


static func confirmer_nouvelle() -> MenuListe:
	var m := MenuListe.new()
	m.titre = "Recommencer ? La partie en cours sera effacée."
	m.ajouter("non", "Non, revenir")
	m.ajouter("oui", "Oui, nouvelle partie")
	return m


static func pause() -> MenuListe:
	var m := MenuListe.new()
	m.titre = "Pause"
	m.ajouter("reprendre", "Reprendre")
	m.ajouter("carnet", "Carnet")
	m.ajouter("point_sur", "Revenir au dernier point sûr")
	m.ajouter("options", "Options")
	m.ajouter("menu", "Sauvegarder et revenir au menu")
	m.ajouter("quitter", "Sauvegarder et quitter le jeu")
	return m


static func options(r: Reglages, vr: bool) -> MenuListe:
	var m := MenuListe.new()
	m.titre = "Options"
	m.reglages = r
	for cle in ["volume", "volume_ambiance", "volume_effets", "son_notifications", "noms_pnj"]:
		m.ajouter_reglage(cle)
	if vr:
		for cle in ["vr_deplacement", "vr_vitesse", "vr_rotation", "vr_vignette", "vr_position", "vr_main"]:
			m.ajouter_reglage(cle)
	else:
		for cle in ["sensibilite", "inverser_y", "plein_ecran"]:
			m.ajouter_reglage(cle)
	m.ajouter("retour", "Retour")
	return m
