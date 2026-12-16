extends GutTest
## Décor : profils des personnages (book) et forêt.


func test_profils_des_personnages_du_camp() -> void:
	var p := FabriquePersonnage.profils()
	for id in ["kranz", "pappel", "enzo", "olek", "ada", "magasinier"]:
		assert_true(p.has(id), id)
		assert_true(p[id].has("nom"), id + " sans nom")
		assert_true(Color.html_is_valid(p[id].get("peau", "")), id + " couleur de peau invalide")
	assert_false(p.has("_note"), "les clés techniques sont ignorées")


func test_silhouette_a_la_bonne_taille() -> void:
	var olek := FabriquePersonnage.construire("npc_olek", FabriquePersonnage.profils().olek)
	add_child_autofree(olek)
	var visuel: Node3D = olek.get_node("Visuel")
	assert_almost_eq(visuel.scale.y, 1.91 / 1.75, 0.01)
	assert_not_null(olek.get_node_or_null("Collision"))


func test_foret_hors_du_camp_et_reproductible() -> void:
	var f := Foret.new()
	var a := f.calculer_positions()
	var b := f.calculer_positions()
	assert_eq(a.size(), f.nombre)
	assert_eq(a[10].origin, b[10].origin, "même graine, même forêt")
	for t in a:
		assert_false(f.zone_libre.has_point(Vector2(t.origin.x, t.origin.z)), "arbre dans le camp")
	f.free()


func test_le_camp_a_sa_foret_et_ses_personnages() -> void:
	Jeu.etat = EtatJeu.new()
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	add_child_autofree(camp)
	assert_not_null(camp.find_child("Foret", true, false))
	var kranz := camp.find_child("npc_kranz", true, false)
	assert_not_null(kranz.get_node_or_null("Visuel/Tete"))
	assert_not_null(camp.find_child("piston_oie", true, false), "M. Piston est dans la cour")
