extends Node
## Autoload : installe les contrôles au démarrage du jeu.


func _ready() -> void:
	ControlesJeu.installer()
