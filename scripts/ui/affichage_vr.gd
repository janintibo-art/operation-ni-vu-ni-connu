class_name AffichageVR
extends Node3D
## Textes du jeu dans le casque. Les textes 2D de l'écran (notification, objectif, invite, carnet) ne
## s'affichent pas dans un casque : on les reprend ici, en panneaux fixés devant le regard
## (PanneauTexteVR : plaque sombre, taille réglable).
## - en haut : sous-titres des bruits (réglage), puis la notification (indice noté, message, nouvel
##   objectif), qui s'efface seule comme sur PC ;
## - juste sous le centre : ce que vise la main dominante et le bouton pour l'examiner ;
## - au centre, à la demande : le carnet, qu'on fait défiler au stick de la main dominante.
## Créé par niveau.gd en VR, comme enfant de la caméra du casque. VR non testée en casque.

## Lignes du carnet visibles à la fois.
const LIGNES_CARNET := 12
## Notifications montrées ensemble au plus (un indice noté et le nouvel objectif qu'il entraîne).
const NOTIFICATIONS_MAX := 2
## Lignes sautées par coup de stick.
const PAS_DEFILEMENT := 4
const SEUIL_STICK := 0.6
const LARGEUR_CARNET := 820
const TAILLE_CARNET := 32

var notification: PanneauTexteVR
var invite: PanneauTexteVR
var sous_titres: PanneauTexteVR
var carnet: PanneauTexteVR
## Main dominante : son stick fait défiler le carnet.
var manette: XRController3D = null
## Tests : stick imposé (sinon celui de la manette).
var stick_simule := Vector2.ZERO
## Première ligne du carnet affichée.
var debut := 0

var _lignes: PackedStringArray = []
var _texte_carnet := ""
## Notifications affichées : [{texte, reste}], de la plus ancienne à la plus récente.
var _notifications: Array[Dictionary] = []
var _stick_arme := true
var _pied := ""


func _init() -> void:
	name = "AffichageVR"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	sous_titres = PanneauTexteVR.new().preparer("SousTitresVR", 34, 760, 0.0012, 8)
	sous_titres.position = Vector3(0, 0.42, -1.5)
	sous_titres.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sous_titres.modulate = Color(1.0, 0.92, 0.6)
	notification = PanneauTexteVR.new().preparer("NotificationVR", 38, 860, 0.0012, 8)
	notification.position = Vector3(0, 0.33, -1.5)
	notification.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	invite = PanneauTexteVR.new().preparer("InviteVR", 36, 800, 0.0012, 8)
	invite.position = Vector3(0, -0.1, -1.5)
	invite.modulate = Color(1, 0.97, 0.88)
	carnet = PanneauTexteVR.new().preparer("CarnetVR", TAILLE_CARNET, LARGEUR_CARNET, 0.0012, 12, true)
	carnet.largeur_fixe = true
	carnet.position = Vector3(0, -0.02, -1.2)
	carnet.autowrap_mode = TextServer.AUTOWRAP_OFF
	carnet.modulate = Color(1, 0.97, 0.9)
	for p in [sous_titres, notification, invite, carnet]:
		p.visible = false
		add_child(p)


## Taille des textes et fond sombre (réglages).
func regler(echelle: float, contraste: bool) -> void:
	for p: PanneauTexteVR in [sous_titres, notification, invite, carnet]:
		p.echelle = echelle
		p.contraste = contraste
	# Les lignes du carnet dépendent de la taille des lettres : on le recoupe.
	if carnet.visible:
		ouvrir_carnet(_texte_carnet, _pied)


## Nouvelle notification : elle s'ajoute sous celle qui est encore affichée (deux au plus), puis chacune
## s'efface au bout de sa durée.
func notifier(texte: String, duree: float) -> void:
	if texte == "":
		return
	_notifications = _notifications.filter(func(n: Dictionary) -> bool: return n.texte != texte)
	_notifications.append({"texte": texte, "reste": duree})
	while _notifications.size() > NOTIFICATIONS_MAX:
		_notifications.remove_at(0)
	_montrer_notifications()


func _montrer_notifications() -> void:
	var textes := PackedStringArray()
	for n in _notifications:
		textes.append(n.texte)
	notification.text = PanneauTexteVR.garder_lignes_vides("\n\n".join(textes))
	notification.visible = notification.text != "" and not carnet.visible


func montrer_invite(texte: String) -> void:
	invite.text = texte
	invite.visible = texte != "" and not carnet.visible


func montrer_sous_titres(texte: String) -> void:
	sous_titres.text = texte
	sous_titres.visible = texte != ""


## Carnet : texte complet (BBCode accepté, les balises sont retirées) ; pied : rappel des boutons.
func ouvrir_carnet(texte: String, pied: String) -> void:
	_texte_carnet = texte
	_lignes = PanneauTexteVR.couper(PanneauTexteVR.sans_balises(texte), carnet.font_size, LARGEUR_CARNET)
	_pied = pied
	if not carnet.visible:
		debut = 0
		_stick_arme = false
	debut = clampi(debut, 0, maxi(0, _lignes.size() - LIGNES_CARNET))
	carnet.visible = true
	notification.visible = false
	invite.visible = false
	_montrer_carnet()


func fermer_carnet() -> void:
	carnet.visible = false
	notification.visible = notification.text != ""
	invite.visible = invite.text != ""


func carnet_ouvert() -> bool:
	return carnet.visible


func defiler(sens: int) -> void:
	debut = clampi(debut + sens * PAS_DEFILEMENT, 0, maxi(0, _lignes.size() - LIGNES_CARNET))
	_montrer_carnet()


func _montrer_carnet() -> void:
	var fin := mini(debut + LIGNES_CARNET, _lignes.size())
	var t := "\n".join(_lignes.slice(debut, fin))
	# Pied : une ligne pour le défilement, une pour fermer ; chacune est coupée
	# comme le reste pour ne pas déborder du panneau, même en grands textes.
	var pied: Array[String] = []
	if _lignes.size() > LIGNES_CARNET:
		pied.append("(lignes %d à %d sur %d ; stick : faire défiler)" % [debut + 1, fin, _lignes.size()])
	pied.append("(%s)" % _pied)
	var lignes_pied := PackedStringArray()
	for ligne in pied:
		lignes_pied.append_array(PanneauTexteVR.couper(ligne, carnet.font_size, LARGEUR_CARNET))
	carnet.text = PanneauTexteVR.garder_lignes_vides(t + "\n\n" + "\n".join(lignes_pied))


func _process(delta: float) -> void:
	if not _notifications.is_empty():
		var avant := _notifications.size()
		for n in _notifications:
			n.reste -= delta
		_notifications = _notifications.filter(func(n: Dictionary) -> bool: return n.reste > 0.0)
		if _notifications.size() != avant:
			_montrer_notifications()
	if not carnet.visible:
		return
	var s := stick_simule
	if s == Vector2.ZERO and manette and manette.get_is_active():
		s = manette.get_vector2("primary")
	if _stick_arme and absf(s.y) > SEUIL_STICK:
		defiler(-1 if s.y > 0.0 else 1)
		_stick_arme = false
	elif absf(s.y) < 0.3:
		_stick_arme = true
