extends GutTest

var r: RotationParCrans


func before_each() -> void:
	r = RotationParCrans.new()


func test_un_cran_a_droite() -> void:
	assert_almost_eq(r.mettre_a_jour(1.0), -deg_to_rad(30.0), 0.0001)


func test_un_cran_a_gauche() -> void:
	assert_almost_eq(r.mettre_a_jour(-1.0), deg_to_rad(30.0), 0.0001)


func test_pas_de_cran_en_continu_sans_relacher() -> void:
	r.mettre_a_jour(1.0)
	assert_eq(r.mettre_a_jour(1.0), 0.0)
	assert_eq(r.mettre_a_jour(0.8), 0.0)


func test_relacher_rearme() -> void:
	r.mettre_a_jour(1.0)
	r.mettre_a_jour(0.0)
	assert_ne(r.mettre_a_jour(1.0), 0.0)


func test_petite_poussee_ignoree() -> void:
	assert_eq(r.mettre_a_jour(0.5), 0.0)


func test_angle_reglable_45() -> void:
	r.angle_cran_degres = 45.0
	assert_almost_eq(r.mettre_a_jour(1.0), -deg_to_rad(45.0), 0.0001)
