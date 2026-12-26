extends GutTest
## Objets modélisés dans Blender (assets/objets/) : présents, légers, à la bonne taille.

const BUDGET_TRIANGLES := 7000
const TAILLES := {
	"lit_superpose": Vector3(2.0, 1.9, 0.9),
	"casier": Vector3(0.52, 1.8, 0.65),
	"caisse": Vector3(0.8, 0.6, 0.63),
	"tonneau": Vector3(0.62, 0.9, 0.62),
	"table": Vector3(2.4, 0.78, 0.99),
	"banc": Vector3(2.2, 0.46, 0.31),
	"poele": Vector3(0.8, 3.0, 0.8),
	"comptoir": Vector3(4.6, 1.0, 0.96),
	"etagere": Vector3(5.5, 2.2, 0.5),
	"paquetage": Vector3(0.4, 0.25, 0.31),
	"bureau": Vector3(2.2, 0.79, 0.8),
	"classeur": Vector3(0.5, 1.4, 0.63),
	"tableau_affectation": Vector3(2.0, 2.47, 0.48),
	"plan_camp": Vector3(1.48, 2.2, 0.16),
	"panneau_avis": Vector3(2.8, 2.42, 0.48),
	"puits": Vector3(1.95, 2.6, 1.68),
	"mat": Vector3(1.2, 8.1, 1.2),
	"abreuvoir": Vector3(2.2, 0.55, 0.6),
	"lampadaire": Vector3(0.88, 4.24, 0.4),
	"tas_de_bois": Vector3(1.05, 0.51, 1.12),
	"petit_tas_de_bois": Vector3(0.55, 0.26, 0.39),
	"corde_a_linge": Vector3(8.1, 2.2, 0.5),
	"armoire_rayonnages": Vector3(1.4, 2.2, 0.62),
	"gamelle": Vector3(0.21, 0.06, 0.16),
	"tampon": Vector3(0.14, 0.09, 0.06),
	"registre": Vector3(0.35, 0.07, 0.45),
	"mirador": Vector3(3.55, 8.07, 3.55),
	"cloture_troncon": Vector3(3.07, 3.37, 0.61),
	"portail": Vector3(5.62, 3.96, 0.44),
	"porte_fermee": Vector3(1.5, 2.38, 0.75),
	"enseigne": Vector3(2.66, 0.39, 0.1),
	"cheminee": Vector3(0.48, 1.74, 0.48),
	"toit_16x7": Vector3(16.75, 2.31, 7.96),
	"sapin_a": Vector3(4.67, 9.0, 4.8),
	"rocher_a": Vector3(2.29, 0.93, 1.93),
	"potager": Vector3(6.1, 1.1, 3.33),
	"brouette": Vector3(1.63, 0.63, 0.63),
	"tableau_missions": Vector3(1.2, 0.85, 0.03),
	"plan_taupiniere": Vector3(0.8, 0.6, 0.01),
	"coffre": Vector3(0.97, 0.52, 0.57),
	"echelle_service": Vector3(0.85, 3.34, 0.85),
	"trappe_service": Vector3(1.14, 1.1, 1.0),
	"carnet_service": Vector3(0.21, 0.03, 0.34),
	"tasse": Vector3(0.13, 0.09, 0.09),
	"couverture_pliee": Vector3(0.51, 0.1, 0.37),
	"couverture_froissee": Vector3(0.72, 0.32, 0.54),
	"pupitre": Vector3(1.1, 0.76, 0.56),
	"lit_superpose_defait": Vector3(2.0, 1.9, 0.9),
	"avis_atelier": Vector3(0.42, 0.6, 0.01),
	"avis_cuisine": Vector3(0.42, 0.6, 0.01),
	"avis_administration": Vector3(0.42, 0.6, 0.01),
	"circulaire_hn01": Vector3(0.21, 0.0, 0.3),
	"registre_public": Vector3(0.46, 0.015, 0.39),
}
## Objets dont l'origine n'est pas au sol (fenêtre : centre de l'ouverture ; toit : haut des murs ;
## tableaux, plan et avis punaisés : milieu du dos).
const PAS_AU_SOL := ["fenetre", "toit_16x7", "enseigne", "rocher_a", "tableau_missions", "plan_taupiniere", "avis_atelier",
	"avis_cuisine", "avis_administration"]


func _maillages(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false)


func test_chaque_objet_se_charge_avec_un_maillage() -> void:
	for id in TAILLES:
		var scene: PackedScene = load("res://assets/objets/%s.gltf" % id)
		assert_not_null(scene, id)
		var o := scene.instantiate()
		assert_gt(_maillages(o).size(), 0, id + " a un maillage")
		o.free()


## Boîte englobante du modèle dans le repère de sa racine (transformations des nœuds comprises).
func _boite(o: Node) -> AABB:
	var boite := AABB()
	var premier := true
	for mi in _maillages(o):
		var t := Transform3D()
		var n: Node = mi
		while n != o and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b: AABB = t * (mi as MeshInstance3D).mesh.get_aabb()
		boite = b if premier else boite.merge(b)
		premier = false
	return boite


func test_budget_de_triangles_et_taille() -> void:
	for id in TAILLES:
		var o: Node = load("res://assets/objets/%s.gltf" % id).instantiate()
		var tris := _triangles(o)
		var boite := _boite(o)
		assert_lt(tris, BUDGET_TRIANGLES, "%s : %d triangles" % [id, tris])
		var attendu: Vector3 = TAILLES[id]
		assert_almost_eq(boite.size.y, attendu.y, 0.03, id + " hauteur")
		assert_almost_eq(boite.size.x, attendu.x, 0.03, id + " largeur")
		assert_almost_eq(boite.size.z, attendu.z, 0.03, id + " profondeur")
		if not id in PAS_AU_SOL:
			assert_almost_eq(boite.position.y, 0.0, 0.01, id + " posé au sol")
		o.free()


## Tous les modèles du dossier, pas seulement ceux de TAILLES : chargés, maillés, dans leur budget.
func test_tous_les_modeles_du_dossier() -> void:
	var n := 0
	for f in DirAccess.get_files_at("res://assets/objets"):
		if not f.ends_with(".gltf"):
			continue
		var id := f.get_basename()
		var o: Node = load("res://assets/objets/" + f).instantiate()
		# Les coques et la salle de la base sont des pièces entières, pas des objets.
		var piece := id.begins_with("coque_") or id == "salle_taupiniere"
		var budget := 30000 if piece else (15000 if id == "relief_lointain" else BUDGET_TRIANGLES)
		var tris := _triangles(o)
		assert_gt(tris, 0, id + " a des triangles")
		assert_lt(tris, budget, "%s : %d triangles" % [id, tris])
		o.free()
		n += 1
	assert_gt(n, 60, "%d modèles" % n)


## Sans mipmaps, une texture vue de loin ou en biais grésille (habillages de l'escalier en v27).
## Les fichiers .import créés par un import sans éditeur n'en ont pas : project.godot les active par défaut.
func test_les_textures_des_objets_ont_des_mipmaps() -> void:
	var n := 0
	for f in DirAccess.get_files_at("res://assets/objets/textures"):
		if not f.ends_with(".import"):
			continue
		var c := ConfigFile.new()
		assert_eq(c.load("res://assets/objets/textures/" + f), OK, f)
		assert_true(c.get_value("params", "mipmaps/generate", false), f + " a des mipmaps")
		n += 1
	assert_gt(n, 70, "%d textures" % n)
	var defaut: Dictionary = ProjectSettings.get_setting("importer_defaults/texture", {})
	assert_true(defaut.get("mipmaps/generate", false), "nouvelles textures : mipmaps par défaut")


## v41 : textures compressées pour la carte graphique (BPTC, haute qualité) au lieu de « sans perte »
## (décodées au chargement, envoyées en RGBA) : 4 fois moins de mémoire vidéo, décor chargé bien plus
## vite. La qualité normale (S3TC) a été écartée : sol noirci et visages tachés sur les captures.
## Textures extraites des GLB (non versionnées) : réglages par défaut du projet (importer_defaults).
func test_les_textures_sont_compressees_pour_la_carte() -> void:
	var defaut: Dictionary = ProjectSettings.get_setting("importer_defaults/texture", {})
	assert_eq(int(defaut.get("compress/mode", 0)), 2, "nouvelles textures : compressées pour la carte")
	assert_true(defaut.get("compress/high_quality", false), "nouvelles textures : haute qualité (BPTC)")
	var chemins := PackedStringArray()
	for dossier: String in ["res://assets/objets/textures", "res://assets/personnages"]:
		for f in DirAccess.get_files_at(dossier):
			if f.ends_with(".import"):
				var source := dossier + "/" + f.trim_suffix(".import")
				if source.get_extension() in ["jpg", "png"]:
					chemins.append(source)
	var personnages := 0
	for source in chemins:
		var c := ConfigFile.new()
		assert_eq(c.load(source + ".import"), OK, source)
		assert_eq(int(c.get_value("params", "compress/mode", 0)), 2, source + " : compressée pour la carte")
		assert_true(c.get_value("params", "compress/high_quality", false), source + " : haute qualité")
		var t := load(source) as CompressedTexture2D
		assert_not_null(t, source)
		if t:
			assert_eq(t.get_format(), Image.FORMAT_BPTC_RGBA, source + " : importée en BPTC")
		if source.contains("/personnages/"):
			personnages += 1
	assert_gt(chemins.size(), 110, "%d textures vérifiées" % chemins.size())
	assert_gt(personnages, 29, "textures des personnages (3 par modèle) : %d" % personnages)


func test_le_camp_utilise_les_objets() -> void:
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	for nom in ["bed_6_2", "Casier_K-12", "Table", "Poele", "Comptoir", "crate_P3", "BureauKranz",
			"TableauAffectation", "Puits", "Mat", "cabinet_pivot", "CordeLinge", "PanneauAvis",
			"Cloture_0_0", "PortailModele", "Toit", "PorteModele", "PlancheEnseigne", "TableauMissions",
			"TableauPreuves", "PlanTaupiniere", "Coffre", "EchelleService", "TrappeService", "Pupitre",
			"service_book", "cup", "blanket", "place_service_book", "place_cup", "place_blanket", "TablePappel", "Avis_1",
			"Avis_2", "Avis_3", "Circulaire", "bench_wait", "BancCour", "RegistrePublic"]:
		var n := camp.find_child(nom, true, false)
		assert_not_null(n, nom)
		if n:
			assert_not_null(n.find_child("Modele", true, false), nom + " a son modèle Blender")
	camp.free()


func test_la_foret_utilise_les_sapins_blender() -> void:
	var f := Foret.new()
	add_child_autofree(f)
	var sapins := 0
	var rochers := 0
	for mmi in f.get_children():
		var n := (mmi as MultiMeshInstance3D).multimesh.instance_count
		if String(mmi.name).begins_with("Sapins_"):
			sapins += n
		elif String(mmi.name).begins_with("Rochers"):
			rochers += n
	assert_eq(sapins, f.nombre, "tous les sapins viennent des modèles Blender")
	assert_eq(rochers, f.nombre_rochers)


func test_les_batiments_ont_leur_coque_et_gardent_leurs_collisions() -> void:
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	for nom in ["Accueil", "Guerite", "Magasin", "Baraquement6", "Baraquement5", "Administration", "Cuisine", "Atelier"]:
		var csg := camp.find_child(nom, true, false) as CSGCombiner3D
		assert_not_null(csg, nom)
		if csg:
			assert_true(csg.use_collision, nom + " : collisions des murs gardées")
			assert_false(csg.visible, nom + " : forme simple cachée")
		var deco := camp.find_child(nom + "_decor", true, false)
		assert_not_null(deco.get_node_or_null("Coque/Modele") if deco else null, nom + " : coque Blender")
	camp.free()


## Triangles d'un modèle : par les index s'il y en a, sinon par les sommets (maillage non indexé).
func _triangles(n: Node) -> int:
	var tris := 0
	for mi in _maillages(n):
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var idx: Variant = a[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
				tris += (idx as PackedInt32Array).size() / 3
			else:
				tris += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tris


func test_relief_et_flaques_du_lot_6() -> void:
	var relief: Node = load("res://assets/objets/relief_lointain.gltf").instantiate()
	var tris := _triangles(relief)
	assert_lt(tris, 15000, "relief : %d triangles" % tris)
	var m: Mesh = (_maillages(relief)[0] as MeshInstance3D).mesh
	assert_gt((m.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray).size(), 0, "relief : couleurs par sommet")
	var boite := m.get_aabb()
	assert_gt(boite.size.x, 900.0, "le relief entoure toute la vallée")
	assert_gt(boite.size.y, 150.0, "des montagnes")
	relief.free()
	for id in ["flaque_a", "flaque_b", "flaque_c"]:
		var f: Node = load("res://assets/objets/%s.gltf" % id).instantiate()
		assert_lt(_triangles(f), 400, id)
		var b := ((_maillages(f)[0] as MeshInstance3D).mesh as Mesh).get_aabb()
		assert_lt(b.size.y, 0.01, id + " : à plat")
		f.free()


func test_le_camp_a_son_relief_son_sol_et_ses_flaques() -> void:
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	var relief := camp.find_child("Relief", true, false)
	assert_not_null(relief.get_node_or_null("Modele") if relief else null, "relief Blender")
	assert_eq(relief.get("materiau").shader.resource_path if relief else "", "res://shaders/relief.gdshader")
	assert_null(camp.find_child("Colline_0", true, false), "plus de sphères en guise de collines")
	assert_null(camp.find_child("Route", true, false), "la route est peinte par le shader du sol")
	var sol := camp.find_child("Sol", true, false) as CSGBox3D
	assert_true(sol.use_collision, "le sol garde sa collision")
	var mat := sol.material as ShaderMaterial
	for p in ["herbe_couleur", "terre_couleur", "gravier_couleur", "boue_couleur"]:
		assert_not_null(mat.get_shader_parameter(p), "sol : " + p)
	assert_eq(mat.get_shader_parameter("nombre_chemins"), 4)
	var flaques := camp.find_children("Flaque_*", "", true, false)
	assert_eq(flaques.size(), 10)
	camp.free()


func test_la_foret_est_decoupee_en_cellules_sans_perdre_d_arbre() -> void:
	var f := Foret.new()
	add_child_autofree(f)
	var cellules := 0
	var sapins := 0
	for mmi in f.get_children():
		if String(mmi.name).begins_with("Sapins_"):
			cellules += 1
			sapins += (mmi as MultiMeshInstance3D).multimesh.instance_count
			var b := (mmi as MultiMeshInstance3D).get_aabb()
			assert_lt(b.size.x, f.taille_cellule + 12.0, "%s : une cellule reste petite" % mmi.name)
	assert_gt(cellules, 20, "plusieurs cellules par variante")
	assert_eq(sapins, f.nombre)
	var bloc := Foret.new()
	bloc.par_cellules = false
	add_child_autofree(bloc)
	var n := 0
	for mmi in bloc.get_children():
		if String(mmi.name).begins_with("Sapins_"):
			n += 1
	assert_eq(n, bloc.modeles_sapins.size(), "mode bloc (comparaison A/B) : un MultiMesh par variante")
