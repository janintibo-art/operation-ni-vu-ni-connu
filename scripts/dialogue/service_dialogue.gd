class_name ServiceDialogue
extends RefCounted
## Dialogues à choix (doc 05 : DialogueService). Logique pure, partagée PC et VR.
## Les données viennent de data/c01/dialogues.json. Une ligne applique ses
## « effets » quand elle s'affiche ; un choix applique les siens quand il est pris.
## Effets reconnus : drapeaux (liste), valeurs (dict), ajouter (dict de nombres),
## checkpoint ([id, point sûr]) : ce dernier est signalé, pas appliqué ici.
## Un dialogue qui porte une clé « bilan » (son titre dans le bilan du chapitre) retient la réponse
## prise : valeur choix_<id du dialogue> = texte du choix (voir BilanC01).

const FICHIER := "res://data/c01/dialogues.json"

signal ligne_affichee(ligne: Dictionary)
signal termine(id_dialogue: String)
signal checkpoint_demande(id: String, point: String)

var dialogues: Dictionary = {}
var erreurs: Array[String] = []
var id_actuel := ""
var _id_ligne := ""


static func charger(fichier: String = FICHIER) -> ServiceDialogue:
	var s := ServiceDialogue.new()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(fichier)) != OK:
		s.erreurs.append("dialogues illisibles : " + fichier)
		return s
	for k in json.data:
		if not String(k).begins_with("_"):
			s.dialogues[k] = json.data[k]
	s.erreurs.append_array(s.valider())
	return s


func existe(id: String) -> bool:
	return dialogues.has(id)


func en_cours() -> bool:
	return id_actuel != ""


## Démarre un dialogue. Renvoie false s'il n'existe pas.
func demarrer(id: String, etat: EtatJeu) -> bool:
	if not existe(id):
		return false
	id_actuel = id
	_aller(String(dialogues[id].debut), etat)
	return true


## Ligne courante : {id, locuteur, texte, choix: Array[String]}, plus « son » si la réplique en demande un
## (vide si aucun dialogue).
func ligne() -> Dictionary:
	if not en_cours():
		return {}
	var l: Dictionary = dialogues[id_actuel].lignes[_id_ligne]
	var textes: Array[String] = []
	for c in l.get("choix", []):
		textes.append(String(c.texte))
	var d := {"id": _id_ligne, "locuteur": String(l.get("locuteur", "")), "texte": String(l.texte), "choix": textes}
	# Bruit que demande la réplique (tampon, punaise…), joué par le directeur du son quand elle s'affiche.
	if l.has("son"):
		d["son"] = String(l.son)
	return d


func a_des_choix() -> bool:
	return en_cours() and not ligne().choix.is_empty()


## Passe à la suite (ligne sans choix). Renvoie false si un choix est attendu.
func avancer(etat: EtatJeu) -> bool:
	if not en_cours() or a_des_choix():
		return false
	var l: Dictionary = dialogues[id_actuel].lignes[_id_ligne]
	if l.has("suivant"):
		_aller(String(l.suivant), etat)
	else:
		_finir()
	return true


## Prend le choix n° i (à partir de 0).
func choisir(i: int, etat: EtatJeu) -> bool:
	if not a_des_choix():
		return false
	var choix: Array = dialogues[id_actuel].lignes[_id_ligne].choix
	if i < 0 or i >= choix.size():
		return false
	var c: Dictionary = choix[i]
	appliquer_effets(c.get("effets", {}), etat)
	if dialogues[id_actuel].has("bilan"):
		etat.definir_valeur("choix_" + id_actuel, String(c.texte))
	if c.has("suivant"):
		_aller(String(c.suivant), etat)
	else:
		_finir()
	return true


## Abandon (dialogue interrompable) : les effets déjà appliqués restent.
func interrompre() -> void:
	if en_cours():
		_finir()


func appliquer_effets(effets: Dictionary, etat: EtatJeu) -> void:
	for d in effets.get("drapeaux", []):
		etat.definir_drapeau(String(d))
	var valeurs: Dictionary = effets.get("valeurs", {})
	for k in valeurs:
		etat.definir_valeur(String(k), valeurs[k])
	var ajouts: Dictionary = effets.get("ajouter", {})
	for k in ajouts:
		etat.definir_valeur(String(k), float(etat.valeur(String(k), 0)) + float(ajouts[k]))
	if effets.has("checkpoint"):
		var cp: Array = effets.checkpoint
		checkpoint_demande.emit(String(cp[0]), String(cp[1]))


## Vérifie que chaque « suivant » mène à une ligne existante.
func valider() -> Array[String]:
	var e: Array[String] = []
	for id in dialogues:
		var d: Dictionary = dialogues[id]
		if not d.has("lignes") or not d.lignes.has(String(d.get("debut", ""))):
			e.append(id + " : ligne de début absente")
			continue
		for lid in d.lignes:
			var l: Dictionary = d.lignes[lid]
			if not l.has("texte"):
				e.append("%s/%s : texte manquant" % [id, lid])
			var suites: Array = []
			if l.has("suivant"):
				suites.append(l.suivant)
			for c in l.get("choix", []):
				if c.has("suivant"):
					suites.append(c.suivant)
			for s in suites:
				if not d.lignes.has(String(s)):
					e.append("%s/%s : suite inconnue %s" % [id, lid, s])
	return e


func _aller(id_ligne: String, etat: EtatJeu) -> void:
	_id_ligne = id_ligne
	appliquer_effets(dialogues[id_actuel].lignes[id_ligne].get("effets", {}), etat)
	ligne_affichee.emit(ligne())


func _finir() -> void:
	var id := id_actuel
	id_actuel = ""
	_id_ligne = ""
	termine.emit(id)
