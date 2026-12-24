class_name MenuListe
extends RefCounted
## Modèle d'un menu, commun au PC (boutons) et à la VR (panneau de texte devant le regard) :
## une liste d'entrées {id, texte, actif, reglage}. Une entrée « reglage » change de valeur avec
## gauche/droite ; les autres se choisissent (Entrée, A, gâchette).
## Les options sont rangées en rubriques (son et sous-titres, textes et affichage, commandes) : toutes
## ensemble, elles ne tiendraient plus à l'écran, surtout avec de grands textes.

signal change
## Une valeur de réglage a changé (à enregistrer et appliquer).
signal reglage_change

const TITRE_POINT_SUR := "Revenir au dernier point sûr ? Vous y serez ramené tout de suite."
const TITRE_TOUCHES := "Touches du clavier et de la manette"
## Rubriques des options : id de l'entrée -> réglages qu'elle montre (en VR, au PC, partout).
const RUBRIQUES := {
	"options_son": {"titre": "Son et sous-titres",
		"cles": ["volume", "volume_ambiance", "volume_effets", "son_notifications", "sous_titres"]},
	"options_affichage": {"titre": "Textes et affichage",
		"cles": ["taille_textes", "contraste", "noms_pnj"], "pc": ["plein_ecran"]},
	"options_commandes": {"titre": "Commandes", "pc": ["sensibilite", "inverser_y"],
		"vr": ["vr_bouton", "vr_main", "vr_position"]},
	"options_vr": {"titre": "Confort en VR", "vr": ["vr_deplacement", "vr_vitesse", "vr_rotation", "vr_vignette"]},
}

var titre := ""
## Id envoyé quand le joueur revient en arrière (Échap, B) ; vide : la scène décide (signal retour).
var id_retour := ""
## Ligne sous le titre (ex. le résultat d'un changement de touche).
var message := ""
## Id qui a ouvert ce menu (rubrique des options...) : en revenant au menu d'avant, on y resélectionne
## l'entrée de même id.
var id_menu := ""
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


## Titre affiché, avec le message en dessous s'il y en a un.
func titre_complet() -> String:
	return titre if message == "" else titre + "\n" + message


## Texte complet (VR) : titre puis entrées, la sélection marquée.
func en_texte() -> String:
	var t := titre_complet()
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
	m.id_retour = "rester"
	m.ajouter("rester", "Non, rester ici")
	m.ajouter("aller_point_sur", "Oui, y retourner")
	return m


static func confirmer_nouvelle() -> MenuListe:
	var m := MenuListe.new()
	m.titre = "Recommencer ? La partie en cours sera effacée."
	m.id_retour = "non"
	m.ajouter("non", "Non, revenir")
	m.ajouter("oui", "Oui, nouvelle partie")
	return m


static func pause() -> MenuListe:
	var m := MenuListe.new()
	m.titre = "Pause"
	m.id_retour = "reprendre"
	m.ajouter("reprendre", "Reprendre")
	m.ajouter("carnet", "Carnet")
	m.ajouter("point_sur", "Revenir au dernier point sûr")
	m.ajouter("options", "Options")
	m.ajouter("menu", "Sauvegarder et revenir au menu")
	m.ajouter("quitter", "Sauvegarder et quitter le jeu")
	return m


## Options : une entrée par rubrique ; « Retour » revient au menu d'avant (id « retour »).
static func options(_r: Reglages, vr: bool) -> MenuListe:
	var m := MenuListe.new()
	m.titre = "Options"
	m.id_retour = "retour"
	for id in RUBRIQUES:
		if not MenuListe.cles_rubrique(id, vr).is_empty():
			m.ajouter(id, RUBRIQUES[id].titre)
	m.ajouter("retour", "Retour")
	return m


## Réglages d'une rubrique, selon la machine (VR ou PC).
static func cles_rubrique(id: String, vr: bool) -> Array:
	var r: Dictionary = RUBRIQUES.get(id, {})
	return r.get("cles", []) + r.get("vr" if vr else "pc", [])


## Tous les réglages qu'on peut changer en VR ou sur PC.
static func cles_options(vr: bool) -> Array:
	var toutes := []
	for id in RUBRIQUES:
		toutes.append_array(MenuListe.cles_rubrique(id, vr))
	return toutes


static func rubrique(id: String, r: Reglages, vr: bool) -> MenuListe:
	var m := MenuListe.new()
	m.titre = RUBRIQUES[id].titre
	m.reglages = r
	m.id_retour = "options"
	for cle in MenuListe.cles_rubrique(id, vr):
		m.ajouter_reglage(cle)
	if id == "options_commandes" and not vr:
		m.ajouter("touches", TITRE_TOUCHES)
	m.ajouter("options", "Retour")
	return m


## Touches (PC) : une entrée par action réaffectable (« Avancer : Z (manette : stick gauche) »).
static func touches() -> MenuListe:
	var m := MenuListe.new()
	m.titre = TITRE_TOUCHES
	m.id_retour = "options_commandes"
	for nom in ControlesJeu.REAFFECTABLES:
		m.ajouter("touche:" + nom, ControlesJeu.decrire(nom))
	m.ajouter("touches_origine", "Rétablir les touches d'origine")
	m.ajouter("options_commandes", "Retour")
	return m


## Menus que la vue ouvre seule, au menu principal comme en pause (options, rubriques, touches) ;
## null si l'id n'en ouvre pas.
static func sous_menu(id: String, r: Reglages, vr: bool) -> MenuListe:
	var m: MenuListe = null
	if id == "options":
		m = MenuListe.options(r, vr)
	elif RUBRIQUES.has(id) and not MenuListe.cles_rubrique(id, vr).is_empty():
		m = MenuListe.rubrique(id, r, vr)
	elif id == "touches" and not vr:
		m = MenuListe.touches()
	if m:
		m.id_menu = id
	return m


## Indice de l'entrée qui porte cet id, -1 s'il n'y en a pas.
func indice(id: String) -> int:
	for i in entrees.size():
		if entrees[i].id == id:
			return i
	return -1
