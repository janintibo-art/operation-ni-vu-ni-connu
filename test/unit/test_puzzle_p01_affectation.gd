extends GutTest
## P01 : 6 permutations possibles, une seule correcte (06_Chapitre_01_implementation.md).

var p: PuzzleP01Affectation


func before_each() -> void:
	p = PuzzleP01Affectation.new()


func _place_all(bed: String, locker: String, pack: String) -> void:
	p.place(PuzzleP01Affectation.CARD_BED, bed)
	p.place(PuzzleP01Affectation.CARD_LOCKER, locker)
	p.place(PuzzleP01Affectation.CARD_PACK, pack)


func test_bonne_association_resout() -> void:
	_place_all("6-2", "K-12", "P-3")
	assert_eq(p.validate(), [] as Array[String])
	assert_true(p.is_solved())


func test_ordre_de_pose_libre() -> void:
	p.place(PuzzleP01Affectation.CARD_PACK, "P-3")
	p.place(PuzzleP01Affectation.CARD_BED, "6-2")
	p.place(PuzzleP01Affectation.CARD_LOCKER, "K-12")
	assert_true(p.validate().is_empty())


func test_les_cinq_mauvaises_permutations_echouent() -> void:
	var vals := ["6-2", "K-12", "P-3"]
	var echecs := 0
	for a in vals:
		for b in vals:
			for c in vals:
				if a == b or b == c or a == c:
					continue
				p = PuzzleP01Affectation.new()
				_place_all(a, b, c)
				if not p.validate().is_empty():
					echecs += 1
					assert_false(p.is_solved())
	assert_eq(echecs, 5)


func test_formulaire_de_kranz_marque_les_cartes_fausses() -> void:
	_place_all("K-12", "6-2", "P-3")
	var a_verifier := p.validate()
	assert_has(a_verifier, PuzzleP01Affectation.CARD_BED)
	assert_has(a_verifier, PuzzleP01Affectation.CARD_LOCKER)
	assert_does_not_have(a_verifier, PuzzleP01Affectation.CARD_PACK)


func test_erreur_ne_remet_pas_a_zero() -> void:
	_place_all("K-12", "6-2", "P-3")
	p.validate()
	assert_eq(p.get_placement(PuzzleP01Affectation.CARD_PACK), "P-3")
	assert_eq(p.get_placement(PuzzleP01Affectation.CARD_BED), "K-12")


func test_association_incomplete_non_validee() -> void:
	p.place(PuzzleP01Affectation.CARD_BED, "6-2")
	var a_verifier := p.validate()
	assert_eq(a_verifier.size(), 2)
	assert_false(p.is_solved())


func test_valeur_ou_carte_inconnue_refusee() -> void:
	assert_false(p.place("chapeau", "6-2"))
	assert_false(p.place(PuzzleP01Affectation.CARD_BED, "Z-99"))


func test_resolu_reste_resolu() -> void:
	_place_all("6-2", "K-12", "P-3")
	p.validate()
	p.reset()
	assert_false(p.place(PuzzleP01Affectation.CARD_BED, "P-3"))
	assert_true(p.is_solved())
	assert_eq(p.get_placement(PuzzleP01Affectation.CARD_BED), "6-2")
