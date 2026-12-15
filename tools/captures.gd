extends SceneTree
## Prend des captures d'écran de la scène de démarrage, sans joueur humain.
## Usage : godot --path . --resolution 1280x720 -s tools/captures.gd -- --sortie=/chemin/dossier
## Chaque vue = position du joueur (x, z), lacet et tangage en degrés, interface visible ou non.

const VUES := [
	{"nom": "01_depart", "pos": Vector3(0, 0, 5), "lacet": 0.0, "tangage": 0.0, "interface": true},
	{"nom": "02_baraquement", "pos": Vector3(-3, 0, -3), "lacet": -20.0, "tangage": 5.0, "interface": false},
	{"nom": "03_caisses", "pos": Vector3(6, 0, 1), "lacet": 45.0, "tangage": -10.0, "interface": false},
	{"nom": "04_vue_arriere", "pos": Vector3(0, 0, -6), "lacet": 180.0, "tangage": 0.0, "interface": true},
	{"nom": "06_viser_tableau", "pos": Vector3(-2, 0, -0.3), "lacet": 0.0, "tangage": 0.0, "interface": true, "sans_aide": true},
	{"nom": "07_indice_note", "pos": Vector3(2.5, 0, 0.3), "lacet": 0.0, "tangage": -5.0, "interface": true, "sans_aide": true, "interagir": true},
	{"nom": "08_carnet", "pos": Vector3(1.5, 0, 1.5), "lacet": 30.0, "tangage": -10.0, "interface": true, "sans_aide": true, "indices": ["CL_BED", "CL_LOCKER"], "carnet": true},
]

var _sortie := "user://captures"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sortie="):
			_sortie = arg.trim_prefix("--sortie=")
	DirAccess.make_dir_recursive_absolute(_sortie)
	_lancer.call_deferred()


func _lancer() -> void:
	var scene: Node = load("res://scenes/boot.tscn").instantiate()
	root.add_child(scene)
	var joueur: Node3D = scene.get_node("JoueurPC")
	var tete: Node3D = joueur.get_node("Tete")
	var interface: CanvasLayer = scene.get_node("Interface")
	joueur.set_physics_process(false)
	scene.set_process(false)
	for vue in VUES:
		joueur.global_position = vue.pos
		joueur.rotation.y = deg_to_rad(vue.lacet)
		tete.rotation.x = deg_to_rad(vue.tangage)
		interface.visible = vue.interface
		scene.get_node("Interface/Aide").visible = not vue.get("sans_aide", false)
		for i in 3:
			await physics_frame
		joueur.mettre_a_jour_cible()
		if vue.get("interagir", false) and joueur.cible != null:
			root.get_node("Jeu").interagir_avec(joueur.cible)
		for id in vue.get("indices", []):
			root.get_node("Jeu").interactions.interagir("capture", "examiner", id, root.get_node("Jeu").etat)
		if vue.get("carnet", false):
			scene.basculer_carnet()
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var chemin: String = _sortie.path_join(vue.nom + ".png")
		var err := root.get_texture().get_image().save_png(chemin)
		print("Capture ", chemin, " : ", error_string(err))
	await _capture_vr(scene, interface)
	quit(0)


## Vue « comme dans le casque », sans casque : caméra VR et mains placées à la main.
## L'image réelle dans le casque reste à vérifier sur le Quest 3.
func _capture_vr(scene: Node, interface: CanvasLayer) -> void:
	scene.get_node("JoueurPC").queue_free()
	var vr: Node3D = load("res://scenes/joueur_vr.tscn").instantiate()
	scene.add_child(vr)
	vr.set_physics_process(false)
	vr.global_position = Vector3(1, 0, 0)
	var camera: Camera3D = vr.get_node("XROrigin3D/XRCamera3D")
	camera.rotation.x = deg_to_rad(-15.0)
	camera.make_current()
	vr.get_node("XROrigin3D/MainGauche").position = Vector3(-0.2, 1.3, -0.45)
	vr.get_node("XROrigin3D/MainDroite").position = Vector3(0.2, 1.3, -0.45)
	vr.get_node("XROrigin3D/MainDroite").rotation.y = deg_to_rad(-15.0)
	interface.visible = false
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var chemin: String = _sortie.path_join("05_vr_mains.png")
	var err := root.get_texture().get_image().save_png(chemin)
	print("Capture ", chemin, " : ", error_string(err))
