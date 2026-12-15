extends GutTest


func test_zone_morte_coupe_les_petits_mouvements() -> void:
	assert_eq(CalculVR.zone_morte(Vector2(0.1, 0.1)), Vector2.ZERO)


func test_zone_morte_plein_stick_vaut_un() -> void:
	assert_almost_eq(CalculVR.zone_morte(Vector2(0, 1)).length(), 1.0, 0.001)


func test_stick_vers_le_haut_avance() -> void:
	var d := CalculVR.direction_depuis_stick(Vector2(0, 1), 0.0)
	assert_almost_eq(d, Vector3(0, 0, -1), Vector3.ONE * 0.001)


func test_avance_dans_la_direction_du_regard() -> void:
	var d := CalculVR.direction_depuis_stick(Vector2(0, 1), PI / 2.0)
	assert_almost_eq(d, Vector3(-1, 0, 0), Vector3.ONE * 0.001)


func test_lacet_ignore_le_tangage() -> void:
	var b := Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -0.5)
	assert_almost_eq(CalculVR.lacet_de(b), 0.7, 0.001)


func test_lacet_identite_nul() -> void:
	assert_almost_eq(CalculVR.lacet_de(Basis.IDENTITY), 0.0, 0.0001)
