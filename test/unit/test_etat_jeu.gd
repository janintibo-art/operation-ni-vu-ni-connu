extends GutTest


func test_drapeaux() -> void:
	var e := EtatJeu.new()
	assert_false(e.a_drapeau("M01_done"))
	e.definir_drapeau("M01_done")
	assert_true(e.a_drapeau("M01_done"))
	e.definir_drapeau("M01_done", false)
	assert_false(e.a_drapeau("M01_done"))


func test_indice_sans_doublon() -> void:
	var e := EtatJeu.new()
	assert_true(e.ajouter_indice("CL_BED"))
	assert_false(e.ajouter_indice("CL_BED"))
	assert_eq(e.indices.size(), 1)


func test_aller_retour_dict() -> void:
	var e := EtatJeu.new()
	e.definir_drapeau("assignment_valid")
	e.definir_valeur("mission_active", "M01")
	e.definir_valeur("suspicion_camp", 10)
	e.ajouter_indice("CL_BED")
	e.ajouter_indice("CL_PACK")
	e.checkpoint("CP01B", "safe_spawn_base")
	e.temps_de_jeu = 125.5
	var r := EtatJeu.depuis_dict(e.vers_dict())
	assert_true(r.a_drapeau("assignment_valid"))
	assert_eq(r.valeur("mission_active"), "M01")
	assert_eq(r.valeur("suspicion_camp"), 10)
	assert_eq(r.indices, e.indices)
	assert_eq(r.dernier_checkpoint, "CP01B")
	assert_eq(r.point_sur, "safe_spawn_base")
	assert_almost_eq(r.temps_de_jeu, 125.5, 0.001)


func test_champs_absents_valeurs_par_defaut() -> void:
	var r := EtatJeu.depuis_dict({"version_format": 1})
	assert_eq(r.point_sur, EtatJeu.POINT_SUR_DEFAUT)
	assert_eq(r.indices.size(), 0)
	assert_eq(r.dernier_checkpoint, "")
