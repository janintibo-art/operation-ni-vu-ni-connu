class_name ServiceSauvegarde
extends RefCounted
## Sauvegarde et chargement (doc 05 : SaveService).
## Écriture sûre : fichier temporaire vérifié, ancienne sauvegarde gardée en
## « .bak », puis remplacement. Au chargement, si le fichier principal est
## abîmé, on reprend la copie de secours. Une erreur n'efface jamais rien.

const EXTENSION := ".json"
const SECOURS := ".bak"
const TEMPORAIRE := ".tmp"

var dossier := "user://sauvegardes"
var derniere_erreur := ""


func _init(dossier_sauvegardes: String = "user://sauvegardes") -> void:
	dossier = dossier_sauvegardes


func chemin(slot: String) -> String:
	return dossier.path_join(slot + EXTENSION)


func existe(slot: String) -> bool:
	return FileAccess.file_exists(chemin(slot)) or FileAccess.file_exists(chemin(slot) + SECOURS)


## Sauvegarde l'état dans le slot. Renvoie OK ou un code d'erreur ;
## en cas d'erreur, la sauvegarde précédente reste intacte.
func sauver(etat: EtatJeu, slot: String) -> Error:
	derniere_erreur = ""
	var err := DirAccess.make_dir_recursive_absolute(dossier)
	if err != OK:
		return _echec(err, "impossible de créer le dossier de sauvegarde")
	var texte := JSON.stringify(etat.vers_dict(), "\t")
	var principal := chemin(slot)
	var tmp := principal + TEMPORAIRE

	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return _echec(FileAccess.get_open_error(), "écriture du fichier temporaire impossible")
	f.store_string(texte)
	f.close()

	if _lire_dict(tmp).is_empty():
		DirAccess.remove_absolute(tmp)
		return _echec(ERR_FILE_CORRUPT, "le fichier écrit ne se relit pas")

	if FileAccess.file_exists(principal):
		if FileAccess.file_exists(principal + SECOURS):
			DirAccess.remove_absolute(principal + SECOURS)
		err = DirAccess.rename_absolute(principal, principal + SECOURS)
		if err != OK:
			DirAccess.remove_absolute(tmp)
			return _echec(err, "impossible de garder la copie de secours")
	err = DirAccess.rename_absolute(tmp, principal)
	if err != OK:
		return _echec(err, "impossible de remplacer la sauvegarde")
	return OK


## Charge le slot. Renvoie null si rien n'est lisible (voir derniere_erreur).
func charger(slot: String) -> EtatJeu:
	derniere_erreur = ""
	var principal := chemin(slot)
	for candidat in [principal, principal + SECOURS]:
		if not FileAccess.file_exists(candidat):
			continue
		var d := _lire_dict(candidat)
		if d.is_empty():
			continue
		var migre := migrer(d)
		if migre.is_empty():
			continue
		return EtatJeu.depuis_dict(migre)
	if derniere_erreur == "":
		derniere_erreur = "aucune sauvegarde lisible"
	return null


## Met un dictionnaire au format actuel. Dictionnaire vide = refusé.
func migrer(d: Dictionary) -> Dictionary:
	var version := int(d.get("version_format", 0))
	if version < 1:
		derniere_erreur = "format de sauvegarde inconnu"
		return {}
	if version > EtatJeu.VERSION_FORMAT:
		derniere_erreur = "sauvegarde faite par une version plus récente du jeu"
		return {}
	# Les migrations futures s'ajouteront ici : if version == 1: ... version = 2
	return d


func supprimer(slot: String) -> void:
	for c in [chemin(slot), chemin(slot) + SECOURS, chemin(slot) + TEMPORAIRE]:
		if FileAccess.file_exists(c):
			DirAccess.remove_absolute(c)


func _lire_dict(fichier: String) -> Dictionary:
	var texte := FileAccess.get_file_as_string(fichier)
	if texte == "":
		return {}
	var json := JSON.new()
	if json.parse(texte) != OK or not json.data is Dictionary:
		derniere_erreur = "fichier abîmé : " + fichier.get_file()
		return {}
	return json.data


func _echec(err: Error, message: String) -> Error:
	derniere_erreur = message + " (" + error_string(err) + ")"
	push_warning("Sauvegarde : " + derniere_erreur)
	return err
