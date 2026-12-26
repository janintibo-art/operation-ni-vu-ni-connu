extends GutTest
## Visages (v25-v26, v40 pour les modèles légers) : formes ajoutées aux personnages par
## tools/blender/visage_meshy.py et leur jeu en partie.

const FORMES := ["parler", "cligner", "sourire", "serieux", "sourcils_hauts", "sourcils_fronces", "mecontent"]


func _pnj(id: String) -> StaticBody3D:
	var p := FabriquePersonnage.construire("npc_" + id, FabriquePersonnage.profils()[id])
	add_child_autofree(p)
	return p


## Triangles avant visage (preparer_meshy.py) : 45 000 pour le trio, 30 000 pour les PNJ secondaires.
const BUDGET := {"julo": 45000, "kranz": 45000, "boulon": 45000, "enzo": 30000, "magasinier": 30000}
## v40 : modèles légers de Tibo (3 500 à 4 700 triangles), visage redécoupé autour de la bouche et des
## sourcils, paupières en grille : triangles avec le visage, tels que Godot les importe.
const LEGERS := {"ada": 7863, "olek": 7307, "pappel": 8223, "kessel": 9274}


func test_chaque_personnage_a_ses_formes_de_visage() -> void:
	for id in BUDGET.keys() + LEGERS.keys():
		var scene: Node = load("res://assets/personnages/%s.glb" % id).instantiate()
		autofree(scene)
		var mis := scene.find_children("*", "MeshInstance3D", true, false).filter(
			func(m: MeshInstance3D) -> bool: return m.mesh.get_blend_shape_count() > 0)
		assert_eq(mis.size(), 1, "%s : un maillage à formes" % id)
		if mis.is_empty():
			continue
		var mi: MeshInstance3D = mis[0]
		var noms := []
		for i in mi.mesh.get_blend_shape_count():
			noms.append(String(mi.mesh.get_blend_shape_name(i)))
		for f in FORMES:
			assert_has(noms, f, "%s : forme %s" % [id, f])
		# Peau + fond de bouche : 2 matériaux, dans le budget (2 à 4).
		assert_eq(mi.mesh.get_surface_count(), 2, "%s : 2 matériaux" % id)
		var tris := 0
		for s in mi.mesh.get_surface_count():
			tris += mi.mesh.surface_get_array_index_len(s) / 3
		if LEGERS.has(id):
			# Le redécoupage reste sous 10 000 triangles (modèles légers : fluidité en casque).
			assert_almost_eq(tris, int(LEGERS[id]), 50, "%s : triangles avec le visage (%d)" % [id, tris])
			assert_lt(tris, 10000, "%s : moins de 10 000 triangles" % id)
			continue
		# Fente, paupières et fond de bouche ajoutent quelques centaines de triangles.
		assert_between(tris, int(BUDGET[id]) - 1000, int(BUDGET[id]) + 1500, "%s : budget de triangles tenu (%d)" % [id, tris])


func test_tous_les_pnj_ont_un_visage() -> void:
	for id in BUDGET.keys() + LEGERS.keys():
		assert_true((_pnj(id).get_node("AnimationRepos") as AnimationRepos).a_un_visage(), id)


func test_la_bouche_remue_le_temps_de_la_replique() -> void:
	var vie: AnimationRepos = _pnj("julo").get_node("AnimationRepos")
	vie.set_process(false)
	vie._prochain_clin = 999.0
	vie.parler_pendant("Je dors donc dans un casier ?")
	var maxi := 0.0
	var mini := 1.0
	var t := 0.0
	while t < 1.5:
		var v := vie.valeurs_voulues(0.02)
		maxi = maxf(maxi, v.parler)
		mini = minf(mini, v.parler)
		t += 0.02
	assert_gt(maxi, 0.3, "la bouche s'ouvre")
	assert_lt(mini, 0.1, "et se referme entre deux syllabes")
	assert_almost_eq(float(vie.valeurs_voulues(0.02).sourcils_hauts), 0.6, 0.001, "une question lève les sourcils")
	while t < 5.0:
		vie.valeurs_voulues(0.05)
		t += 0.05
	assert_eq(float(vie.valeurs_voulues(0.02).parler), 0.0, "bouche fermée une fois la réplique dite")


func test_il_cligne_des_yeux() -> void:
	var vie: AnimationRepos = _pnj("julo").get_node("AnimationRepos")
	vie.set_process(false)
	var clins := 0
	var avant := 0.0
	for i in 500:
		var c := float(vie.valeurs_voulues(0.02).cligner)
		if c > 0.9 and avant <= 0.9:
			clins += 1
		avant = c
	assert_between(clins, 1, 6, "1 à 6 clignements en 10 s")


func test_un_geste_change_l_expression() -> void:
	var vie: AnimationRepos = _pnj("julo").get_node("AnimationRepos")
	vie.set_process(false)
	assert_true(vie.jouer_geste("secouer_tete"))
	var v := vie.valeurs_voulues(0.02)
	assert_almost_eq(float(v.mecontent), 0.8, 0.001)
	assert_almost_eq(float(v.sourcils_fronces), 0.7, 0.001)
	vie._jouer_repos()
	assert_eq(float(vie.valeurs_voulues(0.02).mecontent), 0.0, "visage neutre au repos")


func test_les_formes_sont_appliquees_au_maillage() -> void:
	var p := _pnj("julo")
	var vie: AnimationRepos = p.get_node("AnimationRepos")
	vie._prochain_clin = 999.0
	vie.jouer_geste("hocher_tete")
	await wait_seconds(0.6)
	assert_gt(vie._visage.get_blend_shape_value(vie._formes["sourire"]), 0.5, "le sourire monte en douceur")
