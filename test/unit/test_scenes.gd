extends GutTest
## Les scènes se chargent et contiennent ce qu'il faut.


func test_scene_principale_definie() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/menu_principal.tscn", "le jeu s'ouvre sur le menu principal")


func test_boot_cree_le_joueur_pc_sans_casque() -> void:
	var racine: Node = load("res://scenes/salle_test.tscn").instantiate()
	add_child_autofree(racine)
	assert_not_null(racine.get_node_or_null("JoueurPC"))
	assert_null(racine.get_node_or_null("JoueurVR"))
	assert_not_null(racine.get_node_or_null("JoueurPC/Tete/Camera3D"))
	assert_eq(racine.get_node("Interface/Mode").text, "Mode : PC")


func test_joueur_tombe_sur_le_sol_et_y_reste() -> void:
	var racine: Node3D = load("res://scenes/salle_test.tscn").instantiate()
	add_child_autofree(racine)
	var joueur: CharacterBody3D = racine.get_node("JoueurPC")
	await wait_physics_frames(30)
	assert_true(joueur.is_on_floor(), "le joueur touche le sol")
	assert_gt(joueur.global_position.y, -0.5, "le joueur ne traverse pas le sol")


func test_scene_vr_complete() -> void:
	var vr: Node = load("res://scenes/joueur_vr.tscn").instantiate()
	add_child_autofree(vr)
	assert_not_null(vr.get_node_or_null("XROrigin3D/XRCamera3D"))
	assert_not_null(vr.get_node_or_null("XROrigin3D/MainDroite/Rayon"))
	assert_eq(vr.get_node("XROrigin3D/MainGauche").tracker, &"left_hand")
	assert_eq(vr.get_node("XROrigin3D/MainDroite").tracker, &"right_hand")


func test_rotation_vr_garde_la_tete_en_place() -> void:
	var vr: JoueurVR = load("res://scenes/joueur_vr.tscn").instantiate()
	add_child_autofree(vr)
	vr.set_physics_process(false)
	var camera: Node3D = vr.get_node("XROrigin3D/XRCamera3D")
	camera.position = Vector3(0.4, 1.6, -0.3)
	var avant := camera.global_position
	vr._tourner_autour_de_la_tete(deg_to_rad(30.0))
	var apres := camera.global_position
	assert_almost_eq(Vector2(apres.x, apres.z), Vector2(avant.x, avant.z), Vector2.ONE * 0.001)
