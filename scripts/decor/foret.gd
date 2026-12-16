class_name Foret
extends Node3D
## Forêt de sapins stylisés générée au lancement (MultiMesh : peu coûteux en VR).
## Générée à l'exécution car les MultiMesh préparés en mode sans affichage
## perdent leurs positions à la sauvegarde de la scène.

@export var nombre := 320
@export var graine := 47
@export var etendue := 150.0
## Rectangle sans arbres (xmin, zmin, xmax, zmax) : le camp et ses abords.
@export var zone_libre := Rect2(-42, -38, 84, 78)
## Couloir sans arbres pour la route au sud du portail (demi-largeur).
@export var demi_largeur_route := 8.0
@export var couleur_aiguilles := Color(0.17, 0.27, 0.19)
@export var couleur_tronc := Color(0.28, 0.2, 0.14)


func _ready() -> void:
	var positions := calculer_positions()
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
		var s := hasard.randf_range(0.7, 1.5)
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


func _ajouter(nom: String, mesh: Mesh, couleur: Color, positions: Array[Transform3D], hauteur: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = positions.size()
	for i in positions.size():
		mm.set_instance_transform(i, positions[i].translated_local(Vector3(0, hauteur, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nom
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.roughness = 0.95
	mmi.material_override = m
	add_child(mmi)
