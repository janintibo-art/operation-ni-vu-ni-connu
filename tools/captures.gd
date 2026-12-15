extends SceneTree
## Prend des captures d'écran de la scène de démarrage, sans joueur humain.
## Usage : godot --path . --resolution 1280x720 -s tools/captures.gd -- --sortie=/chemin/dossier
## Chaque vue = position du joueur (x, z), lacet et tangage en degrés, interface visible ou non.

const VUES := [
	{"nom": "01_depart", "pos": Vector3(0, 0, 5), "lacet": 0.0, "tangage": 0.0, "interface": true},
	{"nom": "02_baraquement", "pos": Vector3(-3, 0, -3), "lacet": -20.0, "tangage": 5.0, "interface": false},
	{"nom": "03_caisses", "pos": Vector3(6, 0, 1), "lacet": 45.0, "tangage": -10.0, "interface": false},
	{"nom": "04_vue_arriere", "pos": Vector3(0, 0, -6), "lacet": 180.0, "tangage": 0.0, "interface": true},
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
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var chemin: String = _sortie.path_join(vue.nom + ".png")
		var err := root.get_texture().get_image().save_png(chemin)
		print("Capture ", chemin, " : ", error_string(err))
	quit(0)
