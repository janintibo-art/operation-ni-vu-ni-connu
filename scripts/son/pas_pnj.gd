class_name PasPnj
extends Node3D
## Pas d'un personnage qui marche (trajet, poste, passage) : un pas tous les « longueur » mètres, sur le
## plancher sous un toit, sur le gravier dehors. Posé par construire_camp.gd sur chaque PNJ (enfant du
## corps qui se déplace) ; silencieux tant que le personnage ne bouge pas.

@export var longueur := 0.75
@export var volume_db := -3.0

var _foulee: Foulee
var _voix: AudioStreamPlayer3D
var _hasard := RandomNumberGenerator.new()


func _ready() -> void:
	_foulee = Foulee.new(longueur)
	_voix = AudioStreamPlayer3D.new()
	_voix.name = "Voix"
	_voix.bus = BanqueSons.BUS_EFFETS
	_voix.unit_size = 1.5
	_voix.max_db = 0.0
	_voix.max_distance = 20.0
	add_child(_voix)
	_hasard.seed = hash(String(get_parent().name)) if get_parent() else 0


func _physics_process(_delta: float) -> void:
	if _foulee.avancer(global_position, true):
		var sol := BanqueSons.sol("dedans" if _sous_un_toit() else "dehors")
		_voix.stream = BanqueSons.flux(BanqueSons.pas(sol, _hasard.randi()))
		_voix.pitch_scale = _hasard.randf_range(0.9, 1.05)
		_voix.volume_db = volume_db + _hasard.randf_range(-2.0, 0.0)
		_voix.play()


func _sous_un_toit() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.2, global_position + Vector3.UP * 8.0)
	if get_parent() is CollisionObject3D:
		q.exclude = [(get_parent() as CollisionObject3D).get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
