extends GutTest


func test_carnet_vide() -> void:
	assert_string_contains(Carnet.texte(EtatJeu.new(), DonneesJeu.charger()), "Aucun indice")


func test_carnet_dans_l_ordre_de_decouverte() -> void:
	var e := EtatJeu.new()
	e.ajouter_indice("CL_PACK")
	e.ajouter_indice("CL_BED")
	var l := Carnet.entrees(e, DonneesJeu.charger())
	assert_eq(l.size(), 2)
	assert_eq(l[0].id, "CL_PACK")
	assert_eq(l[0].titre, "Registre du magasin")
	assert_string_contains(l[1].texte, "6-2")
