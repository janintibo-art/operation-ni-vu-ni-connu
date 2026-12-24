extends GutTest
## Greybox du camp (C01) : identifiants stables, indices M01 et M02, portes franchissables.

const CAMP := "res://scenes/camp/camp_c01.tscn"
var camp: Node3D
var joueur: JoueurPC


func before_each() -> void:
	Jeu.etat = EtatJeu.new()
	camp = load(CAMP).instantiate()
	add_child_autofree(camp)
	joueur = camp.get_node("JoueurPC")
	await wait_physics_frames(2)


func after_each() -> void:
	for a in ControlesJeu.TOUTES:
		Input.action_release(a)


func _interactifs(n: Node, liste: Array) -> void:
	if n is Interactif:
		liste.append(n)
	for c in n.get_children():
		_interactifs(c, liste)


func test_secteurs_du_chapitre_1() -> void:
	for id in ["camp_arrival", "camp_store", "barracks_06", "base_common", "camp_notice_zone", "spawn_arrival",
			"spawn_barracks_06", "safe_spawn_base"]:
		assert_not_null(camp.find_child(id, true, false), id)


func test_entites_stables_presentes() -> void:
	for id in ["npc_kranz", "npc_enzo", "npc_storekeeper", "npc_olek", "npc_ada", "npc_pappel",
			"notice_assignment", "registry_equipment", "crate_P3", "counter_form",
			"bed_6_1", "bed_6_2", "bed_6_3", "locker_K12", "cabinet_pivot", "poem_enzo", "photo_canteen",
			"bench_wait", "npc_boulon", "notice_workshop", "notice_kitchen", "notice_admin", "circular_HN01",
			"public_registry", "npc_kessel"]:
		assert_not_null(camp.find_child(id, true, false), id)


func test_les_indices_de_m01_a_m03_sont_dans_le_camp() -> void:
	var liste := []
	_interactifs(camp, liste)
	var indices := []
	var ids := {}
	for o in liste:
		assert_false(ids.has(o.id_entite), "id en double : " + o.id_entite)
		ids[o.id_entite] = true
		if o.id_indice != "":
			assert_true(Jeu.donnees.a_indice(o.id_indice), o.id_indice)
			indices.append(o.id_indice)
	indices.sort()
	assert_eq(indices, ["CL_BED", "CL_BOARD", "CL_CHEST", "CL_EVIDENCE", "CL_EXIT", "CL_FAN", "CL_HN01_circular", "CL_HN01_registry", "CL_LOCKER",
		"CL_MAP", "CL_NOTICE_ADMIN", "CL_NOTICE_KITCHEN", "CL_NOTICE_WORKSHOP", "CL_PACK", "CL_PHOTO", "CL_POEM", "CL_SHELF"])


func test_joueur_apparait_a_l_arrivee_et_tient_debout() -> void:
	var depart: Node3D = camp.find_child("spawn_arrival", true, false)
	assert_almost_eq(joueur.global_position.x, depart.global_position.x, 0.5)
	assert_almost_eq(joueur.global_position.z, depart.global_position.z, 0.5)
	await wait_physics_frames(20)
	assert_true(joueur.is_on_floor())


func test_reprise_au_point_sur_de_la_sauvegarde() -> void:
	Jeu.etat.point_sur = "spawn_barracks_06"
	var c2: Node3D = load(CAMP).instantiate()
	add_child_autofree(c2)
	var p: Node3D = c2.find_child("spawn_barracks_06", true, false)
	assert_almost_eq(c2.get_node("JoueurPC").global_position.x, p.global_position.x, 0.5)


## Fait marcher le joueur tout droit pendant n images physiques.
func _marcher(depart: Vector3, lacet_deg: float, images: int) -> Vector3:
	joueur.global_position = depart
	joueur.velocity = Vector3.ZERO
	joueur._lacet = deg_to_rad(lacet_deg)
	joueur.rotation.y = joueur._lacet
	await wait_physics_frames(3)
	Input.action_press(ControlesJeu.AVANCER)
	await wait_physics_frames(images)
	Input.action_release(ControlesJeu.AVANCER)
	return joueur.global_position


func test_on_entre_dans_le_baraquement_6() -> void:
	var fin := await _marcher(Vector3(-5, 0.1, 2), 90.0, 90)
	assert_lt(fin.x, -9.0, "le joueur doit passer la porte est du B6")


func test_on_entre_dans_le_magasin() -> void:
	var fin := await _marcher(Vector3(9, 0.1, 10), -90.0, 90)
	assert_gt(fin.x, 13.0, "le joueur doit passer la porte ouest du magasin")


func test_on_entre_a_l_accueil() -> void:
	var fin := await _marcher(Vector3(-1.5, 0.1, 21), 90.0, 90)
	assert_lt(fin.x, -5.5, "le joueur doit passer la porte de l'accueil")


func test_porte_fermee_bloque() -> void:
	var fin := await _marcher(Vector3(-5, 0.1, -10), 90.0, 90)
	assert_gt(fin.x, -8.2, "le baraquement 5 est fermé")


func test_cloture_bloque_la_sortie() -> void:
	var fin := await _marcher(Vector3(0, 0.1, 26), 180.0, 120)
	assert_lt(fin.z, 30.0, "on ne sort pas par le portail")


func test_m01_branche_dans_le_camp() -> void:
	for id in ["npc_kranz", "npc_enzo", "npc_olek", "npc_ada", "npc_storekeeper", "npc_pappel"]:
		var p := camp.find_child(id, true, false)
		var parler: Interactif = p.get_node_or_null("Parler")
		assert_not_null(parler, id + " sans zone Parler")
		if parler:
			assert_eq(parler.id_action, "parler")
			assert_eq(parler.id_entite, id)
	var formulaire: Interactif = camp.find_child("Formulaire", true, false)
	assert_eq(formulaire.id_action, "p01")
	assert_eq((camp.find_child("Ranger_6_2", true, false) as Interactif).id_action, "ranger")
	assert_not_null(camp.find_child("spawn_store", true, false))
	assert_not_null(camp.find_child("zone_barracks_06", true, false))


func test_entrer_au_baraquement_6_est_note() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	var zone: Node3D = camp.find_child("zone_barracks_06", true, false)
	joueur.global_position = zone.global_position + Vector3(4, -1.1, 0)
	await wait_physics_frames(4)
	assert_true(Jeu.etat.a_drapeau("entree_B6"))
