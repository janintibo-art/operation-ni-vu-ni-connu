class_name CadranP02
extends Node3D
## Un cadran de l'étagère (P02). Son modèle « cadran » porte les quatre emblèmes de
## PuzzleP02Cadrans.SYMBOLES à 90° l'un de l'autre, dans le sens inverse des aiguilles d'une montre
## en partant du haut : tourner le nœud de -k quarts de tour (axe Z, face vers +Z) met l'emblème k en haut.
## Il tourne toujours dans le même sens, comme le puzzle (emblème suivant à chaque appui).

## 0, 1 ou 2 : cadran I, II ou III.
@export var indice := 0
@export var duree := 0.25

var _tween: Tween
## Cliquet du cadran qui tourne (son « cadran »).
var _son: AudioStreamPlayer3D


func _ready() -> void:
	_son = AudioStreamPlayer3D.new()
	_son.name = "Son"
	_son.bus = BanqueSons.BUS_EFFETS
	_son.unit_size = 1.5
	_son.max_db = 0.0
	_son.stream = BanqueSons.flux("cadran")
	add_child(_son)
	Jeu.cadran_change.connect(_sur_cadran)
	Jeu.etat_remplace.connect(appliquer_etat)
	appliquer_etat()


## Position affichée : celle du puzzle, ou la solution si le passage est déjà ouvert (partie rechargée).
func position_courante() -> int:
	if Jeu.etat.a_drapeau("base_open"):
		return PuzzleP02Cadrans.SYMBOLES.find(PuzzleP02Cadrans.SOLUTION[indice])
	return Jeu.p02.positions[indice]


func symbole_affiche() -> String:
	var k := posmod(roundi(-rotation.z / (PI / 2.0)), PuzzleP02Cadrans.SYMBOLES.size())
	return PuzzleP02Cadrans.SYMBOLES[k]


func appliquer_etat() -> void:
	if _tween:
		_tween.kill()
	rotation.z = -position_courante() * PI / 2.0


func _sur_cadran(i: int, symbole: String) -> void:
	if i != indice:
		return
	var k := PuzzleP02Cadrans.SYMBOLES.find(symbole)
	if k < 0:
		return
	if _tween:
		_tween.kill()
	# Quart(s) de tour dans le sens des aiguilles d'une montre jusqu'à l'emblème demandé.
	var ecart := fposmod(rotation.z + k * PI / 2.0, TAU)
	if ecart < 0.01:
		return
	if _son.stream != null and _son.is_inside_tree():
		_son.play()
		get_tree().call_group(BanqueSons.GROUPE_SOUS_TITRES, "sous_titrer", "cadran", global_position)
	_tween = create_tween()
	_tween.tween_property(self, "rotation:z", rotation.z - ecart, duree).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
