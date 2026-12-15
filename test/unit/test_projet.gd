extends GutTest
## Test de fumée : le projet se charge et GUT tourne.


func test_nom_du_projet() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/name"), "Operation ni vu ni connu")


func test_version_moteur_4_7_ou_plus() -> void:
	var v := Engine.get_version_info()
	assert_eq(v.major, 4)
	assert_true(v.minor >= 7, "Godot 4.7 minimum attendu")
