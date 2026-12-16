class_name QueteM01
extends RefCounted
## Mission M01 « Accueil » (C01) : étapes, objectifs et choix des dialogues.
## Tout se déduit des drapeaux de l'état : rien n'est stocké en double,
## donc une partie rechargée retrouve exactement la même étape.
##
## M01.10 parler à Kranz -> M01_lancee, mission_active = M01, CP01A
## M01.20 relever CL_BED, CL_LOCKER, CL_PACK (ordre libre, même avant M01.10)
## M01.30 P01 au guichet du magasin, voie A ou B -> assignment_valid, CP01B
## M01.40 entrer au baraquement 6, poser le paquetage, parler à Olek et Ada -> M01_done, CP01C

const INDICES := ["CL_BED", "CL_LOCKER", "CL_PACK"]

const OBJECTIFS := {
	"M01.10": "Se présenter au sergent Kranz, à l'accueil.",
	"M01.20": "Vérifier l'affectation : tableau, registre du magasin, casier K-12.",
	"M01.30": "Corriger l'affectation au guichet du magasin.",
	"M01.40": "Rejoindre le baraquement 6 et s'installer sur le lit 6-2.",
	"M01.fin": "Mission terminée. Enzo a peut-être encore quelque chose à dire.",
}


static func indices_releves(etat: EtatJeu) -> int:
	var n := 0
	for i in INDICES:
		if etat.a_indice(i):
			n += 1
	return n


static func etape(etat: EtatJeu) -> String:
	if etat.a_drapeau("M01_done"):
		return "M01.fin"
	if etat.a_drapeau("assignment_valid"):
		return "M01.40"
	if not etat.a_drapeau("M01_lancee"):
		return "M01.10"
	if indices_releves(etat) < INDICES.size():
		return "M01.20"
	return "M01.30"


static func objectif(etat: EtatJeu) -> String:
	var e := etape(etat)
	var texte: String = OBJECTIFS[e]
	if e == "M01.20":
		texte += " (%d/3)" % indices_releves(etat)
	elif e == "M01.40":
		var restes: Array[String] = []
		if not etat.a_drapeau("paquetage_range"):
			restes.append("poser le paquetage")
		if not etat.a_drapeau("parle_olek_M01"):
			restes.append("parler à Olek")
		if not etat.a_drapeau("parle_ada_M01"):
			restes.append("parler à Ada")
		texte += " Reste : " + ", ".join(restes) + "."
	return texte


## Dialogue à lancer quand on parle au PNJ, selon l'avancement.
static func dialogue_pour(id_pnj: String, etat: EtatJeu) -> String:
	var installe := etat.a_drapeau("paquetage_range")
	match id_pnj:
		"npc_kranz":
			if not etat.a_drapeau("M01_lancee"):
				return "kranz_accueil"
			return "kranz_apres" if etat.a_drapeau("assignment_valid") else "kranz_attente"
		"npc_enzo":
			return "enzo_secret" if etat.a_drapeau("M01_done") else "enzo_accueil"
		"npc_storekeeper":
			return "magasinier"
		"npc_pappel":
			return "pappel_harmonica"
		"npc_olek":
			if not installe:
				return "olek_avant"
			return "olek_apres" if etat.a_drapeau("parle_olek_M01") else "olek_m01"
		"npc_ada":
			if not installe:
				return "ada_avant"
			return "ada_apres" if etat.a_drapeau("parle_ada_M01") else "ada_m01"
	return ""


## Le formulaire P01 s'ouvre une fois la mission lancée et tant qu'il n'est pas validé.
static func peut_ouvrir_p01(etat: EtatJeu) -> bool:
	return etat.a_drapeau("M01_lancee") and not etat.a_drapeau("assignment_valid")


## Poser le paquetage sur le lit 6-2. Renvoie un message pour le joueur.
static func ranger(etat: EtatJeu) -> String:
	if etat.a_drapeau("paquetage_range"):
		return "Le paquetage est déjà sur le lit 6-2."
	if not etat.a_drapeau("assignment_valid"):
		return "Ce lit est-il vraiment le vôtre ? Mieux vaut d'abord corriger l'affectation."
	etat.definir_drapeau("paquetage_range")
	return "Paquetage posé sur le lit 6-2."


## Termine M01 quand tout est fait. Renvoie true au moment où elle se termine.
static func verifier_fin(etat: EtatJeu) -> bool:
	if etat.a_drapeau("M01_done"):
		return false
	for d in ["assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01", "parle_ada_M01"]:
		if not etat.a_drapeau(d):
			return false
	etat.definir_drapeau("M01_done")
	etat.definir_valeur("mission_active", "")
	return true


## Aides du puzzle P01 (A1 rappel, A2 carnet, A3 solution proposée).
static func aide_p01(niveau: int) -> String:
	match niveau:
		1:
			return "Trois documents parlent de vous : le tableau d'affectation, le registre du magasin et la plaque du casier."
		2:
			return "Carnet : tableau = lit 6-2 ; plaque = casier K-12 ; registre = paquetage P-3."
		_:
			return "Solution : lit 6-2, casier K-12, paquetage P-3. Placez-les puis validez."
