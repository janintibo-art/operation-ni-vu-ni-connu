class_name PostePnj
extends Marker3D
## Deuxième poste d'un PNJ : dès que le drapeau est posé (ex. « entree_base »), le PNJ est déplacé
## sur ce repère (Ada, descendue à la Taupinière par la sortie de service) ; sans le drapeau
## (nouvelle partie), il retourne à sa place d'origine. Au poste, ses maillages passent sur la couche
## de rendu « couche » (celle de la base : lampes de la cave, pas de soleil) ; à sa place d'origine,
## ils reprennent leur couche d'avant. Le déplacement se fait quand le joueur est ailleurs (le
## drapeau entree_base tombe alors qu'il est encore dans le couloir de l'escalier).

@export var pnj: NodePath
@export var drapeau := "entree_base"
@export var couche := 2

var _pnj: Node3D
var _origine: Transform3D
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


func est_au_poste() -> bool:
	return _pnj != null and _pnj.global_transform.is_equal_approx(global_transform)


func appliquer_etat() -> void:
	if _pnj == null:
		return
	var au_poste := Jeu.etat.a_drapeau(drapeau)
	var cible := global_transform if au_poste else _origine
	if _pnj.global_transform.is_equal_approx(cible):
		return
	_pnj.global_transform = cible
	for v: GeometryInstance3D in _pnj.find_children("*", "GeometryInstance3D", true, false):
		if not _couches.has(v):
			_couches[v] = v.layers
		v.layers = couche if au_poste else _couches[v]
	var vie := _pnj.get_node_or_null("AnimationRepos")
	if vie and vie.has_method("recaler_repos"):
		vie.recaler_repos()
