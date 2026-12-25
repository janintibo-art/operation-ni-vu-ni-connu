extends SceneTree
## Vitesse naturelle de l'animation Walking d'un personnage (« vitesse_walking » de data/personnages.json) :
## vitesse du pied posé au sol par rapport au personnage (animation sur place), en m/s, à la taille du modèle. AnimationRepos règle
## la cadence de la marche sur allure / vitesse_walking, pour que les pieds ne glissent pas.
##   godot --headless --path . -s tools/mesurer_marche.gd -- --perso=ada,olek
## Sans --perso : tous les GLB de assets/personnages qui ont une animation Walking.
## Lit les fichiers directement (aucune classe du jeu : ce script est compilé avant les autoloads).

const PAS := 1.0 / 240.0
## Hauteur au-dessus du point le plus bas du pied (m) en dessous de laquelle il est posé.
const SEUIL_POSE := 0.02


func _initialize() -> void:
	_tout.call_deferred()


func _tout() -> void:
	var ids: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perso="):
			ids = a.trim_prefix("--perso=").split(",", false)
	if ids.is_empty():
		for f in DirAccess.get_files_at("res://assets/personnages"):
			if f.ends_with(".glb"):
				ids.append(f.get_basename())
	for id in ids:
		var chemin := "res://assets/personnages/%s.glb" % id
		if not ResourceLoader.exists(chemin):
			print("%s : pas de GLB" % id)
			continue
		var scene: Node3D = (load(chemin) as PackedScene).instantiate()
		root.add_child(scene)
		print(mesurer(id, scene))
		scene.free()
	quit(0)


static func mesurer(id: String, scene: Node3D) -> String:
	var m := mesure(scene)
	if m.has("erreur"):
		return "%s : %s" % [id, m.erreur]
	return "%s : vitesse_walking %.2f m/s (pied gauche %.2f, droit %.2f ; cycle %.2f s ; le bassin avance de %.2f m par cycle)" % [
		id, m.vitesse, m.gauche, m.droit, m.cycle, m.avance]


## Mesure sur un modèle déjà dans l'arbre : {vitesse, gauche, droit, cycle, avance} ou {erreur}.
static func mesure(scene: Node3D) -> Dictionary:
	var lecteur := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var squelettes := scene.find_children("*", "Skeleton3D", true, false)
	if lecteur == null or squelettes.is_empty() or not lecteur.has_animation("Walking"):
		return {"erreur": "pas d'animation Walking"}
	var sq: Skeleton3D = squelettes[0]
	var bassin := _os(sq, ["Hips"])
	var pieds := [_os(sq, ["LeftToeBase", "LeftFoot"]), _os(sq, ["RightToeBase", "RightFoot"])]
	if bassin < 0 or pieds[0] < 0 or pieds[1] < 0:
		return {"erreur": "os du bassin ou des pieds introuvables"}
	var duree := lecteur.get_animation("Walking").length
	lecteur.play("Walking")
	var traces := [[], []]
	var bas := [INF, INF]
	var t := 0.0
	var b0 := Vector3.INF
	var b1 := Vector3.ZERO
	while t <= duree:
		lecteur.seek(t, true)
		var b := (sq.global_transform * sq.get_bone_global_pose(bassin)).origin
		if b0 == Vector3.INF:
			b0 = b
		b1 = b
		for k in 2:
			var p := (sq.global_transform * sq.get_bone_global_pose(pieds[k])).origin
			traces[k].append([p, p.y])
			bas[k] = minf(bas[k], p.y)
		t += PAS
	# Animation « sur place » attendue : le bassin revient à son point de départ à la fin du cycle.
	var avance := Vector2(b1.x - b0.x, b1.z - b0.z).length()
	var vitesses := []
	var par_pied := []
	for k in 2:
		var vk := []
		for i in range(1, traces[k].size()):
			if traces[k][i][1] - bas[k] < SEUIL_POSE and traces[k][i - 1][1] - bas[k] < SEUIL_POSE:
				var d: Vector3 = traces[k][i][0] - traces[k][i - 1][0]
				vk.append(Vector2(d.x, d.z).length() / PAS)
		vk.sort()
		par_pied.append(vk[vk.size() / 2] if not vk.is_empty() else 0.0)
		vitesses.append_array(vk)
	if vitesses.is_empty():
		return {"erreur": "aucun pied posé trouvé"}
	vitesses.sort()
	return {"vitesse": vitesses[vitesses.size() / 2], "gauche": par_pied[0], "droit": par_pied[1], "cycle": duree,
		"avance": avance}


static func _os(sq: Skeleton3D, suffixes: Array) -> int:
	for s in suffixes:
		for i in sq.get_bone_count():
			if sq.get_bone_name(i).ends_with(s):
				return i
	return -1
