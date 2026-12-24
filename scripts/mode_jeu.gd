class_name ModeJeu
extends RefCounted
## Choix du mode au démarrage : VR si un casque OpenXR est prêt, sinon PC.
## L'argument « --pc » (après « -- » sur la ligne de commande) force le mode PC.

const PC := "pc"
const VR := "vr"

## Tests et captures : impose un mode (« vr » sans casque : le joueur VR rend son image comme une
## caméra ordinaire, sans OpenXR). Vide : choix normal.
static var force := ""


static func choisir(xr_pret: bool, arguments: PackedStringArray) -> String:
	if arguments.has("--pc"):
		return PC
	return VR if xr_pret else PC


## Mode de la partie : celui qui est imposé, sinon VR si un casque est prêt (sauf « --pc »).
static func du_jeu() -> String:
	if force != "":
		return force
	return choisir(openxr_pret(), OS.get_cmdline_user_args())


## Vrai si l'interface OpenXR a démarré (runtime présent et casque connecté).
static func openxr_pret() -> bool:
	var xr := XRServer.find_interface("OpenXR")
	return xr != null and xr.is_initialized()
