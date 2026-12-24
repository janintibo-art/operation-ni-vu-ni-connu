class_name VisibleSelonEtat
extends Node3D
## Montre ce nœud, et laisse viser ses Interactif, seulement quand le drapeau est posé et tant que
## drapeau_fin (s'il y en a un) n'est pas tombé. Ex. : la circulaire n'est sur la table de Pappel
## qu'à partir de M03. Se remet à jour à chaque progrès et à chaque nouvelle partie.

@export var drapeau := ""
## Drapeau qui fait de nouveau disparaître le nœud (« » : il reste).
@export var drapeau_fin := ""


func _ready() -> void:
	Jeu.objectif_change.connect(func(_t: String) -> void: maj())
	Jeu.etat_remplace.connect(maj)
	maj()


func voulu() -> bool:
	return Jeu.etat.a_drapeau(drapeau) and (drapeau_fin == "" or not Jeu.etat.a_drapeau(drapeau_fin))


func maj() -> void:
	var oui := voulu()
	visible = oui
	_activer(self, oui)


func _activer(n: Node, oui: bool) -> void:
	for c in n.get_children():
		if c is Interactif:
			(c as Interactif).actif = oui
		_activer(c, oui)
