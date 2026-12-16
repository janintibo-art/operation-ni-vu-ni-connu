class_name Foret
extends Node3D
## Forêt de sapins générée au lancement (MultiMesh : peu coûteux en VR).
## Sapins, rochers et souches viennent de Blender (assets/objets/, tools/blender/creer_objets.py) ;
## sans ces modèles, on retombe sur des cônes simples.
## Générée à l'exécution car les MultiMesh préparés en mode sans affichage
## perdent leurs positions à la sauvegarde de la scène.

@export var nombre := 500
@export var graine := 47
@export var etendue := 150.0
## Rectangle sans arbres (xmin, zmin, xmax, zmax) : le camp et ses abords.
@export var zone_libre := Rect2(-42, -38, 84, 78)
## Couloir sans arbres pour la route au sud du portail (demi-largeur).
@export var demi_largeur_route := 8.0
@export var modeles_sapins: Array[String] = ["sapin_a", "sapin_b", "sapin_c"]
@export var nombre_rochers := 70
@export var nombre_souches := 18
## Découpe chaque variante en cellules carrées (un MultiMesh par cellule) : Godot écarte alors les
## cellules hors du champ de vision au lieu de dessiner toute la forêt. « -- --foret=bloc » revient
## à un seul MultiMesh par variante, pour comparer les mesures (mode diagnostic, F4).
@export var par_cellules := true
@export var taille_cellule := 64.0
## Rochers et souches ne sont plus dessinés au-delà de cette distance (m) ; 0 = toujours.
@export var distance_petits_objets := 90.0
@export var couleur_aiguilles := Color(0.17, 0.27, 0.19)
@export var couleur_tronc := Color(0.28, 0.2, 0.14)


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--foret=bloc"):
		par_cellules = false
	var positions := calculer_positions()
	var mailles: Array[Mesh] = []
	for id in modeles_sapins:
		var m := maille_modele(id)
		if m:
			mailles.append(m)
	if mailles.is_empty():
		_ancienne_foret(positions)
	else:
		for k in mailles.size():
			var part: Array[Transform3D] = []
			for i in positions.size():
				if i % mailles.size() == k:
					part.append(positions[i])
			_ajouter("Sapins_%d" % k, mailles[k], null, part, 0.0)
	_semer(["rocher_a", "rocher_b"], nombre_rochers, graine + 1, 0.6, 1.7, "Rochers")
	_semer(["souche"], nombre_souches, graine + 2, 0.8, 1.2, "Souches")


## Maillage d'un modèle Blender (premier MeshInstance3D de la scène glTF), ou null.
static func maille_modele(id: String) -> Mesh:
	var chemin := "res://assets/objets/%s.gltf" % id
	if not ResourceLoader.exists(chemin):
		return null
	var scene: Node = (load(chemin) as PackedScene).instantiate()
	var mi := scene.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (mi[0] as MeshInstance3D).mesh if mi.size() > 0 else null
	scene.free()
	return m


func _semer(ids: Array, n: int, g: int, s_min: float, s_max: float, nom: String) -> void:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = g
	var par_modele := {}
	var essais := 0
	var poses := 0
	while poses < n and essais < n * 30:
		essais += 1
		var x := hasard.randf_range(-etendue * 0.7, etendue * 0.7)
		var z := hasard.randf_range(-etendue * 0.7, etendue * 0.7)
		if zone_libre.grow(-4.0).has_point(Vector2(x, z)):
			continue
		if absf(x) < demi_largeur_route and z > zone_libre.end.y - 12.0:
			continue
		var s := hasard.randf_range(s_min, s_max)
		var b := Basis(Vector3.UP, hasard.randf() * TAU).scaled(Vector3(s, s * hasard.randf_range(0.7, 1.1), s))
		var id: String = ids[poses % ids.size()]
		if not par_modele.has(id):
			var liste: Array[Transform3D] = []
			par_modele[id] = liste
		par_modele[id].append(Transform3D(b, Vector3(x, 0, z)))
		poses += 1
	for id in par_modele:
		var m := maille_modele(id)
		if m:
			_ajouter(nom + "_" + id, m, null, par_modele[id], 0.0, distance_petits_objets)


func _ancienne_foret(positions: Array[Transform3D]) -> void:
	var couronne := _maille_couronne()
	var tronc := CylinderMesh.new()
	tronc.top_radius = 0.18
	tronc.bottom_radius = 0.25
	tronc.height = 2.4
	tronc.radial_segments = 6
	_ajouter("Sapins", couronne, couleur_aiguilles, positions, 0.0)
	_ajouter("Troncs", tronc, couleur_tronc, positions, 1.2)


func calculer_positions() -> Array[Transform3D]:
	var hasard := RandomNumberGenerator.new()
	hasard.seed = graine
	var positions: Array[Transform3D] = []
	var essais := 0
	while positions.size() < nombre and essais < nombre * 20:
		essais += 1
		var x := hasard.randf_range(-etendue, etendue)
		var z := hasard.randf_range(-etendue, etendue)
		if zone_libre.has_point(Vector2(x, z)):
			continue
		if absf(x) < demi_largeur_route and z > zone_libre.end.y - 12.0:
			continue
		var s := hasard.randf_range(0.75, 1.3)
		var b := Basis(Vector3.UP, hasard.randf() * TAU).scaled(Vector3(s, s * hasard.randf_range(0.9, 1.3), s))
		positions.append(Transform3D(b, Vector3(x, 0, z)))
	return positions


func _maille_couronne() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for etage in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2.2 - etage * 0.55
		cone.height = 3.0
		cone.radial_segments = 9
		st.append_from(cone, 0, Transform3D(Basis(), Vector3(0, 3.2 + etage * 1.6, 0)))
	return st.commit()


func _ajouter(nom: String, mesh: Mesh, couleur: Variant, positions: Array[Transform3D], hauteur: float, distance_max := 0.0) -> void:
	var groupes := {}
	for t in positions:
		var cle := Vector2i(floori(t.origin.x / taille_cellule), floori(t.origin.z / taille_cellule)) if par_cellules else Vector2i.ZERO
		if not groupes.has(cle):
			var liste: Array[Transform3D] = []
			groupes[cle] = liste
		groupes[cle].append(t)
	var mat: StandardMaterial3D = null
	if couleur is Color:
		mat = StandardMaterial3D.new()
		mat.albedo_color = couleur
		mat.roughness = 0.95
	for cle in groupes:
		var liste: Array[Transform3D] = groupes[cle]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = liste.size()
		for i in liste.size():
			mm.set_instance_transform(i, liste[i].translated_local(Vector3(0, hauteur, 0)))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_c%d_%d" % [nom, cle.x, cle.y] if par_cellules else nom
		mmi.multimesh = mm
		mmi.material_override = mat
		if distance_max > 0.0:
			mmi.visibility_range_end = distance_max
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(mmi)
