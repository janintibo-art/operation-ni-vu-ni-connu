class_name FabriquePersonnage
extends RefCounted
## Construit une silhouette provisoire de personnage à partir de formes simples
## et des couleurs du book (data/personnages.json). Pose A neutre, regard vers -Z.
## Si le profil donne un « modele » (GLB fait dans Blender, voir
## tools/blender/creer_personnages.py), il remplace la silhouette.

const FICHIER := "res://data/personnages.json"


static func profils() -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(FICHIER)) != OK:
		return {}
	var d: Dictionary = json.data
	for k in d.keys():
		if String(k).begins_with("_"):
			d.erase(k)
	return d


static func construire(id_entite: String, profil: Dictionary) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.name = id_entite
	var echelle: float = float(profil.get("taille", 1.75)) / 1.75
	var large: float = float(profil.get("corpulence", 1.0))
	var modele := charger_modele(profil)
	if modele != null:
		corps.add_child(modele)
		var anim := AnimationRepos.new()
		anim.name = "AnimationRepos"
		anim.gestes = PackedStringArray(profil.get("gestes", []))
		anim.gestes_parole = PackedStringArray(profil.get("gestes_parole", []))
		anim.nom_locuteur = String(profil.get("nom", ""))
		var attente: Array = profil.get("attente_gestes", [6.0, 14.0])
		anim.attente_gestes = Vector2(float(attente[0]), float(attente[1]))
		anim.vitesse_walking = float(profil.get("vitesse_walking", 2.1))
		anim.allure = float(profil.get("allure", 1.15))
		anim.os_regard = String(profil.get("os_regard", ""))
		corps.add_child(anim)
		_finir(corps, profil, id_entite, echelle, large)
		return corps
	var visuel := Node3D.new()
	visuel.name = "Visuel"
	visuel.scale = Vector3(echelle, echelle, echelle)
	corps.add_child(visuel)

	var peau := _mat(profil.get("peau", "#d9a782"))
	var cheveux := _mat(profil.get("cheveux", "#49362d"))
	var haut := _mat(profil.get("haut", "#777c56"))
	var bas := _mat(profil.get("bas", "#515e60"))
	var veste := _mat(profil.get("veste", profil.get("haut", "#777c56")))
	var chaussures := _mat("#2a221d")

	# Jambes et chaussures.
	for cote in [-1.0, 1.0]:
		_capsule(visuel, "Jambe", Vector3(cote * 0.1 * large, 0.45, 0), 0.075 * large, 0.9, bas)
		_boite(visuel, "Chaussure", Vector3(cote * 0.1 * large, 0.04, -0.04), Vector3(0.11, 0.08, 0.26), chaussures)
	# Torse : chemise dessous, veste par-dessus.
	_capsule(visuel, "Torse", Vector3(0, 1.2, 0), 0.19 * large, 0.68, haut, Vector3(1.0, 1.0, 0.7))
	var longueur_veste := 0.95 if profil.get("veste_longue", false) else 0.62
	var v := _capsule(visuel, "Veste", Vector3(0, 1.55 - longueur_veste / 2.0 - 0.02, 0.01), 0.2 * large, longueur_veste, veste, Vector3(1.03, 1.0, 0.72))
	v.name = "Veste"
	# Ouverture de la veste : bande de chemise visible devant.
	_boite(visuel, "Plastron", Vector3(0, 1.33, -0.135 * large), Vector3(0.09, 0.34, 0.02), haut)
	# Bras.
	for cote in [-1.0, 1.0]:
		_capsule(visuel, "Bras", Vector3(cote * (0.25 * large), 1.15, 0), 0.06, 0.62, veste)
		_sphere(visuel, "Main", Vector3(cote * (0.25 * large), 0.83, 0), 0.055, peau)
	# Cou et tête.
	_capsule(visuel, "Cou", Vector3(0, 1.57, 0), 0.05, 0.14, peau)
	_sphere(visuel, "Tete", Vector3(0, 1.7, 0), 0.11, peau, Vector3(0.92, 1.08, 1.0))
	_sphere(visuel, "Nez", Vector3(0, 1.69, -0.105), 0.022, peau, Vector3(0.8, 1.0, 1.3))
	for cote in [-1.0, 1.0]:
		_sphere(visuel, "Oeil", Vector3(cote * 0.038, 1.725, -0.095), 0.012, _mat("#1c1714"))
	_sphere(visuel, "Cheveux", Vector3(0, 1.75, 0.015), 0.112, cheveux, Vector3(0.95, 0.75, 1.02))
	if profil.get("moustache", false):
		_boite(visuel, "Moustache", Vector3(0, 1.655, -0.103), Vector3(0.07, 0.015, 0.015), cheveux)
	if profil.get("lunettes", false):
		var monture := _mat("#202020")
		for cote in [-1.0, 1.0]:
			_boite(visuel, "Verre", Vector3(cote * 0.04, 1.725, -0.112), Vector3(0.05, 0.03, 0.006), monture)
		_boite(visuel, "Pont", Vector3(0, 1.73, -0.112), Vector3(0.03, 0.006, 0.006), monture)
	if profil.has("foulard"):
		_capsule(visuel, "Foulard", Vector3(0, 1.55, 0), 0.075, 0.12, _mat(profil.foulard))
	if profil.get("casque_radio", false):
		_capsule(visuel, "CasqueRadio", Vector3(0, 1.56, 0.02), 0.085, 0.07, _mat("#3a3a3a"), Vector3(1.0, 0.5, 1.0))
	match String(profil.get("coiffe", "")):
		"casquette":
			var c := _mat(profil.get("coiffe_couleur", "#4d5852"))
			_cylindre(visuel, "Casquette", Vector3(0, 1.82, 0), 0.12, 0.08, c, Vector3(1.0, 1.0, 1.1))
			_boite(visuel, "Visiere", Vector3(0, 1.79, -0.13), Vector3(0.17, 0.015, 0.09), _mat("#1d1d1b"))
		"bonnet":
			_sphere(visuel, "Bonnet", Vector3(0, 1.79, 0.01), 0.118, _mat(profil.get("coiffe_couleur", "#5c6457")), Vector3(1.0, 0.7, 1.05))
		"beret":
			_cylindre(visuel, "Beret", Vector3(0, 1.81, 0.02), 0.125, 0.04, _mat(profil.get("coiffe_couleur", "#3e3430")))

	_finir(corps, profil, id_entite, echelle, large)
	return corps


## Modèle 3D du profil (GLB modelé à la taille réelle, tourné vers -Z), ou null.
static func charger_modele(profil: Dictionary) -> Node3D:
	var chemin := String(profil.get("modele", ""))
	if chemin.is_empty() or not ResourceLoader.exists(chemin):
		return null
	var scene := load(chemin) as PackedScene
	if scene == null:
		return null
	var racine := Node3D.new()
	racine.name = "Visuel"
	var instance := scene.instantiate() as Node3D
	instance.name = "Modele"
	# Blender exporte le regard vers +Z ; le jeu regarde vers -Z.
	instance.rotation.y = PI
	racine.add_child(instance)
	return racine


static func _finir(corps: StaticBody3D, profil: Dictionary, id_entite: String, echelle: float, large: float) -> void:
	var forme := CapsuleShape3D.new()
	forme.radius = 0.28 * large
	forme.height = 1.75 * echelle
	var col := CollisionShape3D.new()
	col.name = "Collision"
	col.shape = forme
	col.position.y = forme.height / 2.0
	corps.add_child(col)

	var nom := Label3D.new()
	nom.name = "Nom"
	nom.text = String(profil.get("nom", id_entite))
	nom.font_size = 36
	nom.pixel_size = 0.004
	nom.outline_size = 8
	nom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nom.position.y = 2.05 * echelle
	nom.modulate = Color(1, 0.95, 0.85, 0.9)
	corps.add_child(nom)


## Oie M. Piston (mascotte) : le modèle Meshy du profil « piston » (v37 : Idle d'oie, la tête suit le
## joueur), sinon une silhouette (corps ovale, long cou, bec orange). Ni nom affiché ni « Parler ».
static func construire_oie(id_entite: String) -> StaticBody3D:
	var corps := StaticBody3D.new()
	corps.name = id_entite
	var profil: Dictionary = profils().get("piston", {})
	var modele := charger_modele(profil)
	if modele != null:
		corps.add_child(modele)
		var anim := AnimationRepos.new()
		anim.name = "AnimationRepos"
		anim.os_regard = String(profil.get("os_regard", ""))
		anim.attente_gestes = Vector2(999.0, 999.0)
		corps.add_child(anim)
		_collision_oie(corps)
		return corps
	var blanc := _mat("#eee9d9")
	var orange := _mat("#d89242")
	_sphere(corps, "Corps", Vector3(0, 0.28, 0.05), 0.16, blanc, Vector3(1.0, 0.85, 1.5))
	_capsule(corps, "Cou", Vector3(0, 0.47, -0.13), 0.04, 0.3, blanc)
	_sphere(corps, "Tete", Vector3(0, 0.62, -0.17), 0.055, blanc, Vector3(0.9, 0.9, 1.2))
	_boite(corps, "Bec", Vector3(0, 0.61, -0.25), Vector3(0.04, 0.03, 0.08), orange)
	for cote in [-1.0, 1.0]:
		_sphere(corps, "Oeil", Vector3(cote * 0.035, 0.635, -0.2), 0.009, _mat("#151515"))
		_capsule(corps, "Patte", Vector3(cote * 0.06, 0.08, 0.05), 0.015, 0.16, orange)
		_boite(corps, "Pied", Vector3(cote * 0.06, 0.01, 0.0), Vector3(0.07, 0.015, 0.09), orange)
		_sphere(corps, "Aile", Vector3(cote * 0.13, 0.3, 0.07), 0.08, _mat("#ddcfb3"), Vector3(0.4, 0.8, 1.6))
	_collision_oie(corps)
	return corps


static func _collision_oie(corps: StaticBody3D) -> void:
	var col := CollisionShape3D.new()
	col.name = "Collision"
	var forme := SphereShape3D.new()
	forme.radius = 0.25
	col.shape = forme
	col.position.y = 0.3
	corps.add_child(col)


static func _mat(hex: Variant) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.html(String(hex))
	m.roughness = 0.85
	return m


static func _maille(parent: Node, nom: String, mesh: Mesh, pos: Vector3, mat: Material, echelle := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = mesh
	mi.position = pos
	mi.scale = echelle
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _capsule(parent: Node, nom: String, pos: Vector3, rayon: float, hauteur: float, mat: Material, echelle := Vector3.ONE) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = rayon
	m.height = maxf(hauteur, rayon * 2.0)
	m.radial_segments = 12
	m.rings = 4
	return _maille(parent, nom, m, pos, mat, echelle)


static func _sphere(parent: Node, nom: String, pos: Vector3, rayon: float, mat: Material, echelle := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = rayon
	m.height = rayon * 2.0
	m.radial_segments = 16
	m.rings = 8
	return _maille(parent, nom, m, pos, mat, echelle)


static func _cylindre(parent: Node, nom: String, pos: Vector3, rayon: float, hauteur: float, mat: Material, echelle := Vector3.ONE) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = rayon
	m.bottom_radius = rayon
	m.height = hauteur
	m.radial_segments = 16
	return _maille(parent, nom, m, pos, mat, echelle)


static func _boite(parent: Node, nom: String, pos: Vector3, taille: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = taille
	return _maille(parent, nom, m, pos, mat)
