extends Node3D
## Écran titre : le camp vu de la route, au pied des montagnes, et le menu principal
## (Continuer, Nouvelle partie, Options, Quitter). En VR, le menu flotte devant le regard.
## Le décor est la vraie scène du camp, sans sa logique de niveau (pas de joueur, pas d'interface).
## On y entend l'ambiance du camp (vent, oiseaux) et les sources posées dans le décor (le mât).

const SCENE_CAMP := "res://scenes/camp/camp_c01.tscn"
const POSITION_CAMERA := Vector3(4.0, 2.4, 38.0)
const ROTATION_CAMERA := Vector3(-3.0, 8.0, 0.0)

var mode := ModeJeu.PC
var menu: VueMenu
var camera: Camera3D
var _temps := 0.0


func _ready() -> void:
	var decor: Node = load(SCENE_CAMP).instantiate()
	decor.set_script(null)
	decor.name = "Decor"
	add_child(decor)
	var ambiance := AudioStreamPlayer.new()
	ambiance.name = "Ambiance"
	ambiance.stream = BanqueSons.flux(BanqueSons.AMBIANCE_DU_LIEU.dehors)
	ambiance.bus = BanqueSons.BUS_AMBIANCE
	ambiance.autoplay = ambiance.stream != null
	add_child(ambiance)
	menu = VueMenu.new()
	menu.reglages = Jeu.reglages
	menu.enregistrer = Jeu.reglages_modifies
	add_child(menu)
	menu.choisi.connect(_sur_choix)
	menu.retour.connect(func() -> void: menu.ouvrir(_principal()))
	Jeu.reglages_changes.connect(_appliquer_reglages)
	mode = ModeJeu.du_jeu()
	if mode == ModeJeu.VR:
		if ModeJeu.openxr_pret():
			get_viewport().use_xr = true
		var origine := XROrigin3D.new()
		origine.position = Vector3(0, 0, 34)
		add_child(origine)
		var cam := XRCamera3D.new()
		origine.add_child(cam)
		# La manette du menu est celle de la main dominante (réglage « VR : main dominante »).
		var main := XRController3D.new()
		main.name = "MainMenu"
		main.tracker = _main_dominante()
		origine.add_child(main)
		Jeu.reglages_changes.connect(func() -> void: main.tracker = _main_dominante())
		menu.camera_vr = cam
		menu.manette_vr = main
	else:
		camera = Camera3D.new()
		camera.name = "CameraTitre"
		camera.position = POSITION_CAMERA
		camera.rotation_degrees = ROTATION_CAMERA
		camera.far = 1200.0
		add_child(camera)
		camera.make_current()
		var version := Label.new()
		version.text = "v%s  —  F3 : diagnostic" % ProjectSettings.get_setting("application/config/version", "?")
		version.anchor_top = 1.0
		version.anchor_bottom = 1.0
		version.offset_left = 16
		version.offset_top = -36
		version.offset_bottom = -10
		version.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		var calque := CanvasLayer.new()
		calque.add_child(version)
		add_child(calque)
	_appliquer_reglages()
	menu.ouvrir(_principal())


## Fond des menus (textes sur fond sombre) et taille des textes du panneau VR.
func _appliquer_reglages() -> void:
	menu.reglages = Jeu.reglages
	menu.appliquer_reglages(Reglages.echelle_vr(Jeu.reglages.valeurs.get("taille_textes", 100)),
		bool(Jeu.reglages.valeurs.get("contraste", false)))


func _process(delta: float) -> void:
	_temps += delta
	if camera:
		# Lent balancement de la caméra, pour que l'écran titre vive un peu.
		camera.rotation_degrees.y = ROTATION_CAMERA.y + sin(_temps * 0.12) * 4.0


func _main_dominante() -> StringName:
	return &"left_hand" if Jeu.reglages.valeurs.vr_main == "gauche" else &"right_hand"


func _principal() -> MenuListe:
	return MenuListe.principal(Jeu.resume_partie())


func _sur_choix(id: String) -> void:
	# Options, rubriques et touches : la vue du menu s'en occupe.
	menu.reglages = Jeu.reglages
	if menu.gerer(id):
		return
	match id:
		"continuer":
			_lancer()
		"nouvelle":
			if Jeu.resume_partie() != "":
				menu.ouvrir(MenuListe.confirmer_nouvelle())
			else:
				Jeu.recommencer()
				_lancer()
		"oui":
			Jeu.recommencer()
			_lancer()
		"non", "retour":
			menu.ouvrir(_principal())
		"quitter":
			get_tree().quit()


func _lancer() -> void:
	menu.fermer()
	get_tree().change_scene_to_file(SCENE_CAMP)
