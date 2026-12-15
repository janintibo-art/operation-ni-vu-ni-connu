extends GutTest
## Greybox du camp (C01) : identifiants stables, indices M01, portes franchissables.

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
	for id in ["camp_arrival", "camp_store", "barracks_06", "spawn_arrival", "spawn_barracks_06"]:
		assert_not_null(camp.find_child(id, true, false), id)


func test_entites_stables_presentes() -> void:
	for id in ["npc_kranz", "npc_enzo", "npc_storekeeper", "npc_olek", "npc_ada", "npc_pappel",
			"notice_assignment", "registry_equipment", "crate_P3", "counter_form",
			"bed_6_1", "bed_6_2", "bed_6_3", "locker_K12", "cabinet_pivot", "bench_wait"]:
		assert_not_null(camp.find_child(id, true, false), id)


func test_les_trois_indices_m01_sont_dans_le_camp() -> void:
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
	assert_eq(indices, ["CL_BED", "CL_LOCKER", "CL_PACK"])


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
