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
## Où l'objet tenu (inspection de Kranz) se tient : devant la caméra, en bas à droite (PC) ;
## dans la main dominante (VR, taille réelle).
const POSE_MAIN_PC := Vector3(0.22, -0.2, -0.45)
const POSE_MAIN_VR := Vector3(0.0, 0.03, -0.09)
## Retour de l'image après une téléportation VR (noir d'un coup, puis l'image revient) (s).
const FONDU_TELEPORTATION := 0.2
const NIVEAUX_VIGNETTE := {"non": 0, "legere": 1, "forte": 2}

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
## Noir bref pendant les déplacements imposés (sortie de service, retour au point sûr).
var voile: VoileFondu
## Porte l'objet de l'inspection que le joueur tient (Jeu.en_main).
var objet_en_main: Node3D
## Ambiance, pas, bruits des objets et de l'interface (DirecteurSon).
var son: DirecteurSon
## VR : écoute la session OpenXR (casque retiré, fin de session, recentrage).
var casque: SurveillanceCasque
## Fin de session VR : sauvegarde puis sortie (les tests la remplacent).
var quitter_le_jeu := func() -> void: get_tree().quit()
var _temps_notification := 0.0
## Objet visé (PC), pour remettre l'invite à jour quand son action change.
var _cible: Interactif = null


func _ready() -> void:
	interface = SCENE_INTERFACE.instantiate()
	add_child(interface)
	aide = interface.get_node("Aide")
	etat_manette = interface.get_node("EtatManette")
	etiquette_mode = interface.get_node("Mode")
	invite = interface.get_node("Invite")
	notification = interface.get_node("Notification")
	# Les indices s'affichent avec leur texte (poème, photo...) : sur plusieurs lignes.
	notification.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notification.offset_left = -270
	notification.offset_right = 270
	notification.add_theme_constant_override("outline_size", 6)
	notification.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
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

	mode = ModeJeu.du_jeu()
	if mode == ModeJeu.VR:
		if ModeJeu.openxr_pret():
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
	voile = VoileFondu.new()
	voile.name = "VoileFondu"
	add_child(voile)
	voile.installer(interface, joueur.get_node("XROrigin3D/XRCamera3D") if mode == ModeJeu.VR else null)
	objet_en_main = Node3D.new()
	objet_en_main.name = "ObjetEnMain"
	if mode == ModeJeu.VR:
		joueur.get_node("XROrigin3D/MainDroite").add_child(objet_en_main)
		objet_en_main.position = POSE_MAIN_VR
	else:
		joueur.get_node("Tete/Camera3D").add_child(objet_en_main)
		objet_en_main.position = POSE_MAIN_PC
	son = DirecteurSon.new()
	son.joueur = joueur
	son.zone_base = find_child("zone_eclairage_base", true, false) as Area3D
	add_child(son)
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
		joueur.teleporte.connect(func(_depuis: Vector3, _vers: Vector3) -> void: voile.cligner(FONDU_TELEPORTATION))
		casque = SurveillanceCasque.new()
		casque.name = "SurveillanceCasque"
		add_child(casque)
		casque.casque_quitte.connect(_sur_casque_quitte)
		casque.fin_de_session.connect(_sur_fin_de_session)
		casque.recentrage.connect(joueur.calibrer_hauteur)
		if ModeJeu.openxr_pret():
			casque.surveiller(XRServer.find_interface("OpenXR"))
	Jeu.reglages_changes.connect(_appliquer_reglages)
	_appliquer_reglages()
	Jeu.indice_note.connect(_sur_indice)
	Jeu.message.connect(afficher_notification)
	Jeu.objectif_change.connect(_maj_objectif)
	Jeu.checkpoint_atteint.connect(func(_id: String) -> void: _maj_carnet())
	Jeu.base_ouverte.connect(_maj_invite)
	Jeu.passage_demande.connect(traverser)
	Jeu.en_main_change.connect(_sur_en_main)
	_sur_en_main(Jeu.en_main)
	_maj_objectif(Jeu.objectif())
	Input.joy_connection_changed.connect(_sur_manette)
	_maj_manette()
	_maj_carnet()


## Si le joueur est coincé ou enfermé (souterrain, meuble fermé) : retour au point sûr de la partie.
func ramener_au_point_sur() -> void:
	_poser(point_apparition())
	afficher_notification("De retour au dernier point sûr.")


## Passage emprunté (sortie de service de la Taupinière, dans un sens ou dans l'autre) : le joueur
## est posé au repère nommé, derrière un bref fondu au noir. Faux si le repère n'existe pas.
func traverser(nom_point: String) -> bool:
	var cible := find_child(nom_point, true, false) as Node3D
	if cible == null:
		push_warning("Passage : repère introuvable : " + nom_point)
		return false
	_poser(cible)
	return true


func _poser(cible: Node3D) -> void:
	if voile:
		voile.cligner()
	joueur.global_transform = cible.global_transform
	if joueur is CharacterBody3D:
		joueur.velocity = Vector3.ZERO
	if joueur.has_method("recaler_regard"):
		joueur.recaler_regard()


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


## Le carnet ouvert reprend l'objectif et masque le bandeau et la notification qu'il recouvrirait.
func basculer_carnet() -> void:
	carnet.visible = not carnet.visible
	if son:
		son.jouer("carnet_ouvrir" if carnet.visible else "carnet_fermer")
	objectif.visible = not carnet.visible
	if carnet.visible:
		afficher_notification("")
	_maj_carnet()


func _sur_cible(objet: Interactif) -> void:
	_cible = objet
	_maj_invite()


func _maj_invite() -> void:
	invite.text = "" if _cible == null or not is_instance_valid(_cible) else "[E] / [A]  " + Jeu.libelle(_cible)


func _sur_indice(id: String) -> void:
	var quoi := "Indice noté au carnet"
	if Jeu.donnees.est_note(id):
		quoi = "Noté au carnet"
	elif Jeu.donnees.est_preuve(id):
		quoi = "Preuve notée au carnet"
	afficher_notification("%s : %s\n%s" % [quoi, Jeu.donnees.titre_indice(id), Jeu.donnees.texte_indice(id)])
	_maj_carnet()
	_maj_invite()


func _maj_objectif(texte: String) -> void:
	objectif.text = "Objectif : " + texte
	if carnet.visible:
		_maj_carnet()
	_maj_invite()


## Le joueur prend ou pose un objet de l'inspection : on montre l'objet tenu (sans ombre, même
## couche de rendu que le joueur pour être éclairé aussi dans la base).
func _sur_en_main(id: String) -> void:
	for c in objet_en_main.get_children():
		objet_en_main.remove_child(c)
		c.queue_free()
	var o: Dictionary = QueteM02.OBJETS_INSPECTION.get(id, {})
	if not o.is_empty():
		var m: Node3D = load(String(o.modele)).instantiate()
		m.name = "Modele"
		if mode != ModeJeu.VR:
			m.scale = Vector3.ONE * float(o.get("echelle_main", 0.8))
		m.rotation_degrees = o.get("rot_main", Vector3(20, -25, 0))
		objet_en_main.add_child(m)
		var couches := 1 | (EclairageBase.COUCHE if _joueur_dans_la_base() else 0)
		for v: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
			v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			v.layers = couches
	_maj_carnet()
	_maj_invite()


func _joueur_dans_la_base() -> bool:
	var zone := find_child("zone_eclairage_base", true, false) as Area3D
	return zone != null and zone.overlaps_body(joueur)


func afficher_notification(texte: String) -> void:
	notification.text = texte
	# Plus le texte est long, plus il reste (un poème se lit moins vite qu'un « Cadran I : tasse »).
	_temps_notification = DUREE_NOTIFICATION + texte.length() / 30.0


func _maj_carnet() -> void:
	texte_carnet.text = Carnet.texte(Jeu.etat, Jeu.donnees, Jeu.objectif(), QueteM02.rappels(Jeu.etat, Jeu.en_main)) + "\n[i]Tab / Back pour fermer[/i]"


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


## Casque retiré ou menu du système (recette T35) : pause ; le casque remis, on reprend soi-même.
func _sur_casque_quitte() -> void:
	if not menu.ouvert:
		ouvrir_pause()


## La session VR s'arrête (on quitte depuis le système, liaison perdue) : sauvegarde, puis sortie propre.
func _sur_fin_de_session() -> void:
	Jeu.sauver_partie()
	quitter_le_jeu.call()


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
	if menu.liste and menu.liste.titre in ["Options", MenuListe.TITRE_POINT_SUR]:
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
		"retour", "rester":
			menu.ouvrir(MenuListe.pause())
		"point_sur":
			menu.ouvrir(MenuListe.confirmer_point_sur())
		"aller_point_sur":
			ramener_au_point_sur()
			reprendre()
		"menu":
			Jeu.sauver_partie()
			get_tree().paused = false
			get_tree().change_scene_to_file(SCENE_MENU)
		"quitter":
			Jeu.sauver_partie()
			get_tree().quit()


## Réglages du menu Options : souris et axe vertical sur PC ; en VR, déplacement, vitesse, rotation,
## vignette, jeu assis et main dominante ; noms au-dessus des PNJ.
func _appliquer_reglages() -> void:
	var r := Jeu.reglages
	if joueur is JoueurPC:
		joueur.sensibilite_souris = r.sensibilite_souris()
		joueur.inverser_axe_vertical = r.valeurs.inverser_y
	elif joueur is JoueurVR:
		var vr := joueur as JoueurVR
		vr.rotation_continue = r.valeurs.vr_rotation == 0
		if r.valeurs.vr_rotation > 0:
			vr.angle_cran_degres = float(r.valeurs.vr_rotation)
		vr.teleportation = r.valeurs.vr_deplacement == "teleportation"
		vr.vitesse_marche = float(r.valeurs.vr_vitesse)
		vr.niveau_vignette = NIVEAUX_VIGNETTE.get(r.valeurs.vr_vignette, 1)
		vr.assis = r.valeurs.vr_position == "assis"
		vr.gaucher = r.valeurs.vr_main == "gauche"
		# L'objet tenu et la navigation dans le menu suivent la main dominante.
		if objet_en_main.get_parent() != vr.main_pointeur():
			objet_en_main.reparent(vr.main_pointeur(), false)
		menu.manette_vr = vr.main_pointeur()
	for n in find_children("Nom", "Label3D", true, false):
		(n as Label3D).visible = r.valeurs.noms_pnj
