extends GutTest
## Mouvements des PNJ (v24) : gestes construits sur le squelette, routine,
## marche, conversation et regard.

## v37 : Ada, Olek, Pappel et Kessel ont rejoint les cinq premiers modèles.
const MODELES := ["julo", "boulon", "kranz", "enzo", "magasinier", "ada", "olek", "pappel", "kessel"]


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false


func after_all() -> void:
	Jeu.nouvelle_partie()


func _pnj(id: String) -> StaticBody3D:
	var p := FabriquePersonnage.construire("npc_" + id, FabriquePersonnage.profils()[id])
	add_child_autofree(p)
	return p


func test_catalogue_des_gestes() -> void:
	var cat := Gestes.catalogue()
	assert_gt(cat.size(), 15, "au moins 16 gestes")
	var squelette: Skeleton3D = _pnj("julo").find_children("*", "Skeleton3D", true, false)[0]
	for id in cat.keys():
		var g: Dictionary = cat[id]
		assert_gt(float(g.duree), 0.5, id)
		assert_between(float(g.get("pic", 0.5)), 0.0, 1.0, id + " : pic")
		for c in g.cles:
			assert_between(float(c[0]), 0.0, float(g.duree), id + " : clé hors du geste")
			for os in (c[1] as Dictionary).keys():
				assert_true(squelette.find_bone(Gestes.PREFIXE_OS + String(os).trim_prefix("~").trim_prefix("^")) >= 0, id + " : os inconnu " + os)


func test_chaque_personnage_a_des_gestes_connus() -> void:
	var cat := Gestes.catalogue()
	var profils := FabriquePersonnage.profils()
	for id in MODELES:
		var gestes: Array = profils[id].get("gestes", [])
		var parole: Array = profils[id].get("gestes_parole", [])
		assert_gt(gestes.size(), 4, id + " : gestes d'attente")
		assert_gt(parole.size(), 2, id + " : gestes de parole")
		for g in gestes + parole:
			assert_true(cat.has(g), id + " : geste inconnu " + g)


func test_gestes_installes_sur_les_cinq_modeles() -> void:
	for id in MODELES:
		var vie: AnimationRepos = _pnj(id).get_node("AnimationRepos")
		var profil: Dictionary = FabriquePersonnage.profils()[id]
		var attendus: int = (profil.gestes + profil.gestes_parole).size()
		# Un même geste peut servir aux deux listes.
		var uniques := {}
		for g in profil.gestes + profil.gestes_parole:
			uniques[g] = true
		assert_eq(vie.gestes_installes().size(), attendus, id)
		for g in uniques.keys():
			assert_true(vie.lecteur.has_animation(Gestes.BIBLIOTHEQUE + "/" + g), id + " : " + g)


func test_un_geste_bouge_vraiment_les_os() -> void:
	var p := _pnj("julo")
	var lecteur := AnimationRepos.trouver_lecteur(p)
	Gestes.installer(lecteur, ["croiser_bras"])
	var geste := lecteur.get_animation("gestes/croiser_bras")
	var idle := lecteur.get_animation("Idle")
	var t_geste := _piste(geste, "mixamorig_RightForeArm")
	var t_idle := _piste(idle, "mixamorig_RightForeArm")
	assert_true(t_geste >= 0 and t_idle >= 0)
	var a := geste.rotation_track_interpolate(t_geste, geste.length / 2.0)
	var b := idle.rotation_track_interpolate(t_idle, geste.length / 2.0)
	assert_gt(rad_to_deg(a.angle_to(b)), 40.0, "l'avant-bras se replie")
	# Début et fin du geste = Idle : pas d'à-coup au fondu.
	var debut := geste.rotation_track_interpolate(t_geste, 0.0)
	assert_lt(rad_to_deg(debut.angle_to(idle.rotation_track_interpolate(t_idle, 0.0))), 1.0)


func test_visee_vers_une_direction() -> void:
	# « montrer_du_doigt » vise devant à droite : on vérifie la direction de l'avant-bras.
	var p := _pnj("julo")
	var lecteur := AnimationRepos.trouver_lecteur(p)
	var noms := Gestes.installer(lecteur, ["montrer_du_doigt"])
	lecteur.play(noms[0])
	lecteur.seek(1.6, true)
	lecteur.pause()
	await wait_physics_frames(2)
	var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
	var racine := lecteur.get_node(lecteur.root_node) as Node3D
	var inv := racine.global_transform.affine_inverse()
	var coude := inv * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightForeArm"))).origin
	var poignet := inv * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("mixamorig_RightHand"))).origin
	var dir := (poignet - coude).normalized()
	assert_gt(dir.dot(Vector3(-0.4, 0.15, 0.9).normalized()), 0.95, "avant-bras pointé devant, à droite")


func test_geste_puis_retour_au_repos() -> void:
	var vie: AnimationRepos = _pnj("kranz").get_node("AnimationRepos")
	assert_eq(vie.etat, AnimationRepos.Etat.REPOS)
	assert_true(vie.jouer_geste("hocher_tete"))
	assert_eq(vie.etat, AnimationRepos.Etat.GESTE)
	assert_eq(vie.lecteur.current_animation, "gestes/hocher_tete")
	assert_false(vie.jouer_geste("geste_inexistant"))
	vie.lecteur.advance(5.0)
	assert_eq(vie.etat, AnimationRepos.Etat.REPOS, "retour à Idle à la fin du geste")
	assert_eq(vie.lecteur.current_animation, "Idle")


func test_jamais_deux_fois_le_meme_geste_de_suite() -> void:
	var vie: AnimationRepos = _pnj("enzo").get_node("AnimationRepos")
	var precedent := ""
	for i in 12:
		vie._jouer_repos()
		assert_true(vie.jouer_geste_au_hasard())
		assert_ne(vie._dernier_geste, precedent)
		precedent = vie._dernier_geste


func test_marche_le_long_du_trajet() -> void:
	var p := _pnj("enzo")
	var vie: AnimationRepos = p.get_node("AnimationRepos")
	vie.set_process(false)
	vie.trajet = PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -4)])
	vie._partir()
	assert_eq(vie.etat, AnimationRepos.Etat.MARCHE)
	assert_eq(vie.lecteur.current_animation, "Walking")
	assert_almost_eq(vie.lecteur.speed_scale, vie.allure / vie.vitesse_walking, 0.001, "cadence réglée sur la vitesse")
	var temps := 0.0
	while vie.etat == AnimationRepos.Etat.MARCHE and temps < 10.0:
		vie._marcher(0.05, null)
		temps += 0.05
	assert_eq(vie.etat, AnimationRepos.Etat.REPOS, "arrivé")
	assert_almost_eq(p.position.distance_to(Vector3(0, 0, -4)), 0.0, 0.01)
	assert_between(temps, 4.0 / vie.allure * 0.9, 4.0 / vie.allure * 1.3, "à son allure")
	# Il regarde où il va (-Z du personnage = vers le but).
	assert_almost_eq(-p.global_transform.basis.z.dot(Vector3(0, 0, -1)), 1.0, 0.01)


func test_il_parle_et_se_tourne_vers_le_joueur() -> void:
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	add_child_autofree(camp)
	var kranz: AnimationRepos = camp.find_child("npc_kranz", true, false).get_node("AnimationRepos")
	var enzo: AnimationRepos = camp.find_child("npc_enzo", true, false).get_node("AnimationRepos")
	assert_true(Jeu.parler("npc_kranz"))
	assert_eq(Jeu.interlocuteur, "npc_kranz")
	assert_true(kranz._ecoute, "Kranz écoute et parle")
	assert_true(kranz._parle, "c'est lui qui parle")
	assert_false(enzo._ecoute, "Enzo n'est pas concerné")
	Jeu.conversation_interrompre()
	assert_eq(Jeu.interlocuteur, "")
	assert_false(kranz._ecoute)


func test_oui_fait_hocher_la_tete() -> void:
	var vie: AnimationRepos = _pnj("kranz").get_node("AnimationRepos")
	vie._ponctuer("Oui, c'est réglementaire.")
	assert_eq(vie._dernier_geste, "hocher_tete")
	vie._jouer_repos()
	vie._ponctuer("Non. Le règlement est clair.")
	assert_eq(vie._dernier_geste, "secouer_tete")


func test_regard_sur_la_tete() -> void:
	for id in MODELES:
		var p := _pnj(id)
		var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
		var regard := sk.get_node_or_null("Regard") as LookAtModifier3D
		assert_not_null(regard, id)
		if regard == null:
			continue
		assert_eq(regard.bone_name, "mixamorig_Head", id)
		assert_true(regard.use_angle_limitation, id + " : angles limités")
		# L'axe « devant » de l'os n'est pas son axe de rotation principal.
		var principal: int = regard.primary_rotation_axis
		assert_ne(int(regard.forward_axis) / 2, principal, id)


func test_la_tete_suit_la_camera() -> void:
	var p := _pnj("julo")
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	# Le PNJ regarde vers -Z ; la caméra est devant lui, sur le côté.
	cam.global_position = Vector3(-1.6, 1.6, -2.0)
	var vie: AnimationRepos = p.get_node("AnimationRepos")
	var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
	var os := sk.find_bone("mixamorig_Head")
	var mesure := [Basis()]
	sk.skeleton_updated.connect(func() -> void: mesure[0] = (sk.global_transform * sk.get_bone_global_pose(os)).basis)
	await wait_seconds(1.2)
	assert_almost_eq(vie._poids_regard, 1.0, 0.01, "regard actif")
	var tete := (sk.global_transform * sk.get_bone_global_pose(os)).origin
	var vers := (cam.global_position - tete).normalized()
	assert_gt((mesure[0] as Basis).z.normalized().dot(vers), 0.93, "le visage est tourné vers la caméra")


func _piste(anim: Animation, os: String) -> int:
	for t in anim.get_track_count():
		if String(anim.track_get_path(t)).ends_with(":" + os) and anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			return t
	return -1
