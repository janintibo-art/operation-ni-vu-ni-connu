extends GutTest
## Décor : profils des personnages (book) et forêt.


func test_profils_des_personnages_du_camp() -> void:
	var p := FabriquePersonnage.profils()
	for id in ["kranz", "pappel", "enzo", "olek", "ada", "magasinier", "julo", "boulon"]:
		assert_true(p.has(id), id)
		assert_true(p[id].has("nom"), id + " sans nom")
		assert_true(Color.html_is_valid(p[id].get("peau", "")), id + " couleur de peau invalide")
	assert_false(p.has("_note"), "les clés techniques sont ignorées")


func test_silhouette_a_la_bonne_taille() -> void:
	# Depuis la v37, tous les personnages du camp ont leur modèle : la silhouette (profil sans « modele »)
	# reste celle d'un personnage pas encore modélisé.
	var profil: Dictionary = FabriquePersonnage.profils().olek.duplicate()
	profil.erase("modele")
	var olek := FabriquePersonnage.construire("npc_olek", profil)
	add_child_autofree(olek)
	var visuel: Node3D = olek.get_node("Visuel")
	assert_almost_eq(visuel.scale.y, 1.91 / 1.75, 0.01)
	assert_not_null(olek.get_node_or_null("Collision"))


func test_modeles_blender_charges_et_animes() -> void:
	var profils := FabriquePersonnage.profils()
	for id in ["julo", "boulon", "kranz", "enzo", "magasinier", "ada", "olek", "pappel", "kessel"]:
		assert_true(ResourceLoader.exists(profils[id].modele), id + " : GLB manquant")
		var p := FabriquePersonnage.construire("npc_" + id, profils[id])
		add_child_autofree(p)
		var modele := p.get_node_or_null("Visuel/Modele")
		assert_not_null(modele, id + " : modèle 3D attendu")
		assert_not_null(p.get_node_or_null("Collision"))
		var lecteur := AnimationRepos.trouver_lecteur(p)
		assert_not_null(lecteur, id + " : pas d'AnimationPlayer")
		if lecteur:
			assert_true(lecteur.has_animation("Idle"), id + " : animation Idle")


func test_modele_a_la_taille_du_book() -> void:
	# Mesure par l'os de la tête (la boîte englobante d'un maillage avec squelette n'est pas fiable).
	var profils := FabriquePersonnage.profils()
	for id in ["julo", "boulon", "kranz", "enzo", "magasinier", "ada", "olek", "pappel", "kessel"]:
		var p := FabriquePersonnage.construire("npc_" + id, profils[id])
		add_child_autofree(p)
		var squelette: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
		var os_tete := -1
		for i in squelette.get_bone_count():
			var nom := squelette.get_bone_name(i)
			if nom.begins_with("Tete") or nom.ends_with("_Head"):
				os_tete = i
		assert_true(os_tete >= 0, id + " : os de la tête introuvable")
		if os_tete < 0:
			continue
		var y := (squelette.global_transform * squelette.get_bone_global_rest(os_tete)).origin.y
		var taille := float(profils[id].taille)
		# 0,75 : le magasinier Meshy a une grosse tête sous sa casquette (os de la tête à 78 % de sa taille).
		# 0,68 : le colonel von Kessel (v37), caricature à très grosse tête sous une haute casquette
		# d'officier (os de la tête à 71 % de sa taille, casquette comprise).
		var mini := 0.68 if id == "kessel" else 0.75
		assert_between(y, taille * mini, taille * 0.97, id + " : hauteur de la tête")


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
	var visuel := kranz.get_node_or_null("Visuel")
	assert_not_null(visuel)
	assert_not_null(visuel.get_node_or_null("Modele"), "Kranz utilise son modèle 3D")
	for id in ["npc_enzo", "npc_storekeeper"]:
		var pnj := camp.find_child(id, true, false)
		assert_not_null(pnj, id)
		if pnj:
			assert_not_null(pnj.get_node_or_null("Visuel/Modele"), id + " utilise son modèle 3D")
	assert_not_null(camp.find_child("piston_oie", true, false), "M. Piston est dans la cour")
