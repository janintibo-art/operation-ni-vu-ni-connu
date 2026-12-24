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
	add_child(menu)
	menu.choisi.connect(_sur_choix)
	menu.retour.connect(func() -> void: menu.ouvrir(_principal()))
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
		version.position = Vector2(16, 690)
		version.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		var calque := CanvasLayer.new()
		calque.add_child(version)
		add_child(calque)
	menu.ouvrir(_principal())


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
		"options":
			var o := MenuListe.options(Jeu.reglages, mode == ModeJeu.VR)
			o.reglage_change.connect(Jeu.reglages_modifies)
			menu.ouvrir(o)
		"quitter":
			get_tree().quit()


func _lancer() -> void:
	menu.fermer()
	get_tree().change_scene_to_file(SCENE_CAMP)
