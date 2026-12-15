extends GutTest

const DOSSIER := "user://test_sauvegardes"
var s: ServiceSauvegarde


func before_each() -> void:
	s = ServiceSauvegarde.new(DOSSIER)
	s.supprimer("slot1")


func after_all() -> void:
	ServiceSauvegarde.new(DOSSIER).supprimer("slot1")


func _etat(checkpoint: String) -> EtatJeu:
	var e := EtatJeu.new()
	e.definir_drapeau("M01_done")
	e.ajouter_indice("CL_BED")
	e.checkpoint(checkpoint, "safe_spawn_base")
	return e


func _ecrire(chemin: String, texte: String) -> void:
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	f.store_string(texte)
	f.close()


func test_sauver_puis_charger() -> void:
	assert_eq(s.sauver(_etat("CP01A"), "slot1"), OK)
	var r := s.charger("slot1")
	assert_not_null(r)
	assert_true(r.a_drapeau("M01_done"))
	assert_true(r.a_indice("CL_BED"))
	assert_eq(r.dernier_checkpoint, "CP01A")


func test_pas_de_fichier_temporaire_restant() -> void:
	s.sauver(_etat("CP01A"), "slot1")
	assert_false(FileAccess.file_exists(s.chemin("slot1") + ServiceSauvegarde.TEMPORAIRE))


func test_ancienne_sauvegarde_gardee_en_secours() -> void:
	s.sauver(_etat("CP01A"), "slot1")
	s.sauver(_etat("CP01B"), "slot1")
	assert_true(FileAccess.file_exists(s.chemin("slot1") + ServiceSauvegarde.SECOURS))
	assert_eq(s.charger("slot1").dernier_checkpoint, "CP01B")


func test_fichier_abime_reprend_la_copie_de_secours() -> void:
	s.sauver(_etat("CP01A"), "slot1")
	s.sauver(_etat("CP01B"), "slot1")
	_ecrire(s.chemin("slot1"), "{ ceci n'est pas du json")
	var r := s.charger("slot1")
	assert_not_null(r, "la copie de secours doit être chargée")
	assert_eq(r.dernier_checkpoint, "CP01A")


func test_coupure_pendant_la_sauvegarde() -> void:
	s.sauver(_etat("CP01A"), "slot1")
	_ecrire(s.chemin("slot1") + ServiceSauvegarde.TEMPORAIRE, "{\"version_form")
	var r := s.charger("slot1")
	assert_eq(r.dernier_checkpoint, "CP01A", "un .tmp à moitié écrit est ignoré")
	assert_eq(s.sauver(_etat("CP01B"), "slot1"), OK, "la sauvegarde suivante fonctionne")


func test_fichier_vide_ignore() -> void:
	s.sauver(_etat("CP01A"), "slot1")
	s.sauver(_etat("CP01B"), "slot1")
	_ecrire(s.chemin("slot1"), "")
	assert_eq(s.charger("slot1").dernier_checkpoint, "CP01A")


func test_tout_abime_renvoie_null_sans_planter() -> void:
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	_ecrire(s.chemin("slot1"), "xx")
	_ecrire(s.chemin("slot1") + ServiceSauvegarde.SECOURS, "yy")
	assert_null(s.charger("slot1"))
	assert_ne(s.derniere_erreur, "")


func test_slot_inexistant() -> void:
	assert_false(s.existe("slot1"))
	assert_null(s.charger("slot1"))


func test_version_future_refusee() -> void:
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	_ecrire(s.chemin("slot1"), JSON.stringify({"version_format": EtatJeu.VERSION_FORMAT + 1}))
	assert_null(s.charger("slot1"))
	assert_string_contains(s.derniere_erreur, "plus récente")


func test_version_absente_refusee() -> void:
	assert_eq(s.migrer({"drapeaux": []}), {})


func test_objectif_termine_ne_se_reactive_pas() -> void:
	var e := _etat("CP01B")
	e.definir_drapeau("M01_done")
	s.sauver(e, "slot1")
	var r := s.charger("slot1")
	r.definir_drapeau("M01_done")
	assert_eq(r.drapeaux.size(), e.drapeaux.size(), "pas de doublon de progression")
