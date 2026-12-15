extends GutTest
## Les scènes se chargent et contiennent ce qu'il faut.


func test_scene_principale_definie() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/boot.tscn")


func test_boot_se_charge() -> void:
	var scene: PackedScene = load("res://scenes/boot.tscn")
	assert_not_null(scene)
	var racine := scene.instantiate()
	add_child_autofree(racine)
	assert_not_null(racine.get_node_or_null("JoueurPC"))
	assert_not_null(racine.get_node_or_null("JoueurPC/Tete/Camera3D"))


func test_joueur_tombe_sur_le_sol_et_y_reste() -> void:
	var racine: Node3D = load("res://scenes/boot.tscn").instantiate()
	add_child_autofree(racine)
	var joueur: CharacterBody3D = racine.get_node("JoueurPC")
	await wait_physics_frames(30)
	assert_true(joueur.is_on_floor(), "le joueur touche le sol")
	assert_gt(joueur.global_position.y, -0.5, "le joueur ne traverse pas le sol")
