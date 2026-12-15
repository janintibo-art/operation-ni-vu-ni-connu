extends SceneTree
## Génère la greybox du camp pour le chapitre 1 : scenes/camp/camp_c01.tscn.
## Usage : godot --headless --path . -s tools/construire_camp.gd
## ATTENTION : relancer ce script écrase la scène. Pour retoucher le camp à la
## main dans l'éditeur, ne plus relancer le script (ou reporter les retouches ici).
##
## Repères : nord = -Z. Unités en mètres. Portes 1,2 x 2,2 m.
## Les identifiants stables viennent de docs/conception/06_Chapitre_01_implementation.md.

const SORTIE := "res://scenes/camp/camp_c01.tscn"
var SCRIPT_NIVEAU: Script
var SCRIPT_INTERACTIF: Script

var racine: Node3D
var mats := {}


func _initialize() -> void:
	# Chargés ici et non en preload : les autoloads (Jeu) ne sont connus qu'à l'exécution.
	SCRIPT_NIVEAU = load("res://scripts/niveau.gd")
	SCRIPT_INTERACTIF = load("res://scripts/interaction/interactif.gd")
	_materiaux()
	racine = Node3D.new()
	racine.name = "CampC01"
	racine.set_script(SCRIPT_NIVEAU)
	racine.set("point_depart_defaut", "spawn_arrival")
	_ambiance()
	_enceinte()
	_arrivee()
	_magasin()
	_cour()
	_baraquement_06()
	_batiments_fermes()
	_proprietaire(racine)
	var paquet := PackedScene.new()
	var err := paquet.pack(racine)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(SORTIE.get_base_dir())
		err = ResourceSaver.save(paquet, SORTIE)
	print("Camp généré : ", SORTIE, " -> ", error_string(err))
	quit(0 if err == OK else 1)


# --- Outils -----------------------------------------------------------------

func _materiaux() -> void:
	var couleurs := {
		"terre": Color(0.47, 0.42, 0.32), "bois": Color(0.42, 0.32, 0.22),
		"bois_clair": Color(0.6, 0.5, 0.36), "planches": Color(0.36, 0.3, 0.24),
		"pierre": Color(0.55, 0.55, 0.52), "toit": Color(0.25, 0.27, 0.25),
		"cloture": Color(0.35, 0.36, 0.34), "metal": Color(0.4, 0.45, 0.5),
		"tableau": Color(0.22, 0.32, 0.22), "registre": Color(0.45, 0.28, 0.15),
		"porte_fermee": Color(0.3, 0.18, 0.12), "couverture": Color(0.38, 0.4, 0.3),
	}
	for nom in couleurs:
		var m := StandardMaterial3D.new()
		m.albedo_color = couleurs[nom]
		m.roughness = 0.9
		mats[nom] = m


func _groupe(nom: String, parent: Node = null) -> Node3D:
	var n := Node3D.new()
	n.name = nom
	(parent if parent else racine).add_child(n)
	return n


func _boite(parent: Node, nom: String, pos: Vector3, taille: Vector3, mat: String, collision := true) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.name = nom
	b.position = pos
	b.size = taille
	b.material = mats[mat]
	b.use_collision = collision
	parent.add_child(b)
	return b


func _texte(parent: Node, nom: String, pos: Vector3, texte: String, taille := 48, rot_y := 0.0) -> Label3D:
	var l := Label3D.new()
	l.name = nom
	l.position = pos
	l.rotation.y = deg_to_rad(rot_y)
	l.text = texte
	l.font_size = taille
	l.pixel_size = 0.004
	l.modulate = Color(0.95, 0.92, 0.8)
	l.outline_size = 8
	parent.add_child(l)
	return l


func _interactif(parent: Node, id_entite: String, libelle: String, pos: Vector3, zone: Vector3, id_indice := "", id_action := "examiner") -> Area3D:
	var a := Area3D.new()
	a.name = id_entite
	a.set_script(SCRIPT_INTERACTIF)
	a.set("id_entite", id_entite)
	a.set("libelle", libelle)
	a.set("id_indice", id_indice)
	a.set("id_action", id_action)
	a.position = pos
	var c := CollisionShape3D.new()
	c.name = "Zone"
	var forme := BoxShape3D.new()
	forme.size = zone
	c.shape = forme
	a.add_child(c)
	parent.add_child(a)
	return a


func _point(parent: Node, nom: String, pos: Vector3, lacet_deg := 0.0) -> void:
	var m := Marker3D.new()
	m.name = nom
	m.position = pos
	m.rotation.y = deg_to_rad(lacet_deg)
	parent.add_child(m)


## Silhouette provisoire de PNJ : capsule colorée + nom au-dessus.
func _pnj(parent: Node, id: String, nom_affiche: String, pos: Vector3, couleur: Color, lacet_deg := 0.0) -> void:
	var corps := StaticBody3D.new()
	corps.name = id
	corps.position = pos
	corps.rotation.y = deg_to_rad(lacet_deg)
	var mesh := MeshInstance3D.new()
	mesh.name = "Silhouette"
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.75
	mesh.mesh = capsule
	mesh.position.y = 0.875
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	mesh.material_override = m
	corps.add_child(mesh)
	var nez := MeshInstance3D.new()
	nez.name = "Regard"
	var boite := BoxMesh.new()
	boite.size = Vector3(0.12, 0.06, 0.12)
	nez.mesh = boite
	nez.position = Vector3(0, 1.55, -0.3)
	corps.add_child(nez)
	var c := CollisionShape3D.new()
	c.name = "Collision"
	var forme := CapsuleShape3D.new()
	forme.radius = 0.28
	forme.height = 1.75
	c.shape = forme
	c.position.y = 0.875
	corps.add_child(c)
	var l := _texte(corps, "Nom", Vector3(0, 2.1, 0), nom_affiche, 40)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(corps)


## Bâtiment creux : murs, toit plat, porte (ouverte ou fermée) et fenêtres.
## cote_porte : "n", "s", "e" ou "o". decalage : position de la porte le long du mur.
func _batiment(parent: Node, nom: String, centre: Vector3, l: float, p: float, h: float, cote_porte: String, porte_ouverte: bool, enseigne: String, decalage := 0.0) -> CSGCombiner3D:
	var comb := CSGCombiner3D.new()
	comb.name = nom
	comb.position = centre
	comb.use_collision = true
	parent.add_child(comb)
	var ext := CSGBox3D.new()
	ext.name = "Murs"
	ext.size = Vector3(l, h + 0.3, p)
	ext.position.y = (h + 0.3) / 2.0
	ext.material = mats["planches"]
	comb.add_child(ext)
	var inter := CSGBox3D.new()
	inter.name = "Interieur"
	inter.operation = CSGShape3D.OPERATION_SUBTRACTION
	inter.size = Vector3(l - 0.5, h, p - 0.5)
	inter.position.y = h / 2.0 - 0.01
	comb.add_child(inter)
	var porte := CSGBox3D.new()
	porte.name = "Porte"
	porte.operation = CSGShape3D.OPERATION_SUBTRACTION
	var pos_porte := Vector3.ZERO
	var rot := 0.0
	match cote_porte:
		"n":
			porte.size = Vector3(1.2, 2.2, 1.0)
			pos_porte = Vector3(decalage, 1.1, -p / 2.0)
			rot = 180.0
		"s":
			porte.size = Vector3(1.2, 2.2, 1.0)
			pos_porte = Vector3(decalage, 1.1, p / 2.0)
			rot = 0.0
		"e":
			porte.size = Vector3(1.0, 2.2, 1.2)
			pos_porte = Vector3(l / 2.0, 1.1, decalage)
			rot = 90.0
		"o":
			porte.size = Vector3(1.0, 2.2, 1.2)
			pos_porte = Vector3(-l / 2.0, 1.1, decalage)
			rot = -90.0
	porte.position = pos_porte
	comb.add_child(porte)
	# Fenêtres sur les grands côtés (simples ouvertures).
	var n_fen := int(l / 4.0)
	for i in n_fen:
		var x := -l / 2.0 + (i + 0.5) * l / n_fen
		for z in [-p / 2.0, p / 2.0]:
			if (cote_porte == "n" and z < 0 or cote_porte == "s" and z > 0) and absf(x - decalage) < 1.5:
				continue
			var f := CSGBox3D.new()
			f.name = "Fenetre_%d_%s" % [i, "n" if z < 0 else "s"]
			f.operation = CSGShape3D.OPERATION_SUBTRACTION
			f.size = Vector3(0.9, 0.7, 1.0)
			f.position = Vector3(x, 1.7, z)
			comb.add_child(f)
	var toit := CSGBox3D.new()
	toit.name = "Toit"
	toit.size = Vector3(l + 0.6, 0.15, p + 0.6)
	toit.position.y = h + 0.35
	toit.material = mats["toit"]
	comb.add_child(toit)
	# Enseigne au-dessus de la porte, côté extérieur.
	var dir := (pos_porte * Vector3(1, 0, 1)).normalized()
	var pos_ens := pos_porte + dir * 0.2 + Vector3(0, 1.45, 0)
	_texte(comb, "Enseigne", pos_ens, enseigne, 56, rot)
	if not porte_ouverte:
		var battant := _boite(comb, "PorteFermee", pos_porte - dir * 0.05, Vector3(1.2, 2.2, 0.08) if cote_porte in ["n", "s"] else Vector3(0.08, 2.2, 1.2), "porte_fermee")
		battant.use_collision = true
		var zone := Vector3(1.4, 2.3, 0.5) if cote_porte in ["n", "s"] else Vector3(0.5, 2.3, 1.4)
		_interactif(comb, "porte_" + nom.to_lower(), "Porte fermée : " + enseigne + " (pas encore accessible)", pos_porte + dir * 0.15, zone, "", "porte_fermee")
	return comb


func _lumiere(parent: Node, nom: String, pos: Vector3, couleur := Color(1.0, 0.78, 0.5), portee := 9.0) -> void:
	var o := OmniLight3D.new()
	o.name = nom
	o.position = pos
	o.light_color = couleur
	o.light_energy = 1.4
	o.omni_range = portee
	parent.add_child(o)


func _proprietaire(n: Node) -> void:
	for c in n.get_children():
		c.owner = racine
		_proprietaire(c)


# --- Secteurs ---------------------------------------------------------------

func _ambiance() -> void:
	var env := WorldEnvironment.new()
	env.name = "Environnement"
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var ciel := Sky.new()
	var mat_ciel := ProceduralSkyMaterial.new()
	mat_ciel.sky_top_color = Color(0.45, 0.55, 0.65)
	mat_ciel.sky_horizon_color = Color(0.7, 0.72, 0.7)
	mat_ciel.ground_horizon_color = Color(0.6, 0.6, 0.55)
	ciel.sky_material = mat_ciel
	e.sky = ciel
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = Color(0.62, 0.68, 0.75)
	e.fog_density = 0.0015
	env.environment = e
	racine.add_child(env)
	var soleil := DirectionalLight3D.new()
	soleil.name = "Soleil"
	soleil.rotation_degrees = Vector3(-50, -35, 0)
	soleil.light_energy = 1.1
	soleil.shadow_enabled = true
	racine.add_child(soleil)
	var sol := _groupe("Sol")
	_boite(sol, "Terre", Vector3(0, -0.5, 0), Vector3(120, 1, 120), "terre")


func _enceinte() -> void:
	var g := _groupe("enceinte")
	var x0 := -32.0
	var x1 := 32.0
	var z0 := -28.0
	var z1 := 30.0
	var h := 2.8
	_boite(g, "ClotureNord", Vector3(0, h / 2, z0), Vector3(x1 - x0, h, 0.3), "cloture")
	_boite(g, "ClotureOuest", Vector3(x0, h / 2, (z0 + z1) / 2), Vector3(0.3, h, z1 - z0), "cloture")
	_boite(g, "ClotureEst", Vector3(x1, h / 2, (z0 + z1) / 2), Vector3(0.3, h, z1 - z0), "cloture")
	_boite(g, "ClotureSudOuest", Vector3((x0 - 2.5) / 2, h / 2, z1), Vector3(-2.5 - x0, h, 0.3), "cloture")
	_boite(g, "ClotureSudEst", Vector3((x1 + 2.5) / 2, h / 2, z1), Vector3(x1 - 2.5, h, 0.3), "cloture")
	_boite(g, "PortailPrincipal", Vector3(0, 1.6, z1), Vector3(5, 3.2, 0.15), "bois")
	_interactif(g, "gate_main", "Portail principal : gardé et fermé", Vector3(0, 1.5, z1 - 0.3), Vector3(5, 3, 0.6), "", "porte_fermee")
	for coin in [Vector2(x0 + 1.5, z0 + 1.5), Vector2(x1 - 1.5, z0 + 1.5), Vector2(x0 + 1.5, z1 - 1.5), Vector2(x1 - 1.5, z1 - 1.5)]:
		var t := _groupe("Mirador_%d_%d" % [int(coin.x), int(coin.y)], g)
		t.position = Vector3(coin.x, 0, coin.y)
		for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_boite(t, "Pied_%d_%d" % [d.x, d.y], Vector3(d.x * 1.2, 2.5, d.y * 1.2), Vector3(0.2, 5, 0.2), "bois")
		_boite(t, "Plateforme", Vector3(0, 5.1, 0), Vector3(3, 0.2, 3), "bois")
		_boite(t, "Toit", Vector3(0, 7, 0), Vector3(3.4, 0.15, 3.4), "toit")


func _arrivee() -> void:
	var g := _groupe("camp_arrival")
	_point(g, "spawn_arrival", Vector3(0, 0.1, 26), 0.0)
	_texte(g, "Bienvenue", Vector3(0, 3.6, 29.7), "STALAG 47-B", 96, 180.0)
	_batiment(g, "Accueil", Vector3(-8, 0, 21), 7, 5, 3, "e", true, "Accueil")
	_boite(g, "BureauKranz", Vector3(-9, 0.4, 21), Vector3(0.8, 0.8, 2.2), "bois_clair")
	_pnj(g, "npc_kranz", "Sgt Kranz", Vector3(-10, 0, 21), Color(0.32, 0.36, 0.3), -90.0)
	_lumiere(g, "LampeAccueil", Vector3(-8, 2.6, 21))
	# Tableau d'affectation (indice CL_BED), face au sud.
	_boite(g, "TableauAffectation", Vector3(4, 1.6, 19), Vector3(1.6, 1.1, 0.06), "tableau")
	_boite(g, "PiedTableauG", Vector3(3.3, 0.55, 19), Vector3(0.1, 1.1, 0.1), "bois")
	_boite(g, "PiedTableauD", Vector3(4.7, 0.55, 19), Vector3(0.1, 1.1, 0.1), "bois")
	_texte(g, "TexteTableau", Vector3(4, 1.95, 19.04), "AFFECTATIONS", 36)
	_interactif(g, "notice_assignment", "Lire le tableau d'affectation", Vector3(4, 1.6, 19.1), Vector3(1.7, 1.2, 0.4), "CL_BED")
	_pnj(g, "npc_enzo", "Enzo", Vector3(5.8, 0, 19.6), Color(0.55, 0.45, 0.35), 60.0)
	# Plan du camp (sans indice).
	_boite(g, "PlanDuCamp", Vector3(-2.5, 1.5, 24), Vector3(1.2, 0.9, 0.06), "bois_clair")
	_boite(g, "PiedPlan", Vector3(-2.5, 0.5, 24), Vector3(0.1, 1.0, 0.1), "bois")
	_texte(g, "TextePlan", Vector3(-2.5, 1.75, 24.04), "PLAN DU CAMP", 32)
	_interactif(g, "map_board", "Regarder le plan du camp", Vector3(-2.5, 1.5, 24.1), Vector3(1.3, 1.0, 0.4))


func _magasin() -> void:
	var g := _groupe("camp_store")
	_batiment(g, "Magasin", Vector3(17, 0, 10), 10, 7, 3.2, "o", true, "Magasin")
	_boite(g, "Comptoir", Vector3(16, 0.5, 10), Vector3(0.8, 1.0, 4.5), "bois_clair")
	_boite(g, "counter_form", Vector3(15.8, 1.03, 8.6), Vector3(0.3, 0.02, 0.4), "bois_clair", false)
	_boite(g, "Registre", Vector3(15.9, 1.04, 10.6), Vector3(0.35, 0.08, 0.45), "registre")
	_interactif(g, "registry_equipment", "Consulter le registre du magasin", Vector3(15.9, 1.1, 10.6), Vector3(0.6, 0.3, 0.7), "CL_PACK")
	_pnj(g, "npc_storekeeper", "Magasinier", Vector3(17.2, 0, 10), Color(0.45, 0.42, 0.38), 90.0)
	for i in 3:
		_boite(g, "Etagere_%d" % i, Vector3(21.3, 1.0 + i * 0.55, 10), Vector3(0.5, 0.06, 5.5), "bois")
	_boite(g, "MontantEtagere", Vector3(21.3, 1.1, 7.3), Vector3(0.5, 2.2, 0.08), "bois")
	_boite(g, "crate_P3", Vector3(19.5, 0.35, 12.3), Vector3(0.9, 0.7, 0.7), "bois_clair")
	_texte(g, "EtiquetteP3", Vector3(19.5, 0.45, 11.94), "P-3", 40, 180.0)
	_lumiere(g, "LampeMagasin", Vector3(17, 2.8, 10))


func _cour() -> void:
	var g := _groupe("camp_cour")
	_boite(g, "Mat", Vector3(0, 4, 4), Vector3(0.15, 8, 0.15), "bois")
	_boite(g, "SocleMat", Vector3(0, 0.2, 4), Vector3(1.2, 0.4, 1.2), "pierre")
	_boite(g, "bench_wait", Vector3(7, 0.25, 3), Vector3(2, 0.5, 0.5), "bois")
	_boite(g, "Puits", Vector3(-4, 0.45, 6), Vector3(1.6, 0.9, 1.6), "pierre")
	_pnj(g, "npc_pappel", "Cpl Pappel", Vector3(3, 0, 8), Color(0.3, 0.33, 0.28), 200.0)


func _baraquement_06() -> void:
	var g := _groupe("barracks_06")
	var c := Vector3(-16, 0, 2)
	_batiment(g, "Baraquement6", c, 16, 7, 3, "e", true, "Baraquement 6")
	_lumiere(g, "LampeB6_1", c + Vector3(-4, 2.6, 0))
	_lumiere(g, "LampeB6_2", c + Vector3(3, 2.6, 0))
	# Lits superposés le long des murs nord et sud. Le lit 6-2 est celui de Jules.
	var lits := [["bed_6_1", -5.5, -1], ["bed_6_2", -2.5, -1], ["bed_6_3", 0.5, -1], ["bed_6_4", -5.5, 1], ["bed_6_5", -2.5, 1], ["bed_6_6", 0.5, 1]]
	for lit in lits:
		var z: float = lit[2] * 2.6
		var p: Vector3 = c + Vector3(lit[1], 0, z)
		var ng := _groupe(lit[0], g)
		ng.position = p
		_boite(ng, "Bas", Vector3(0, 0.45, 0), Vector3(2.0, 0.12, 0.9), "bois")
		_boite(ng, "MatelasBas", Vector3(0, 0.56, 0), Vector3(1.9, 0.1, 0.8), "couverture")
		_boite(ng, "Haut", Vector3(0, 1.55, 0), Vector3(2.0, 0.12, 0.9), "bois")
		_boite(ng, "MatelasHaut", Vector3(0, 1.66, 0), Vector3(1.9, 0.1, 0.8), "couverture")
		for dx in [-0.95, 0.95]:
			for dz in [-0.4, 0.4]:
				_boite(ng, "Montant_%d_%d" % [int(dx * 10), int(dz * 10)], Vector3(dx, 0.95, dz), Vector3(0.08, 1.9, 0.08), "bois")
		var face: float = -lit[2] * 0.47
		_texte(ng, "Plaque", Vector3(0.95, 1.05, face), String(lit[0]).trim_prefix("bed_").replace("_", "-"), 40, 0.0 if lit[2] < 0 else 180.0)
	# Casiers le long du mur ouest. K-12 donne l'indice CL_LOCKER.
	var noms_casiers := ["K-10", "K-11", "K-12", "K-13"]
	for i in noms_casiers.size():
		var z := -1.8 + i * 1.2
		var p := c + Vector3(-7.4, 0.9, z)
		var id: String = "locker_" + String(noms_casiers[i]).replace("-", "")
		_boite(g, id, p, Vector3(0.5, 1.8, 0.6), "metal")
		_texte(g, "Plaque_" + id, p + Vector3(0.26, 0.5, 0), noms_casiers[i], 36, 90.0)
		if noms_casiers[i] == "K-12":
			_interactif(g, "locker_K12", "Examiner la plaque du casier K-12", p + Vector3(0.1, 0, 0), Vector3(0.7, 1.9, 0.7), "CL_LOCKER")
	# Table commune et bancs.
	_boite(g, "Table", c + Vector3(4.5, 0.75, 0), Vector3(2.4, 0.08, 1.0), "bois_clair")
	_boite(g, "PiedTable", c + Vector3(4.5, 0.37, 0), Vector3(2.0, 0.74, 0.1), "bois")
	_boite(g, "BancN", c + Vector3(4.5, 0.25, -0.9), Vector3(2.2, 0.5, 0.35), "bois")
	_boite(g, "BancS", c + Vector3(4.5, 0.25, 0.9), Vector3(2.2, 0.5, 0.35), "bois")
	_boite(g, "Poele", c + Vector3(1.8, 0.5, 0), Vector3(0.7, 1.0, 0.7), "metal")
	# Meuble pivotant (entrée future de La Taupinière, M02) : décor seulement.
	_boite(g, "cabinet_pivot", c + Vector3(-7.3, 1.1, 2.6), Vector3(0.6, 2.2, 1.4), "bois_clair")
	_pnj(g, "npc_olek", "Olek", c + Vector3(4.5, 0, -1.6), Color(0.35, 0.4, 0.5), 180.0)
	_pnj(g, "npc_ada", "Ada", c + Vector3(6.2, 0, 1.2), Color(0.5, 0.38, 0.42), -60.0)
	_point(g, "spawn_barracks_06", c + Vector3(6.5, 0.1, 0), 90.0)


func _batiments_fermes() -> void:
	var g := _groupe("batiments_fermes")
	_batiment(g, "Baraquement5", Vector3(-16, 0, -10), 16, 7, 3, "e", false, "Baraquement 5")
	_batiment(g, "Baraquement7", Vector3(-16, 0, 14), 16, 7, 3, "e", false, "Baraquement 7")
	_batiment(g, "Administration", Vector3(4, 0, -20), 16, 8, 3.6, "s", false, "Administration")
	_batiment(g, "Cuisine", Vector3(18, 0, -6), 10, 7, 3, "o", false, "Cuisine")
	_batiment(g, "Atelier", Vector3(18, 0, 22), 9, 6, 3, "o", false, "Atelier")
