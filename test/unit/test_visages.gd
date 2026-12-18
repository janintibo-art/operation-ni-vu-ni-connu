extends GutTest
## Visages (v25) : formes ajoutées à Julo par tools/blender/visage_meshy.py et leur jeu en partie.

const FORMES := ["parler", "cligner", "sourire", "serieux", "sourcils_hauts", "sourcils_fronces"]


func _pnj(id: String) -> StaticBody3D:
	var p := FabriquePersonnage.construire("npc_" + id, FabriquePersonnage.profils()[id])
	add_child_autofree(p)
	return p


func test_julo_a_ses_formes_de_visage() -> void:
	var scene: Node = load("res://assets/personnages/julo.glb").instantiate()
	autofree(scene)
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false).filter(
		func(m: MeshInstance3D) -> bool: return m.mesh.get_blend_shape_count() > 0)[0]
	var noms := []
	for i in mi.mesh.get_blend_shape_count():
		noms.append(String(mi.mesh.get_blend_shape_name(i)))
	for f in FORMES:
		assert_has(noms, f)
	# Peau + fond de bouche : 2 matériaux, dans le budget (2 à 4).
	assert_eq(mi.mesh.get_surface_count(), 2)
	var tris := 0
	for s in mi.mesh.get_surface_count():
		tris += mi.mesh.surface_get_array_index_len(s) / 3
	assert_between(tris, 44000, 47000, "budget de triangles tenu (45 000 + fente, paupières, fond de bouche)")


func test_seul_un_modele_avec_formes_a_un_visage() -> void:
	assert_true((_pnj("julo").get_node("AnimationRepos") as AnimationRepos).a_un_visage())
	assert_false((_pnj("kranz").get_node("AnimationRepos") as AnimationRepos).a_un_visage(), "Kranz n'a pas encore de formes")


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
	assert_almost_eq(float(v.serieux), 0.7, 0.001)
	assert_almost_eq(float(v.sourcils_fronces), 0.6, 0.001)
	vie._jouer_repos()
	assert_eq(float(vie.valeurs_voulues(0.02).serieux), 0.0, "visage neutre au repos")


func test_les_formes_sont_appliquees_au_maillage() -> void:
	var p := _pnj("julo")
	var vie: AnimationRepos = p.get_node("AnimationRepos")
	vie._prochain_clin = 999.0
	vie.jouer_geste("hocher_tete")
	await wait_seconds(0.6)
	assert_gt(vie._visage.get_blend_shape_value(vie._formes["sourire"]), 0.5, "le sourire monte en douceur")
