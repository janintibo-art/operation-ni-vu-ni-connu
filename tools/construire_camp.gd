extends SceneTree
## Génère le camp du chapitre 1 : scenes/camp/camp_c01.tscn.
## Usage : godot --headless --path . -s tools/construire_camp.gd
## ATTENTION : relancer ce script écrase la scène. Pour retoucher le camp,
## modifier ce script puis le relancer (pas la scène à la main).
##
## Repères : nord = -Z. Unités en mètres. Portes 1,2 x 2,2 m.
## Identifiants stables : docs/conception/06_Chapitre_01_implementation.md.
## Aucun asset externe : matériaux procéduraux (shaders/) et formes simples.

const SORTIE := "res://scenes/camp/camp_c01.tscn"
const GRAINE := 47

var SCRIPT_NIVEAU: Script
var SCRIPT_INTERACTIF: Script
var racine: Node3D
var mats := {}
var hasard := RandomNumberGenerator.new()


func _initialize() -> void:
	# Chargés ici et non en preload : les autoloads (Jeu) ne sont connus qu'à l'exécution.
	SCRIPT_NIVEAU = load("res://scripts/niveau.gd")
	SCRIPT_INTERACTIF = load("res://scripts/interaction/interactif.gd")
	hasard.seed = GRAINE
	_materiaux()
	racine = Node3D.new()
	racine.name = "CampC01"
	racine.set_script(SCRIPT_NIVEAU)
	racine.set("point_depart_defaut", "spawn_arrival")
	_ambiance()
	_vallee()
	_enceinte()
	_arrivee()
	_magasin()
	_cour()
	_baraquement_06()
	_batiments_fermes()
	_accessoires()
	_proprietaire(racine)
	var paquet := PackedScene.new()
	var err := paquet.pack(racine)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(SORTIE.get_base_dir())
		err = ResourceSaver.save(paquet, SORTIE)
	print("Camp généré : ", SORTIE, " -> ", error_string(err))
	racine.free()
	quit(0 if err == OK else 1)


# --- Matériaux --------------------------------------------------------------

func _materiaux() -> void:
	var couleurs := {
		"bois": Color(0.36, 0.27, 0.19), "bois_clair": Color(0.58, 0.47, 0.33),
		"bois_sombre": Color(0.24, 0.18, 0.13), "pierre": Color(0.5, 0.49, 0.45),
		"cloture": Color(0.3, 0.27, 0.22), "fil": Color(0.22, 0.22, 0.22),
		"metal": Color(0.38, 0.42, 0.44), "tableau": Color(0.2, 0.3, 0.21),
		"registre": Color(0.45, 0.28, 0.15), "porte_fermee": Color(0.28, 0.17, 0.11),
		"couverture": Color(0.36, 0.38, 0.28), "linge_blanc": Color(0.85, 0.83, 0.76),
		"linge_gris": Color(0.55, 0.56, 0.52), "chemin": Color(0.47, 0.41, 0.32),
		"colline": Color(0.32, 0.38, 0.3), "montagne": Color(0.38, 0.43, 0.46),
		"tronc": Color(0.28, 0.2, 0.14), "sapin": Color(0.17, 0.27, 0.19),
		"tole": Color(0.3, 0.32, 0.33), "papier": Color(0.86, 0.82, 0.7),
	}
	for nom in couleurs:
		var m := StandardMaterial3D.new()
		m.albedo_color = couleurs[nom]
		m.roughness = 0.9
		mats[nom] = m
	var flaque := StandardMaterial3D.new()
	flaque.albedo_color = Color(0.2, 0.17, 0.13)
	flaque.roughness = 0.08
	flaque.metallic_specular = 0.8
	mats["flaque"] = flaque
	var ampoule := StandardMaterial3D.new()
	ampoule.albedo_color = Color(1.0, 0.85, 0.55)
	ampoule.emission_enabled = true
	ampoule.emission = Color(1.0, 0.75, 0.4)
	ampoule.emission_energy_multiplier = 3.0
	mats["ampoule"] = ampoule
	mats["planches"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.43, 0.34, 0.25)})
	mats["planches_sombres"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.33, 0.27, 0.21)})
	mats["planches_admin"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.47, 0.44, 0.36), "usure": 0.2})
	mats["plancher"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.5, 0.4, 0.29), "variation": 0.3})
	mats["toit"] = _shader("res://shaders/toit.gdshader", {})
	mats["sol"] = _shader("res://shaders/sol.gdshader", {})


func _shader(chemin: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(chemin)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


# --- Outils -----------------------------------------------------------------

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


## Maille simple sans collision (décor léger, moins coûteux que le CSG).
func _deco(parent: Node, nom: String, mesh: Mesh, pos: Vector3, mat: String, rot_deg := Vector3.ZERO, echelle := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = echelle
	mi.material_override = mats[mat]
	parent.add_child(mi)
	return mi


func _pave(taille: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = taille
	return m


func _cyl(rayon_haut: float, rayon_bas: float, hauteur: float, segments := 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rayon_haut
	m.bottom_radius = rayon_bas
	m.height = hauteur
	m.radial_segments = segments
	return m


func _solide(parent: Node, nom: String, pos: Vector3, taille: Vector3) -> void:
	var s := StaticBody3D.new()
	s.name = nom
	s.position = pos
	var c := CollisionShape3D.new()
	c.name = "Forme"
	var f := BoxShape3D.new()
	f.size = taille
	c.shape = f
	s.add_child(c)
	parent.add_child(s)


func _texte(parent: Node, nom: String, pos: Vector3, texte: String, taille := 48, rot_y := 0.0, couleur := Color(0.95, 0.92, 0.8)) -> Label3D:
	var l := Label3D.new()
	l.name = nom
	l.position = pos
	l.rotation.y = deg_to_rad(rot_y)
	l.text = texte
	l.font_size = taille
	l.pixel_size = 0.004
	l.modulate = couleur
	l.outline_size = 8
	parent.add_child(l)
	return l


func _interactif(parent: Node, id_entite: String, libelle: String, pos: Vector3, zone: Vector3, id_indice := "", id_action := "examiner", nom := "") -> Area3D:
	var a := Area3D.new()
	a.name = id_entite if nom == "" else nom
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


var _profils := {}


func _pnj(parent: Node, id: String, profil: String, pos: Vector3, lacet_deg := 0.0) -> void:
	if _profils.is_empty():
		_profils = FabriquePersonnage.profils()
	var donnees: Dictionary = _profils.get(profil, {"nom": profil})
	var p := FabriquePersonnage.construire(id, donnees)
	p.position = pos
	p.rotation.y = deg_to_rad(lacet_deg)
	parent.add_child(p)
	# Zone « Parler » : le joueur vise le personnage et appuie sur E / A / gâchette.
	_interactif(p, id, "Parler à " + String(donnees.get("nom", profil)), Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.9), "", "parler", "Parler")


## Lampe de plafond : abat-jour, ampoule lumineuse et lumière chaude.
func _lampe(parent: Node, nom: String, pos: Vector3, portee := 9.0) -> void:
	var g := _groupe(nom, parent)
	g.position = pos
	_deco(g, "Fil", _cyl(0.005, 0.005, 0.3), Vector3(0, 0.15, 0), "fil")
	_deco(g, "AbatJour", _cyl(0.05, 0.2, 0.12, 16), Vector3(0, -0.04, 0), "tole")
	var s := SphereMesh.new()
	s.radius = 0.05
	s.height = 0.1
	_deco(g, "Ampoule", s, Vector3(0, -0.1, 0), "ampoule")
	var o := OmniLight3D.new()
	o.name = "Lumiere"
	o.position = Vector3(0, -0.2, 0)
	o.light_color = Color(1.0, 0.78, 0.5)
	o.light_energy = 1.5
	o.omni_range = portee
	o.shadow_enabled = false
	g.add_child(o)


## Bâtiment en planches : soubassement en pierre, toit à deux pentes avec
## pignons, plancher, cadres de fenêtres, porte ouverte ou fermée, enseigne.
## cote_porte : "n", "s", "e" ou "o". decalage : position de la porte le long du mur.
func _batiment(parent: Node, nom: String, centre: Vector3, l: float, p: float, h: float, cote_porte: String, porte_ouverte: bool, enseigne: String, decalage := 0.0, mat_murs := "planches", cheminee := false) -> CSGCombiner3D:
	var comb := CSGCombiner3D.new()
	comb.name = nom
	comb.position = centre
	comb.use_collision = true
	parent.add_child(comb)
	var ext := CSGBox3D.new()
	ext.name = "Murs"
	ext.size = Vector3(l, h + 0.3, p)
	ext.position.y = (h + 0.3) / 2.0
	ext.material = mats[mat_murs]
	comb.add_child(ext)
	var socle := CSGBox3D.new()
	socle.name = "Soubassement"
	socle.size = Vector3(l + 0.16, 0.4, p + 0.16)
	socle.position.y = 0.2
	socle.material = mats["pierre"]
	comb.add_child(socle)
	var inter := CSGBox3D.new()
	inter.name = "Interieur"
	inter.operation = CSGShape3D.OPERATION_SUBTRACTION
	inter.size = Vector3(l - 0.5, h, p - 0.5)
	inter.position.y = h / 2.0 - 0.01
	inter.material = mats[mat_murs]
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
	porte.material = mats["bois_sombre"]
	comb.add_child(porte)
	var dir := (pos_porte * Vector3(1, 0, 1)).normalized()
	var deco := _groupe(nom + "_decor", parent)
	deco.position = centre
	# Fenêtres sur les grands côtés : ouverture, cadre, appui et volets.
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
			f.material = mats["bois_sombre"]
			comb.add_child(f)
			var s: float = signf(z)
			var zf: float = z + s * 0.27
			_deco(deco, "CadreH_%d_%s" % [i, f.name], _pave(Vector3(1.04, 0.07, 0.05)), Vector3(x, 2.07, zf), "bois_clair")
			_deco(deco, "Appui_%d_%s" % [i, f.name], _pave(Vector3(1.1, 0.06, 0.14)), Vector3(x, 1.33, zf), "bois_clair")
			for cote in [-1.0, 1.0]:
				_deco(deco, "CadreV_%d_%s_%d" % [i, f.name, int(cote)], _pave(Vector3(0.07, 0.76, 0.05)), Vector3(x + cote * 0.485, 1.7, zf), "bois_clair")
				_deco(deco, "Volet_%d_%s_%d" % [i, f.name, int(cote)], _pave(Vector3(0.45, 0.72, 0.03)), Vector3(x + cote * 0.75, 1.7, zf + s * 0.01), "planches_sombres")
	# Plancher intérieur (visuel).
	_deco(deco, "Plancher", _pave(Vector3(l - 0.52, 0.02, p - 0.52)), Vector3(0, 0.01, 0), "plancher")
	# Toit à deux pentes (faîtage le long du grand côté) et pignons.
	var pente := deg_to_rad(28.0)
	var demi := p / 2.0 + 0.45
	var longueur := demi / cos(pente)
	var haut_mur := h + 0.3
	var montee := demi * tan(pente)
	for cote in [-1.0, 1.0]:
		var pan := _deco(deco, "PanToit_%d" % int(cote), _pave(Vector3(l + 0.7, 0.1, longueur)), Vector3(0, haut_mur + montee / 2.0 - 0.02, cote * demi / 2.0), "toit")
		pan.rotation.x = cote * pente
	for cote in [-1.0, 1.0]:
		var pig := CSGPolygon3D.new()
		pig.name = "Pignon_%d" % int(cote)
		var m := (p / 2.0) * tan(pente)
		pig.polygon = PackedVector2Array([Vector2(-p / 2.0, 0), Vector2(p / 2.0, 0), Vector2(0, m)])
		pig.depth = 0.2
		pig.material = mats[mat_murs]
		pig.rotation.y = deg_to_rad(90.0)
		pig.position = Vector3(cote * (l / 2.0 - 0.1) + 0.1, haut_mur - 0.01, 0)
		deco.add_child(pig)
	_deco(deco, "Faitage", _pave(Vector3(l + 0.75, 0.12, 0.16)), Vector3(0, haut_mur + montee + 0.02, 0), "bois_sombre")
	if cheminee:
		_deco(deco, "Cheminee", _cyl(0.1, 0.1, 1.6), Vector3(l * 0.15, haut_mur + montee, -0.8), "tole")
		_deco(deco, "ChapeauCheminee", _cyl(0.0, 0.2, 0.15), Vector3(l * 0.15, haut_mur + montee + 0.85, -0.8), "tole")
	# Cadre de porte et enseigne.
	var lat := Vector3(-dir.z, 0, dir.x)
	for cote in [-1.0, 1.0]:
		_deco(deco, "Chambranle_%d" % int(cote), _pave(Vector3(0.08, 2.3, 0.08)), pos_porte + dir * 0.27 + lat * cote * 0.64 + Vector3(0, 0.05, 0), "bois_clair")
	var linteau := _deco(deco, "Linteau", _pave(Vector3(1.4, 0.1, 0.1)), pos_porte + dir * 0.27 + Vector3(0, 1.16, 0), "bois_clair")
	linteau.rotation.y = deg_to_rad(rot)
	var planche := _deco(deco, "PlancheEnseigne", _pave(Vector3(minf(2.6, l * 0.6), 0.36, 0.04)), pos_porte + dir * 0.3 + Vector3(0, 1.5, 0), "bois_sombre")
	planche.rotation.y = deg_to_rad(rot)
	_texte(deco, "Enseigne", pos_porte + dir * 0.33 + Vector3(0, 1.5, 0), enseigne, 52, rot)
	if porte_ouverte:
		# Battant ouvert contre le mur extérieur.
		var battant := _deco(deco, "BattantOuvert", _pave(Vector3(1.1, 2.1, 0.05)), pos_porte + dir * 0.3 + lat * 1.2 + Vector3(0, -0.05, 0), "planches_sombres")
		battant.rotation.y = deg_to_rad(rot)
	else:
		var b := _boite(comb, "PorteFermee", pos_porte - dir * 0.05, Vector3(1.2, 2.2, 0.08) if cote_porte in ["n", "s"] else Vector3(0.08, 2.2, 1.2), "porte_fermee")
		b.use_collision = true
		var zone := Vector3(1.4, 2.3, 0.5) if cote_porte in ["n", "s"] else Vector3(0.5, 2.3, 1.4)
		_interactif(comb, "porte_" + nom.to_lower(), "Porte fermée : " + enseigne + " (pas encore accessible)", pos_porte + dir * 0.15, zone, "", "porte_fermee")
	return comb


func _proprietaire(n: Node) -> void:
	for c in n.get_children():
		c.owner = racine
		# Scène instanciée (modèle GLB) : ses nœuds internes restent à elle.
		if c.scene_file_path.is_empty():
			_proprietaire(c)


# --- Ambiance et vallée -----------------------------------------------------

func _ambiance() -> void:
	var env := WorldEnvironment.new()
	env.name = "Environnement"
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var ciel := Sky.new()
	var mat_ciel := ProceduralSkyMaterial.new()
	mat_ciel.sky_top_color = Color(0.38, 0.5, 0.64)
	mat_ciel.sky_horizon_color = Color(0.74, 0.76, 0.74)
	mat_ciel.ground_bottom_color = Color(0.25, 0.27, 0.22)
	mat_ciel.ground_horizon_color = Color(0.62, 0.64, 0.6)
	mat_ciel.sun_angle_max = 20.0
	ciel.sky_material = mat_ciel
	e.sky = ciel
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 1.6
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.glow_bloom = 0.05
	e.fog_enabled = true
	e.fog_light_color = Color(0.6, 0.67, 0.75)
	e.fog_density = 0.0035
	e.fog_aerial_perspective = 0.6
	e.fog_sky_affect = 0.25
	e.adjustment_enabled = true
	e.adjustment_saturation = 0.9
	env.environment = e
	racine.add_child(env)
	var soleil := DirectionalLight3D.new()
	soleil.name = "Soleil"
	soleil.rotation_degrees = Vector3(-38, -40, 0)
	soleil.light_color = Color(1.0, 0.93, 0.82)
	soleil.light_energy = 1.25
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 90.0
	racine.add_child(soleil)


func _vallee() -> void:
	var g := _groupe("vallee")
	_boite(g, "Sol", Vector3(0, -0.5, 0), Vector3(400, 1, 400), "sol")
	_deco(g, "Route", _pave(Vector3(4.5, 0.02, 120)), Vector3(0, 0.01, 90), "chemin")
	_deco(g, "AlleeCentrale", _pave(Vector3(3.5, 0.02, 44)), Vector3(0, 0.01, 8), "chemin")
	_deco(g, "AlleeB6", _pave(Vector3(16, 0.02, 2.5)), Vector3(-6, 0.01, 2), "chemin")
	_deco(g, "AlleeMagasin", _pave(Vector3(10, 0.02, 2.5)), Vector3(7, 0.01, 10), "chemin")
	# Collines et montagnes lointaines, adoucies par la brume.
	for i in 14:
		var ang := TAU * i / 14.0 + hasard.randf_range(-0.15, 0.15)
		var dist := hasard.randf_range(170, 230)
		var r := hasard.randf_range(45, 80)
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 24
		s.rings = 12
		_deco(g, "Colline_%d" % i, s, Vector3(cos(ang) * dist, -r * 0.55, sin(ang) * dist), "colline", Vector3.ZERO, Vector3(1.4, hasard.randf_range(0.55, 0.8), 1.0))
	for i in 9:
		var ang := TAU * i / 9.0 + 0.3
		var dist := 340.0
		var r := hasard.randf_range(90, 140)
		var cone := _cyl(r * 0.15, r, r * 1.1, 10)
		_deco(g, "Montagne_%d" % i, cone, Vector3(cos(ang) * dist, r * 0.3, sin(ang) * dist), "montagne")
	_foret(g)


## Forêt de sapins autour du camp : construite au lancement par scripts/decor/foret.gd.
func _foret(parent: Node) -> void:
	var f := Node3D.new()
	f.name = "Foret"
	f.set_script(load("res://scripts/decor/foret.gd"))
	parent.add_child(f)


# --- Enceinte -----------------------------------------------------------------

func _enceinte() -> void:
	var g := _groupe("enceinte")
	var x0 := -32.0
	var x1 := 32.0
	var z0 := -28.0
	var z1 := 30.0
	var h := 2.8
	# Collisions invisibles (la clôture visible est en poteaux et fils).
	_solide(g, "BlocNord", Vector3(0, h / 2, z0), Vector3(x1 - x0, h, 0.3))
	_solide(g, "BlocOuest", Vector3(x0, h / 2, (z0 + z1) / 2), Vector3(0.3, h, z1 - z0))
	_solide(g, "BlocEst", Vector3(x1, h / 2, (z0 + z1) / 2), Vector3(0.3, h, z1 - z0))
	_solide(g, "BlocSudOuest", Vector3((x0 - 2.5) / 2, h / 2, z1), Vector3(-2.5 - x0, h, 0.3))
	_solide(g, "BlocSudEst", Vector3((x1 + 2.5) / 2, h / 2, z1), Vector3(x1 - 2.5, h, 0.3))
	var cotes := [
		[Vector3(x0, 0, z0), Vector3(x1, 0, z0)], [Vector3(x0, 0, z0), Vector3(x0, 0, z1)],
		[Vector3(x1, 0, z0), Vector3(x1, 0, z1)], [Vector3(x0, 0, z1), Vector3(-2.5, 0, z1)],
		[Vector3(2.5, 0, z1), Vector3(x1, 0, z1)],
	]
	var poteau := _cyl(0.07, 0.08, h + 0.2, 6)
	var n_cote := 0
	for c in cotes:
		var a: Vector3 = c[0]
		var b: Vector3 = c[1]
		var longueur := a.distance_to(b)
		var n := int(ceil(longueur / 3.0))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			_deco(g, "Poteau_%d_%d" % [n_cote, i], poteau, p + Vector3(0, (h + 0.2) / 2.0, 0), "cloture")
		var milieu := (a + b) / 2.0
		var horizontal := absf(b.x - a.x) > absf(b.z - a.z)
		for f in 6:
			var taille := Vector3(longueur, 0.015, 0.015) if horizontal else Vector3(0.015, 0.015, longueur)
			_deco(g, "Fil_%d_%d" % [n_cote, f], _pave(taille), milieu + Vector3(0, 0.35 + f * 0.42, 0), "fil")
		n_cote += 1
	# Portail en bois cerclé de fil, gardé.
	var portail := _groupe("Portail", g)
	portail.position = Vector3(0, 0, z1)
	for cote in [-1.0, 1.0]:
		_deco(portail, "Pilier_%d" % int(cote), _pave(Vector3(0.35, 3.6, 0.35)), Vector3(cote * 2.6, 1.8, 0), "bois_sombre")
		var vantail := _deco(portail, "Vantail_%d" % int(cote), _pave(Vector3(2.4, 2.6, 0.08)), Vector3(cote * 1.25, 1.45, 0), "planches_sombres")
		var traverse := _deco(portail, "Echarpe_%d" % int(cote), _pave(Vector3(3.3, 0.12, 0.1)), Vector3(cote * 1.25, 1.45, -0.07), "bois")
		traverse.rotation.z = cote * deg_to_rad(45)
		vantail.name = "Vantail_%d" % int(cote)
	_deco(portail, "Fronton", _pave(Vector3(5.6, 0.35, 0.3)), Vector3(0, 3.55, 0), "bois_sombre")
	_texte(portail, "Bienvenue", Vector3(0, 3.55, -0.17), "STALAG 47-B", 90, 180.0)
	_solide(portail, "BlocPortail", Vector3(0, 1.6, 0), Vector3(5, 3.2, 0.3))
	_interactif(g, "gate_main", "Portail principal : gardé et fermé", Vector3(0, 1.5, z1 - 0.3), Vector3(5, 3, 0.6), "", "porte_fermee")
	for coin in [Vector2(x0 + 1.5, z0 + 1.5), Vector2(x1 - 1.5, z0 + 1.5), Vector2(x0 + 1.5, z1 - 1.5), Vector2(x1 - 1.5, z1 - 1.5)]:
		_mirador(g, "Mirador_%d_%d" % [int(coin.x), int(coin.y)], Vector3(coin.x, 0, coin.y))


func _mirador(parent: Node, nom: String, pos: Vector3) -> void:
	var t := _groupe(nom, parent)
	t.position = pos
	for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_boite(t, "Pied_%d_%d" % [d.x, d.y], Vector3(d.x * 1.2, 2.5, d.y * 1.2), Vector3(0.2, 5, 0.2), "bois")
	for i in 4:
		var bras := _deco(t, "Croisillon_%d" % i, _pave(Vector3(3.3, 0.1, 0.08)), Vector3(0, 2.4, 0), "bois")
		bras.rotation.y = deg_to_rad(90 * i)
		bras.position = Vector3(1.2 * sin(deg_to_rad(90 * i)), 2.4, 1.2 * cos(deg_to_rad(90 * i)))
		bras.rotation.z = deg_to_rad(40)
	_deco(t, "Plateforme", _pave(Vector3(3.1, 0.2, 3.1)), Vector3(0, 5.1, 0), "planches_sombres")
	for i in 4:
		var garde := _deco(t, "Garde_corps_%d" % i, _pave(Vector3(3.1, 1.0, 0.06)), Vector3(0, 5.7, 0), "planches")
		garde.rotation.y = deg_to_rad(90 * i)
		garde.position = Vector3(1.52 * sin(deg_to_rad(90 * i)), 5.7, 1.52 * cos(deg_to_rad(90 * i)))
	for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_deco(t, "Poteau_%d_%d" % [d.x, d.y], _pave(Vector3(0.12, 1.8, 0.12)), Vector3(d.x * 1.45, 6.1, d.y * 1.45), "bois")
	_deco(t, "Toit", _cyl(0.1, 2.5, 1.0, 4), Vector3(0, 7.4, 0), "toit", Vector3(0, 45, 0))
	_deco(t, "Projecteur", _cyl(0.22, 0.18, 0.35), Vector3(1.0, 6.4, 1.0), "tole", Vector3(70, 0, 0))
	_deco(t, "Echelle", _pave(Vector3(0.5, 5.2, 0.05)), Vector3(0, 2.6, 1.35), "bois_clair", Vector3(-8, 0, 0))


# --- Secteurs -----------------------------------------------------------------

func _arrivee() -> void:
	var g := _groupe("camp_arrival")
	_point(g, "spawn_arrival", Vector3(0, 0.1, 26), 0.0)
	_batiment(g, "Accueil", Vector3(-8, 0, 21), 7, 5, 3, "e", true, "Accueil", 0.0, "planches_admin")
	_boite(g, "BureauKranz", Vector3(-9, 0.4, 21), Vector3(0.8, 0.8, 2.2), "bois_clair")
	_deco(g, "TamponKranz", _cyl(0.04, 0.04, 0.08), Vector3(-9.1, 0.84, 20.4), "bois_sombre")
	for i in 3:
		_deco(g, "PileFormulaires_%d" % i, _pave(Vector3(0.3, 0.04 + i * 0.03, 0.22)), Vector3(-9.1, 0.82 + i * 0.015, 21.2 + i * 0.3), "papier")
	_deco(g, "Classeur", _pave(Vector3(0.5, 1.4, 0.6)), Vector3(-11.1, 0.7, 19.2), "metal")
	_pnj(g, "npc_kranz", "kranz", Vector3(-10, 0, 21), -90.0)
	_lampe(g, "LampeAccueil", Vector3(-8, 2.9, 21))
	# Tableau d'affectation (indice CL_BED), face au sud.
	_boite(g, "TableauAffectation", Vector3(4, 1.6, 19), Vector3(1.6, 1.1, 0.06), "tableau")
	_deco(g, "CadreTableau", _pave(Vector3(1.72, 1.22, 0.04)), Vector3(4, 1.6, 18.96), "bois_sombre")
	_deco(g, "AuventTableau", _pave(Vector3(1.9, 0.06, 0.45)), Vector3(4, 2.25, 19.12), "toit", Vector3(-15, 0, 0))
	_boite(g, "PiedTableauG", Vector3(3.3, 0.55, 19), Vector3(0.1, 1.1, 0.1), "bois")
	_boite(g, "PiedTableauD", Vector3(4.7, 0.55, 19), Vector3(0.1, 1.1, 0.1), "bois")
	_texte(g, "TexteTableau", Vector3(4, 1.98, 19.04), "AFFECTATIONS", 36)
	for i in 6:
		_deco(g, "Feuille_%d" % i, _pave(Vector3(0.22, 0.3, 0.005)), Vector3(3.45 + (i % 3) * 0.55, 1.55 - (i / 3) * 0.38, 19.035), "papier")
	_interactif(g, "notice_assignment", "Lire le tableau d'affectation", Vector3(4, 1.6, 19.1), Vector3(1.7, 1.2, 0.4), "CL_BED")
	_pnj(g, "npc_enzo", "enzo", Vector3(5.8, 0, 19.6), 60.0)
	# Plan du camp (sans indice).
	_boite(g, "PlanDuCamp", Vector3(-2.5, 1.5, 24), Vector3(1.2, 0.9, 0.06), "bois_clair")
	_deco(g, "CartePlan", _pave(Vector3(1.0, 0.7, 0.005)), Vector3(-2.5, 1.45, 24.035), "papier")
	_boite(g, "PiedPlan", Vector3(-2.5, 0.5, 24), Vector3(0.1, 1.0, 0.1), "bois")
	_texte(g, "TextePlan", Vector3(-2.5, 1.86, 24.04), "PLAN DU CAMP", 30)
	_interactif(g, "map_board", "Regarder le plan du camp", Vector3(-2.5, 1.5, 24.1), Vector3(1.3, 1.0, 0.4))
	# Guérite à l'intérieur du portail.
	_batiment(g, "Guerite", Vector3(5, 0, 27.3), 2.2, 2, 2.4, "o", true, "Garde", 0.0, "planches_sombres")


func _magasin() -> void:
	var g := _groupe("camp_store")
	_batiment(g, "Magasin", Vector3(17, 0, 10), 10, 7, 3.2, "o", true, "Magasin")
	_boite(g, "Comptoir", Vector3(16, 0.5, 10), Vector3(0.8, 1.0, 4.5), "bois_clair")
	_deco(g, "PlateauComptoir", _pave(Vector3(0.95, 0.05, 4.6)), Vector3(16, 1.02, 10), "bois")
	_boite(g, "counter_form", Vector3(15.8, 1.05, 8.6), Vector3(0.3, 0.02, 0.4), "papier", false)
	_interactif(g, "counter_form", "Remplir le formulaire de correction (P01)", Vector3(15.8, 1.1, 8.6), Vector3(0.6, 0.4, 0.7), "", "p01", "Formulaire")
	_point(g, "spawn_store", Vector3(10.5, 0.1, 10), -90.0)
	_boite(g, "Registre", Vector3(15.9, 1.08, 10.6), Vector3(0.35, 0.08, 0.45), "registre")
	_interactif(g, "registry_equipment", "Consulter le registre du magasin", Vector3(15.9, 1.1, 10.6), Vector3(0.6, 0.3, 0.7), "CL_PACK")
	_pnj(g, "npc_storekeeper", "magasinier", Vector3(17.2, 0, 10), 90.0)
	for i in 4:
		_boite(g, "Etagere_%d" % i, Vector3(21.3, 0.4 + i * 0.55, 10), Vector3(0.5, 0.06, 5.5), "bois")
		for j in 6:
			if hasard.randf() < 0.75:
				var t := Vector3(0.4, hasard.randf_range(0.2, 0.4), hasard.randf_range(0.3, 0.6))
				_deco(g, "Paquet_%d_%d" % [i, j], _pave(t), Vector3(21.3, 0.43 + i * 0.55 + t.y / 2.0, 7.8 + j * 0.85), "linge_gris" if hasard.randf() < 0.5 else "couverture")
	for z in [7.25, 12.75]:
		_boite(g, "MontantEtagere_%d" % int(z), Vector3(21.3, 1.1, z), Vector3(0.5, 2.2, 0.08), "bois")
	_boite(g, "crate_P3", Vector3(19.5, 0.35, 12.3), Vector3(0.9, 0.7, 0.7), "bois_clair")
	_texte(g, "EtiquetteP3", Vector3(19.5, 0.45, 11.94), "P-3", 40, 180.0)
	_lampe(g, "LampeMagasin", Vector3(17, 3.1, 10))


func _cour() -> void:
	var g := _groupe("camp_cour")
	_deco(g, "Mat", _cyl(0.07, 0.1, 8), Vector3(0, 4, 4), "bois")
	_boite(g, "SocleMat", Vector3(0, 0.2, 4), Vector3(1.2, 0.4, 1.2), "pierre")
	_boite(g, "bench_wait", Vector3(7, 0.25, 3), Vector3(2, 0.08, 0.5), "bois")
	for dx in [-0.8, 0.8]:
		_deco(g, "PiedBanc_%d" % int(dx * 10), _pave(Vector3(0.08, 0.42, 0.4)), Vector3(7 + dx, 0.21, 3), "bois_sombre")
	_boite(g, "Puits", Vector3(-4, 0.45, 6), Vector3(1.6, 0.9, 1.6), "pierre")
	for dx in [-0.7, 0.7]:
		_deco(g, "MontantPuits_%d" % int(dx * 10), _pave(Vector3(0.1, 1.4, 0.1)), Vector3(-4 + dx, 1.6, 6), "bois")
	_deco(g, "ToitPuits", _pave(Vector3(1.9, 0.06, 1.2)), Vector3(-4, 2.35, 6), "toit")
	_deco(g, "Abreuvoir", _pave(Vector3(2.2, 0.5, 0.5)), Vector3(-6.5, 0.25, 6), "bois_sombre")
	_pnj(g, "npc_pappel", "pappel", Vector3(3, 0, 8), 200.0)
	var oie := FabriquePersonnage.construire_oie("piston_oie")
	oie.position = Vector3(-3.2, 0, 7.6)
	oie.rotation.y = deg_to_rad(140)
	g.add_child(oie)


func _baraquement_06() -> void:
	var g := _groupe("barracks_06")
	var c := Vector3(-16, 0, 2)
	_batiment(g, "Baraquement6", c, 16, 7, 3, "e", true, "Baraquement 6", 0.0, "planches", true)
	_lampe(g, "LampeB6_1", c + Vector3(-4, 2.9, 0))
	_lampe(g, "LampeB6_2", c + Vector3(3, 2.9, 0))
	# Lits superposés le long des murs nord et sud. Le lit 6-2 est celui de Jules.
	var lits := [["bed_6_1", -5.5, -1], ["bed_6_2", -2.5, -1], ["bed_6_3", 0.5, -1], ["bed_6_4", -5.5, 1], ["bed_6_5", -2.5, 1], ["bed_6_6", 0.5, 1]]
	for lit in lits:
		var z: float = lit[2] * 2.6
		var p: Vector3 = c + Vector3(lit[1], 0, z)
		var ng := _groupe(lit[0], g)
		ng.position = p
		_boite(ng, "Bas", Vector3(0, 0.45, 0), Vector3(2.0, 0.12, 0.9), "bois")
		_deco(ng, "MatelasBas", _pave(Vector3(1.9, 0.12, 0.8)), Vector3(0, 0.57, 0), "couverture")
		_deco(ng, "OreillerBas", _pave(Vector3(0.4, 0.1, 0.6)), Vector3(-0.7, 0.67, 0), "linge_blanc")
		_boite(ng, "Haut", Vector3(0, 1.55, 0), Vector3(2.0, 0.12, 0.9), "bois")
		_deco(ng, "MatelasHaut", _pave(Vector3(1.9, 0.12, 0.8)), Vector3(0, 1.67, 0), "couverture")
		_deco(ng, "OreillerHaut", _pave(Vector3(0.4, 0.1, 0.6)), Vector3(-0.7, 1.77, 0), "linge_blanc")
		for dx in [-0.95, 0.95]:
			for dz in [-0.4, 0.4]:
				_boite(ng, "Montant_%d_%d" % [int(dx * 10), int(dz * 10)], Vector3(dx, 0.95, dz), Vector3(0.08, 1.9, 0.08), "bois")
		var face: float = -lit[2] * 0.47
		_deco(ng, "SupportPlaque", _pave(Vector3(0.26, 0.14, 0.02)), Vector3(0.95, 1.05, face - lit[2] * 0.005), "papier")
		_texte(ng, "Plaque", Vector3(0.95, 1.05, face - lit[2] * 0.02), String(lit[0]).trim_prefix("bed_").replace("_", "-"), 36, 0.0 if lit[2] < 0 else 180.0, Color(0.15, 0.12, 0.1))
	# Casiers le long du mur ouest. K-12 donne l'indice CL_LOCKER.
	var noms_casiers := ["K-10", "K-11", "K-12", "K-13"]
	for i in noms_casiers.size():
		var z := -1.8 + i * 1.2
		var p := c + Vector3(-7.4, 0.9, z)
		var id: String = "locker_" + String(noms_casiers[i]).replace("-", "")
		_boite(g, "Casier_" + noms_casiers[i], p, Vector3(0.5, 1.8, 0.6), "metal")
		for j in 3:
			_deco(g, "Aeration_%d_%d" % [i, j], _pave(Vector3(0.01, 0.02, 0.3)), p + Vector3(0.255, 0.65 - j * 0.06, 0), "bois_sombre")
		_texte(g, "Plaque_" + id, p + Vector3(0.26, 0.3, 0), noms_casiers[i], 36, 90.0)
		if noms_casiers[i] == "K-12":
			_interactif(g, "locker_K12", "Examiner la plaque du casier K-12", p + Vector3(0.1, 0, 0), Vector3(0.7, 1.9, 0.7), "CL_LOCKER")
	# Table commune, bancs, poêle et objets du quotidien.
	_boite(g, "Table", c + Vector3(4.5, 0.75, 0), Vector3(2.4, 0.08, 1.0), "bois_clair")
	_boite(g, "PiedTable", c + Vector3(4.5, 0.37, 0), Vector3(2.0, 0.74, 0.1), "bois")
	_boite(g, "BancN", c + Vector3(4.5, 0.25, -0.9), Vector3(2.2, 0.5, 0.35), "bois")
	_boite(g, "BancS", c + Vector3(4.5, 0.25, 0.9), Vector3(2.2, 0.5, 0.35), "bois")
	for i in 4:
		_deco(g, "Gamelle_%d" % i, _cyl(0.07, 0.06, 0.06), c + Vector3(3.7 + i * 0.5, 0.82, 0.2 - (i % 2) * 0.4), "tole")
	_deco(g, "JeuDeCartes", _pave(Vector3(0.09, 0.02, 0.06)), c + Vector3(4.9, 0.8, -0.1), "papier")
	_boite(g, "Poele", c + Vector3(1.8, 0.45, 0), Vector3(0.6, 0.9, 0.6), "metal")
	_deco(g, "TuyauPoele", _cyl(0.07, 0.07, 2.2), c + Vector3(1.8, 1.95, 0), "tole")
	_deco(g, "TasDeBois", _pave(Vector3(0.6, 0.35, 0.4)), c + Vector3(1.8, 0.18, 0.75), "bois")
	# Meuble pivotant (entrée future de La Taupinière, M02) : décor seulement.
	_boite(g, "cabinet_pivot", c + Vector3(-7.3, 1.1, 2.6), Vector3(0.6, 2.2, 1.4), "bois_clair")
	for i in 3:
		_deco(g, "RayonMeuble_%d" % i, _pave(Vector3(0.05, 0.03, 1.3)), c + Vector3(-6.98, 0.6 + i * 0.6, 2.6), "bois_sombre")
	_pnj(g, "npc_olek", "olek", c + Vector3(4.5, 0, -1.6), 180.0)
	_pnj(g, "npc_ada", "ada", c + Vector3(6.2, 0, 1.2), -60.0)
	_point(g, "spawn_barracks_06", c + Vector3(6.5, 0.1, 0), 90.0)
	# Lit 6-2 : poser le paquetage (M01.40).
	_interactif(g, "bed_6_2", "Poser le paquetage sur le lit 6-2", c + Vector3(-2.5, 0.7, -2.6), Vector3(2.0, 0.6, 0.9), "", "ranger", "Ranger_6_2")
	# Zone d'entrée du baraquement 6.
	var zone := Area3D.new()
	zone.name = "zone_barracks_06"
	zone.set_script(load("res://scripts/interaction/zone_jeu.gd"))
	zone.set("id_zone", "barracks_06")
	zone.position = c + Vector3(0, 1.2, 0)
	var cz := CollisionShape3D.new()
	cz.name = "Zone"
	var bz := BoxShape3D.new()
	bz.size = Vector3(15, 2.4, 6)
	cz.shape = bz
	zone.add_child(cz)
	g.add_child(zone)


func _batiments_fermes() -> void:
	var g := _groupe("batiments_fermes")
	_batiment(g, "Baraquement5", Vector3(-16, 0, -10), 16, 7, 3, "e", false, "Baraquement 5", 0.0, "planches", true)
	_batiment(g, "Baraquement7", Vector3(-16, 0, 14), 16, 7, 3, "e", false, "Baraquement 7", 0.0, "planches", true)
	_batiment(g, "Administration", Vector3(4, 0, -20), 16, 8, 3.6, "s", false, "Administration", 0.0, "planches_admin")
	_batiment(g, "Cuisine", Vector3(18, 0, -6), 10, 7, 3, "o", false, "Cuisine", 0.0, "planches", true)
	_batiment(g, "Atelier", Vector3(18, 0, 22), 9, 6, 3, "o", false, "Atelier", 0.0, "planches_sombres")


func _accessoires() -> void:
	var g := _groupe("accessoires")
	# Tonneaux et caisses près de la cuisine et du magasin.
	var tonneau := _cyl(0.3, 0.3, 0.9, 12)
	for i in 5:
		_deco(g, "Tonneau_%d" % i, tonneau, Vector3(12.2 + (i % 2) * 0.7, 0.45, -8.5 + i * 0.65), "bois")
	for i in 4:
		var t := Vector3(0.8, 0.6, 0.6)
		_boite(g, "Caisse_%d" % i, Vector3(11.6, 0.3 + (i / 2) * 0.6, 13.2 + (i % 2) * 0.8), t, "bois_clair")
	# Corde à linge entre le baraquement 6 et le 7.
	for x in [-20.0, -12.0]:
		_deco(g, "PoteauLinge_%d" % int(x), _cyl(0.05, 0.05, 2.2), Vector3(x, 1.1, 8.2), "bois")
	_deco(g, "CordeLinge", _pave(Vector3(8, 0.01, 0.01)), Vector3(-16, 2.05, 8.2), "fil")
	for i in 6:
		_deco(g, "Linge_%d" % i, _pave(Vector3(0.5, hasard.randf_range(0.5, 0.8), 0.01)), Vector3(-19.2 + i * 1.2, 1.7, 8.2), "linge_blanc" if i % 2 == 0 else "linge_gris")
	# Tas de bois contre le baraquement 6.
	var buche := _cyl(0.09, 0.09, 1.0, 8)
	for r in 3:
		for i in 6 - r:
			_deco(g, "Buche_%d_%d" % [r, i], buche, Vector3(-11, 0.1 + r * 0.17, -2.2 + i * 0.19 + r * 0.09), "bois", Vector3(0, 0, 90))
	# Flaques après la pluie.
	for p in [Vector3(1.5, 0.012, 12), Vector3(-5, 0.012, 15), Vector3(8, 0.012, 5), Vector3(-2, 0.012, -6)]:
		_deco(g, "Flaque_%d_%d" % [int(p.x), int(p.z)], _cyl(1.0, 1.0, 0.01, 16), p, "flaque", Vector3.ZERO, Vector3(hasard.randf_range(0.8, 1.6), 1, hasard.randf_range(0.6, 1.2)))
	# Lampadaires le long de l'allée centrale (éteints le jour).
	for z in [-10.0, 0.0, 12.0, 22.0]:
		_deco(g, "Lampadaire_%d" % int(z), _cyl(0.06, 0.08, 4.2), Vector3(-2.2, 2.1, z), "bois_sombre")
		_deco(g, "BrasLampadaire_%d" % int(z), _pave(Vector3(0.7, 0.06, 0.06)), Vector3(-1.9, 4.1, z), "bois_sombre")
		_deco(g, "Lanterne_%d" % int(z), _cyl(0.08, 0.2, 0.15, 12), Vector3(-1.6, 4.0, z), "tole")
	# Panneau d'avis près de l'administration (futur M03).
	_boite(g, "PanneauAvis", Vector3(-3, 1.5, -14), Vector3(2.4, 1.2, 0.08), "bois_sombre")
	for i in 3:
		_deco(g, "Avis_%d" % i, _pave(Vector3(0.5, 0.65, 0.005)), Vector3(-3.8 + i * 0.8, 1.5, -13.955), "papier")
	for dx in [-1.0, 1.0]:
		_boite(g, "PiedAvis_%d" % int(dx), Vector3(-3 + dx, 0.5, -14), Vector3(0.1, 1.0, 0.1), "bois")
	# Potager derrière le baraquement 7.
	for i in 4:
		_deco(g, "Sillon_%d" % i, _pave(Vector3(6, 0.15, 0.4)), Vector3(-16, 0.07, 19.5 + i * 0.9), "chemin")
		for j in 8:
			var s := SphereMesh.new()
			s.radius = 0.15
			s.height = 0.25
			_deco(g, "Plant_%d_%d" % [i, j], s, Vector3(-18.6 + j * 0.75, 0.2, 19.5 + i * 0.9), "sapin")
