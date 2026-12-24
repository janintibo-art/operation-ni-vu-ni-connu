extends SceneTree
## Plan des parcours de mesure (scripts/diagnostic/parcours_mesure.gd) vu de dessus : la cour et la
## Taupinière, les trois boucles en couleur, les sauts, les passages et les départs.
##   xvfb-run -a -s "-screen 0 1200x1200x24" godot --path . --resolution 1200x1200 -s tools/plan_parcours.gd -- --sortie=DOSSIER
## Sans nommer de classe qui utilise l'autoload Jeu : ce script est compilé avant les autoloads.

const COULEURS := {"cour": Color(1.0, 0.5, 0.05), "base": Color(0.1, 0.75, 1.0), "passage": Color(0.95, 0.2, 0.75)}
const NOMS_PASSAGES := {"sortie": "sortie de service", "trappe": "trappe", "point_sur": "point sûr", "menu": "menu puis reprise"}
## Vues : centre de la caméra orthographique (au-dessus), côté de l'image en mètres, et l'étage montré
## (« surface » : tout ce qui est au-dessus de -1,7 m ; « base » : en dessous).
const VUES := [
	{"nom": "plan_parcours_surface", "centre": Vector3(-3.0, 30.0, 5.0), "taille": 56.0, "etage": "surface", "texte": 0.02, "trait": 0.28},
	{"nom": "plan_parcours_base", "centre": Vector3(-19.0, -1.35, 7.6), "taille": 13.5, "etage": "base", "texte": 0.0055, "trait": 0.09},
]

var _sortie := "user://plan_parcours"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
	DirAccess.make_dir_recursive_absolute(_sortie)
	var parcours: GDScript = load("res://scripts/diagnostic/parcours_mesure.gd")
	var jeu: Node = root.get_node("Jeu")
	jeu.call("nouvelle_partie")
	jeu.set("sauvegarde_active", false)
	for d in parcours.get("DRAPEAUX"):
		jeu.get("etat").call("definir_drapeau", d)
	for i in parcours.get("INDICES"):
		jeu.get("etat").call("ajouter_indice", i)
	var scene: Node3D = load("res://scenes/camp/camp_c01.tscn").instantiate()
	root.add_child(scene)
	for i in 10:
		await process_frame
	scene.set_process(false)
	scene.get_node("Interface").visible = false
	root.get_node("Diagnostic").get_node("Panneau").visible = false
	var joueur: Node3D = scene.get("joueur")
	joueur.set_physics_process(false)
	joueur.global_position = Vector3(40, -20, 40)
	for v: Dictionary in VUES:
		var calque := Node3D.new()
		scene.add_child(calque)
		for id: String in parcours.get("ORDRE"):
			_tracer(calque, scene, parcours.call("programme", id), id, parcours.get("PARCOURS")[id].nom, v)
		var cam := Camera3D.new()
		scene.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = v.taille
		cam.near = 0.05
		cam.far = 60.0 if v.etage == "surface" else 4.0
		cam.global_position = v.centre
		cam.rotation_degrees = Vector3(-90, 0, 0)
		cam.make_current()
		var legende := _legende(parcours, v)
		root.add_child(legende)
		for i in 12:
			await process_frame
		var image := root.get_viewport().get_texture().get_image()
		var chemin := "%s/%s.png" % [_sortie, v.nom]
		image.save_png(chemin)
		print("Plan : ", chemin)
		legende.free()
		calque.free()
		cam.free()
	quit(0)


## Trace une boucle sur l'étage de la vue : rubans entre les sauts, points de saut, passages, départ.
func _tracer(calque: Node3D, scene: Node3D, prog: Dictionary, id: String, nom: String, v: Dictionary) -> void:
	var couleur: Color = COULEURS[id]
	var avant := Vector3.INF
	var premier := true
	for e: Dictionary in prog.evenements:
		var p := _sol(scene, e.pos)
		var surface := p.y > -1.7
		var dans_la_vue: bool = surface == (v.etage == "surface")
		if e.type == "action":
			var depart_dans_la_vue: bool = avant != Vector3.INF and (avant.y > -1.7) == (v.etage == "surface")
			if depart_dans_la_vue:
				_rond(calque, avant, couleur, v.trait * 2.2)
				_texte(calque, avant + Vector3(0, 0.3, -v.trait * 5.0), NOMS_PASSAGES.get(e.nom, e.nom), couleur, v.texte)
			elif dans_la_vue:
				# Arrivée d'un passage pris à l'autre étage (la trappe vue de la Taupinière...).
				_rond(calque, p, couleur.lightened(0.3), v.trait * 1.8)
				_texte(calque, p + Vector3(0, 0.3, v.trait * 5.0), "arrivée : " + String(NOMS_PASSAGES.get(e.nom, e.nom)), couleur, v.texte * 0.9)
			avant = p
			continue
		if premier:
			if dans_la_vue:
				_rond(calque, p, couleur.lightened(0.5), v.trait * 2.6)
				_texte(calque, p + Vector3(0, 0.3, v.trait * 6.0), nom + " : départ", couleur, v.texte * 1.15)
			premier = false
		elif avant != Vector3.INF and avant.distance_to(p) > 0.01:
			var milieu_surface := (avant.y + p.y) / 2.0 > -1.7
			if milieu_surface == (v.etage == "surface") or (v.etage == "base" and p.y < -0.2):
				_ruban(calque, avant, p, couleur, v.trait)
				if e.saut:
					_rond(calque, p, couleur, v.trait * 1.1)
		avant = p


func _sol(scene: Node3D, pos: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.2, pos + Vector3.DOWN * 1.5)
	q.collide_with_areas = false
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else pos


func _materiau(couleur: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = couleur
	m.no_depth_test = true
	m.render_priority = 10
	return m


func _ruban(calque: Node3D, a: Vector3, b: Vector3, couleur: Color, largeur: float) -> void:
	var m := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = Vector3(largeur, 0.02, a.distance_to(b))
	boite.material = _materiau(couleur)
	m.mesh = boite
	calque.add_child(m)
	m.global_position = (a + b) / 2.0 + Vector3.UP * 0.15
	m.look_at(b + Vector3.UP * 0.15, Vector3.UP if absf(a.y - b.y) < a.distance_to(b) * 0.99 else Vector3.FORWARD)


func _rond(calque: Node3D, p: Vector3, couleur: Color, rayon: float) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = rayon
	c.bottom_radius = rayon
	c.height = 0.03
	c.material = _materiau(couleur.darkened(0.15))
	m.mesh = c
	calque.add_child(m)
	m.global_position = p + Vector3.UP * 0.18


func _texte(calque: Node3D, p: Vector3, texte: String, couleur: Color, pixel: float) -> void:
	var l := Label3D.new()
	l.text = texte
	l.font_size = 48
	l.outline_size = 14
	l.pixel_size = pixel
	l.modulate = couleur.lightened(0.35)
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.no_depth_test = true
	l.render_priority = 20
	l.outline_render_priority = 19
	calque.add_child(l)
	l.global_position = p
	l.rotation_degrees = Vector3(-90, 0, 0)


## Légende (2D) : couleurs, durée d'une boucle, sauts et crans.
func _legende(parcours: GDScript, v: Dictionary) -> CanvasLayer:
	var calque := CanvasLayer.new()
	var fond := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.72)
	style.set_content_margin_all(14)
	fond.add_theme_stylebox_override("panel", style)
	fond.position = Vector2(16, 16)
	var boite := VBoxContainer.new()
	fond.add_child(boite)
	var titre := Label.new()
	titre.text = "Parcours de mesure : %s (nord en haut)" % ("la surface" if v.etage == "surface" else "la Taupinière, sous le baraquement 6")
	titre.add_theme_font_size_override("font_size", 22)
	boite.add_child(titre)
	for id: String in parcours.get("ORDRE"):
		var l := Label.new()
		var boucle: float = parcours.call("programme", id).duree_boucle
		l.text = "■ %s : boucle de %d s, refaite pendant 5 minutes" % [parcours.get("PARCOURS")[id].nom, roundi(boucle)]
		l.add_theme_color_override("font_color", COULEURS[id].lightened(0.25))
		l.add_theme_font_size_override("font_size", 19)
		boite.add_child(l)
	var note := Label.new()
	note.text = "Un point = un saut (2,5 m toutes les 1,25 s) ; gros points : passages du jeu"
	note.add_theme_font_size_override("font_size", 16)
	boite.add_child(note)
	calque.add_child(fond)
	return calque
