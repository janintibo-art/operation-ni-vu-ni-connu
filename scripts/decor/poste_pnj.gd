class_name PostePnj
extends Marker3D
## Deuxième poste d'un PNJ : dès que le drapeau est posé (ex. « entree_base »), le PNJ est déplacé
## sur ce repère (Ada, descendue à la Taupinière par la sortie de service ; Kranz et Enzo, à la porte
## du baraquement 6 pendant l'inspection ; Olek, à la base après la visite). Quand drapeau_fin tombe
## (s'il y en a un), ou sans le drapeau (nouvelle partie), il retourne à sa place d'origine.
## Au poste, ses maillages passent sur la couche de rendu « couche » (2 : celle de la base, lampes de
## la cave et pas de soleil ; 1 : la surface) ; à sa place d'origine, ils reprennent leur couche
## d'avant. Un PNJ qui marche (Enzo) suspend son trajet tant qu'il est au poste.
## Les drapeaux choisis tombent quand le joueur est ailleurs (dans l'escalier, dans la base...) :
## personne ne le voit changer de place.

@export var pnj: NodePath
@export var drapeau := "entree_base"
## Drapeau qui renvoie le PNJ à sa place d'origine (« » : il reste au poste).
@export var drapeau_fin := ""
@export var couche := 2

var _pnj: Node3D
var _origine: Transform3D
var _au_poste := false
## Couche d'origine de chaque maillage, notée au premier déplacement.
var _couches := {}


func _ready() -> void:
	_pnj = get_node_or_null(pnj) as Node3D
	if _pnj == null:
		push_warning("PostePnj : PNJ introuvable (%s)" % pnj)
		return
	_origine = _pnj.global_transform
	Jeu.objectif_change.connect(func(_t: String) -> void: appliquer_etat())
	Jeu.etat_remplace.connect(appliquer_etat)
	appliquer_etat()


## Le PNJ doit-il être à ce poste, pour l'état de la partie ?
func voulu() -> bool:
	return Jeu.etat.a_drapeau(drapeau) and (drapeau_fin == "" or not Jeu.etat.a_drapeau(drapeau_fin))


func est_au_poste() -> bool:
	return _pnj != null and _au_poste


## Ne déplace le PNJ que si sa place doit changer : un PNJ qui s'est tourné vers le joueur, ou qui
## marche, n'est pas ramené à chaque progrès de la partie.
func appliquer_etat() -> void:
	if _pnj == null:
		return
	var au_poste := voulu()
	if au_poste == _au_poste:
		return
	_au_poste = au_poste
	_pnj.global_transform = global_transform if au_poste else _origine
	for v: GeometryInstance3D in _pnj.find_children("*", "GeometryInstance3D", true, false):
		if not _couches.has(v):
			_couches[v] = v.layers
		v.layers = couche if au_poste else _couches[v]
	var vie := _pnj.get_node_or_null("AnimationRepos")
	if vie and vie.has_method("recaler_repos"):
		vie.recaler_repos()
	if vie and vie.has_method("suspendre_trajet"):
		vie.suspendre_trajet(au_poste)
