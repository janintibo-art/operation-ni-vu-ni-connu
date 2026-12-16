extends Node3D
## Logique commune à tous les niveaux jouables : crée le joueur PC ou VR,
## l'interface (aide, invite, notifications, carnet) et branche les signaux.
## Le joueur apparaît sur le point sûr de la sauvegarde s'il existe dans
## ce niveau, sinon sur le point de départ par défaut.

const SCENE_PC := preload("res://scenes/joueur_pc.tscn")
const SCENE_VR := preload("res://scenes/joueur_vr.tscn")
const SCENE_INTERFACE := preload("res://scenes/ui/interface.tscn")
const DUREE_NOTIFICATION := 3.0
const SCENE_MENU := "res://scenes/menu_principal.tscn"

## Nom du Marker3D utilisé quand le point sûr de la sauvegarde est absent.
@export var point_depart_defaut := "PointDepart"

var mode := ModeJeu.PC
var joueur: CharacterBody3D
var interface: CanvasLayer
var aide: Label
var etat_manette: Label
var etiquette_mode: Label
var invite: Label
var notification: Label
var carnet: PanelContainer
var texte_carnet: RichTextLabel
var objectif: Label
var conversation: PanneauConversation
## Menu de pause (Échap / Start sur PC, bouton menu de la manette gauche en VR).
var menu: VueMenu
var _temps_notification := 0.0


func _ready() -> void:
	interface = SCENE_INTERFACE.instantiate()
	add_child(interface)
	aide = interface.get_node("Aide")
	etat_manette = interface.get_node("EtatManette")
	etiquette_mode = interface.get_node("Mode")
	invite = interface.get_node("Invite")
	notification = interface.get_node("Notification")
	carnet = interface.get_node("Carnet")
	texte_carnet = interface.get_node("Carnet/Texte")
	objectif = Label.new()
	objectif.name = "Objectif"
	objectif.anchor_left = 1.0
	objectif.anchor_right = 1.0
	objectif.offset_left = -360
	objectif.offset_right = -20
	objectif.offset_top = 70
	objectif.offset_bottom = 190
	objectif.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objectif.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objectif.add_theme_font_size_override("font_size", 20)
	objectif.add_theme_constant_override("outline_size", 6)
	objectif.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	interface.add_child(objectif)
	conversation = PanneauConversation.new()
	interface.add_child(conversation)

	mode = ModeJeu.choisir(ModeJeu.openxr_pret(), OS.get_cmdline_user_args())
	if mode == ModeJeu.VR:
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		joueur = SCENE_VR.instantiate()
		etiquette_mode.text = "Mode : VR (regardez dans le casque)"
	else:
		joueur = SCENE_PC.instantiate()
		joueur.pause_demandee.connect(_sur_pause)
		joueur.cible_changee.connect(_sur_cible)
		etiquette_mode.text = "Mode : PC"
	add_child(joueur)
	joueur.global_transform = point_apparition().global_transform
	menu = VueMenu.new()
	add_child(menu)
	menu.choisi.connect(_sur_choix_menu)
	menu.retour.connect(_sur_retour_menu)
	if mode == ModeJeu.VR:
		joueur.get_node("XROrigin3D/XRCamera3D").add_child(BulleVR.new())
		# Le casque et les manettes restent suivis pendant la pause.
		joueur.get_node("XROrigin3D").process_mode = Node.PROCESS_MODE_ALWAYS
		menu.camera_vr = joueur.get_node("XROrigin3D/XRCamera3D")
		menu.manette_vr = joueur.get_node("XROrigin3D/MainDroite")
		joueur.get_node("XROrigin3D/MainGauche").button_pressed.connect(func(nom: String) -> void:
			if nom == "menu_button":
				basculer_pause())
	Jeu.reglages_changes.connect(_appliquer_reglages)
	_appliquer_reglages()
	Jeu.indice_note.connect(_sur_indice)
	Jeu.message.connect(afficher_notification)
	Jeu.objectif_change.connect(_maj_objectif)
	Jeu.checkpoint_atteint.connect(func(_id: String) -> void: _maj_carnet())
	_maj_objectif(Jeu.objectif())
	Input.joy_connection_changed.connect(_sur_manette)
	_maj_manette()
	_maj_carnet()


## Point où faire apparaître le joueur : point sûr sauvegardé, sinon défaut.
func point_apparition() -> Node3D:
	var sur := find_child(Jeu.etat.point_sur, true, false)
	if sur is Node3D:
		return sur
	return find_child(point_depart_defaut, true, false)


func _process(delta: float) -> void:
	if not get_tree().paused:
		Jeu.etat.temps_de_jeu += delta
	aide.visible = mode == ModeJeu.PC and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not carnet.visible and not conversation.visible and not menu.ouvert
	if _temps_notification > 0.0:
		_temps_notification -= delta
		if _temps_notification <= 0.0:
			notification.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ControlesJeu.CARNET):
		basculer_carnet()


func basculer_carnet() -> void:
	carnet.visible = not carnet.visible
	_maj_carnet()


func _sur_cible(objet: Interactif) -> void:
	invite.text = "" if objet == null else "[E] / [A]  " + objet.libelle


func _sur_indice(id: String) -> void:
	afficher_notification("Indice noté au carnet : " + Jeu.donnees.titre_indice(id))
	_maj_carnet()


func _maj_objectif(texte: String) -> void:
	objectif.text = "Objectif : " + texte


func afficher_notification(texte: String) -> void:
	notification.text = texte
	_temps_notification = DUREE_NOTIFICATION


func _maj_carnet() -> void:
	texte_carnet.text = Carnet.texte(Jeu.etat, Jeu.donnees) + "\n[i]Tab / Back pour fermer[/i]"


func _sur_manette(_appareil: int, _connectee: bool) -> void:
	_maj_manette()


func _maj_manette() -> void:
	var manettes := Input.get_connected_joypads()
	if manettes.is_empty():
		etat_manette.text = "Aucune manette"
	else:
		etat_manette.text = "Manette : " + Input.get_joy_name(manettes[0])


func _sur_pause() -> void:
	ouvrir_pause()


func basculer_pause() -> void:
	if menu.ouvert:
		reprendre()
	else:
		ouvrir_pause()


func ouvrir_pause() -> void:
	get_tree().paused = true
	menu.ouvrir(MenuListe.pause())


func reprendre() -> void:
	menu.fermer()
	get_tree().paused = false
	if mode == ModeJeu.PC and not carnet.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _sur_retour_menu() -> void:
	if menu.liste and menu.liste.titre == "Options":
		menu.ouvrir(MenuListe.pause())
	else:
		reprendre()


func _sur_choix_menu(id: String) -> void:
	match id:
		"reprendre":
			reprendre()
		"carnet":
			reprendre()
			if not carnet.visible:
				basculer_carnet()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		"options":
			var o := MenuListe.options(Jeu.reglages, mode == ModeJeu.VR)
			o.reglage_change.connect(Jeu.reglages_modifies)
			menu.ouvrir(o)
		"retour":
			menu.ouvrir(MenuListe.pause())
		"menu":
			Jeu.sauver_partie()
			get_tree().paused = false
			get_tree().change_scene_to_file(SCENE_MENU)
		"quitter":
			Jeu.sauver_partie()
			get_tree().quit()


## Réglages du menu Options : souris, axe vertical, rotation VR, noms au-dessus des PNJ.
func _appliquer_reglages() -> void:
	var r := Jeu.reglages
	if joueur is JoueurPC:
		joueur.sensibilite_souris = r.sensibilite_souris()
		joueur.inverser_axe_vertical = r.valeurs.inverser_y
	elif joueur is JoueurVR:
		joueur.rotation_continue = r.valeurs.vr_rotation == 0
		if r.valeurs.vr_rotation > 0:
			joueur.angle_cran_degres = float(r.valeurs.vr_rotation)
	for n in find_children("Nom", "Label3D", true, false):
		(n as Label3D).visible = r.valeurs.noms_pnj
