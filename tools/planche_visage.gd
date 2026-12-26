extends SceneTree
## Planche des formes du visage d'un personnage, rendue dans Godot (éclairage du jeu proche).
## Usage : godot --path . --resolution 2400x500 -s tools/planche_visage.gd -- --sortie=DOSSIER [--perso=julo]
##   [--ecart=0.25] (m entre deux têtes) [--haut=0.08] (hauteur du centre de l'image au-dessus de l'os de la tête ;
##   Kessel, grosse tête à l'os bas : --ecart=0.32 --haut=0.17)

const VUES := [["repos", {}], ["parle", {"parler": 0.5}], ["cligne", {"cligner": 1.0}], ["sourit", {"sourire": 1.0}],
	["serieux", {"serieux": 1.0, "sourcils_fronces": 0.5}], ["surpris", {"sourcils_hauts": 1.0, "parler": 0.25}],
	["agace", {"sourcils_fronces": 1.0, "serieux": 0.7}], ["mecontent", {"mecontent": 1.0, "sourcils_fronces": 1.0}],
	["question", {"sourcils_hauts": 0.6, "parler": 0.4}]]

var _sortie := "user://captures"
var _perso := "julo"
var _ecart := 0.25
var _haut := 0.08


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
		elif a.begins_with("--perso="):
			_perso = a.trim_prefix("--perso=")
		elif a.begins_with("--ecart="):
			_ecart = a.trim_prefix("--ecart=").to_float()
		elif a.begins_with("--haut="):
			_haut = a.trim_prefix("--haut=").to_float()
	DirAccess.make_dir_recursive_absolute(_sortie)
	_lancer.call_deferred()


func _lancer() -> void:
	var monde := Node3D.new()
	root.add_child(monde)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.66, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.82)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	monde.add_child(env)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-30, 25, 0)
	soleil.light_energy = 1.2
	monde.add_child(soleil)
	var profil: Dictionary = FabriquePersonnage.profils()[_perso]
	var ecart := _ecart
	var x0 := -ecart * (VUES.size() - 1) / 2.0
	var hauteur := 0.0
	for i in VUES.size():
		var modele := FabriquePersonnage.charger_modele(profil)
		monde.add_child(modele)
		modele.position = Vector3(x0 + i * ecart, 0, 0)
		modele.rotation.y = PI
		var lecteur := AnimationRepos.trouver_lecteur(modele)
		lecteur.play("Idle")
		lecteur.seek(0.0, true)
		lecteur.pause()
		var mi: MeshInstance3D = null
		for m in modele.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh.get_blend_shape_count() > 0:
				mi = m
		var sk: Skeleton3D = modele.find_children("*", "Skeleton3D", true, false)[0]
		hauteur = (sk.global_transform * sk.get_bone_global_rest(sk.find_bone("mixamorig_Head"))).origin.y
		if mi:
			for f in VUES[i][1].keys():
				var idx: int = mi.find_blend_shape_by_name(f)
				if idx >= 0:
					mi.set_blend_shape_value(idx, VUES[i][1][f])
		var etiquette := Label3D.new()
		etiquette.text = VUES[i][0]
		etiquette.font_size = 24
		etiquette.pixel_size = 0.0006
		etiquette.outline_size = 8
		etiquette.position = Vector3(x0 + i * ecart, hauteur + _haut - 0.15, 0.3)
		monde.add_child(etiquette)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.42
	monde.add_child(cam)
	cam.position = Vector3(0, hauteur + _haut, 2.0)
	cam.make_current()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(_sortie.path_join("planche_visage_%s.png" % _perso))
	print("capture : planche_visage_", _perso)
	quit(0)
