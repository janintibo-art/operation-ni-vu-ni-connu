extends GutTest


func test_vr_si_casque_pret() -> void:
	assert_eq(ModeJeu.choisir(true, PackedStringArray()), ModeJeu.VR)


func test_pc_sans_casque() -> void:
	assert_eq(ModeJeu.choisir(false, PackedStringArray()), ModeJeu.PC)


func test_forcer_pc_meme_avec_casque() -> void:
	assert_eq(ModeJeu.choisir(true, PackedStringArray(["--pc"])), ModeJeu.PC)


func test_openxr_active_dans_le_projet() -> void:
	assert_true(ProjectSettings.get_setting("xr/openxr/enabled"))
	assert_false(ProjectSettings.get_setting("xr/openxr/startup_alert"), "pas de fenêtre d'alerte sans casque")
	assert_true(ProjectSettings.get_setting("xr/shaders/enabled"))


func test_sans_casque_openxr_pas_pret() -> void:
	assert_false(ModeJeu.openxr_pret(), "aucun casque sur la machine de test")
