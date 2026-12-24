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


func test_la_mission_en_cours_d_abord() -> void:
	var e := EtatJeu.new()
	e.definir_drapeau("M01_done")
	e.ajouter_indice("CL_BED")
	e.ajouter_indice("CL_SHELF")
	var t := Carnet.texte(e, DonneesJeu.charger())
	assert_lt(t.find("Étagère numérotée"), t.find("Tableau d'affectation"), "M02 en cours : ses pages d'abord")
	assert_string_contains(t, "[i]Autres pages[/i]")
	var seul := EtatJeu.new()
	seul.ajouter_indice("CL_BED")
	assert_false(Carnet.texte(seul, DonneesJeu.charger()).contains("Autres pages"), "une seule mission : pas de séparation")


func test_la_preuve_en_tete_des_pages_de_la_mission() -> void:
	var e := EtatJeu.new()
	for d in ["M01_done", "M02_done", "olek_tableau_M02", "M03_lancee"]:
		e.definir_drapeau(d)
	for i in ["CL_NOTICE_KITCHEN", "CL_HN01_circular", "HN01"]:
		e.ajouter_indice(i)
	var t := Carnet.texte(e, DonneesJeu.charger())
	assert_lt(t.find("Preuve HN-01"), t.find("Avis de la cuisine"), "la preuve d'abord, puis les indices qui y ont mené")

