extends SceneTree
## Planche des gestes des PNJ : un personnage par geste, côte à côte, figés à
## un instant donné (par défaut le milieu du geste), photographiés de face et de profil.
## Usage : godot --path . --resolution 1600x720 -s tools/planche_gestes.gd -- --sortie=DOSSIER
##   [--camera=x,y,z --cible=x,y,z (gros plan)] [--perso=julo] [--gestes=a,b,c] [--instant=0.5 (fraction de la durée ; par défaut le « pic » du geste)] [--nom=planche]

var _sortie := "user://captures"
var _perso := "julo"
var _gestes: Array = []
var _instant := -1.0
var _nom := ""
const PAR_IMAGE := 5
var _camera := Vector3.ZERO
var _cible := Vector3.ZERO


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
		elif a.begins_with("--perso="):
			_perso = a.trim_prefix("--perso=")
		elif a.begins_with("--gestes="):
			_gestes = Array(a.trim_prefix("--gestes=").split(","))
		elif a.begins_with("--instant="):
			_instant = float(a.trim_prefix("--instant="))
		elif a.begins_with("--camera="):
			var v := a.trim_prefix("--camera=").split_floats(",")
			_camera = Vector3(v[0], v[1], v[2])
		elif a.begins_with("--cible="):
			var v := a.trim_prefix("--cible=").split_floats(",")
			_cible = Vector3(v[0], v[1], v[2])
		elif a.begins_with("--nom="):
			_nom = a.trim_prefix("--nom=")
	if _gestes.is_empty():
		_gestes = Gestes.catalogue().keys()
	if _nom.is_empty():
		_nom = "planche_gestes_" + _perso
	DirAccess.make_dir_recursive_absolute(_sortie)
	_lancer.call_deferred()


func _lancer() -> void:
	var monde := Node3D.new()
	root.add_child(monde)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.74, 0.76)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.78)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	monde.add_child(env)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-40, 30, 0)
	soleil.light_energy = 1.3
	soleil.shadow_enabled = true
	monde.add_child(soleil)
	var sol := MeshInstance3D.new()
	var plan := PlaneMesh.new()
	plan.size = Vector2(60, 20)
	sol.mesh = plan
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color(0.45, 0.43, 0.4)
	sol.material_override = ms
	monde.add_child(sol)
	var profil: Dictionary = FabriquePersonnage.profils()[_perso]
	var cam := Camera3D.new()
	cam.fov = 40.0
	monde.add_child(cam)
	cam.make_current()
	# Par lots de PAR_IMAGE personnages, pour qu'ils restent lisibles.
	var lot := 0
	for debut in range(0, _gestes.size(), PAR_IMAGE):
		var ids := _gestes.slice(debut, debut + PAR_IMAGE)
		var poses: Array[Node3D] = []
		var ecart := 1.25
		var x0 := -ecart * (PAR_IMAGE - 1) / 2.0
		for i in ids.size():
			var id: String = ids[i]
			var modele := FabriquePersonnage.charger_modele(profil)
			monde.add_child(modele)
			poses.append(modele)
			modele.position = Vector3(x0 + i * ecart, 0, 0)
			modele.rotation.y = PI
			var lecteur := AnimationRepos.trouver_lecteur(modele)
			var noms := Gestes.installer(lecteur, [id])
			var etiquette := Label3D.new()
			etiquette.text = id
			etiquette.font_size = 32
			etiquette.pixel_size = 0.004
			etiquette.outline_size = 10
			etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			etiquette.position = Vector3(0, 2.05, 0)
			modele.add_child(etiquette)
			if noms.is_empty():
				etiquette.text += " (?)"
				continue
			lecteur.play(noms[0])
			var instant := _instant if _instant >= 0.0 else float(Gestes.catalogue()[id].get("pic", 0.5))
			lecteur.seek(lecteur.current_animation_length * instant, true)
			lecteur.pause()
		var largeur := ecart * PAR_IMAGE
		var distance := largeur / 2.0 / tan(deg_to_rad(cam.fov * 1.6 / 2.0)) + 0.6
		cam.position = Vector3(0, 1.1, distance)
		cam.rotation_degrees = Vector3(-3, 0, 0)
		if _camera != Vector3.ZERO:
			cam.position = _camera
			cam.look_at(_cible)
		var suffixe := "" if _gestes.size() <= PAR_IMAGE else "_%d" % (lot + 1)
		await _photo(_nom + suffixe + "_face")
		# Profil : chaque personnage tourné d'un quart de tour vers sa droite.
		for m in poses:
			m.rotation.y = PI / 2.0
		await _photo(_nom + suffixe + "_profil")
		for m in poses:
			m.free()
		lot += 1
	quit(0)


func _photo(nom: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_sortie.path_join(nom + ".png"))
	print("capture : ", nom)
