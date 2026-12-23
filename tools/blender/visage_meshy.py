"""Ajoute des formes de visage (shape keys / blend shapes) à un personnage Meshy préparé.

Les modèles Meshy n'ont ni os de visage ni formes : la bouche et les yeux sont sculptés et peints
dans un seul maillage. Ce script déplace les sommets autour de repères mesurés à la main
(tools/blender/visages.json) pour fabriquer :
  parler          mâchoire qui s'abaisse (le pli des lèvres s'ouvre)
  cligner         paupières supérieures qui descendent sur l'œil
  sourire         coins de la bouche relevés
  serieux         coins de la bouche abaissés (le sourire figé s'efface)
  sourcils_hauts  sourcils relevés (surprise, question)
  sourcils_fronces  sourcils rapprochés et baissés (souci, agacement)
  mecontent       bouche en arc vers le bas, lèvre inférieure poussée, menton plissé (moue)
Ce sont des déformations calculées, pas un travail d'animateur : à juger sur captures et en casque.

Usage (Blender 4.x, numpy) :
  blender -b -P tools/blender/visage_meshy.py -- --id julo [--entree assets/personnages/julo.glb]
      [--sortie assets/personnages]
Le GLB est relu puis réécrit (squelette, poids, animations et matériau inchangés ; un 2e matériau
« fond_bouche »). À lancer une seule fois, sur le GLB sorti de preparer_meshy.py.
"""
import json
import math
import os
import sys

import bpy
import numpy as np

FORMES = ["parler", "cligner", "sourire", "serieux", "sourcils_hauts", "sourcils_fronces", "mecontent"]


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return lambda n, d=None: a[a.index(n) + 1] if n in a else d


def lisse(a, b, x):
    """0 en a, 1 en b, lissé (a peut être plus grand que b)."""
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def bouche_z(rep, x):
    """Hauteur du pli des lèvres en x : parabole par les deux coins et le milieu."""
    (x0, z0), (x1, z1), (x2, z2) = rep["bouche"]
    c = np.polyfit([x0, x1, x2], [z0, z1, z2], 2)
    return np.polyval(c, x)


def formes(rep, co, normales, poids_tete, roles):
    """Décalages (n, 3) par forme, à partir des positions de repos du maillage."""
    x, y, z = co[:, 0], co[:, 1], co[:, 2]
    devant = (normales[:, 1] < -0.15) & (poids_tete > 0.4) & (roles != ROLE_PAUPIERE) & (roles < ROLE_BOUCHE_BAS)
    (bx0, _), (bx1, _), (bx2, _) = rep["bouche"]
    cx = bx1
    res = {}

    # parler : rotation autour de la charnière de la mâchoire, sous le pli des lèvres.
    zb = bouche_z(rep, x)
    demi_b = (bx2 - bx0) / 2
    largeur = demi_b + 0.03
    w = lisse(zb - 0.0001, zb - 0.0009, z)
    # Copies hautes du pli (posées sur la courbe) : restent avec la lèvre du haut.
    w = np.where((np.abs(z - zb) < 0.00015) & (roles != ROLE_LEVRE_BAS), 0.0, w)
    # Lèvre du bas (côté bas de la fente) : suit la mâchoire en entier ; fond de bouche à moitié.
    w = np.where(roles == ROLE_LEVRE_BAS, 1.0, w)
    w = np.where(roles == ROLE_BOUCHE_HAUT, 0.0, w)
    w = np.where(roles == ROLE_PAUPIERE, 0.0, w)
    w *= 1 - lisse(largeur - 0.015, largeur + 0.01, np.abs(x - cx))
    # La bouche s'ouvre en amande : moins aux coins qu'au milieu.
    w *= 0.25 + 0.75 * (1 - lisse(demi_b * 0.35, demi_b * 0.95, np.abs(x - cx)))
    w *= lisse(rep["menton_z"] - 0.03, rep["menton_z"] + 0.005, z) * (poids_tete > 0.3)
    w *= y < rep["charniere"][0] - 0.01
    w = np.where(roles == ROLE_BOUCHE_BAS, 0.55, w)
    # Angle négatif : le menton descend (et recule un peu).
    a = -math.radians(8.0) * w
    yc, zc = rep["charniere"]
    dy, dz = y - yc, z - zc
    ny = yc + dy * np.cos(a) + dz * np.sin(a)
    nz = zc - dy * np.sin(a) + dz * np.cos(a)
    d = np.zeros_like(co)
    d[:, 1] = ny - y
    d[:, 2] = nz - z
    # Les coins se resserrent un peu quand la bouche s'ouvre.
    coins = np.exp(-((x - bx0) ** 2 + (z - rep["bouche"][0][1]) ** 2) / 0.008 ** 2) - np.exp(-((x - bx2) ** 2 + (z - rep["bouche"][2][1]) ** 2) / 0.008 ** 2)
    d[:, 0] += 0.0015 * coins * devant
    res["parler"] = d

    # cligner : calculé dans main() (paupières ajoutées par geometrie()).

    # sourire / sérieux : coins de la bouche.
    d_s = np.zeros_like(co)
    d_g = np.zeros_like(co)
    for (px, pz), sens in ((rep["bouche"][0], -1), (rep["bouche"][2], 1)):
        g = np.exp(-((x - px) ** 2 / 0.014 ** 2 + (z - pz) ** 2 / 0.011 ** 2)) * devant
        d_s[:, 2] += 0.0045 * g
        d_s[:, 0] += 0.0022 * sens * g
        d_s[:, 1] += 0.0012 * g
        d_g[:, 2] -= 0.0055 * g
        d_g[:, 0] -= 0.0012 * sens * g
    # Sérieux : le milieu remonte légèrement pour aplatir l'arc.
    gm = np.exp(-((x - cx) ** 2 / 0.018 ** 2 + (z - rep["bouche"][1][1]) ** 2 / 0.006 ** 2)) * devant
    d_g[:, 2] += 0.0020 * gm
    res["sourire"] = d_s
    res["serieux"] = d_g

    # Mécontent : moue. Coins nettement tirés vers le bas et un peu en dehors, milieu de la
    # bouche qui remonte (arc inversé), lèvre inférieure poussée en avant, menton qui remonte.
    d_m = np.zeros_like(co)
    for (px, pz), sens in ((rep["bouche"][0], -1), (rep["bouche"][2], 1)):
        g = np.exp(-((x - px) ** 2 / 0.018 ** 2 + (z - pz) ** 2 / 0.016 ** 2)) * devant
        d_m[:, 2] -= 0.0140 * g
        d_m[:, 0] += 0.0010 * sens * g
        d_m[:, 1] += 0.0008 * g
    zm = rep["bouche"][1][1]
    gm2 = np.exp(-((x - cx) ** 2 / 0.020 ** 2 + (z - zm) ** 2 / 0.007 ** 2)) * devant
    d_m[:, 2] += 0.0040 * gm2
    bas = np.exp(-((x - cx) ** 2 / 0.018 ** 2 + (z - (zm - 0.010)) ** 2 / 0.008 ** 2)) * devant
    d_m[:, 1] -= 0.0025 * bas
    d_m[:, 2] += 0.0015 * bas
    zmen = (zm + rep["menton_z"]) / 2
    men = np.exp(-((x - cx) ** 2 / 0.020 ** 2 + (z - zmen) ** 2 / 0.012 ** 2)) * devant
    d_m[:, 2] += 0.0020 * men
    d_m = np.where((roles == ROLE_BOUCHE_BAS)[:, None] | (roles == ROLE_BOUCHE_HAUT)[:, None], 0.0, d_m)
    res["mecontent"] = d_m

    # Sourcils.
    d_h = np.zeros_like(co)
    d_f = np.zeros_like(co)
    for cle, sens in (("sourcil_droit", -1), ("sourcil_gauche", 1)):
        xi, zi, xe, ze = rep[cle]
        mx, mz = (xi + xe) / 2, (zi + ze) / 2
        demi = abs(xe - xi) / 2 + 0.008
        g = np.exp(-((x - mx) ** 2 / demi ** 2 + (z - mz) ** 2 / 0.011 ** 2)) * devant
        d_h[:, 2] += 0.0090 * g
        gi = np.exp(-((x - xi) ** 2 / 0.013 ** 2 + (z - zi) ** 2 / 0.009 ** 2)) * devant
        d_f[:, 2] -= 0.0065 * gi
        d_f[:, 0] -= 0.0040 * sens * gi
        d_f[:, 1] -= 0.0010 * gi
    res["sourcils_hauts"] = d_h
    res["sourcils_fronces"] = d_f
    return res


ROLE_LEVRE_BAS = 1
ROLE_PAUPIERE = 2
ROLE_BOUCHE_BAS = 3
ROLE_BOUCHE_HAUT = 4
# Clarté (R+G+B, texture linéaire) sous laquelle une face est du poil et non de la peau.
SEUIL_POIL = 1.0


def geometrie(corps, rep):
    """Ajoute au maillage ce qu'il faut pour ouvrir la bouche et fermer les yeux.

    - Le pli des lèvres est fendu : la lèvre du bas peut s'écarter de celle du haut.
    - Derrière, un fond de bouche sombre (invisible bouche fermée).
    - Devant chaque œil, une paupière en peau, repliée et cachée sous la peau au repos ;
      la forme « cligner » la déplie sur l'œil.
    Renvoie {index de sommet: (rôle, position cible ou None)} pour les nouveaux sommets.
    """
    import bmesh
    from mathutils import Matrix, Vector

    mw = Matrix(corps.matrix_world)
    inv = mw.inverted()
    bm = bmesh.new()
    bm.from_mesh(corps.data)
    bm.verts.ensure_lookup_table()
    uvl = bm.loops.layers.uv.active
    dl = bm.verts.layers.deform.active
    role = bm.verts.layers.int.new("role_visage")
    mon = lambda v: mw @ v.co
    rot = mw.to_3x3().normalized()
    devant = lambda f: (rot @ f.normal).y < -0.15
    (bx0, bz0), (bx1, bz1), (bx2, bz2) = rep["bouche"]
    cx = bx1
    demi = (bx2 - bx0) / 2

    def zb(x):
        return float(bouche_z(rep, x))

    # Texture de base, pour choisir des couleurs dans le maillage lui-même.
    bsdf = next(n for n in corps.active_material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    image = bsdf.inputs["Base Color"].links[0].from_node.image
    largeur_i, hauteur_i = image.size
    pixels = np.array(image.pixels[:]).reshape(hauteur_i, largeur_i, 4)

    def clarte(uv):
        px = pixels[min(int(uv.y * hauteur_i), hauteur_i - 1) % hauteur_i, min(int(uv.x * largeur_i), largeur_i - 1) % largeur_i]
        return float(px[0] + px[1] + px[2])

    def poil(f):
        """Face peinte en poil (moustache, sourcils) : clarté moyenne de sa texture faible."""
        return sum(clarte(l[uvl].uv) for l in f.loops) / len(f.loops) < SEUIL_POIL

    # --- Fente des lèvres : arêtes entre faces au-dessus et au-dessous du pli.
    def zone(p):
        return abs(p.x - cx) < demi - 0.0025 and abs(p.z - zb(p.x)) < 0.004 and p.y < rep["charniere"][0]

    cote = {}
    for f in bm.faces:
        c = mw @ f.calc_center_median()
        # Une moustache qui tombe sur la bouche reste entière (elle ne doit pas être fendue).
        if zone(c) and devant(f) and not poil(f):
            cote[f.index] = c.z < zb(c.x)
    n_poil = sum(1 for f in bm.faces if devant(f) and zone(mw @ f.calc_center_median()) and poil(f))
    if n_poil:
        print(f"VISAGE {n_poil} faces de poil laissées entières au-dessus de la bouche")
    a_fendre = []
    for e in bm.edges:
        fs = [f for f in e.link_faces if f.index in cote]
        if len(fs) == 2 and cote[fs[0].index] != cote[fs[1].index]:
            a_fendre.append(e)
    # Les sommets du pli sont posés sur la courbe : la fente s'ouvre sans dents de scie.
    for e in a_fendre:
        for v in e.verts:
            p = mon(v)
            p.z = zb(p.x)
            v.co = inv @ p
    bmesh.ops.split_edges(bm, edges=a_fendre)
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    n_levres = 0
    for v in bm.verts:
        p = mon(v)
        if not zone(p) or abs(p.z - zb(p.x)) > 0.0015:
            continue
        fs = [f for f in v.link_faces if f.index in cote]
        if fs and all(cote[f.index] for f in fs):
            v[role] = ROLE_LEVRE_BAS
            n_levres += 1
    print(f"VISAGE fente des lèvres : {len(a_fendre)} arêtes, {n_levres} sommets de la lèvre du bas")

    # Repères de texture : peau (paupière) et sombre (fond de bouche = pupille).
    def uv_pres(cible):
        """UV de la face avant du visage la plus proche de (x, z), et un de ses sommets."""
        meilleur, dmin = None, 9.0
        for f in bm.faces:
            if not devant(f):
                continue
            c = mw @ f.calc_center_median()
            if c.y > -0.03:
                continue
            d = (c.x - cible.x) ** 2 + (c.z - cible.z) ** 2
            if d < dmin:
                dmin, meilleur = d, f
        return meilleur.loops[0][uvl].uv.copy(), meilleur.verts[0]

    # Fond de bouche : le texel le plus sombre de l'œil (la pupille).
    od = rep["oeil_droit"]
    uv_sombre, v_ref, c_min = None, None, 9.0
    for f in bm.faces:
        if not devant(f):
            continue
        c = mw @ f.calc_center_median()
        if (c.x - od[0]) ** 2 + (c.z - od[1]) ** 2 > (od[3] * 0.9) ** 2 or c.y > -0.03:
            continue
        for l in f.loops:
            k = clarte(l[uvl].uv)
            if k < c_min:
                c_min, uv_sombre, v_ref = k, l[uvl].uv.copy(), l.vert

    def poids_de(v_src, v_dst):
        if dl is not None:
            for g, w in v_src[dl].items():
                v_dst[dl][g] = w

    nouveaux = {}
    # --- Fond de bouche : une grille sombre derrière les lèvres.
    pts = [mon(v) for v in bm.verts if zone(mon(v)) and abs(mon(v).z - zb(mon(v).x)) < 0.003]

    def y_fond(x):
        # 7 mm derrière la peau du pli à cet endroit (le visage s'arrondit vers les coins).
        proches = [p.y for p in pts if abs(p.x - x) < 0.003]
        return (min(proches) if proches else max(p.y for p in pts)) + 0.007

    nx, nz = 10, 5
    grille = []
    for j in range(nz + 1):
        ligne = []
        for i in range(nx + 1):
            x = bx0 + 0.005 + (bx2 - bx0 - 0.010) * i / nx
            z = zb(x) + 0.003 - 0.015 * j / nz
            v = bm.verts.new(inv @ Vector((x, y_fond(x), z)))
            poids_de(v_ref, v)
            v[role] = ROLE_BOUCHE_BAS if j >= 2 else ROLE_BOUCHE_HAUT
            ligne.append(v)
        grille.append(ligne)
    # Matériau à part, sombre et mat (2e matériau du personnage).
    mat = bpy.data.materials.get("fond_bouche") or bpy.data.materials.new("fond_bouche")
    mat.use_nodes = True
    p_bsdf = mat.node_tree.nodes.get("Principled BSDF")
    p_bsdf.inputs["Base Color"].default_value = (0.09, 0.03, 0.03, 1.0)
    p_bsdf.inputs["Roughness"].default_value = 0.9
    if mat.name not in [m.name for m in corps.data.materials if m]:
        corps.data.materials.append(mat)
    i_mat = [m.name if m else "" for m in corps.data.materials].index(mat.name)
    for j in range(nz):
        for i in range(nx):
            f = bm.faces.new((grille[j][i], grille[j + 1][i], grille[j + 1][i + 1], grille[j][i + 1]))
            for l in f.loops:
                l[uvl].uv = uv_sombre
            f.material_index = i_mat
            f.smooth = True

    # --- Paupières.
    for cle, cle_s in (("oeil_droit", "sourcil_droit"), ("oeil_gauche", "sourcil_gauche")):
        ox, oz, rx, rz = rep[cle]
        sourcil = rep[cle_s]
        haut = oz + rz * 1.15
        # Peau prise juste sous l'œil (la paupière, plus claire, sort grise une fois étirée).
        # (« peau_paupiere » dans visages.json : autre point (x, z) si le dessous de l'œil est ombré ou fardé.)
        px_, pz_ = rep.get("peau_paupiere", (ox, oz - rz * 2.0))
        uv_peau, _ = uv_pres(Vector((px_, 0.0, pz_)))
        faces = []
        for f in bm.faces:
            if not devant(f):
                continue
            ok = True
            for v in f.verts:
                p = mon(v)
                if ((p.x - ox) / (rx * 1.3)) ** 2 + ((p.z - oz) / (rz * 1.45)) ** 2 > 1.0:
                    ok = False
                    break
            if ok:
                faces.append(f)
        # Lunettes : la monture passe devant l'œil, plusieurs millimètres en avant de la peau.
        if faces:
            ys = sorted((mw @ f.calc_center_median()).y for f in faces)
            y_med = ys[len(ys) // 2]
            faces = [f for f in faces if (mw @ f.calc_center_median()).y > y_med - 0.005]
        res = bmesh.ops.duplicate(bm, geom=faces)
        vs = [g for g in res["geom"] if isinstance(g, bmesh.types.BMVert)]
        fs = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace)]
        for f in fs:
            for l in f.loops:
                l[uvl].uv = uv_peau
        for v in vs:
            p = mon(v)
            n = (rot @ v.normal).normalized()
            plein = p + n * rep.get("epaisseur_paupiere", 0.0012)
            # Bord bas de la paupière fermée : un peu sous le centre de l'œil.
            plein.z = max(plein.z, oz - rz * 0.9) if p.z < oz - rz * 0.9 else plein.z
            replie = Vector((p.x, p.y + 0.0025, haut))
            v.co = inv @ replie
            v[role] = ROLE_PAUPIERE
            nouveaux[v] = plein
        print(f"VISAGE paupière {cle} : {len(fs)} faces")
    bm.verts.index_update()
    cibles = {v.index: c for v, c in nouveaux.items()}
    bm.to_mesh(corps.data)
    bm.free()
    corps.data.update()
    return cibles


def main():
    opt = args()
    id_ = opt("--id", "julo")
    entree = os.path.abspath(opt("--entree", f"assets/personnages/{id_}.glb"))
    sortie = os.path.abspath(opt("--sortie", "assets/personnages"))
    reperes = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "visages.json")))
    rep = reperes[id_]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # bone_heuristic BLENDER : les os gardent les axes du GLB (aller-retour sans changer le squelette).
    bpy.ops.import_scene.gltf(filepath=entree, bone_heuristic="BLENDER")
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    corps = max((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    m = corps.data
    if m.shape_keys and "parler" in m.shape_keys.key_blocks:
        # Fente des lèvres et paupières déjà ajoutées : relancer sur ce fichier les doublerait.
        print(f"VISAGE {id_} : formes déjà présentes, rien à faire (repartir du GLB de preparer_meshy.py).")
        return
    cibles_paupieres = geometrie(corps, rep)
    roles = np.zeros(len(m.vertices), dtype=int)
    if "role_visage" in m.attributes:
        m.attributes["role_visage"].data.foreach_get("value", roles)
        m.attributes.remove(m.attributes["role_visage"])
    # Positions de repos, dans le repère du monde (le squelette porte l'échelle).
    mw = np.array(corps.matrix_world)
    co_local = np.array([v.co[:] for v in m.vertices])
    co = co_local @ mw[:3, :3].T + mw[:3, 3]
    m.calc_normals_split() if hasattr(m, "calc_normals_split") else None
    normales = np.array([v.normal[:] for v in m.vertices]) @ mw[:3, :3].T
    normales /= np.linalg.norm(normales, axis=1, keepdims=True) + 1e-9
    tete = next((g.index for g in corps.vertex_groups if g.name.endswith("Head")), None)
    poids = np.zeros(len(co))
    for v in m.vertices:
        for g in v.groups:
            if g.group == tete:
                poids[v.index] = g.weight
    dec = formes(rep, co, normales, poids, roles)
    # Paupières : dépliées sur l'œil.
    d = np.zeros_like(co)
    for i, c in cibles_paupieres.items():
        d[i] = np.array(c[:]) - co[i]
    dec["cligner"] = d
    inv = np.linalg.inv(mw[:3, :3])
    if m.shape_keys is None:
        corps.shape_key_add(name="Base", from_mix=False)
    for nom in FORMES:
        if nom in m.shape_keys.key_blocks:
            corps.shape_key_remove(m.shape_keys.key_blocks[nom])
        k = corps.shape_key_add(name=nom, from_mix=False)
        loc = co_local + dec[nom] @ inv.T
        k.data.foreach_set("co", loc.astype(np.float32).ravel())
        n = int((np.linalg.norm(dec[nom], axis=1) > 0.0002).sum())
        print(f"VISAGE {id_} {nom} : {n} sommets, déplacement max {np.linalg.norm(dec[nom], axis=1).max() * 1000:.1f} mm")
    # Animations : une piste NLA par action, comme preparer_meshy.py.
    ad = arm.animation_data or arm.animation_data_create()
    ad.action = None
    for t in list(ad.nla_tracks):
        ad.nla_tracks.remove(t)
    for a in bpy.data.actions:
        if a.name.startswith(corps.name) or a.id_root == "KEY":
            continue
        a.name = a.name.replace("_" + arm.name, "")
        piste = ad.nla_tracks.new()
        piste.name = a.name
        piste.strips.new(a.name, int(a.frame_range[0]), a)
        piste.mute = True
    os.makedirs(sortie, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(sortie, id_ + ".glb"), export_format="GLB",
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_skins=True, export_morph=True, export_morph_normal=True, export_yup=True)
    print("ACTIONS", [a.name for a in bpy.data.actions])


if __name__ == "__main__":
    main()
