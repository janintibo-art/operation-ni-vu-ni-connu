class_name ModeJeu
extends RefCounted
## Choix du mode au démarrage : VR si un casque OpenXR est prêt, sinon PC.
## L'argument « --pc » (après « -- » sur la ligne de commande) force le mode PC.

const PC := "pc"
const VR := "vr"


static func choisir(xr_pret: bool, arguments: PackedStringArray) -> String:
	if arguments.has("--pc"):
		return PC
	return VR if xr_pret else PC


## Vrai si l'interface OpenXR a démarré (runtime présent et casque connecté).
static func openxr_pret() -> bool:
	var xr := XRServer.find_interface("OpenXR")
	return xr != null and xr.is_initialized()
