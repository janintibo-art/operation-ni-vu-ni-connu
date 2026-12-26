extends SceneTree
## Inventaire des modèles de personnages tels que Godot les importe (demande de l'audit v18).
## Usage : godot --headless --path . -s tools/inventaire_personnages.gd -- [--sortie=docs/personnages/inventaire_glb.md]
## Tout est lu dans les fichiers : triangles, surfaces, matériaux, textures, os, doigts, visage, animations, LOD.

const MODELES := ["julo", "boulon", "kranz", "enzo", "magasinier", "ada", "olek", "pappel", "kessel", "piston"]
const DOIGTS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const VISAGE := ["Jaw", "Eye", "Mouth", "Lip", "Brow", "Tongue"]


func _initialize() -> void:
	var sortie := "res://docs/personnages/inventaire_glb.md"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			sortie = "res://" + a.trim_prefix("--sortie=")
	var t := "# Inventaire des personnages GLB\n\n"
	t += "Généré par `tools/inventaire_personnages.gd` le %s, sur les fichiers importés par Godot. " % Time.get_date_string_from_system()
	t += "Chiffres lus, pas estimés. Ne dit rien de la qualité artistique (sculpture, déformations, expressions) : elle se juge sur captures et en casque.\n\n"
	t += "| | " + " | ".join(MODELES) + " |\n|---|" + "---|".repeat(MODELES.size()) + "\n"
	var lignes := {}
	var details := ""
	for id in MODELES:
		var chemin := "res://assets/personnages/%s.glb" % id
		var scene: Node = load(chemin).instantiate()
		var tris := 0
		var surfaces := 0
		var lods: PackedStringArray = []
		var mats := {}
		var textures := {}
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			for s in m.get_surface_count():
				surfaces += 1
				var a := m.surface_get_arrays(s)
				var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				tris += idx.size() / 3 if idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				var info := RenderingServer.mesh_get_surface(m.get_rid(), s)
				var niv: Array = info.get("lods", [])
				var tailles: PackedStringArray = []
				for l in niv:
					tailles.append(str((l.index_data as PackedByteArray).size() / 12 if l.has("index_data") else 0))
				lods.append("%d niveaux (%s tris)" % [niv.size(), ", ".join(tailles)])
				var mat := m.surface_get_material(s)
				if mat:
					mats[mat.resource_name if mat.resource_name != "" else "surface %d" % s] = true
					if mat is BaseMaterial3D:
						for p in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "ao_texture", "emission_texture"]:
							var tex: Texture2D = mat.get(p)
							if tex:
								textures["%s %dx%d" % [p.trim_suffix("_texture"), tex.get_width(), tex.get_height()]] = true
		var os_ := 0
		var doigts := 0
		var visage: PackedStringArray = []
		for sq in scene.find_children("*", "Skeleton3D", true, false):
			var sk := sq as Skeleton3D
			os_ += sk.get_bone_count()
			for b in sk.get_bone_count():
				var nom := sk.get_bone_name(b)
				for d in DOIGTS:
					if nom.contains(d):
						doigts += 1
						break
				for v in VISAGE:
					if nom.contains(v):
						visage.append(nom)
						break
		var formes: PackedStringArray = []
		for mi in scene.find_children("*", "MeshInstance3D", true, false):
			var am := (mi as MeshInstance3D).mesh as ArrayMesh
			if am:
				for i in am.get_blend_shape_count():
					formes.append(String(am.get_blend_shape_name(i)))
		var anims: PackedStringArray = []
		for ap in scene.find_children("*", "AnimationPlayer", true, false):
			for n in (ap as AnimationPlayer).get_animation_list():
				anims.append("%s (%.1f s)" % [n, (ap as AnimationPlayer).get_animation(n).length])
		var poids := FileAccess.get_file_as_bytes(chemin).size() / 1048576.0
		var valeurs := {
			"Fichier": "%.1f Mo" % poids,
			"Triangles": str(tris),
			"Surfaces": str(surfaces),
			"Matériaux": str(mats.size()),
			"Textures": "<br>".join(PackedStringArray(textures.keys())) if not textures.is_empty() else "aucune",
			"Os": str(os_),
			"Os de doigts": str(doigts),
			"Os du visage (mâchoire, yeux…)": ", ".join(visage) if not visage.is_empty() else "aucun",
			"Formes du visage (blend shapes)": ", ".join(formes) if not formes.is_empty() else "aucune",
			"Animations": ", ".join(anims) if not anims.is_empty() else "aucune",
			"LOD Godot": "<br>".join(lods),
		}
		for k in valeurs:
			if not lignes.has(k):
				lignes[k] = PackedStringArray()
			lignes[k].append(valeurs[k])
		scene.free()
	for k in lignes:
		t += "| %s | %s |\n" % [k, " | ".join(lignes[k])]
	t += "\n## Défauts constatés (à reprendre avant validation G2/G3)\n\n"
	t += "- Aucun os de visage. Visages (v25 Julo, v26 les autres, v40 Ada, Olek, Pappel et Kessel, `tools/blender/visage_meshy.py`) : formes calculées (bouche qui s'ouvre, clignement, sourire, sérieux, sourcils, mécontent) sur les 9 personnages humains, repères mesurés à la main dans tools/blender/visages.json. Les yeux ne suivent pas (iris peints).\n"
	t += "- Mouvements (v24, `AnimationRepos` + `Gestes`) : Idle, Walking sur trajet, 17 gestes animés par script sur le squelette (data/gestes.json), regard vers le joueur. Running n'est pas joué. Gestes moins fins qu'une capture de mouvement.\n"
	t += "- Boulon : un seul doigt par main (chaîne « Middle », moufle) au lieu de 5 : ses mains ne peuvent ni pointer ni saisir. Rig à reprendre.\n"
	t += "- Un seul matériau par personnage (atlas 2K), plus un fond de bouche sombre : bon pour les appels de dessin, mais yeux, dents et cheveux n'ont pas de matériau propre (pas de dents visibles quand ils parlent).\n"
	t += "- Ada, Olek, Pappel, Kessel (v37) : modèles légers exportés par Tibo (3 500 à 4 700 triangles) ; le relief tient à la carte de normales, les contours (cheveux, mâchoire) restent anguleux de près. v40 : visage redécoupé autour de la bouche et des sourcils pour les formes (7 300 à 9 300 triangles), paupières fermées en aplat de peau.\n"
	t += "- M. Piston (v37) : squelette d'animal de Meshy (28 os, renommés par rôle) sans animation : Idle d'oie fait par script (tools/blender/preparer_meshy.py --squelette oie), pas de marche.\n"
	t += "- Validation artistique non automatique : comparer les captures 12 à 16 et 17-18 (Kranz en dialogue) aux références de face, et 129 à 135 pour les modèles de la v37 (planches de visage de la v40 : tools/planche_visage.gd).\n"
	var f := FileAccess.open(sortie, FileAccess.WRITE)
	f.store_string(t)
	f.close()
	print(t)
	quit(0)
