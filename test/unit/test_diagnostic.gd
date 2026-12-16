extends GutTest
## Mode diagnostic (scripts/diagnostic/diagnostic.gd) : calculs du résumé et format CSV.


func test_centile() -> void:
	var v := PackedFloat32Array()
	for i in range(1, 101):
		v.append(float(i))
	assert_eq(Diagnostic.centile(v, 95.0), 95.0)
	assert_eq(Diagnostic.centile(v, 100.0), 100.0)
	assert_eq(Diagnostic.centile(PackedFloat32Array(), 95.0), -1.0, "vide : indisponible")


func test_resume_sans_temps_gpu_dit_indisponible() -> void:
	var serie: Array[PackedFloat32Array] = []
	for i in 90:
		var image := 11.0 if i % 30 else 25.0
		serie.append(PackedFloat32Array([i / 90.0, image, 2.0, 0.5, -1.0, -1.0, 400.0, 250000.0, 900.0]))
	var r := Diagnostic.resumer(serie, 90.0)
	assert_eq(r.longues, 3, "3 images au-delà de 1,5 période à 90 Hz")
	assert_eq(r.gpu_p95, -1.0)
	assert_eq(r.vram, 900.0)
	var infos := {"version": "0.3.0", "commit": "abc1234", "mode": "PC", "runtime": "aucun", "hz": 90.0, "resolution": "1920x1080", "rendu": "forward_plus"}
	var ligne := Diagnostic.ligne_resume(infos, "Cour", r)
	var champs := ligne.split(";")
	assert_eq(champs.size(), Diagnostic.ENTETE_RESUME.split(";").size(), "même nombre de colonnes que le tableau de l'audit")
	assert_eq(champs[12], "indisponible", "GPU_p95 jamais inventé")
	assert_eq(champs[14], "indisponible", "reprojection : seul le runtime la connaît")


func test_arguments_de_mesure() -> void:
	assert_eq(Diagnostic.duree_demandee(PackedStringArray(["--pc"])), 0.0)
	assert_eq(Diagnostic.duree_demandee(PackedStringArray(["--mesure=45"])), 45.0)
	assert_eq(Diagnostic.duree_demandee(PackedStringArray(["--mesure"])), 30.0)
	assert_eq(Diagnostic.zones_demandees(PackedStringArray(["--zones=cour,magasin"])), PackedStringArray(["cour", "magasin"]))
	assert_eq(Diagnostic.zones_demandees(PackedStringArray()).size(), Diagnostic.ZONES.size())


func test_enregistrement_ecrit_un_csv() -> void:
	Diagnostic.commencer("Test")
	for i in 3:
		await get_tree().process_frame
	var ligne := Diagnostic.terminer()
	assert_true(ligne.begins_with(str(ProjectSettings.get_setting("application/config/version"))))
	assert_true(DirAccess.dir_exists_absolute(Diagnostic.DOSSIER))
