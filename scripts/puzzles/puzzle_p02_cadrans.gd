class_name PuzzleP02Cadrans
extends RefCounted
## P02 « Une cave qui n'est pas une cave » (C01, M02, séquence S07).
## Trois cadrans (I, II, III) montés sur l'étagère du baraquement 6 ; chacun porte les mêmes
## quatre emblèmes. Une seule combinaison sur 64 ouvre le passage : tasse, plume, clé.
## Logique pure, sans scène : partagée entre PC et VR, testée par GUT.
## Les positions des cadrans ne sont pas sauvegardées : seul « base_open » compte.

const SYMBOLES := ["tasse", "plume", "cle", "roue"]
const NOMS := {"tasse": "tasse", "plume": "plume", "cle": "clé", "roue": "roue"}
const NUMEROS := ["I", "II", "III"]
const SOLUTION := ["tasse", "plume", "cle"]
## Au repos, les trois cadrans montrent la roue (l'emblème qui ne sert à rien).
const DEPART := [3, 3, 3]

signal cadran_tourne(i: int, symbole: String)

var positions: Array[int] = []


func _init() -> void:
	positions.assign(DEPART)


## Tourne le cadran i (0, 1 ou 2) d'un cran. Renvoie l'emblème maintenant en haut, ou « » si i est faux.
func tourner(i: int) -> String:
	if i < 0 or i >= positions.size():
		return ""
	positions[i] = (positions[i] + 1) % SYMBOLES.size()
	cadran_tourne.emit(i, symbole(i))
	return symbole(i)


func symbole(i: int) -> String:
	return SYMBOLES[positions[i]]


func regler(symboles: Array) -> void:
	for i in mini(symboles.size(), positions.size()):
		var k := SYMBOLES.find(String(symboles[i]))
		if k >= 0:
			positions[i] = k
			cadran_tourne.emit(i, symbole(i))


func combinaison() -> Array[String]:
	var c: Array[String] = []
	for i in positions.size():
		c.append(symbole(i))
	return c


func est_juste() -> bool:
	for i in SOLUTION.size():
		if symbole(i) != SOLUTION[i]:
			return false
	return true


## Texte court pour le joueur : « Cadran II : plume. »
static func decrire(i: int, symbole_id: String) -> String:
	return "Cadran %s : %s." % [NUMEROS[i], NOMS.get(symbole_id, symbole_id)]
