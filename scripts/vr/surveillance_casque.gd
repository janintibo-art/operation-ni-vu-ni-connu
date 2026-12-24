class_name SurveillanceCasque
extends Node
## Recette T35 : « retirer/remettre le casque, perdre le suivi et reprendre : pause/reprise sûre ou
## sortie propre, pas de déplacement involontaire ». Écoute la session OpenXR :
## - casque retiré (capteur de présence) ou image qui n'a plus la main (menu du système, casque posé) :
##   casque_quitte, le niveau ouvre la pause ; remis, le jeu reste en pause, on reprend soi-même ;
## - session qui s'arrête (on quitte depuis le système, liaison perdue) : fin_de_session, le niveau
##   sauvegarde et quitte proprement ;
## - recentrage (bouton du système maintenu) : recentrage, la hauteur des yeux est recalée en jeu assis.
## Au démarrage, la session passe aussi par « visible » avant d'avoir la main : ce n'est pas un départ.
## VR non testée en casque : les signaux sont ceux de OpenXRInterface (Godot 4.7).

signal casque_quitte
signal fin_de_session
signal recentrage

## Vrai quand le jeu a la main (session « focused ») : c'est en la perdant qu'on part en pause.
var a_la_main := false
var _fini := false


## xr : l'interface OpenXR (XRServer.find_interface("OpenXR")) ou, dans les tests, un objet qui a les
## mêmes signaux.
func surveiller(xr: Object) -> void:
	xr.connect("session_focussed", _sur_main)
	xr.connect("session_visible", _sur_main_perdue)
	xr.connect("session_synchronized", _sur_main_perdue)
	xr.connect("user_presence_changed", _sur_presence)
	xr.connect("session_loss_pending", _sur_fin)
	xr.connect("session_stopping", _sur_fin)
	xr.connect("instance_exiting", _sur_fin)
	xr.connect("pose_recentered", func() -> void: recentrage.emit())


func _sur_main() -> void:
	a_la_main = true


func _sur_main_perdue() -> void:
	if a_la_main:
		a_la_main = false
		casque_quitte.emit()


func _sur_presence(present: bool) -> void:
	if not present:
		casque_quitte.emit()


func _sur_fin() -> void:
	if not _fini:
		_fini = true
		fin_de_session.emit()
