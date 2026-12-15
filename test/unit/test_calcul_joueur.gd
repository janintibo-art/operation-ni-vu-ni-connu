extends GutTest


func test_avancer_va_vers_moins_z() -> void:
	var d := CalculJoueur.direction_monde(Vector2(0, -1), 0.0)
	assert_almost_eq(d, Vector3(0, 0, -1), Vector3.ONE * 0.001)


func test_lacet_tourne_la_direction() -> void:
	var d := CalculJoueur.direction_monde(Vector2(0, -1), PI / 2.0)
	assert_almost_eq(d, Vector3(-1, 0, 0), Vector3.ONE * 0.001)


func test_diagonale_pas_plus_rapide() -> void:
	var d := CalculJoueur.direction_monde(Vector2(1, -1), 0.0)
	assert_almost_eq(d.length(), 1.0, 0.001)


func test_pas_de_composante_verticale() -> void:
	var d := CalculJoueur.direction_monde(Vector2(0.3, 0.7), 1.2)
	assert_eq(d.y, 0.0)


func test_tangage_borne() -> void:
	var r := CalculJoueur.appliquer_regard(0.0, 0.0, Vector2(0, -10))
	assert_almost_eq(r.y, CalculJoueur.TANGAGE_MAX, 0.0001)
	r = CalculJoueur.appliquer_regard(0.0, 0.0, Vector2(0, 10))
	assert_almost_eq(r.y, -CalculJoueur.TANGAGE_MAX, 0.0001)


func test_regard_a_droite_diminue_le_lacet() -> void:
	var r := CalculJoueur.appliquer_regard(0.0, 0.0, Vector2(0.1, 0))
	assert_almost_eq(r.x, -0.1, 0.0001)


func test_vitesse_amortie() -> void:
	var v := CalculJoueur.vitesse_horizontale(Vector3.ZERO, Vector3(3, 0, 0), 20.0, 0.05)
	assert_almost_eq(v.x, 1.0, 0.0001)
