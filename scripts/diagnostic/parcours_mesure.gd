class_name ParcoursMesure
extends RefCounted
## Parcours de mesure du chapitre 1 (doc 05 : « trois parcours reproductibles de 5 minutes (cour,
## base, passage) » ; recette T29 à T32) : les trois boucles, leur programme minuté, le résumé des
## mesures et le rapport à joindre.
##
## Le joueur ne marche pas : il saute de point en point (PAS_SAUT tous les DUREE_SAUT, comme la
## téléportation du jeu, avec son bref fondu en VR) et tourne par crans (CRAN_REGARD). Une mesure en
## casque ne donne donc pas la nausée, et deux mesures voient les mêmes images aux mêmes instants du
## parcours, en PC comme en VR, d'une version à l'autre. Les passages (sortie de service, trappe,
## retour au point sûr, menu puis reprise) passent par le code du jeu.
##
## Lancement : « -- --parcours » (les trois) ou « --parcours=cour,base » ; « --duree=60 » raccourcit
## chaque parcours ; « --hz=72 » demande 72 Hz au casque (profil de confort du doc 05).

const DUREE := 300.0
## Attente sur place avant chaque parcours (chargement des ombres, des PNJ...), non mesurée.
const ATTENTE_AVANT := 5.0
const PAS_SAUT := 2.5
const DUREE_SAUT := 1.25
const CRAN_REGARD := 45.0
const DUREE_CRAN := 1.25
## Après une sortie, une trappe ou un retour au point sûr ; après « menu », le temps passé au menu.
const ATTENTE_PASSAGE := 2.5
const ATTENTE_MENU := 3.0
## Une image est « longue » au-delà de 1,5 période de l'écran ; un « pic » dépasse 50 ms.
const FACTEUR_LONGUE := 1.5
const SEUIL_PIC_MS := 50.0

## État de la partie pendant les mesures, le même d'une version à l'autre : M03 en cours
## (consultation ouverte), Taupinière ouverte, sortie de service connue, notes de la base et avis lus.
const DRAPEAUX := ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01",
	"parle_ada_M01", "M01_done", "M02_lancee", "base_open", "entree_base", "parle_boulon_M02",
	"inspection_proposee", "passage_referme", "range_service_book", "range_cup", "range_blanket",
	"inspection_c01_done", "M02_done", "M02_retour_base", "parle_ada_M02_fin", "olek_tableau_M02",
	"M03_lancee", "circulaire_annoncee", "circulaire_accessible"]
const INDICES := ["CL_BOARD", "CL_CHEST", "CL_MAP", "CL_EXIT", "CL_NOTICE_WORKSHOP", "CL_NOTICE_KITCHEN",
	"CL_NOTICE_ADMIN", "CL_HN01_circular"]
const ETAT := "M03 en cours (consultation ouverte), Taupinière ouverte, sauvegarde coupée"

## Étapes : « aller » (points à rejoindre par sauts, regard dans le sens de la marche), « regarder »
## (crans de CRAN_REGARD), « tenir » (regarder dans une direction, en degrés comme le lacet du joueur :
## 0 vers -Z, 90 vers -X, 180 vers +Z, -90 vers +X), « action » (passage du jeu, avec le point
## d'arrivée). Chaque boucle revient à son départ. Points au niveau du sol (le sol exact est cherché
## sous chaque point) ; tracés vérifiés par test_parcours_mesure.gd (ni mur ni obstacle traversé).
const PARCOURS := {
	"cour": {
		"nom": "Cour",
		"depart": {"pos": Vector3(0, 0, 25.5), "lacet": 0.0},
		"etapes": [
			{"regarder": 8},
			{"aller": [Vector3(1.5, 0, 15), Vector3(3.5, 0, 6), Vector3(9, 0, 5), Vector3(9.5, 0, -4), Vector3(7.5, 0, -12)]},
			{"tenir": 0.0, "duree": 2.5},
			{"aller": [Vector3(2, 0, -12)]},
			{"regarder": 8},
			{"aller": [Vector3(-5.5, 0, -6), Vector3(-6.3, 0, 2)]},
			{"tenir": 90.0, "duree": 2.5},
			{"aller": [Vector3(-1.9, 0, 4), Vector3(-1.2, 0, 9.5), Vector3(-1.2, 0, 16), Vector3(0.8, 0, 22.5), Vector3(0, 0, 25.5)]},
		],
	},
	"base": {
		"nom": "Base (Taupinière)",
		"depart": {"pos": Vector3(-21.6, -3.4, 8.6), "lacet": -120.0},
		"etapes": [
			{"regarder": 8},
			{"aller": [Vector3(-20.65, -3.4, 11.3)]},
			{"tenir": 180.0, "duree": 3.75},
			{"aller": [Vector3(-18.2, -3.4, 10.5)]},
			{"tenir": 180.0, "duree": 2.5},
			{"aller": [Vector3(-17.9, -3.4, 8.2)]},
			{"tenir": 0.0, "duree": 2.5},
			{"aller": [Vector3(-17.9, -3.4, 11.4), Vector3(-15.0, -3.4, 11.4)]},
			{"tenir": -90.0, "duree": 2.5},
			{"aller": [Vector3(-17.9, -3.4, 11.4), Vector3(-17.9, -3.4, 10.5), Vector3(-22.0, -3.4, 10.4), Vector3(-21.6, -3.4, 8.6)]},
		],
	},
	"passage": {
		"nom": "Passage et chargements",
		"depart": {"pos": Vector3(-9.5, 0, 2), "lacet": 90.0},
		"etapes": [
			{"aller": [Vector3(-10.2, 0, 3.55), Vector3(-13.2, 0, 3.55), Vector3(-15.5, 0, 3.3), Vector3(-20, 0, 2.6),
				Vector3(-23, 0, 2.3), Vector3(-23, -3.4, 7.4), Vector3(-22.2, -3.4, 8.1), Vector3(-22, -3.4, 9),
				Vector3(-19, -3.4, 9), Vector3(-17.6, -3.4, 7.8)]},
			{"action": "sortie", "arrivee": Vector3(-15.95, 0, 7.26), "lacet": 90.0},
			{"aller": [Vector3(-11, 0, 7.8), Vector3(-6.8, 0, 7.6)]},
			{"regarder": 8},
			{"aller": [Vector3(-11, 0, 7.6), Vector3(-15.5, 0, 7.3)]},
			{"action": "trappe", "arrivee": Vector3(-17.1, -3.4, 7.9), "lacet": 180.0},
			{"aller": [Vector3(-19, -3.4, 9), Vector3(-22, -3.4, 9), Vector3(-22.2, -3.4, 8.1), Vector3(-23, -3.4, 7.4),
				Vector3(-23, 0, 2.3), Vector3(-20, 0, 2.6),
				Vector3(-15.5, 0, 3.3), Vector3(-13.2, 0, 3.55), Vector3(-10.2, 0, 3.55), Vector3(-9.5, 0, 2), Vector3(-6.8, 0, 2)]},
			{"action": "point_sur", "arrivee": Vector3(0, 0, 26), "lacet": 0.0},
			{"action": "menu", "arrivee": Vector3(0, 0, 26), "lacet": 0.0},
			{"aller": [Vector3(1.5, 0, 15), Vector3(-1.2, 0, 9.5), Vector3(-1.9, 0, 4), Vector3(-6.3, 0, 2), Vector3(-9.5, 0, 2)]},
			{"tenir": 90.0, "duree": 0.0},
		],
	},
}
const ORDRE := ["cour", "base", "passage"]


## Parcours demandés par « --parcours » ou « --parcours=cour,base » (vide : pas de mesure par parcours).
## « --parcours=… » l'emporte sur « --parcours » (les .bat passent le second, on peut ajouter le premier).
static func demandes(args: PackedStringArray) -> PackedStringArray:
	var tous := false
	for a in args:
		if a.begins_with("--parcours="):
			var ids := PackedStringArray()
			for id in a.trim_prefix("--parcours=").split(",", false):
				if PARCOURS.has(id):
					ids.append(id)
				else:
					push_warning("Parcours inconnu : " + id)
			return ids
		tous = tous or a == "--parcours"
	return PackedStringArray(ORDRE) if tous else PackedStringArray()


## Durée de chaque parcours (« --duree=60 »), DUREE par défaut.
static func duree_demandee(args: PackedStringArray) -> float:
	for a in args:
		if a.begins_with("--duree="):
			return maxf(float(a.trim_prefix("--duree=")), 1.0)
	return DUREE


## Fréquence demandée au casque (« --hz=72 »), 0 sinon.
static func frequence_demandee(args: PackedStringArray) -> float:
	for a in args:
		if a.begins_with("--hz="):
			return float(a.trim_prefix("--hz="))
	return 0.0


## Lacet (degrés) pour regarder dans la direction d (plan horizontal).
static func lacet_vers(d: Vector3) -> float:
	return rad_to_deg(atan2(-d.x, -d.z))


## Programme d'une boucle : événements minutés {t, type « poser » ou « action », pos, lacet, saut, nom}
## et durée de la boucle. Ne dépend que des données : le même à chaque mesure.
static func programme(id: String) -> Dictionary:
	var p: Dictionary = PARCOURS[id]
	var pos: Vector3 = p.depart.pos
	var lacet: float = p.depart.lacet
	var t := 0.0
	var evts: Array[Dictionary] = [{"t": 0.0, "type": "poser", "pos": pos, "lacet": lacet, "saut": false}]
	for e: Dictionary in p.etapes:
		if e.has("aller"):
			for but: Vector3 in e.aller:
				var d := Vector3(but.x - pos.x, 0.0, but.z - pos.z)
				var n := maxi(1, ceili(d.length() / PAS_SAUT - 0.001))
				var l := lacet_vers(d) if d.length() > 0.01 else lacet
				var depuis := pos
				for k in range(1, n + 1):
					t += DUREE_SAUT
					evts.append({"t": t, "type": "poser", "pos": depuis.lerp(but, float(k) / n), "lacet": l, "saut": true})
				pos = but
				lacet = l
		elif e.has("regarder"):
			for k in int(e.regarder):
				t += DUREE_CRAN
				lacet = wrapf(lacet - CRAN_REGARD, -180.0, 180.0)
				evts.append({"t": t, "type": "poser", "pos": pos, "lacet": lacet, "saut": false})
		elif e.has("tenir"):
			t += DUREE_CRAN
			lacet = float(e.tenir)
			evts.append({"t": t, "type": "poser", "pos": pos, "lacet": lacet, "saut": false})
			t += float(e.duree)
		elif e.has("action"):
			t += DUREE_CRAN
			pos = e.arrivee
			lacet = float(e.lacet)
			evts.append({"t": t, "type": "action", "nom": String(e.action), "pos": pos, "lacet": lacet, "saut": false})
			t += ATTENTE_MENU if e.action == "menu" else ATTENTE_PASSAGE
	return {"evenements": evts, "duree_boucle": t + DUREE_SAUT}


## Centile (0-100) d'une liste de valeurs, par rang le plus proche ; -1 si la liste est vide.
static func centile(valeurs: PackedFloat32Array, p: float) -> float:
	if valeurs.is_empty():
		return -1.0
	var v := valeurs.duplicate()
	v.sort()
	var rang := clampi(int(ceil(p / 100.0 * v.size())) - 1, 0, v.size() - 1)
	return v[rang]


## Résumé d'un parcours. Échantillons : [t, image, logique, physique (pire de la dernière seconde),
## rendu CPU, rendu GPU, appels, primitives, VRAM, RAM] (ms, Mo ; -1 ou 0 : indisponible).
## CPU = logique + rendu CPU, sans l'attente de l'écran (voir Diagnostic), comme le résumé des zones.
## Rien n'est estimé : sans valeur, le centile vaut -1 (« indisponible »).
static func resumer(echantillons: Array[PackedFloat32Array], hz: float) -> Dictionary:
	var images := PackedFloat32Array()
	var cpu := PackedFloat32Array()
	var logique := PackedFloat32Array()
	var rendu_cpu := PackedFloat32Array()
	var physique := PackedFloat32Array()
	var gpu := PackedFloat32Array()
	var appels := PackedFloat32Array()
	var prims := PackedFloat32Array()
	var vram := -1.0
	var ram := -1.0
	var periode := 1000.0 / hz if hz > 0.0 else 1000.0 / 60.0
	var longues := 0
	var pics := 0
	var total := 0.0
	for s in echantillons:
		images.append(s[1])
		total += s[1]
		if s[1] > periode * FACTEUR_LONGUE:
			longues += 1
		if s[1] > SEUIL_PIC_MS:
			pics += 1
		if s[2] >= 0.0:
			logique.append(s[2])
		if s[3] >= 0.0:
			physique.append(s[3])
		if s[4] > 0.0:
			rendu_cpu.append(s[4])
			if s[2] >= 0.0:
				cpu.append(s[2] + s[4])
		if s[5] > 0.0:
			gpu.append(s[5])
		appels.append(s[6])
		prims.append(s[7])
		if s[8] > 0.0:
			vram = maxf(vram, s[8])
		if s.size() > 9 and s[9] > 0.0:
			ram = maxf(ram, s[9])
	var duree := 0.0
	if echantillons.size() > 1:
		duree = echantillons[-1][0] - echantillons[0][0]
	return {
		"duree": duree,
		"images": images.size(),
		"fps": images.size() / (total / 1000.0) if total > 0.0 else 0.0,
		"image_p50": centile(images, 50.0),
		"image_p95": centile(images, 95.0),
		"image_p99": centile(images, 99.0),
		"image_max": centile(images, 100.0),
		"cpu_p50": centile(cpu, 50.0),
		"cpu_p95": centile(cpu, 95.0),
		"cpu_p99": centile(cpu, 99.0),
		"logique_p95": centile(logique, 95.0),
		"rendu_cpu_p95": centile(rendu_cpu, 95.0),
		"physique_p95": centile(physique, 95.0),
		"gpu_p50": centile(gpu, 50.0),
		"gpu_p95": centile(gpu, 95.0),
		"gpu_p99": centile(gpu, 99.0),
		"longues": longues,
		"longues_pct": 100.0 * longues / images.size() if images.size() > 0 else 0.0,
		"seuil_longue": periode * FACTEUR_LONGUE,
		"pics": pics,
		"appels_p95": centile(appels, 95.0),
		"appels_max": centile(appels, 100.0),
		"prims_p95": centile(prims, 95.0),
		"vram": vram,
		"ram": ram,
	}


const ENTETE := "Version;Commit;Mode;Parcours;Duree_s;Images;FPS_moyen;Image_p50_ms;Image_p95_ms;Image_p99_ms;Image_max_ms;CPU_p50_ms;CPU_p95_ms;CPU_p99_ms;CPU_logique_p95_ms;CPU_rendu_p95_ms;Physique_pire_par_s_p95_ms;GPU_p50_ms;GPU_p95_ms;GPU_p99_ms;Images_longues;Images_longues_pct;Pics_50ms;Draw_calls_p95;Draw_calls_max;Primitives_p95;RAM_max_Mo;VRAM_max_Mo;Pauses_s;Passages;Chargements;Hz;Resolution;Runtime;Reprojection;Observations"
const NOMS_PASSAGES := {"sortie": "sortie de service", "trappe": "trappe de service",
	"point_sur": "retour au point sûr", "menu": "menu puis reprise"}


## Pire image (ms) dans la seconde qui suit chaque passage marqué, par passage :
## {nom: {n, pire}}. evenements : [{indice (échantillon), nom}].
static func passages(echantillons: Array[PackedFloat32Array], evenements: Array) -> Dictionary:
	var r := {}
	for e: Dictionary in evenements:
		var i: int = e.indice
		if i < 0 or i >= echantillons.size():
			continue
		var t0: float = echantillons[i][0]
		var pire := 0.0
		while i < echantillons.size() and echantillons[i][0] <= t0 + 1.0:
			pire = maxf(pire, echantillons[i][1])
			i += 1
		var a: Dictionary = r.get(e.nom, {"n": 0, "pire": 0.0})
		a.n += 1
		a.pire = maxf(a.pire, pire)
		r[e.nom] = a
	return r


## Chargements regroupés par nom : {nom: {n, moyenne, max}} (s). liste : [{nom, duree}].
static func chargements(liste: Array) -> Dictionary:
	var r := {}
	for c: Dictionary in liste:
		var a: Dictionary = r.get(c.nom, {"n": 0, "total": 0.0, "max": 0.0})
		a.n += 1
		a.total += c.duree
		a.max = maxf(a.max, c.duree)
		r[c.nom] = a
	for nom in r:
		r[nom]["moyenne"] = r[nom].total / r[nom].n
	return r


static func _texte_passages(p: Dictionary, separateur := " ; ") -> String:
	var t := PackedStringArray()
	for nom in p:
		t.append("%s %d fois (pire image %s)" % [NOMS_PASSAGES.get(nom, nom), p[nom].n, _ms(p[nom].pire)])
	return separateur.join(t)


static func _texte_chargements(c: Dictionary, separateur := " ; ") -> String:
	var t := PackedStringArray()
	for nom in c:
		if c[nom].n > 1:
			t.append("%s %s en moyenne (%d fois, au plus %s)" % [nom, _s(c[nom].moyenne), c[nom].n, _s(c[nom].max)])
		else:
			t.append("%s %s" % [nom, _s(c[nom].moyenne)])
	return separateur.join(t)


## Une ligne du tableau des parcours (CSV « ; » : aucun champ n'en contient).
static func ligne(infos: Dictionary, nom: String, r: Dictionary, pauses: float, p: Dictionary, c: Dictionary) -> String:
	var champs := PackedStringArray([
		infos.version, infos.commit, infos.mode, nom, "%.1f" % r.duree, str(r.images), "%.1f" % r.fps,
		_val(r.image_p50), _val(r.image_p95), _val(r.image_p99), _val(r.image_max),
		_val(r.cpu_p50), _val(r.cpu_p95), _val(r.cpu_p99), _val(r.logique_p95), _val(r.rendu_cpu_p95), _val(r.physique_p95),
		_val(r.gpu_p50), _val(r.gpu_p95), _val(r.gpu_p99),
		str(r.longues), "%.2f" % r.longues_pct, str(r.pics), "%.0f" % r.appels_p95, "%.0f" % r.appels_max,
		"%.0f" % r.prims_p95, _mo(r.ram), _mo(r.vram), "%.1f" % pauses,
		_texte_passages(p, " / ") if not p.is_empty() else "aucun", _texte_chargements(c, " / ") if not c.is_empty() else "aucun",
		"%.0f" % infos.hz if infos.hz > 0.0 else "indisponible", infos.resolution, infos.runtime,
		"indisponible" if infos.mode == "VR" else "sans objet",
		"images longues > %.1f ms (1,5 période vue par le jeu), CPU = logique + rendu CPU sans l'attente de l'écran, déplacement par sauts" % r.seuil_longue,
	])
	return ";".join(champs)


## Rapport lisible (français), à joindre au rapport de livraison : matériel, réglages, chargements et
## résumé de chaque parcours ; ce que le jeu ne peut pas mesurer est dit « non mesuré ».
## resultats : [{nom, resume, pauses, passages, chargements}] ; infos : infos_systeme() + matériel.
static func rapport(infos: Dictionary, resultats: Array) -> String:
	var l := PackedStringArray()
	l.append("Parcours de mesure — Opération ni vu ni connu %s (commit %s)" % [infos.version, infos.commit])
	l.append("Date : %s" % infos.get("date", "?"))
	l.append("Mode : %s ; runtime : %s" % [infos.mode, infos.runtime])
	if infos.mode == "VR":
		l.append("Casque : %s" % infos.get("casque", "non communiqué par le runtime"))
		l.append("Liaison (Link, Air Link, Virtual Desktop...) : non mesurée, à noter")
	l.append("Matériel : GPU %s ; CPU %s ; RAM %s ; %s" % [infos.get("gpu", "?"), infos.get("cpu", "?"), infos.get("ram_totale", "?"), infos.get("os", "?")])
	l.append("Moteur : Godot %s, rendu %s, %s" % [infos.get("godot", "?"), infos.rendu, infos.get("api", "?")])
	l.append("Affichage : %s ; résolution %s%s ; %s%s" % [infos.get("fenetre", "?"), infos.resolution,
		" par œil" if infos.mode == "VR" else "", ("%.0f Hz" % infos.hz) if infos.hz > 0.0 else "fréquence indisponible",
		infos.get("frequence_note", "")])
	l.append("Réglages : %s" % infos.get("reglages", "?"))
	l.append("État de la partie : %s" % ETAT)
	l.append("Déplacement : sauts de %s m toutes les %s s (comme la téléportation), regard par crans de %d°" % [
		("%.1f" % PAS_SAUT).replace(".", ","), ("%.2f" % DUREE_SAUT).replace(".", ","), int(CRAN_REGARD)])
	l.append("")
	l.append("Démarrage jusqu'au menu (depuis le lancement du moteur) : %s" % _s(infos.get("demarrage", -1.0)))
	l.append("Chargement du camp depuis le menu : %s" % _s(infos.get("chargement_camp", -1.0)))
	for res: Dictionary in resultats:
		var r: Dictionary = res.resume
		l.append("")
		l.append("Parcours %s : %d s, %d images%s" % [res.nom, roundi(r.duree), r.images,
			(", %d s de pause exclues" % roundi(res.pauses)) if res.pauses > 0.0 else ""])
		l.append("  Images : %s par seconde en moyenne ; temps d'image p50 %s, p95 %s, p99 %s, pire %s" % [
			("%.1f" % r.fps).replace(".", ","), _ms(r.image_p50), _ms(r.image_p95), _ms(r.image_p99), _ms(r.image_max)])
		l.append("  CPU par image (logique + rendu, sans l'attente de l'écran) : p50 %s, p95 %s, p99 %s" % [_ms(r.cpu_p50), _ms(r.cpu_p95), _ms(r.cpu_p99)])
		l.append("    dont logique p95 %s, rendu p95 %s ; physique à part (pire valeur de chaque seconde) p95 %s" % [
			_ms(r.logique_p95), _ms(r.rendu_cpu_p95), _ms(r.physique_p95)])
		l.append("  GPU : p50 %s, p95 %s, p99 %s" % [_ms(r.gpu_p50), _ms(r.gpu_p95), _ms(r.gpu_p99)])
		l.append("  Images longues (plus de %s) : %d (%s %%) ; pics de plus de 50 ms : %d" % [_ms(r.seuil_longue), r.longues,
			("%.2f" % r.longues_pct).replace(".", ","), r.pics])
		l.append("  Appels de dessin p95 %.0f (au plus %.0f) ; primitives p95 %.0f ; RAM allouée par Godot au plus %s ; VRAM au plus %s" % [
			r.appels_p95, r.appels_max, r.prims_p95, _mo_texte(r.ram), _mo_texte(r.vram)])
		if not res.passages.is_empty():
			l.append("  Passages : " + _texte_passages(res.passages))
		if not res.chargements.is_empty():
			l.append("  Chargements : " + _texte_chargements(res.chargements))
	l.append("")
	l.append("Non mesuré par le jeu : images perdues et reprojection côté casque (vues par le compositeur),")
	l.append("partage entre rendu du jeu, compositeur et transport. Les relever, si possible, avec l'outil de")
	l.append("performance du runtime (Meta Quest Link, SteamVR...) pendant le même parcours.")
	l.append("Images longues : vues par le jeu (temps entre deux images), pas par le casque.")
	return "\n".join(l)


static func _val(v: float) -> String:
	return "indisponible" if v < 0.0 else "%.2f" % v


static func _mo(v: float) -> String:
	return "indisponible" if v <= 0.0 else "%.0f" % v


static func _mo_texte(v: float) -> String:
	return "indisponible" if v <= 0.0 else "%.0f Mo" % v


static func _ms(v: float) -> String:
	return "indisponible" if v < 0.0 else ("%.1f ms" % v).replace(".", ",")


static func _s(v: float) -> String:
	return "non mesuré" if v < 0.0 else ("%.2f s" % v).replace(".", ",")
