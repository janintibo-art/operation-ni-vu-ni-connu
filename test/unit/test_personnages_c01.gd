extends GutTest
## v37 : Ada, Olek, Pappel et Kessel (modèles Meshy de Tibo) remplacent leurs silhouettes ; M. Piston,
## l'oie de la cour, a son modèle (Idle d'oie, la tête suit le joueur) ; le passage du colonel von Kessel
## joue la vraie marche (AnimationRepos.mener).

const NOUVEAUX := ["ada", "olek", "pappel", "kessel"]
const CAMP := "res://scenes/camp/camp_c01.tscn"


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false


func after_all() -> void:
	Jeu.nouvelle_partie()


func _modele(id: String) -> Node3D:
	var scene: Node3D = load("res://assets/personnages/%s.glb" % id).instantiate()
	add_child_autofree(scene)
	return scene


func test_modeles_legers_et_texturés() -> void:
	for id in NOUVEAUX + ["piston"]:
		var scene := _modele(id)
		var tris := 0
		var mis := scene.find_children("*", "MeshInstance3D", true, false)
		assert_eq(mis.size(), 1, id + " : un seul maillage")
		for mi: MeshInstance3D in mis:
			for s in mi.mesh.get_surface_count():
				tris += mi.mesh.surface_get_array_index_len(s) / 3
			var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
			assert_not_null(mat, id + " : matériau")
			if mat:
				assert_not_null(mat.albedo_texture, id + " : couleur")
				assert_true(mat.normal_enabled and mat.normal_texture != null, id + " : carte de normales (le relief des modèles légers)")
		# Modèles « légers » exportés par Tibo : 3 500 à 6 700 triangles ; depuis la v40, le visage des
		# quatre (bouche et sourcils redécoupés, paupières, fond de bouche) les porte à 7 300 - 9 300.
		assert_between(tris, 3000, 10000, "%s : %d triangles" % [id, tris])
		var lecteur := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
		assert_not_null(lecteur, id)
		if lecteur == null:
			continue
		assert_true(lecteur.has_animation("Idle"), id + " : Idle")
		if id != "piston":
			assert_true(lecteur.has_animation("Walking"), id + " : Walking")


func test_vitesse_de_marche_mesuree() -> void:
	var outil: GDScript = load("res://tools/mesurer_marche.gd")
	var profils := FabriquePersonnage.profils()
	for id in NOUVEAUX:
		var m: Dictionary = outil.mesure(_modele(id))
		assert_false(m.has("erreur"), id)
		if m.has("erreur"):
			continue
		assert_lt(float(m.avance), 0.05, id + " : marche sur place (le jeu fait avancer le personnage)")
		assert_almost_eq(float(profils[id].vitesse_walking), float(m.vitesse), 0.05, id + " : vitesse_walking = vitesse des pieds")


func test_les_quatre_et_l_oie_dans_le_camp() -> void:
	var camp: Node = load(CAMP).instantiate()
	add_child_autofree(camp)
	for id in NOUVEAUX:
		var pnj := camp.find_child("npc_" + id, true, false)
		assert_not_null(pnj, id)
		if pnj == null:
			continue
		assert_not_null(pnj.get_node_or_null("Visuel/Modele"), id + " : modèle 3D à la place de la silhouette")
		assert_null(pnj.get_node_or_null("Visuel/Tete"), id + " : plus de formes simples")
		assert_not_null(pnj.get_node_or_null("AnimationRepos"), id)
		assert_not_null(pnj.get_node_or_null("Parler"), id + " : on lui parle toujours")
	var oie := camp.find_child("piston_oie", true, false)
	assert_not_null(oie, "M. Piston est dans la cour")
	if oie:
		assert_not_null(oie.get_node_or_null("Visuel/Modele"), "l'oie a son modèle")
		assert_null(oie.get_node_or_null("Nom"), "pas de nom affiché au-dessus de l'oie")
		assert_null(oie.get_node_or_null("Parler"), "on ne parle pas à l'oie")
		assert_true(oie.get_node("Collision").shape is SphereShape3D)


func test_l_oie_vit_et_suit_le_joueur_du_regard() -> void:
	var oie := FabriquePersonnage.construire_oie("piston_oie")
	add_child_autofree(oie)
	var vie: AnimationRepos = oie.get_node("AnimationRepos")
	assert_true(vie.lecteur.is_playing() and vie.lecteur.current_animation == "Idle", "Idle d'oie en boucle")
	assert_true(vie.gestes_installes().is_empty(), "pas de gestes humains")
	var sk: Skeleton3D = oie.find_children("*", "Skeleton3D", true, false)[0]
	var os := sk.find_bone("Tete")
	assert_true(os >= 0, "os Tete")
	# L'Idle tourne la tête (à 2 s : vers la gauche de l'oie).
	vie.set_process(false)
	vie.lecteur.seek(0.0, true)
	var a := sk.get_bone_pose_rotation(os)
	vie.lecteur.seek(2.0, true)
	var b := sk.get_bone_pose_rotation(os)
	assert_gt(rad_to_deg(a.angle_to(b)), 20.0, "coup de tête de l'Idle")
	vie.set_process(true)
	var regard := sk.get_node_or_null("Regard") as LookAtModifier3D
	assert_not_null(regard, "regard sur l'os de la tête de l'oie")
	if regard == null:
		return
	assert_eq(regard.bone_name, "Tete")
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	# L'oie regarde vers -Z ; la caméra est devant elle, sur le côté, à hauteur d'homme.
	cam.global_position = Vector3(-1.0, 1.6, -2.0)
	var mesure := [Basis()]
	sk.skeleton_updated.connect(func() -> void: mesure[0] = (sk.global_transform * sk.get_bone_global_pose(os)).basis)
	await wait_seconds(1.2)
	assert_almost_eq(vie._poids_regard, 1.0, 0.01, "regard actif")
	var tete := (sk.global_transform * sk.get_bone_global_pose(os)).origin
	var vers := (cam.global_position - tete).normalized()
	var axes := {SkeletonModifier3D.BONE_AXIS_PLUS_X: Vector3.RIGHT, SkeletonModifier3D.BONE_AXIS_MINUS_X: Vector3.LEFT,
		SkeletonModifier3D.BONE_AXIS_PLUS_Y: Vector3.UP, SkeletonModifier3D.BONE_AXIS_MINUS_Y: Vector3.DOWN,
		SkeletonModifier3D.BONE_AXIS_PLUS_Z: Vector3.BACK, SkeletonModifier3D.BONE_AXIS_MINUS_Z: Vector3.FORWARD}
	var devant: Vector3 = ((mesure[0] as Basis) * axes[regard.forward_axis]).normalized()
	assert_gt(devant.dot(vers), 0.85, "la tête de l'oie est tournée vers la caméra")


func test_kessel_marche_pendant_son_passage() -> void:
	var racine := Node3D.new()
	add_child_autofree(racine)
	var kessel := FabriquePersonnage.construire("npc_kessel", FabriquePersonnage.profils().kessel)
	racine.add_child(kessel)
	var vie: AnimationRepos = kessel.get_node("AnimationRepos")
	var p := PassagePnj.new()
	p.pnj = NodePath("../npc_kessel")
	p.points = PackedVector3Array([Vector3(4.0, 0, -15.3), Vector3(0.9, 0, -12.9), Vector3(2.6, 0, -15.3)])
	p.arret = 1
	p.cap_arret = 115.0
	p.cap_poste = 180.0
	p.repliques = PackedStringArray(["Un.", "Deux."])
	p.intervalle = 0.5
	racine.add_child(p)
	p.set_process(false)
	Jeu.etat.definir_drapeau("HN01")
	p.appliquer_etat()
	p.avancer_temps(0.1)
	p.avancer_temps(0.1)
	assert_eq(p.phase, PassagePnj.Phase.MARCHE)
	assert_eq(vie.etat, AnimationRepos.Etat.MENE, "mené par le passage")
	assert_eq(vie.lecteur.current_animation, "Walking", "il marche vraiment")
	assert_almost_eq(vie.lecteur.speed_scale, p.allure / vie.vitesse_walking, 0.001, "cadence réglée : les pieds ne glissent pas")
	var depart := kessel.position
	for i in 10:
		vie._process(0.1)
	assert_eq(kessel.position, depart, "AnimationRepos ne le déplace pas lui-même")
	for i in 60:
		p.avancer_temps(0.1)
		if p.phase == PassagePnj.Phase.PAROLE:
			break
	assert_eq(p.phase, PassagePnj.Phase.PAROLE)
	assert_eq(vie.etat, AnimationRepos.Etat.REPOS, "arrêté pour ses répliques")
	assert_eq(vie.lecteur.current_animation, "Idle")
	for i in 30:
		vie._process(0.1)
	assert_almost_eq(rad_to_deg(angle_difference(kessel.rotation.y, deg_to_rad(115.0))), 0.0, 1.0, "il garde le cap de ses répliques")
	for i in 120:
		p.avancer_temps(0.1)
		if p.phase == PassagePnj.Phase.POSTE:
			break
	assert_eq(p.phase, PassagePnj.Phase.POSTE)
	assert_eq(vie.etat, AnimationRepos.Etat.REPOS)
	for i in 30:
		vie._process(0.1)
	assert_almost_eq(absf(rad_to_deg(angle_difference(kessel.rotation.y, deg_to_rad(180.0)))), 0.0, 1.0, "et celui de son poste")


func test_mener_sans_modele_ne_fait_rien() -> void:
	var vie := AnimationRepos.new()
	add_child_autofree(vie)
	vie.mener(1.0)
	vie.mener(0.0)
	assert_eq(vie.etat, AnimationRepos.Etat.REPOS)
