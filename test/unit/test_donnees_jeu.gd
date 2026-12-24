extends GutTest
## Validateur de données : indices complets et références des scènes connues.


func test_indices_c01_charges_sans_erreur() -> void:
	var d := DonneesJeu.charger()
	assert_eq(d.erreurs, [] as Array[String])
	for id in ["CL_BED", "CL_LOCKER", "CL_PACK"]:
		assert_true(d.a_indice(id), id)


func test_notes_du_carnet_distinctes_des_indices() -> void:
	var d := DonneesJeu.charger()
	for id in ["CL_BOARD", "CL_CHEST", "CL_MAP", "CL_EXIT", "CL_EVIDENCE"]:
		assert_true(d.est_note(id), id)
	assert_false(d.est_note("CL_SHELF"), "un indice d'énigme n'est pas une note")
	assert_false(d.est_note("CL_INCONNU"))


func test_indice_incomplet_detecte() -> void:
	var d := DonneesJeu.new()
	d.indices = {"CL_X": {"titre": "", "texte": "ok"}, "CL_Y": "pas une fiche"}
	var e := d.valider()
	assert_eq(e.size(), 2)


func test_fichier_absent_signale() -> void:
	var d := DonneesJeu.charger("res://data/n_existe_pas.json")
	assert_eq(d.erreurs.size(), 1)


func _interactifs(n: Node, liste: Array) -> void:
	if n is Interactif:
		liste.append(n)
	for c in n.get_children():
		_interactifs(c, liste)


func test_interactifs_de_la_scene_valides() -> void:
	var d := DonneesJeu.charger()
	var racine: Node = load("res://scenes/salle_test.tscn").instantiate()
	add_child_autofree(racine)
	var liste := []
	_interactifs(racine, liste)
	assert_eq(liste.size(), 3)
	var ids := {}
	for o in liste:
		assert_ne(o.id_entite, "", "id_entite vide")
		assert_false(ids.has(o.id_entite), "id_entite en double : " + o.id_entite)
		ids[o.id_entite] = true
		assert_ne(o.libelle, "")
		if o.id_indice != "":
			assert_true(d.a_indice(o.id_indice), "indice inconnu : " + o.id_indice)
