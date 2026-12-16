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
@export var couleur_aiguilles := Color(0.17, 0.27, 0.19)
@export var couleur_tronc := Color(0.28, 0.2, 0.14)


func _ready() -> void:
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
			_ajouter(nom + "_" + id, m, null, par_modele[id], 0.0)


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


func _ajouter(nom: String, mesh: Mesh, couleur: Variant, positions: Array[Transform3D], hauteur: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = positions.size()
	for i in positions.size():
		mm.set_instance_transform(i, positions[i].translated_local(Vector3(0, hauteur, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nom
	mmi.multimesh = mm
	if couleur is Color:
		var m := StandardMaterial3D.new()
		m.albedo_color = couleur
		m.roughness = 0.95
		mmi.material_override = m
	add_child(mmi)
