extends Node3D
## Logique commune à tous les niveaux jouables : crée le joueur PC ou VR,
## l'interface (aide, invite, notifications, carnet, sous-titres des bruits) et branche les signaux.
## Accessibilité (v35) : les aides à l'écran écrivent les touches choisies par le joueur ; « textes sur
## fond sombre » pose une plaque derrière les textes ; en VR, les textes passent dans le casque
## (AffichageVR), car l'interface 2D n'y apparaît pas.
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
## Plaques derrière les textes : sous-titres (toujours), et tous les textes avec « fond sombre ».
const OPACITE_SOUS_TITRES := 0.62
const OPACITE_CONTRASTE := 0.88
## Haut du bandeau d'objectif (pixels) ; il descend sous la notification quand elle le chevaucherait
## (fenêtre étroite ou grands textes).
const HAUT_OBJECTIF := 70.0
## Bouton VR choisi pour examiner : nom écrit à l'écran.
const NOMS_BOUTON_VR := {"gachette": "gâchette", "grip": "poignée"}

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
## Sous-titres des bruits sur PC (en bas, au-dessus des indications de mode).
var sous_titres: Label
var conversation: PanneauConversation
## VR : textes dans le casque (notification, invite, sous-titres, carnet) et bulle des conversations.
var affichage_vr: AffichageVR
var bulle_vr: BulleVR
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
	objectif.offset_top = HAUT_OBJECTIF
	# Hauteur selon le texte (la plaque du fond sombre l'épouse).
	objectif.offset_bottom = HAUT_OBJECTIF
	objectif.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	objectif.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objectif.add_theme_font_size_override("font_size", 20)
	objectif.add_theme_constant_override("outline_size", 6)
	objectif.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	interface.add_child(objectif)
	sous_titres = Label.new()
	sous_titres.name = "SousTitres"
	sous_titres.anchor_left = 0.5
	sous_titres.anchor_right = 0.5
	sous_titres.anchor_top = 1.0
	sous_titres.anchor_bottom = 1.0
	sous_titres.offset_left = -330
	sous_titres.offset_right = 330
	sous_titres.offset_top = -92
	sous_titres.offset_bottom = -58
	sous_titres.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sous_titres.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sous_titres.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sous_titres.add_theme_font_size_override("font_size", 22)
	sous_titres.add_theme_color_override("font_color", Color(1.0, 0.93, 0.62))
	sous_titres.visible = false
	interface.add_child(sous_titres)
	# L'invite remonte un peu : deux lignes de sous-titres tiennent dessous.
	invite.offset_top = -176
	invite.offset_bottom = -136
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
	son.sous_titres_change.connect(_sur_sous_titres)
	menu = VueMenu.new()
	menu.reglages = Jeu.reglages
	menu.enregistrer = Jeu.reglages_modifies
	add_child(menu)
	menu.choisi.connect(_sur_choix_menu)
	menu.retour.connect(_sur_retour_menu)
	if mode == ModeJeu.VR:
		bulle_vr = BulleVR.new()
		joueur.get_node("XROrigin3D/XRCamera3D").add_child(bulle_vr)
		affichage_vr = AffichageVR.new()
		joueur.get_node("XROrigin3D/XRCamera3D").add_child(affichage_vr)
		joueur.cible_changee.connect(_sur_cible)
		joueur.carnet_demande.connect(basculer_carnet)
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
	_maj_visibilite_textes()


## Un texte vide ne montre pas sa plaque ; l'invite se tait pendant une conversation (le bouton y sert
## à continuer) ; le carnet ouvert cache l'objectif, qu'il reprend.
func _maj_visibilite_textes() -> void:
	objectif.visible = not carnet.visible and objectif.text != ""
	notification.visible = notification.text != ""
	invite.visible = invite.text != "" and not conversation.visible
	sous_titres.visible = sous_titres.text != ""
	var haut := HAUT_OBJECTIF
	if notification.visible and objectif.visible:
		var n := notification.get_rect()
		if n.position.x + n.size.x > objectif.get_rect().position.x:
			haut = maxf(haut, n.position.y + n.size.y + 10.0)
	if objectif.offset_top != haut:
		objectif.offset_top = haut
		objectif.offset_bottom = haut
	if affichage_vr:
		affichage_vr.invite.visible = affichage_vr.invite.text != "" and not conversation.visible \
			and not affichage_vr.carnet_ouvert()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ControlesJeu.CARNET):
		basculer_carnet()


## Le carnet ouvert reprend l'objectif et masque le bandeau et la notification qu'il recouvrirait.
func basculer_carnet() -> void:
	carnet.visible = not carnet.visible
	if son:
		son.jouer("carnet_ouvrir" if carnet.visible else "carnet_fermer")
	if carnet.visible:
		afficher_notification("")
	_maj_carnet()
	if affichage_vr and not carnet.visible:
		affichage_vr.fermer_carnet()
	_maj_visibilite_textes()


func _sur_cible(objet: Interactif) -> void:
	_cible = objet
	_maj_invite()


func _maj_invite() -> void:
	var quoi := "" if _cible == null or not is_instance_valid(_cible) else Jeu.libelle(_cible)
	if affichage_vr:
		affichage_vr.montrer_invite("" if quoi == "" else "[%s]  %s" % [_nom_bouton_vr(), quoi])
		invite.text = ""
		return
	invite.text = "" if quoi == "" else ControlesJeu.invite(ControlesJeu.INTERAGIR) + "  " + quoi


func _nom_bouton_vr() -> String:
	return NOMS_BOUTON_VR.get(Jeu.reglages.valeurs.get("vr_bouton", "gachette"), "gâchette")


## Sous-titres des bruits (DirecteurSon), montrés si le réglage est activé.
func _sur_sous_titres(texte: String) -> void:
	var t := texte if Jeu.reglages.valeurs.get("sous_titres", false) else ""
	sous_titres.text = t
	if affichage_vr:
		affichage_vr.montrer_sous_titres(t)
	_maj_visibilite_textes()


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
	# En VR, pas de bandeau permanent dans le regard : le nouvel objectif passe en notification.
	if affichage_vr and texte != "":
		affichage_vr.notifier("Objectif : " + texte, DUREE_NOTIFICATION + texte.length() / 30.0)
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
	if affichage_vr and texte != "":
		affichage_vr.notifier(texte, _temps_notification)
	_maj_visibilite_textes()


func _maj_carnet() -> void:
	var t := Carnet.texte(Jeu.etat, Jeu.donnees, Jeu.objectif(), QueteM02.rappels(Jeu.etat, Jeu.en_main))
	texte_carnet.text = t + "\n[i]%s pour fermer[/i]" % ControlesJeu.invite(ControlesJeu.CARNET).replace("[", "[lb]")
	if affichage_vr and carnet.visible:
		# Le carnet se ferme par le bouton du haut de la main de déplacement (Y à gauche, B à droite).
		var bouton := "B" if Jeu.reglages.valeurs.get("vr_main", "droite") == "gauche" else "Y"
		affichage_vr.ouvrir_carnet(t, "%s : fermer le carnet" % bouton)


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
	# En VR, le carnet et le menu occuperaient la même place devant le regard : on range le carnet.
	if affichage_vr and affichage_vr.carnet_ouvert():
		basculer_carnet()
	get_tree().paused = true
	menu.ouvrir(MenuListe.pause())


func reprendre() -> void:
	menu.fermer()
	get_tree().paused = false
	if mode == ModeJeu.PC and not carnet.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Retour en arrière dans un menu sans id de retour : on reprend la partie.
func _sur_retour_menu() -> void:
	reprendre()


func _sur_choix_menu(id: String) -> void:
	# Options, rubriques et touches : la vue du menu s'en occupe.
	menu.reglages = Jeu.reglages
	if menu.gerer(id):
		return
	match id:
		"reprendre":
			reprendre()
		"carnet":
			reprendre()
			if not carnet.visible:
				basculer_carnet()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
## vignette, jeu assis, main dominante et bouton pour examiner ; noms au-dessus des PNJ ; textes (aide
## avec les touches choisies, fond sombre, taille des textes en VR) et sous-titres.
func _appliquer_reglages() -> void:
	var r := Jeu.reglages
	menu.reglages = r
	aide.text = ControlesJeu.texte_aide()
	_appliquer_contraste(bool(r.valeurs.get("contraste", false)))
	if not r.valeurs.get("sous_titres", false):
		_sur_sous_titres("")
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
		vr.bouton_action = "grip_click" if r.valeurs.get("vr_bouton", "gachette") == "grip" else "trigger_click"
		# L'objet tenu, la navigation dans le menu et le défilement du carnet suivent la main dominante.
		if objet_en_main.get_parent() != vr.main_pointeur():
			objet_en_main.reparent(vr.main_pointeur(), false)
		menu.manette_vr = vr.main_pointeur()
		var echelle := Reglages.echelle_vr(r.valeurs.get("taille_textes", 100))
		var contraste := bool(r.valeurs.get("contraste", false))
		affichage_vr.manette = vr.main_pointeur()
		affichage_vr.regler(echelle, contraste)
		bulle_vr.echelle = echelle
		bulle_vr.contraste = contraste
		bulle_vr.regler_bouton(_nom_bouton_vr())
		menu.appliquer_reglages(echelle, contraste)
	_maj_invite()
	for n in find_children("Nom", "Label3D", true, false):
		(n as Label3D).visible = r.valeurs.noms_pnj


## « Textes sur fond sombre » : une plaque derrière chaque texte de l'écran, panneaux opaques.
## Les sous-titres ont toujours leur plaque (plus légère sans le réglage).
func _appliquer_contraste(contraste: bool) -> void:
	for l: Label in [notification, objectif, invite, aide]:
		if contraste:
			l.add_theme_stylebox_override("normal", _plaque(OPACITE_CONTRASTE))
		else:
			l.remove_theme_stylebox_override("normal")
	sous_titres.add_theme_stylebox_override("normal", _plaque(OPACITE_CONTRASTE if contraste else OPACITE_SOUS_TITRES))
	var fond_carnet := carnet.get_theme_stylebox("panel") as StyleBoxFlat
	if fond_carnet:
		fond_carnet.bg_color.a = 1.0 if contraste else 0.94
	conversation.regler_contraste(contraste)
	menu.appliquer_reglages(Reglages.echelle_vr(Jeu.reglages.valeurs.get("taille_textes", 100)), contraste)


static func _plaque(opacite: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.035, 0.03, opacite)
	s.set_corner_radius_all(4)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s
