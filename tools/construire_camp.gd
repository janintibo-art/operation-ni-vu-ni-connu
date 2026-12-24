extends SceneTree
## Génère le camp du chapitre 1 : scenes/camp/camp_c01.tscn.
## Usage : godot --headless --path . -s tools/construire_camp.gd
## ATTENTION : relancer ce script écrase la scène. Pour retoucher le camp,
## modifier ce script puis le relancer (pas la scène à la main).
##
## Repères : nord = -Z. Unités en mètres. Portes 1,2 x 2,2 m.
## Identifiants stables : docs/conception/06_Chapitre_01_implementation.md.
## Bâtiments : matériaux procéduraux (shaders/). Mobilier : modèles Blender de assets/objets/
## (tools/blender/creer_objets.py), posés par _objet() avec une collision en boîte.

const SORTIE := "res://scenes/camp/camp_c01.tscn"
const GRAINE := 47
## Couche de rendu de la Taupinière : ses lampes n'éclairent qu'elle, le soleil ne l'éclaire pas.
const COUCHE_BASE := 2
## Centre du baraquement 6 (les modèles du réduit, de l'escalier et de la salle y sont posés).
const CENTRE_B6 := Vector3(-16, 0, 2)
## Étagère pivotante (P02) : profondeur réduite (0,51 m) pour laisser un passage de 0,9 m une fois ouverte.
const ECHELLE_PROFONDEUR_MEUBLE := 0.85
const HAUTEURS_CADRANS := [1.60, 1.28, 0.96]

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
	_taupiniere()
	_batiments_fermes()
	_accessoires()
	_zone_avis()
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
	# Les formes simples qui restent (soubassements, murs bas…) prennent les textures des objets Blender,
	# projetées en triplanaire (1 répétition par mètre).
	var textures := {"pierre": "pierre", "bois": "bois_brut", "bois_clair": "bois_cire", "bois_sombre": "bois_sombre",
		"metal": "metal_peint", "tole": "tole", "papier": "papier", "porte_fermee": "bois_sombre",
		"registre": "cuir", "cloture": "bois_brut", "fil": "fonte"}
	for nom in textures:
		mats[nom] = _materiau_texture(textures[nom])
	var ampoule := StandardMaterial3D.new()
	ampoule.albedo_color = Color(1.0, 0.85, 0.55)
	ampoule.emission_enabled = true
	ampoule.emission = Color(1.0, 0.75, 0.4)
	ampoule.emission_energy_multiplier = 3.0
	mats["ampoule"] = ampoule
	# Silhouettes des places de l'inspection (M02.40) : l'objet en fantôme, sans lumière ni ombre.
	var fantome := StandardMaterial3D.new()
	fantome.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fantome.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fantome.albedo_color = Color(0.8, 0.9, 1.0, 0.22)
	mats["fantome"] = fantome
	mats["planches"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.43, 0.34, 0.25)})
	mats["planches_sombres"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.33, 0.27, 0.21)})
	mats["planches_admin"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.47, 0.44, 0.36), "usure": 0.2})
	mats["plancher"] = _shader("res://shaders/planches.gdshader", {"couleur": Color(0.5, 0.4, 0.29), "variation": 0.3})
	mats["toit"] = _shader("res://shaders/toit.gdshader", {})
	mats["sol"] = _materiau_sol()
	mats["relief"] = _shader("res://shaders/relief.gdshader", {})
	mats["flaque_eau"] = _shader("res://shaders/flaque.gdshader", {"boue_couleur": load(TEXTURES + "boue_couleur.jpg")})


const TEXTURES := "res://assets/objets/textures/"
## Chemins de gravier dessinés par le shader du sol : (centre x, centre z, demi-largeur, demi-longueur).
## Le premier, la route, a des ornières.
const CHEMINS: Array[Vector4] = [
	Vector4(0, 90, 2.25, 60), Vector4(0, 8, 1.75, 22), Vector4(-6, 2, 8, 1.25), Vector4(7, 10, 5, 1.25),
]


## Sol de la vallée (lot 6) : textures PBR de tools/blender/textures_objets.py mêlées par shaders/sol.gdshader.
func _materiau_sol() -> ShaderMaterial:
	var params := {"chemins": CHEMINS, "nombre_chemins": CHEMINS.size()}
	for id in ["herbe", "terre", "gravier", "boue"]:
		var fichier: String = "terre_battue" if id == "terre" else id
		params[id + "_couleur"] = load(TEXTURES + fichier + "_couleur.jpg")
		params[id + "_normale"] = load(TEXTURES + fichier + "_normale.jpg")
	params["boue_mr"] = load(TEXTURES + "boue_mr.jpg")
	return _shader("res://shaders/sol.gdshader", params)


func _materiau_texture(id: String) -> StandardMaterial3D:
	var base := "res://assets/objets/textures/" + id
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(base + "_couleur.jpg")
	m.roughness_texture = load(base + "_mr.jpg")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = m.roughness_texture
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = 1.0
	m.normal_enabled = true
	m.normal_texture = load(base + "_normale.jpg")
	m.uv1_triplanar = true
	return m


func _num(v: float) -> String:
	return (str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)).replace(".", "_")


func _nom_toit(l: float, p: float) -> String:
	return "toit_%sx%s" % [_num(l), _num(p)]


## Coque Blender des murs (tools/blender/creer_objets.py, BATIMENTS) : même nom des deux côtés.
func _nom_coque(l: float, p: float, h: float, cote_porte: String, mat_murs: String) -> String:
	return "coque_%sx%sx%s_%s_%s" % [_num(l), _num(p), _num(h), cote_porte, mat_murs]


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


## Objet modélisé dans Blender (assets/objets/<modele>.gltf) dans un groupe nommé, avec une
## collision en boîte facultative (taille et centre dans le repère du groupe, avant rotation).
func _objet(parent: Node, nom: String, modele: String, pos: Vector3, lacet_deg := 0.0, collision := Vector3.ZERO, echelle := Vector3.ONE) -> Node3D:
	var g := Node3D.new()
	g.name = nom
	g.position = pos
	g.rotation_degrees.y = lacet_deg
	parent.add_child(g)
	var m: Node3D = load("res://assets/objets/%s.gltf" % modele).instantiate()
	m.name = "Modele"
	m.scale = echelle
	g.add_child(m)
	if collision != Vector3.ZERO:
		var corps := StaticBody3D.new()
		corps.name = "Collision"
		var forme := CollisionShape3D.new()
		forme.name = "Forme"
		var boite := BoxShape3D.new()
		boite.size = collision
		forme.shape = boite
		forme.position = Vector3(0, collision.y / 2.0, 0)
		corps.add_child(forme)
		g.add_child(corps)
	return g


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


## trajet : points de passage (repère du parent) que le PNJ parcourt en boucle, en partant
## de pos ; caps : cap en degrés à prendre à chaque arrêt (NAN : celui de la marche).
func _pnj(parent: Node, id: String, profil: String, pos: Vector3, lacet_deg := 0.0, trajet: Array = [], caps: Array = []) -> void:
	if _profils.is_empty():
		_profils = FabriquePersonnage.profils()
	var donnees: Dictionary = _profils.get(profil, {"nom": profil})
	var p := FabriquePersonnage.construire(id, donnees)
	p.position = pos
	p.rotation.y = deg_to_rad(lacet_deg)
	parent.add_child(p)
	var vie := p.get_node_or_null("AnimationRepos") as AnimationRepos
	if vie and not trajet.is_empty():
		vie.trajet = PackedVector3Array([pos] + trajet)
		vie.caps_trajet = PackedFloat32Array([lacet_deg] + caps)
	# Ses pas quand il marche (trajet, poste, passage) : plancher sous un toit, gravier dehors.
	var pas := PasPnj.new()
	pas.name = "Pas"
	p.add_child(pas)
	# Zone « Parler » : le joueur vise le personnage et appuie sur E / A / gâchette.
	_interactif(p, id, "Parler à " + String(donnees.get("nom", profil)), Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.9), "", "parler", "Parler")


## Source d'ambiance en boucle posée dans le décor (BanqueSons.SOURCES) : on l'entend en s'approchant
## (0 dB à « unite » mètres, puis l'inverse de la distance, plus rien au-delà de « portee »).
func _source_son(parent: Node, nom: String, id: String, pos: Vector3, unite: float, portee: float) -> AudioStreamPlayer3D:
	var s := AudioStreamPlayer3D.new()
	s.name = nom
	s.stream = load(BanqueSons.chemin(id))
	s.bus = BanqueSons.BUS_AMBIANCE
	s.autoplay = true
	s.unit_size = unite
	s.max_db = 0.0
	s.max_distance = portee
	s.position = pos
	parent.add_child(s)
	return s


## Lampe de plafond : abat-jour, ampoule lumineuse et lumière chaude.
func _lampe(parent: Node, nom: String, pos: Vector3, portee := 9.0) -> OmniLight3D:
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
	return o


## Bâtiment en planches : soubassement en pierre, toit à deux pentes avec
## pignons, plancher, cadres de fenêtres, porte ouverte ou fermée, enseigne.
## cote_porte : "n", "s", "e" ou "o". decalage : position de la porte le long du mur.
## trou_plancher : trémie dans le plancher (x, z dans le repère du bâtiment), ex. l'escalier de la Taupinière.
func _batiment(parent: Node, nom: String, centre: Vector3, l: float, p: float, h: float, cote_porte: String, porte_ouverte: bool, enseigne: String, decalage := 0.0, mat_murs := "planches", cheminee := false, trou_plancher := Rect2()) -> CSGCombiner3D:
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
	# Murs visibles : coque Blender si elle existe. Le CSG reste, caché, pour les collisions.
	var coque := _nom_coque(l, p, h, cote_porte, mat_murs)
	var avec_coque := decalage == 0.0 and ResourceLoader.exists("res://assets/objets/%s.gltf" % coque)
	if avec_coque:
		comb.visible = false
		_objet(deco, "Coque", coque, Vector3.ZERO)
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
			_objet(deco, "Modele" + f.name, "fenetre", Vector3(x, 1.7, z), 0.0 if z > 0 else 180.0)
	# Plancher intérieur (visuel), en quatre morceaux autour d'une trémie s'il y en a une.
	var tout := Rect2(-(l - 0.52) / 2.0, -(p - 0.52) / 2.0, l - 0.52, p - 0.52)
	if trou_plancher.has_area():
		_plancher_troue(deco, tout, trou_plancher.intersection(tout))
	else:
		_deco(deco, "Plancher", _pave(Vector3(tout.size.x, 0.02, tout.size.y)), Vector3(0, 0.01, 0), "plancher")
	# Toit à deux pentes (faîtage le long du grand côté) et pignons.
	var pente := deg_to_rad(28.0)
	var demi := p / 2.0 + 0.45
	var longueur := demi / cos(pente)
	var haut_mur := h + 0.3
	var montee := demi * tan(pente)
	_objet(deco, "Toit", _nom_toit(l, p), Vector3(0, haut_mur, 0))
	for cote in ([] if avec_coque else [-1.0, 1.0]):
		var pig := CSGPolygon3D.new()
		pig.name = "Pignon_%d" % int(cote)
		var m := (p / 2.0) * tan(pente)
		pig.polygon = PackedVector2Array([Vector2(-p / 2.0, 0), Vector2(p / 2.0, 0), Vector2(0, m)])
		pig.depth = 0.2
		pig.material = mats[mat_murs]
		pig.rotation.y = deg_to_rad(90.0)
		pig.position = Vector3(cote * (l / 2.0 - 0.1) + 0.1, haut_mur - 0.01, 0)
		deco.add_child(pig)
	if cheminee:
		_objet(deco, "Cheminee", "cheminee", Vector3(l * 0.15, haut_mur + (demi - 0.8) * tan(pente) - 0.05, -0.8))
	# Cadre de porte et enseigne.
	var bas_porte := Vector3(pos_porte.x, 0, pos_porte.z)
	_objet(deco, "PorteModele", "porte_ouverte" if porte_ouverte else "porte_fermee", bas_porte + dir * 0.0, rot)
	var largeur_enseigne := minf(2.6, l * 0.6)
	_objet(deco, "PlancheEnseigne", "enseigne", pos_porte + dir * 0.3 + Vector3(0, 1.5, 0), rot, Vector3.ZERO, Vector3(largeur_enseigne / 2.6, 1, 1))
	_texte(deco, "Enseigne", pos_porte + dir * 0.335 + Vector3(0, 1.5, 0), enseigne, 52, rot)
	if not porte_ouverte:
		_solide(deco, "PorteFermee", pos_porte - dir * 0.05, Vector3(1.2, 2.2, 0.08) if cote_porte in ["n", "s"] else Vector3(0.08, 2.2, 1.2))
		var zone := Vector3(1.4, 2.3, 0.5) if cote_porte in ["n", "s"] else Vector3(0.5, 2.3, 1.4)
		_interactif(comb, "porte_" + nom.to_lower(), "Porte fermée : " + enseigne + " (pas encore accessible)", pos_porte + dir * 0.15, zone, "", "porte_fermee")
	return comb


func _plancher_troue(parent: Node, tout: Rect2, trou: Rect2) -> void:
	var morceaux := [
		Rect2(tout.position.x, tout.position.y, tout.size.x, trou.position.y - tout.position.y),
		Rect2(tout.position.x, trou.end.y, tout.size.x, tout.end.y - trou.end.y),
		Rect2(tout.position.x, trou.position.y, trou.position.x - tout.position.x, trou.size.y),
		Rect2(trou.end.x, trou.position.y, tout.end.x - trou.end.x, trou.size.y),
	]
	for i in morceaux.size():
		var r: Rect2 = morceaux[i]
		if r.size.x > 0.001 and r.size.y > 0.001:
			_deco(parent, "Plancher_%d" % i, _pave(Vector3(r.size.x, 0.02, r.size.y)), Vector3(r.get_center().x, 0.01, r.get_center().y), "plancher")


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
	soleil.light_cull_mask &= ~COUCHE_BASE
	racine.add_child(soleil)


func _vallee() -> void:
	var g := _groupe("vallee")
	# Le sol porte aussi la route et les allées (gravier, ornières) : voir _materiau_sol().
	_boite(g, "Sol", Vector3(0, -0.5, 0), Vector3(400, 1, 400), "sol")
	# Collines et montagnes lointaines (Blender, lot 6), adoucies par la brume.
	if ResourceLoader.exists("res://assets/objets/relief_lointain.gltf"):
		var relief := _objet(g, "Relief", "relief_lointain", Vector3.ZERO)
		_surcharger(relief, mats["relief"], false)
	else:
		_anciennes_collines(g)
	_foret(g)


## Formes simples d'avant le lot 6, si le modèle Blender du relief manque.
func _anciennes_collines(g: Node3D) -> void:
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


## Met le même matériau sur tous les maillages d'un objet (shaders du relief et des flaques).
## Le groupe reçoit scripts/decor/surcharge_materiau.gd, qui l'applique au lancement.
func _surcharger(n: Node, mat: Material, ombre := true) -> void:
	n.set_script(load("res://scripts/decor/surcharge_materiau.gd"))
	n.set("materiau", mat)
	n.set("ombre", ombre)


## Flaques après la pluie (Blender, lot 6) : dans la cour, devant les portes, dans les ornières de la route.
const FLAQUES := [
	["flaque_a", Vector3(1.5, 0, 12), 20.0], ["flaque_b", Vector3(-5, 0, 15), 75.0],
	["flaque_a", Vector3(8, 0, 5), -30.0], ["flaque_b", Vector3(-2, 0, -6), 10.0],
	["flaque_b", Vector3(-0.6, 0, 27.5), 0.0], ["flaque_a", Vector3(4.5, 0, -2), 110.0],
	["flaque_c", Vector3(0.8, 0, 36), 90.0], ["flaque_c", Vector3(-0.8, 0, 44), 88.0],
	["flaque_c", Vector3(0.8, 0, 57), 92.0], ["flaque_c", Vector3(-0.8, 0, 71), 90.0],
]


func _flaques(g: Node3D) -> void:
	if not ResourceLoader.exists("res://assets/objets/flaque_a.gltf"):
		return
	for f in FLAQUES:
		var p: Vector3 = f[1]
		var o := _objet(g, "Flaque_%d_%d" % [int(p.x), int(p.z)], f[0], p + Vector3(0, 0.006, 0), f[2])
		_surcharger(o, mats["flaque_eau"], false)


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
	# Tronçons Blender de 3 m (poteau + 6 fils + bavolet), bavolet toujours tourné vers l'intérieur.
	var centre_camp := Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0)
	var n_cote := 0
	for c in cotes:
		var a: Vector3 = c[0]
		var b: Vector3 = c[1]
		var d := (b - a).normalized()
		var lacet := atan2(-d.z, d.x)
		var interieur := Vector3(-sin(lacet), 0, -cos(lacet))
		if interieur.dot(centre_camp - (a + b) / 2.0) < 0.0:
			var t := a
			a = b
			b = t
			d = -d
			lacet = atan2(-d.z, d.x)
		var longueur := a.distance_to(b)
		var n := int(ceil(longueur / 3.0))
		var pas := longueur / n
		for i in n:
			_objet(g, "Cloture_%d_%d" % [n_cote, i], "cloture_troncon", a + d * (pas * i), rad_to_deg(lacet), Vector3.ZERO, Vector3(pas / 3.0, 1, 1))
		_objet(g, "PoteauFin_%d" % n_cote, "cloture_poteau", b, 0.0)
		n_cote += 1
	# Portail en bois cerclé de fil, gardé.
	var portail := _groupe("Portail", g)
	portail.position = Vector3(0, 0, z1)
	_objet(portail, "PortailModele", "portail", Vector3.ZERO, 0.0)
	_texte(portail, "Bienvenue", Vector3(0, 3.55, -0.17), "STALAG 47-B", 90, 180.0)
	_solide(portail, "BlocPortail", Vector3(0, 1.6, 0), Vector3(5, 3.2, 0.3))
	_interactif(g, "gate_main", "Portail principal : gardé et fermé", Vector3(0, 1.5, z1 - 0.3), Vector3(5, 3, 0.6), "", "porte_fermee")
	for coin in [Vector2(x0 + 1.5, z0 + 1.5), Vector2(x1 - 1.5, z0 + 1.5), Vector2(x0 + 1.5, z1 - 1.5), Vector2(x1 - 1.5, z1 - 1.5)]:
		_mirador(g, "Mirador_%d_%d" % [int(coin.x), int(coin.y)], Vector3(coin.x, 0, coin.y))


func _mirador(parent: Node, nom: String, pos: Vector3) -> void:
	# Échelle tournée vers l'intérieur du camp.
	_objet(parent, nom, "mirador", pos, 180.0 if pos.z < 0.0 else 0.0, Vector3(2.6, 8.0, 2.6))


# --- Secteurs -----------------------------------------------------------------

func _arrivee() -> void:
	var g := _groupe("camp_arrival")
	_point(g, "spawn_arrival", Vector3(0, 0.1, 26), 0.0)
	_batiment(g, "Accueil", Vector3(-8, 0, 21), 7, 5, 3, "e", true, "Accueil", 0.0, "planches_admin")
	_objet(g, "BureauKranz", "bureau", Vector3(-9, 0, 21), 90.0, Vector3(2.2, 0.8, 0.8))
	_objet(g, "TamponKranz", "tampon", Vector3(-9.1, 0.78, 20.4), 90.0)
	for i in 3:
		var h := 0.04 + i * 0.03
		_deco(g, "PileFormulaires_%d" % i, _pave(Vector3(0.3, h, 0.22)), Vector3(-9.1, 0.78 + h / 2.0, 21.2 + i * 0.3), "papier")
	_objet(g, "Classeur", "classeur", Vector3(-11.1, 0, 19.2), 90.0, Vector3(0.6, 1.4, 0.5))
	_pnj(g, "npc_kranz", "kranz", Vector3(-10, 0, 21), -90.0)
	_lampe(g, "LampeAccueil", Vector3(-8, 2.9, 21))
	# Tableau d'affectation (indice CL_BED), face au sud.
	_objet(g, "TableauAffectation", "tableau_affectation", Vector3(4, 0, 19), 0.0, Vector3(2.0, 2.3, 0.2))
	_texte(g, "TexteTableau", Vector3(4, 1.98, 19.03), "AFFECTATIONS", 36)
	for i in 6:
		_deco(g, "Feuille_%d" % i, _pave(Vector3(0.22, 0.3, 0.005)), Vector3(3.45 + (i % 3) * 0.55, 1.55 - (i / 3) * 0.38, 19.024), "papier")
	_interactif(g, "notice_assignment", "Lire le tableau d'affectation", Vector3(4, 1.6, 19.1), Vector3(1.7, 1.2, 0.4), "CL_BED")
	# Enzo fait les cent pas entre le tableau d'affectation et la cour.
	_pnj(g, "npc_enzo", "enzo", Vector3(5.8, 0, 19.6), 60.0,
		[Vector3(8.2, 0, 16.2), Vector3(6.0, 0, 12.6), Vector3(3.2, 0, 15.2)], [NAN, 150.0, NAN])
	# Plan du camp (sans indice).
	_objet(g, "PlanDuCamp", "plan_camp", Vector3(-2.5, 0, 24), 0.0, Vector3(1.5, 2.0, 0.2))
	_deco(g, "CartePlan", _pave(Vector3(1.0, 0.7, 0.005)), Vector3(-2.5, 1.45, 24.024), "papier")
	_texte(g, "TextePlan", Vector3(-2.5, 1.86, 24.03), "PLAN DU CAMP", 30)
	_interactif(g, "map_board", "Regarder le plan du camp", Vector3(-2.5, 1.5, 24.1), Vector3(1.3, 1.0, 0.4))
	# Guérite à l'intérieur du portail.
	_batiment(g, "Guerite", Vector3(5, 0, 27.3), 2.2, 2, 2.4, "o", true, "Garde", 0.0, "planches_sombres")


func _magasin() -> void:
	var g := _groupe("camp_store")
	_batiment(g, "Magasin", Vector3(17, 0, 10), 10, 7, 3.2, "o", true, "Magasin")
	_objet(g, "Comptoir", "comptoir", Vector3(16, 0, 10), -90.0, Vector3(4.6, 1.0, 0.95))
	_boite(g, "counter_form", Vector3(15.8, 1.01, 8.6), Vector3(0.3, 0.02, 0.4), "papier", false)
	_interactif(g, "counter_form", "Remplir le formulaire de correction (P01)", Vector3(15.8, 1.1, 8.6), Vector3(0.6, 0.4, 0.7), "", "p01", "Formulaire")
	_point(g, "spawn_store", Vector3(10.5, 0.1, 10), -90.0)
	_objet(g, "Registre", "registre", Vector3(15.9, 1.0, 10.6), 0.0)
	_interactif(g, "registry_equipment", "Consulter le registre du magasin", Vector3(15.9, 1.1, 10.6), Vector3(0.6, 0.3, 0.7), "CL_PACK")
	# Le magasinier va et vient entre son comptoir et les rayonnages.
	_pnj(g, "npc_storekeeper", "magasinier", Vector3(17.2, 0, 10), 90.0,
		[Vector3(20.3, 0, 8.2), Vector3(17.3, 0, 11.4)], [-90.0, 90.0])
	_objet(g, "Etagere", "etagere", Vector3(21.3, 0, 10), -90.0, Vector3(5.5, 2.2, 0.5))
	for i in 4:
		for j in 6:
			if hasard.randf() < 0.75:
				var e := Vector3(1.0, hasard.randf_range(0.8, 1.3), hasard.randf_range(0.9, 1.3))
				_objet(g, "Paquet_%d_%d" % [i, j], "paquetage", Vector3(21.3, 0.4125 + i * 0.55, 7.8 + j * 0.85), hasard.randf_range(-10.0, 10.0), Vector3.ZERO, e)
	_objet(g, "crate_P3", "caisse", Vector3(19.5, 0, 12.3), 0.0, Vector3(0.9, 0.7, 0.7), Vector3(1.125, 1.167, 1.167))
	_texte(g, "EtiquetteP3", Vector3(19.5, 0.45, 11.94), "P-3", 40, 180.0)
	_lampe(g, "LampeMagasin", Vector3(17, 3.1, 10))


func _cour() -> void:
	var g := _groupe("camp_cour")
	_objet(g, "Mat", "mat", Vector3(0, 0, 4), 0.0, Vector3(1.2, 2.0, 1.2))
	# La drisse qui tinte contre le mât, le drapeau qui claque.
	_source_son(g, "SonDrapeau", "amb_drapeau", Vector3(0, 4.0, 4), 3.0, 35.0)
	_objet(g, "BancCour", "banc", Vector3(7, 0, 3), 0.0, Vector3(2.2, 0.46, 0.35))
	_objet(g, "Puits", "puits", Vector3(-4, 0, 6), 0.0, Vector3(1.7, 0.95, 1.7))
	_objet(g, "Abreuvoir", "abreuvoir", Vector3(-6.5, 0, 6), 0.0, Vector3(2.2, 0.55, 0.6))
	_pnj(g, "npc_pappel", "pappel", Vector3(3, 0, 8), 200.0)
	var oie := FabriquePersonnage.construire_oie("piston_oie")
	oie.position = Vector3(-3.2, 0, 7.6)
	oie.rotation.y = deg_to_rad(140)
	g.add_child(oie)


func _baraquement_06() -> void:
	var g := _groupe("barracks_06")
	var c := CENTRE_B6
	# Trémie de l'escalier de la Taupinière dans le coin sud-ouest (repère du bâtiment).
	_batiment(g, "Baraquement6", c, 16, 7, 3, "e", true, "Baraquement 6", 0.0, "planches", true, Rect2(-7.65, 0.95, 1.3, 2.4))
	_lampe(g, "LampeB6_1", c + Vector3(-4, 2.9, 0))
	_lampe(g, "LampeB6_2", c + Vector3(3, 2.9, 0))
	# Lits superposés le long des murs nord et sud. Le lit 6-2 est celui de Jules. Au sud, la rangée
	# laisse la place au réduit et à l'étagère pivotante.
	var lits := [["bed_6_1", -5.5, -1], ["bed_6_2", -2.5, -1], ["bed_6_3", 0.5, -1], ["bed_6_4", -2.0, 1], ["bed_6_5", 1.0, 1], ["bed_6_6", 4.0, 1]]
	for lit in lits:
		var z: float = lit[2] * 2.6
		var p: Vector3 = c + Vector3(lit[1], 0, z)
		# Le lit 6-2 (celui du joueur) n'a pas sa couverture pliée : elle traîne par terre (inspection).
		var modele := "lit_superpose_defait" if lit[0] == "bed_6_2" else "lit_superpose"
		var ng := _objet(g, lit[0], modele, p, 0.0, Vector3(2.0, 1.9, 0.9))
		var face: float = -lit[2] * 0.47
		_deco(ng, "SupportPlaque", _pave(Vector3(0.26, 0.14, 0.02)), Vector3(0.95, 1.05, face - lit[2] * 0.005), "papier")
		_texte(ng, "Plaque", Vector3(0.95, 1.05, face - lit[2] * 0.02), String(lit[0]).trim_prefix("bed_").replace("_", "-"), 36, 0.0 if lit[2] < 0 else 180.0, Color(0.15, 0.12, 0.1))
	# Casiers côte à côte le long du mur ouest, au nord du réduit. K-12 donne l'indice CL_LOCKER.
	var noms_casiers := ["K-10", "K-11", "K-12", "K-13"]
	for i in noms_casiers.size():
		var z := -2.94 + i * 0.59
		var p := c + Vector3(-7.4, 0.9, z)
		var id: String = "locker_" + String(noms_casiers[i]).replace("-", "")
		_objet(g, "Casier_" + noms_casiers[i], "casier", c + Vector3(-7.4, 0, z), 90.0, Vector3(0.5, 1.8, 0.58))
		_texte(g, "Plaque_" + id, p + Vector3(0.312, 0.46, 0), noms_casiers[i], 12, 90.0, Color(0.12, 0.1, 0.08))
		if noms_casiers[i] == "K-12":
			_interactif(g, "locker_K12", "Examiner la plaque du casier K-12", p + Vector3(0.1, 0, 0), Vector3(0.7, 1.9, 0.5), "CL_LOCKER")
	# Table commune, bancs, poêle et objets du quotidien.
	_objet(g, "Table", "table", c + Vector3(4.5, 0, 0), 0.0, Vector3(2.4, 0.78, 1.0))
	_objet(g, "BancN", "banc", c + Vector3(4.5, 0, -0.9), 0.0, Vector3(2.2, 0.46, 0.35))
	_objet(g, "BancS", "banc", c + Vector3(4.5, 0, 0.9), 0.0, Vector3(2.2, 0.46, 0.35))
	for i in 4:
		_objet(g, "Gamelle_%d" % i, "gamelle", c + Vector3(3.7 + i * 0.5, 0.78, 0.2 - (i % 2) * 0.4), hasard.randf_range(0.0, 360.0))
	_deco(g, "JeuDeCartes", _pave(Vector3(0.09, 0.02, 0.06)), c + Vector3(4.9, 0.79, -0.1), "papier")
	_objet(g, "Poele", "poele", c + Vector3(1.8, 0, 0), 0.0, Vector3(0.6, 0.9, 0.6))
	_objet(g, "TasDeBois", "petit_tas_de_bois", c + Vector3(1.8, 0, 0.75), 0.0)
	_pnj(g, "npc_olek", "olek", c + Vector3(4.5, 0, -1.6), 180.0)
	_pnj(g, "npc_ada", "ada", c + Vector3(6.2, 0, 1.2), -60.0)
	_point(g, "spawn_barracks_06", c + Vector3(6.5, 0.1, 0), 90.0)
	# Lit 6-2 : poser le paquetage (M01.40).
	_interactif(g, "bed_6_2", "Poser le paquetage sur le lit 6-2", c + Vector3(-2.5, 0.7, -2.6), Vector3(2.0, 0.6, 0.9), "", "ranger", "Ranger_6_2")
	# M02 : les trois choses qui ne sont pas à leur place (étagère numérotée, ventilateur sans fil,
	# photo de la cantine) et le poème d'Enzo punaisé sur l'étagère.
	_reduit(g, c)
	_meuble_pivotant(g, c)
	_objet(g, "fan_decor", "ventilateur", c + Vector3(3.55, 0.78, -0.3), 90.0)
	_interactif(g, "fan_decor", "Examiner le ventilateur", c + Vector3(3.55, 0.95, -0.3), Vector3(0.3, 0.4, 0.3), "CL_FAN", "examiner", "Ventilateur")
	# Lambris intérieur de la coque à 0,27 m du nu extérieur : le cadre s'y accroche.
	_objet(g, "photo_canteen", "cadre_photo", c + Vector3(7.72, 1.55, -1.8), -90.0)
	_interactif(g, "photo_canteen", "Regarder la photo encadrée", c + Vector3(7.67, 1.55, -1.8), Vector3(0.12, 0.36, 0.36), "CL_PHOTO", "examiner", "Photo")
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
	_inspection_b6(g, c)


## L'inspection de Kranz (M02.40, S09) : le bureau du baraquement, les trois objets qui traînent et
## leurs places (étiquette, silhouette, large zone de pose), la zone de la chambrée (Ada referme
## l'étagère quand le joueur y entre) et les postes de Kranz et d'Enzo à la porte.
## Pas de tirage dans « hasard » ici : le reste du camp garde ses tirages.
func _inspection_b6(g: Node3D, c: Vector3) -> void:
	_objet(g, "Pupitre", "pupitre", c + Vector3(2.7, 0, -2.945), 0.0, Vector3(1.1, 0.76, 0.55))
	_objet(g, "TamponB6", "tampon", c + Vector3(3.08, 0.76, -3.0), 80.0)
	var r := _groupe("inspection_b6", g)
	r.set_script(load("res://scripts/decor/rangement_inspection.gd"))
	# [id, modèle qui traîne, où, lacet ; modèle rangé, place, lacet ; étiquette ; zone de pose (centre, taille) ;
	#  zone pour prendre (centre, taille)]
	var objets := [
		["service_book", "carnet_service", c + Vector3(4.0, 0.46, 0.9), 98.0, "carnet_service", c + Vector3(2.55, 0.76, -2.93), -6.0,
			"CARNET DE SERVICE", Vector3(0.15, 0.15, 0.0), Vector3(0.95, 0.4, 0.55), Vector3(0, 0.08, 0), Vector3(0.45, 0.22, 0.4)],
		["cup", "tasse", c + Vector3(1.97, 0.8, 0.09), 30.0, "tasse", c + Vector3(5.45, 0.78, 0.3), -20.0,
			"TASSE", Vector3(0, 0.14, 0.02), Vector3(0.46, 0.34, 0.44), Vector3(0, 0.06, 0), Vector3(0.24, 0.2, 0.24)],
		["blanket", "couverture_froissee", c + Vector3(-1.85, 0, -1.5), 25.0, "couverture_pliee", c + Vector3(-1.88, 0.54, -2.6), 0.0,
			"COUVERTURE PLIÉE", Vector3(-0.62, 0.2, 0.0), Vector3(2.1, 0.66, 1.06), Vector3(0, 0.16, 0), Vector3(0.8, 0.4, 0.65)],
	]
	for o in objets:
		var id: String = o[0]
		var infos: Dictionary = QueteM02.OBJETS_INSPECTION[id]
		var objet := _objet(r, id, o[1], o[2], o[3])
		_interactif(objet, id, "Regarder " + String(infos.nom), o[10], o[11], "", "prendre", "Prendre")
		var place := _groupe("place_" + id, r)
		place.position = o[5]
		_objet(place, "Range", o[4], Vector3.ZERO, o[6])
		var silhouette := _objet(place, "Silhouette", o[4], Vector3.ZERO, o[6])
		_surcharger(silhouette, mats["fantome"], false)
		# Étiquette écrite, couchée devant la place (lisible en se penchant au-dessus).
		var devant := Vector3(0, 0, 0.2) if id != "cup" else Vector3(0, 0, 0.13)
		if id == "blanket":
			devant = Vector3(0, 0, 0.29)
		var largeur := 0.06 + String(o[7]).length() * 0.0125
		_deco(place, "Carte", _pave(Vector3(largeur, 0.002, 0.045)), devant + Vector3(0, 0.001, 0), "papier")
		var e := _texte(place, "Etiquette", devant + Vector3(0, 0.0025, 0), o[7], 20, 0.0, Color(0.14, 0.11, 0.09))
		e.rotation_degrees.x = -90.0
		e.pixel_size = 0.001
		e.outline_size = 0
		e.double_sided = false
		_interactif(place, "place_" + id, "Place : " + String(infos.titre).to_lower(), o[8], o[9], "", "poser", "Poser")
	# La chambrée, à l'est de la course de l'étagère : y entrer pendant l'inspection la fait refermer.
	var zone := Area3D.new()
	zone.name = "zone_chambree_06"
	zone.set_script(load("res://scripts/interaction/zone_jeu.gd"))
	zone.set("id_zone", "chambree_06")
	_forme(zone, "Zone", c + Vector3(2.3, 1.2, 0), Vector3(11.4, 2.4, 6.9))
	g.add_child(zone)
	# Kranz et Enzo attendent dehors, devant la porte, tournés vers elle (inspection, puis jusqu'au retour
	# du joueur à la Taupinière).
	for p in [["poste_kranz_porte", "camp_arrival/npc_kranz", Vector3(-6.9, 0, 2.3), 75.0],
			["poste_enzo_porte", "camp_arrival/npc_enzo", Vector3(-6.75, 0, 1.3), 115.0]]:
		var poste := Marker3D.new()
		poste.name = p[0]
		poste.set_script(load("res://scripts/decor/poste_pnj.gd"))
		poste.position = p[2]
		poste.rotation.y = deg_to_rad(p[3])
		g.add_child(poste)
		poste.set("pnj", poste.get_path_to(racine.get_node(p[1])))
		poste.set("drapeau", "inspection_proposee")
		poste.set("drapeau_fin", "M02_retour_base")
		poste.set("couche", 1)


## Réduit du coin sud-ouest (cloisons Blender) : il cache la trémie de l'escalier de la Taupinière.
func _reduit(g: Node3D, c: Vector3) -> void:
	_objet(g, "Reduit", "reduit_taupiniere", c)
	_solide(g, "CloisonNord", c + Vector3(-6.575, 1.5, -0.82), Vector3(2.35, 3.0, 0.08))
	_solide(g, "CloisonEstNord", c + Vector3(-5.44, 1.5, -0.69), Vector3(0.08, 3.0, 0.18))
	_solide(g, "CloisonEstSud", c + Vector3(-5.44, 1.5, 2.085), Vector3(0.08, 3.0, 2.33))
	_solide(g, "CloisonEstHaut", c + Vector3(-5.44, 2.61, 0.16), Vector3(0.08, 0.78, 1.52))
	_solide(g, "GardeCorps", c + Vector3(-6.32, 0.5, 2.11), Vector3(0.08, 1.0, 2.28))
	# Rangement le long de la trémie.
	_objet(g, "CaisseReduit_1", "caisse", c + Vector3(-5.9, 0, 2.75), 90.0, Vector3(0.8, 0.6, 0.6))
	_objet(g, "CaisseReduit_2", "caisse", c + Vector3(-5.9, 0.6, 2.72), 84.0)
	_objet(g, "TonneauReduit", "tonneau", c + Vector3(-5.92, 0, 1.75), 20.0, Vector3(0.6, 0.9, 0.6))


## Étagère pivotante (P02, entité « cabinet_pivot ») : le nœud est sa charnière, à l'angle nord de
## l'ouverture du réduit, côté chambrée. Fermée (90°), elle bouche l'ouverture ; ouverte (180°), elle
## dépasse dans la chambrée (scripts/decor/meuble_pivotant.gd). Sur sa face : le montant aux trois
## cadrans (scripts/decor/cadran_p02.gd), les numéros des étagères et le poème d'Enzo.
func _meuble_pivotant(g: Node3D, c: Vector3) -> void:
	var profondeur := 0.6 * ECHELLE_PROFONDEUR_MEUBLE
	var face := profondeur / 2.0
	var pivot := Node3D.new()
	pivot.name = "cabinet_pivot"
	pivot.position = c + Vector3(-5.4, 0, -0.6)
	pivot.rotation_degrees.y = 90.0
	pivot.set_script(load("res://scripts/decor/meuble_pivotant.gd"))
	g.add_child(pivot)
	var m := Node3D.new()
	m.name = "Meuble"
	m.position = Vector3(-0.7, 0, -face)
	pivot.add_child(m)
	var modele: Node3D = load("res://assets/objets/armoire_rayonnages.gltf").instantiate()
	modele.name = "Modele"
	modele.scale = Vector3(1, 1, ECHELLE_PROFONDEUR_MEUBLE)
	m.add_child(modele)
	var corps := StaticBody3D.new()
	corps.name = "Collision"
	var forme := CollisionShape3D.new()
	forme.name = "Forme"
	var boite := BoxShape3D.new()
	boite.size = Vector3(1.4, 2.2, profondeur)
	forme.shape = boite
	forme.position = Vector3(0, 1.1, 0)
	corps.add_child(forme)
	m.add_child(corps)
	_objet(m, "Montant", "montant_cadrans", Vector3(0.58, 0, face))
	for i in 3:
		var cadran := Node3D.new()
		cadran.name = "Cadran_%d" % (i + 1)
		cadran.position = Vector3(0.58, HAUTEURS_CADRANS[i], face + 0.034)
		cadran.set_script(load("res://scripts/decor/cadran_p02.gd"))
		cadran.set("indice", i)
		m.add_child(cadran)
		var mc: Node3D = load("res://assets/objets/cadran.gltf").instantiate()
		mc.name = "Modele"
		cadran.add_child(mc)
		_interactif(m, "cadran_%d" % (i + 1), "Tourner le cadran " + PuzzleP02Cadrans.NUMEROS[i],
			Vector3(0.58, HAUTEURS_CADRANS[i], face + 0.05), Vector3(0.18, 0.18, 0.08), "", "cadran")
	# Numéros peints sur des plaquettes, du haut (1) vers le bas (3).
	var bord := 0.28 * ECHELLE_PROFONDEUR_MEUBLE
	for k in 3:
		var y := 1.8 - k * 0.6
		_deco(m, "PlaqueEtagere_%d" % (k + 1), _pave(Vector3(0.05, 0.045, 0.003)), Vector3(-0.1, y - 0.016, bord + 0.002), "papier")
		var n := _texte(m, "NumeroEtagere_%d" % (k + 1), Vector3(-0.1, y - 0.016, bord + 0.0045), str(k + 1), 40, 0.0, Color(0.12, 0.1, 0.08))
		n.pixel_size = 0.0008
		n.outline_size = 0
	# Poème d'Enzo punaisé au bord de l'étagère du haut.
	_objet(m, "CartePoeme", "carte_poeme", Vector3(-0.42, 1.68, bord + 0.002))
	var poeme := _texte(m, "TextePoeme", Vector3(-0.42, 1.665, bord + 0.0075),
		"Quand vient le matin,\nje bois ;\nquand vient le courrier,\nj'écris ;\nquand vient la nuit,\nje ferme.\n\n— E.", 32, 0.0, Color(0.16, 0.13, 0.1))
	poeme.pixel_size = 0.00042
	poeme.outline_size = 0
	_interactif(m, "poem_enzo", "Lire la carte punaisée", Vector3(-0.42, 1.68, bord + 0.04), Vector3(0.24, 0.3, 0.08), "CL_POEM")
	_interactif(m, "cabinet_pivot", "Examiner l'étagère numérotée", Vector3(0.08, 1.1, face + 0.04), Vector3(0.72, 1.7, 0.1), "CL_SHELF", "etagere", "ExaminerEtagere")


## La Taupinière, sous le baraquement 6 : escalier dans la trémie du réduit, couloir sous la cour,
## salle de 10 x 6 m. Lumières sur la couche COUCHE_BASE (scripts/decor/eclairage_base.gd).
func _taupiniere() -> void:
	var c := CENTRE_B6
	var g := _groupe("base_common")
	g.set_script(load("res://scripts/decor/eclairage_base.gd"))
	g.set("zone", NodePath("zone_eclairage_base"))
	# Trémie (sous le plancher du B6) et couloir (sous la cour, 20 cm de terre au-dessus) creusés dans le sol.
	var sol := racine.get_node("vallee/Sol") as CSGBox3D
	_creuser(sol, "Tremie", Vector3(-23.0, -0.5, 4.225), Vector3(1.3, 1.1, 2.55))
	_creuser(sol, "Couloir", Vector3(-23.0, -0.625, 6.18), Vector3(1.3, 0.85, 1.36))
	# Puits de la sortie de service : le dessous du sol (y = -1) cacherait l'habillage et la trappe.
	# 5 cm de terre restent au-dessus : en surface, le sol (et sa collision) n'est pas percé.
	_creuser(sol, "PuitsService", Vector3(-17.1, -0.55, 7.26), Vector3(0.9, 1.0, 0.9))
	_objet(g, "Escalier", "escalier_taupiniere", c)
	_objet(g, "Salle", "salle_taupiniere", c)
	# Collisions : rampe sous les nez de marche (41°), sol, murs, plafond.
	var corps := StaticBody3D.new()
	corps.name = "Collisions"
	g.add_child(corps)
	var pente := atan2(3.4, 3.91)
	var milieu := Vector3(-23.0, -1.7, 4.905)
	_forme(corps, "Rampe", milieu - 0.15 * Vector3(0, cos(pente), sin(pente)), Vector3(1.24, 0.3, Vector2(3.91, 3.4).length()), pente)
	_forme(corps, "Sol", Vector3(-18.65, -3.55, 9.745), Vector3(10, 0.3, 6.23))
	_forme(corps, "EscalierOuest", Vector3(-23.735, -1.7, 4.905), Vector3(0.23, 3.4, 3.91))
	_forme(corps, "EscalierEst", Vector3(-22.265, -1.7, 4.905), Vector3(0.23, 3.4, 3.91))
	_forme(corps, "MurOuest", Vector3(-23.775, -2.23, 9.86), Vector3(0.25, 2.34, 6.5))
	_forme(corps, "MurEst", Vector3(-13.525, -2.23, 9.86), Vector3(0.25, 2.34, 6.5))
	_forme(corps, "MurSud", Vector3(-18.65, -2.23, 12.985), Vector3(10.5, 2.34, 0.25))
	_forme(corps, "MurNord", Vector3(-17.89, -2.23, 6.735), Vector3(8.98, 2.34, 0.25))
	_forme(corps, "Plafond", Vector3(-18.65, -0.93, 9.86), Vector3(10.5, 0.26, 6.5))
	_forme(corps, "Linteau", Vector3(-23.0, -0.63, 6.93), Vector3(1.24, 0.86, 0.14))
	# L'atelier de Boulon : établi, table de réunion, bureau, rayonnages, caisses et tonneaux.
	var y := -3.4
	_objet(g, "Etabli", "etabli", Vector3(-18.65, y, 12.45), 180.0, Vector3(1.8, 0.95, 0.75))
	# Boulon bricole : petits coups, cliquet, lime (on l'entend à peine depuis la surface : « c'est l'architecture »).
	_source_son(g, "SonAtelier", "amb_atelier", Vector3(-18.65, y + 1.0, 12.45), 1.0, 7.0)
	_objet(g, "TableBase", "table", Vector3(-16.0, y, 9.6), 0.0, Vector3(2.4, 0.78, 1.0))
	_objet(g, "BancBaseN", "banc", Vector3(-16.0, y, 8.7), 0.0, Vector3(2.2, 0.46, 0.35))
	_objet(g, "BancBaseS", "banc", Vector3(-16.0, y, 10.5), 0.0, Vector3(2.2, 0.46, 0.35))
	_deco(g, "CarteTable", _pave(Vector3(0.6, 0.004, 0.45)), Vector3(-16.3, y + 0.782, 9.55), "papier", Vector3(0, 8, 0))
	_objet(g, "GamelleBase_1", "gamelle", Vector3(-15.2, y + 0.78, 9.35), 40.0)
	_objet(g, "GamelleBase_2", "gamelle", Vector3(-17.0, y + 0.78, 9.8), 200.0)
	_objet(g, "BureauBase", "bureau", Vector3(-23.2, y, 9.2), 90.0, Vector3(2.2, 0.8, 0.8))
	_objet(g, "RegistreBase", "registre", Vector3(-23.25, y + 0.786, 8.75), 80.0)
	_objet(g, "TamponBase", "tampon", Vector3(-23.3, y + 0.786, 9.6), 90.0)
	for i in 3:
		_deco(g, "Feuilles_%d" % i, _pave(Vector3(0.22, 0.01 + i * 0.01, 0.3)), Vector3(-23.25, y + 0.79 + i * 0.005, 9.95 + i * 0.03), "papier", Vector3(0, 5.0 * i - 4.0, 0))
	# Hasard propre à la base : le reste du camp garde ses tirages.
	var h := RandomNumberGenerator.new()
	h.seed = 702
	_objet(g, "RayonnagesBase", "etagere", Vector3(-13.95, y, 9.86), -90.0, Vector3(5.5, 1.98, 0.5), Vector3(1, 0.9, 1))
	var etages := [y + 0.36, y + 0.855, y + 1.35, y + 1.845]
	var rangement := [[0, 8.0, "caisse", 0.5], [0, 9.0, "caisse", 0.5], [0, 11.6, "tonneau", 0.45], [1, 10.5, "caisse", 0.5],
		[1, 7.8, "paquetage", 1.0], [2, 8.6, "paquetage", 1.0], [2, 9.9, "paquetage", 1.0], [3, 11.2, "caisse", 0.5]]
	for i in rangement.size():
		var r: Array = rangement[i]
		_objet(g, "Rangement_%d" % i, r[2], Vector3(-13.95, etages[r[0]] + 0.0125, r[1]), h.randf_range(80.0, 100.0), Vector3.ZERO, Vector3.ONE * r[3])
	for i in 3:
		_objet(g, "GamelleRayon_%d" % i, "gamelle", Vector3(-13.95, etages[1] + 0.0125, 8.6 + i * 0.25), h.randf_range(0.0, 360.0))
	_objet(g, "CaisseBase_1", "caisse", Vector3(-22.9, y, 12.3), 0.0, Vector3(0.8, 0.6, 0.6))
	_objet(g, "CaisseBase_2", "caisse", Vector3(-22.9, y + 0.6, 12.3), 8.0)
	_objet(g, "CaisseBase_3", "caisse", Vector3(-22.0, y, 12.35), -5.0, Vector3(0.8, 0.6, 0.6))
	_objet(g, "TonneauBase_1", "tonneau", Vector3(-15.3, y, 7.35), 30.0, Vector3(0.6, 0.9, 0.6))
	_objet(g, "TonneauBase_2", "tonneau", Vector3(-15.95, y, 7.3), 150.0, Vector3(0.6, 0.9, 0.6))
	# Mur nord, entre les poteaux : tableau des missions, plan de la Taupinière et deux notes ;
	# l'échelle de la sortie de service monte dans le puits, contre le mur, jusqu'à la trappe.
	var tableau := _objet(g, "TableauMissions", "tableau_missions", Vector3(-20.65, -1.85, 6.862))
	tableau.set_script(load("res://scripts/decor/tableau_missions.gd"))
	_fiches(tableau, "MISSIONS", ["", "", ""], true)
	_fiche_hors_cadre(tableau)
	_interactif(g, "quest_board", "Examiner le tableau des missions", Vector3(-20.65, -1.85, 6.93), Vector3(1.2, 0.85, 0.12), "CL_BOARD")
	_objet(g, "PlanTaupiniere", "plan_taupiniere", Vector3(-18.75, -1.95, 6.861))
	_interactif(g, "map_base", "Examiner le plan", Vector3(-18.75, -1.95, 6.92), Vector3(0.8, 0.6, 0.1), "CL_MAP")
	for f in [Vector3(-18.15, -2.25, 6.864), Vector3(-17.93, -1.88, 6.864)]:
		_deco(g, "Note_%d" % int(-f.x * 100), _pave(Vector3(0.21, 0.3, 0.003)), f, "papier", Vector3(0, 0, h.randf_range(-4.0, 4.0)))
	_objet(g, "EchelleService", "echelle_service", Vector3(-17.1, y, 7.26))
	_forme(corps, "Echelle", Vector3(-17.1, -2.25, 6.93), Vector3(0.6, 2.3, 0.14))
	_interactif(g, "exit_service", "Examiner l'échelle", Vector3(-17.1, -2.35, 7.06), Vector3(0.8, 2.0, 0.4), "CL_EXIT", "sortie")
	_point(g, QueteM02.POINT_SERVICE_BASE, Vector3(-17.1, y + 0.1, 7.9), 180.0)
	# Mur sud, entre les caisses et l'établi : le tableau des preuves (une note au tour de la base de M02 ;
	# à la fin de M03, la preuve HN-01 s'épingle sous ORIGINE, puis le bilan du chapitre s'y relit).
	# Le point de reprise de la fin du chapitre (CP03B) est devant, face au tableau.
	var preuves := _objet(g, "TableauPreuves", "tableau_missions", Vector3(-20.65, -1.85, 12.858), 180.0)
	_fiches(preuves, "PREUVES", ["ORIGINE ?", "QUI ?", "QUAND ?"], false)
	_preuve_epinglee(preuves)
	_interactif(g, "evidence_board", "Examiner le tableau des preuves", Vector3(-20.65, -1.85, 12.79), Vector3(1.2, 0.85, 0.12),
		"CL_EVIDENCE", "preuves")
	_point(g, QueteM03.POINT_TABLEAU, Vector3(-20.65, y + 0.1, 11.75), 180.0)
	_objet(g, "Coffre", "coffre", Vector3(-16.65, y, 12.55), 180.0, Vector3(0.95, 0.53, 0.55))
	_interactif(g, "chest_base", "Examiner le coffre", Vector3(-16.65, y + 0.3, 12.5), Vector3(1.0, 0.6, 0.6), "CL_CHEST")
	# Lampes : elles n'éclairent que la base.
	for l in [["LampeBase_1", Vector3(-20.65, -1.36, 8.7), 6.0], ["LampeBase_2", Vector3(-16.65, -1.36, 9.6), 6.0],
			["LampeBase_3", Vector3(-18.65, -1.36, 11.7), 6.0], ["LampeCouloir", Vector3(-23.0, -0.53, 6.2), 5.0]]:
		var o := _lampe(g, l[0], l[1], l[2])
		o.light_cull_mask = COUCHE_BASE
		o.light_energy = 1.15
	var sonde := ReflectionProbe.new()
	sonde.name = "Sonde"
	sonde.position = Vector3(-18.65, -1.85, 7.9)
	sonde.size = Vector3(10.3, 3.2, 10.1)
	sonde.interior = true
	sonde.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	sonde.ambient_color = Color(0.13, 0.11, 0.09)
	sonde.ambient_color_energy = 1.0
	g.add_child(sonde)
	# Boulon dans son atelier, tourné vers l'entrée ; point sûr de la base.
	_pnj(g, "npc_boulon", "boulon", Vector3(-18.65, y, 11.55), 40.0)
	_point(g, "safe_spawn_base", Vector3(-21.6, y + 0.1, 8.3), -120.0)
	# Ada descend par la sortie de service dès que le joueur entre dans la salle (M02.25) : elle
	# l'attend entre le tableau des missions et le plan, tournée vers l'entrée.
	var poste := Marker3D.new()
	poste.name = "poste_ada_base"
	poste.set_script(load("res://scripts/decor/poste_pnj.gd"))
	poste.position = Vector3(-19.75, y, 7.8)
	poste.rotation.y = deg_to_rad(-57.0)
	g.add_child(poste)
	poste.set("pnj", poste.get_path_to(racine.get_node("barracks_06/npc_ada")))
	poste.set("drapeau", "entree_base")
	poste.set("couche", COUCHE_BASE)
	# Après l'inspection, Olek descend montrer le tableau (S10) : à l'ouest du tableau, tourné vers la salle.
	# Il y est posé quand le joueur s'engage dans l'escalier (ou derrière le fondu de la trappe).
	var poste_olek := Marker3D.new()
	poste_olek.name = "poste_olek_base"
	poste_olek.set_script(load("res://scripts/decor/poste_pnj.gd"))
	poste_olek.position = Vector3(-21.55, y, 7.55)
	poste_olek.rotation.y = deg_to_rad(-150.0)
	g.add_child(poste_olek)
	poste_olek.set("pnj", poste_olek.get_path_to(racine.get_node("barracks_06/npc_olek")))
	poste_olek.set("drapeau", "M02_retour_base")
	poste_olek.set("couche", COUCHE_BASE)
	# Entrer dans la salle (M02.25), et lumière des lampes de la base sur le joueur dès l'escalier.
	var zone := Area3D.new()
	zone.name = "zone_base_common"
	zone.set_script(load("res://scripts/interaction/zone_jeu.gd"))
	zone.set("id_zone", "base_common")
	_forme(zone, "Zone", Vector3(-18.65, -2.25, 9.86), Vector3(9.9, 2.3, 5.9))
	g.add_child(zone)
	# L'escalier : après l'inspection, s'y engager suffit pour « retourner à la Taupinière ».
	var escalier := Area3D.new()
	escalier.name = "zone_escalier_base"
	escalier.set_script(load("res://scripts/interaction/zone_jeu.gd"))
	escalier.set("id_zone", "escalier_base")
	_forme(escalier, "Zone", Vector3(-23.0, -1.7, 4.9), Vector3(1.3, 3.4, 3.9))
	g.add_child(escalier)
	var eclairage := Area3D.new()
	eclairage.name = "zone_eclairage_base"
	_forme(eclairage, "Zone", Vector3(-18.65, -1.875, 7.9), Vector3(10.2, 3.15, 10.0))
	g.add_child(eclairage)
	# En surface, au-dessus du puits : la trappe de service entre les baraquements 6 et 7, son panneau
	# dissuasif, et le repère où l'on sort (à l'est de la trappe, face au panneau).
	var surface := _groupe("sortie_service")
	_objet(surface, "TrappeService", "trappe_service", Vector3(-17.1, 0, 7.26))
	for t in [["TextePanneau", 0.955, "FOSSE", 56], ["TextePanneau2", 0.8, "NE PAS OUVRIR", 34]]:
		var l := _texte(surface, t[0], Vector3(-17.667, t[1], 7.26), t[2], t[3], 90.0, Color(0.2, 0.03, 0.02))
		l.pixel_size = 0.002
		l.outline_size = 0
		l.double_sided = false
	_solide(surface, "Piquet", Vector3(-17.72, 0.55, 7.26), Vector3(0.06, 1.1, 0.06))
	_interactif(surface, "hatch_service", "Examiner la trappe", Vector3(-17.1, 0.25, 7.26), Vector3(1.15, 0.5, 1.05), "", "trappe")
	_point(surface, QueteM02.POINT_SERVICE_SURFACE, Vector3(-15.95, 0.1, 7.26), 90.0)


## Bandeau et trois fiches écrits sur un tableau (modèle tableau_missions : fiches de 0,26 x 0,34 m,
## face avant en z = 0,025). statuts : une ligne rouge sous chaque fiche (Statut_1..), que
## TableauMissions remplit selon la partie.
func _fiches(tableau: Node3D, en_tete: String, textes: Array, statuts: bool) -> void:
	var encre := Color(0.13, 0.11, 0.09)
	var b := _texte(tableau, "Bandeau", Vector3(0, 0.282, 0.0262), en_tete, 40, 0.0, encre)
	b.pixel_size = 0.0011
	b.outline_size = 0
	b.double_sided = false
	for i in 3:
		var x := -0.37 + 0.37 * i
		var f := _texte(tableau, "Fiche_%d" % (i + 1), Vector3(x, -0.02 if statuts else -0.06, 0.0262), String(textes[i]), 28, 0.0, encre)
		f.pixel_size = 0.0011
		f.outline_size = 0
		f.double_sided = false
		f.width = 200
		f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if statuts:
			var st := _texte(tableau, "Statut_%d" % (i + 1), Vector3(x, -0.17, 0.0262), "", 30, 0.0, Color(0.5, 0.09, 0.06))
			st.pixel_size = 0.0011
			st.outline_size = 0
			st.double_sided = false


## Quatrième affaire (M03) : plus de place dans le cadre du tableau des missions, Olek la punaise sur le
## poteau voisin (x = -19,65, face sud à z = 7,02), sous la jambe de force. Carte_4 et ses textes sont
## enfants du tableau : TableauMissions les remplit et ne montre la carte qu'avec une affaire.
func _fiche_hors_cadre(tableau: Node3D) -> void:
	var encre := Color(0.13, 0.11, 0.09)
	var local := Vector3(1.0, -0.15, 0.1615)
	var carte := _deco(tableau, "Carte_4", _pave(Vector3(0.26, 0.34, 0.003)), local, "papier", Vector3(0, 0, 2.5))
	_deco(carte, "Punaise", _cyl(0.008, 0.008, 0.004, 10), Vector3(0, 0.155, 0.003), "fil", Vector3(90, 0, 0))
	var f := _texte(tableau, "Fiche_4", local + Vector3(0, 0.05, 0.004), "", 25, 0.0, encre)
	var st := _texte(tableau, "Statut_4", local + Vector3(0, -0.1, 0.004), "", 30, 0.0, Color(0.5, 0.09, 0.06))
	for l: Label3D in [f, st]:
		l.pixel_size = 0.0011
		l.outline_size = 0
		l.double_sided = false
	f.width = 215
	f.autowrap_mode = TextServer.AUTOWRAP_WORD


## La preuve HN-01 (S14) : la fiche de comparaison tamponnée par Pappel (un formulaire vert pâle, pour se
## détacher des fiches), punaisée de travers sous le titre de la fiche ORIGINE ? (Fiche_1, x = -0,37 dans
## le repère du tableau), dont elle dépasse un peu. Visible une fois épinglée (drapeau HN01_classee) ;
## textes posés comme ceux des fiches, tampon à l'encre rouge.
func _preuve_epinglee(tableau: Node3D) -> void:
	var encre := Color(0.13, 0.11, 0.09)
	var fiche := Node3D.new()
	fiche.name = "PreuveOrigine"
	fiche.set_script(load("res://scripts/decor/visible_selon_etat.gd"))
	fiche.set("drapeau", "HN01_classee")
	fiche.position = Vector3(-0.355, -0.19, 0.0266)
	fiche.rotation_degrees = Vector3(0, 0, -4.0)
	tableau.add_child(fiche)
	var papier := _deco(fiche, "Papier", _pave(Vector3(0.18, 0.12, 0.002)), Vector3.ZERO, "papier")
	var vert := (mats["papier"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	vert.albedo_color = Color(0.84, 0.95, 0.8)
	papier.material_override = vert
	_deco(fiche, "Punaise", _cyl(0.008, 0.008, 0.004, 10), Vector3(0, 0.046, 0.003), "fil", Vector3(90, 0, 0))
	for t in [["Titre", Vector3(0, 0.026, 0.0022), "FICHE DE COMPARAISON", 15, 0.0007, encre, 0.0],
			["Code", Vector3(-0.03, -0.002, 0.0022), "HN-01", 32, 0.0011, encre, 0.0],
			["Service", Vector3(-0.03, -0.034, 0.0022), "Administration", 18, 0.0009, encre, 0.0],
			["Tampon", Vector3(0.058, 0.006, 0.0024), "CONCORDE", 15, 0.0008, Color(0.62, 0.12, 0.09), 14.0]]:
		var l := _texte(fiche, t[0], t[1], t[2], t[3], 0.0, t[5])
		l.pixel_size = t[4]
		l.outline_size = 0
		l.double_sided = false
		l.rotation_degrees.z = t[6]


func _creuser(sol: CSGBox3D, nom: String, centre: Vector3, taille: Vector3) -> void:
	var b := CSGBox3D.new()
	b.name = nom
	b.operation = CSGShape3D.OPERATION_SUBTRACTION
	b.position = centre - sol.position
	b.size = taille
	b.material = mats["bois_sombre"]
	sol.add_child(b)


## Forme de collision en boîte (centre dans le repère du parent), inclinée de tangage_rad autour de x.
func _forme(parent: Node, nom: String, centre: Vector3, taille: Vector3, tangage_rad := 0.0) -> void:
	var f := CollisionShape3D.new()
	f.name = nom
	var b := BoxShape3D.new()
	b.size = taille
	f.shape = b
	f.position = centre
	f.rotation.x = tangage_rad
	parent.add_child(f)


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
	for i in 5:
		_objet(g, "Tonneau_%d" % i, "tonneau", Vector3(12.2 + (i % 2) * 0.7, 0, -8.5 + i * 0.65), hasard.randf_range(0.0, 360.0), Vector3(0.6, 0.9, 0.6))
	for i in 4:
		_objet(g, "Caisse_%d" % i, "caisse", Vector3(11.6, (i / 2) * 0.6, 13.2 + (i % 2) * 0.8), hasard.randf_range(-8.0, 8.0), Vector3(0.8, 0.6, 0.6))
	# Corde à linge entre le baraquement 6 et le 7.
	_objet(g, "CordeLinge", "corde_a_linge", Vector3(-16, 0, 8.2), 0.0)
	# Tas de bois contre le baraquement 6.
	_objet(g, "TasDeBoisB6", "tas_de_bois", Vector3(-11, 0, -1.725), 0.0, Vector3(1.0, 0.5, 1.1))
	_flaques(g)
	# Lampadaires le long de l'allée centrale (éteints le jour).
	for z in [-10.0, 0.0, 12.0, 22.0]:
		_objet(g, "Lampadaire_%d" % int(z), "lampadaire", Vector3(-2.2, 0, z), 0.0, Vector3(0.16, 4.2, 0.16))
	# Potager derrière le baraquement 7.
	_objet(g, "Potager", "potager", Vector3(-16, 0, 20.85), 0.0)
	_objet(g, "Arrosoir", "arrosoir", Vector3(-12.4, 0, 19.4), 35.0)
	_objet(g, "Brouette", "brouette", Vector3(-20.2, 0, 18.6), 160.0, Vector3(1.6, 0.65, 0.65))
	# Quelques rochers et une souche au pied de la clôture.
	_objet(g, "Rocher_1", "rocher_a", Vector3(-29.5, 0, 26.5), 40.0, Vector3(2.0, 0.8, 1.7))
	_objet(g, "Rocher_2", "rocher_b", Vector3(-27.8, 0, 27.6), 110.0)
	_objet(g, "Rocher_3", "rocher_b", Vector3(28.6, 0, -24.0), 200.0)
	_objet(g, "Souche_1", "souche", Vector3(26.5, 0, 26.0), 0.0, Vector3(0.6, 0.5, 0.6))


## Zone d'affichage (camp_notice_zone, M03) devant l'administration : le tableau des avis en trois secteurs
## (Atelier/Lune, Cuisine/Soleil, Administration/Étoile : notes du carnet), la table de Pappel (il s'y
## poste avec M03, la circulaire et le registre public y apparaissent), le banc d'attente du créneau
## public (voie B), la zone où l'on entend Pappel annoncer la circulaire, et le colonel von Kessel, qui ne
## sort de l'administration qu'après P03. Aucun tirage dans `hasard` (les suivants ne bougent pas).
func _zone_avis() -> void:
	var g := _groupe("camp_notice_zone")
	var c := Vector3(-3, 0, -14)
	_objet(g, "PanneauAvis", "panneau_avis", c, 0.0, Vector3(2.8, 2.3, 0.2))
	var secteurs := [
		["notice_workshop", "ATELIER", "avis_atelier", "CL_NOTICE_WORKSHOP", "Lire l'avis de l'atelier"],
		["notice_kitchen", "CUISINE", "avis_cuisine", "CL_NOTICE_KITCHEN", "Lire l'avis de la cuisine"],
		["notice_admin", "ADMINISTRATION", "avis_administration", "CL_NOTICE_ADMIN", "Lire l'avis de l'administration"],
	]
	for i in secteurs.size():
		var s: Array = secteurs[i]
		var x := c.x - 0.8 + 0.8 * i
		# Planches du panneau : face avant à z + 0,02 ; l'avis (dos à l'origine) est punaisé dessus.
		_objet(g, "Avis_%d" % (i + 1), String(s[2]), Vector3(x, 1.42, c.z + 0.021))
		var t := _texte(g, "Secteur_%d" % (i + 1), Vector3(x, 1.9, c.z + 0.024), String(s[1]), 30, 0.0, Color(0.9, 0.86, 0.72))
		t.pixel_size = 0.0012
		t.outline_size = 0
		t.double_sided = false
		_interactif(g, String(s[0]), String(s[4]), Vector3(x, 1.45, c.z + 0.16), Vector3(0.62, 0.8, 0.3), String(s[3]))
	# La table de Pappel, à l'est du tableau, tiroir de son côté ; un chevalet, au fond, annonce le créneau public.
	var table := Vector3(-0.6, 0, -13.35)
	_objet(g, "TablePappel", "pupitre", table, 180.0, Vector3(1.1, 0.76, 0.55))
	_deco(g, "Chevalet", _pave(Vector3(0.32, 0.15, 0.006)), table + Vector3(0.3, 0.84, -0.2), "papier")
	var ch := _texte(g, "TexteChevalet", table + Vector3(0.3, 0.84, -0.196), "CONSULTATION\nPUBLIQUE : 16 h", 26, 0.0, Color(0.13, 0.11, 0.09))
	ch.pixel_size = 0.00085
	ch.outline_size = 0
	ch.double_sided = false
	# La circulaire n'est sur la table qu'à partir de M03 (VisibleSelonEtat) ; elle se lit sur place.
	var circ := Node3D.new()
	circ.name = "circular_HN01"
	circ.set_script(load("res://scripts/decor/visible_selon_etat.gd"))
	circ.set("drapeau", "M03_lancee")
	circ.position = table + Vector3(-0.18, 0.761, 0.04)
	g.add_child(circ)
	_objet(circ, "Circulaire", "circulaire_hn01", Vector3.ZERO, -8.0)
	# Zone large, jusqu'au bord de la table : on la vise aussi en regardant presque à ses pieds.
	_interactif(circ, "circular_HN01", "Circulaire (sous la garde de Pappel)", Vector3(0, 0.08, 0.06), Vector3(0.4, 0.2, 0.54),
		"CL_HN01_circular", "circulaire", "Lire")
	# Le registre public (S13), ouvert à côté de la circulaire : même garde, même consultation. Une fois lu,
	# sa fiche de comparaison ouvre P03.
	var reg := Node3D.new()
	reg.name = "public_registry"
	reg.set_script(load("res://scripts/decor/visible_selon_etat.gd"))
	reg.set("drapeau", "M03_lancee")
	reg.position = table + Vector3(0.27, 0.761, 0.05)
	g.add_child(reg)
	_objet(reg, "RegistrePublic", "registre_public", Vector3.ZERO, 4.0)
	_interactif(reg, "public_registry", "Registre public (sous la garde de Pappel)", Vector3(0, 0.07, 0.02), Vector3(0.5, 0.18, 0.46),
		"CL_HN01_registry", "registre", "Consulter")
	# Pappel quitte la cour pour sa table dès qu'Ada a lancé M03 (le joueur est alors à la Taupinière).
	var poste := Marker3D.new()
	poste.name = "poste_pappel_avis"
	poste.set_script(load("res://scripts/decor/poste_pnj.gd"))
	poste.position = table + Vector3(0, 0, -0.6)
	poste.rotation.y = deg_to_rad(180.0)
	g.add_child(poste)
	poste.set("pnj", poste.get_path_to(racine.get_node("camp_cour/npc_pappel")))
	poste.set("drapeau", "M03_lancee")
	poste.set("couche", 1)
	# Le colonel von Kessel ne sort de l'administration qu'après P03 (S13) : il passe près de la table de
	# Pappel, se vante, Pappel lui répond, puis il se poste devant la porte de l'administration
	# (PassagePnj ; caché avant, et le joueur garde la main pendant la scène).
	var depart := Vector3(4.0, 0, -15.3)
	_pnj(g, "npc_kessel", "kessel", depart, 0.0)
	var passage := Node3D.new()
	passage.name = "passage_kessel"
	passage.set_script(load("res://scripts/decor/passage_pnj.gd"))
	g.add_child(passage)
	passage.set("pnj", passage.get_path_to(g.get_node("npc_kessel")))
	passage.set("points", PackedVector3Array([depart, Vector3(0.9, 0, -12.9), Vector3(2.6, 0, -15.3)]))
	passage.set("arret", 1)
	passage.set("cap_arret", 115.0)
	passage.set("cap_poste", 180.0)
	passage.set("repliques", PackedStringArray([QueteM03.KESSEL_PASSE, QueteM03.PAPPEL_REPOND]))
	# Le banc d'attente (voie B), face au tableau ; après l'attente, le joueur est debout à côté, face à Pappel.
	var banc := _objet(g, "bench_wait", "banc", Vector3(-3.4, 0, -10.9), 0.0, Vector3(2.2, 0.46, 0.35))
	_interactif(banc, "bench_wait", "Banc d'attente", Vector3(0, 0.5, 0), Vector3(2.2, 0.7, 0.7), "", "banc", "Attendre")
	var vers := table - Vector3(-2.0, 0, -11.5)
	_point(g, QueteM03.POINT_BANC, Vector3(-2.0, 0.1, -11.5), rad_to_deg(atan2(-vers.x, -vers.z)))
	# En approchant du tableau (ou de la table, ou du banc), on entend Pappel annoncer la circulaire.
	var zone := Area3D.new()
	zone.name = "zone_tableau_public"
	zone.set_script(load("res://scripts/interaction/zone_jeu.gd"))
	zone.set("id_zone", "tableau_public")
	_forme(zone, "Zone", Vector3(-1.8, 1.2, -12.6), Vector3(7.0, 2.4, 4.6))
	g.add_child(zone)
