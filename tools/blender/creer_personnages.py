"""Crée les personnages d'« Opération : Ni vu, ni connu ! » dans Blender.

Usage (Blender 4.x ou plus récent, sans interface) :
    blender -b -P tools/blender/creer_personnages.py -- --sortie assets/personnages [--rendus captures/personnages] [--seulement julo,kranz]

Pour chaque personnage : un fichier .blend (source modifiable à la main),
un .glb pour Godot (maillage + squelette + animation « Idle »).
Silhouettes d'après le book V1 (planches et palettes de prompts_concept_art.md).
Méthode : squelette de sommets + modificateur Skin (volumes lisses), puis
détails en formes simples rattachés aux os. Pas d'asset externe.
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector

# ---------------------------------------------------------------------------
# Profils (hauteurs, corpulences et couleurs du book)
# ---------------------------------------------------------------------------

PROFILS = {
    "julo": {
        "nom": "Jules « Julo » Varenne", "taille": 1.78, "large": 1.0, "ventre": 1.0,
        "peau": "d9a782", "cheveux": "49362d", "veste": "777c56", "chemise": "8c9468",
        "pantalon": "515e60", "chaussures": "3e3b33", "accent": "bc8053",
        "cheveux_style": "meche", "foulard": True,
    },
    "boulon": {
        "nom": "Marcel « Boulon » Leduc", "taille": 1.66, "large": 1.22, "ventre": 1.15,
        "peau": "d7a07a", "cheveux": "74513b", "veste": "8b744e", "chemise": "a3875a",
        "pantalon": "4c5758", "chaussures": "3a3630", "accent": "bd9852",
        "cheveux_style": "court", "moustache": "grosse", "lunettes_protection": True,
        "bretelles": "515a5a", "poche_poitrine": "666e6a",
    },
    "kranz": {
        "nom": "Sergent Otto Kranz", "taille": 1.77, "large": 0.92, "ventre": 0.95,
        "peau": "dbad91", "cheveux": "6e5d50", "veste": "657061", "chemise": "7b8774",
        "pantalon": "4d5852", "chaussures": "2f2c28", "accent": "a59574",
        "cheveux_style": "raie", "lunettes": True, "ceinturon": "3d3a35",
        "casquette": "4d5852",
    },
}


def hex_couleur(h):
    h = h.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    # sRGB -> linéaire
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(r), lin(g), lin(b), 1.0)


def materiau(nom, hexa, rugosite=0.8):
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_couleur(hexa)
    bsdf.inputs["Roughness"].default_value = rugosite
    m.diffuse_color = hex_couleur(hexa)
    return m


# ---------------------------------------------------------------------------
# Scène
# ---------------------------------------------------------------------------

def vider_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def lier(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def selectionner(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


# ---------------------------------------------------------------------------
# Squelette (articulations en mètres, pose A, regard vers -Y dans Blender)
# ---------------------------------------------------------------------------

def articulations(p):
    H = p["taille"]
    L = p["large"]
    j = {}
    j["bassin"] = Vector((0, 0, 0.53 * H))
    j["ventre"] = Vector((0, 0, 0.61 * H))
    j["poitrine"] = Vector((0, 0, 0.71 * H))
    j["cou"] = Vector((0, 0, 0.82 * H))
    j["tete"] = Vector((0, -0.005, 0.875 * H))
    j["sommet"] = Vector((0, 0, 0.99 * H))
    for cote, s in (("G", 1), ("D", -1)):
        j["hanche" + cote] = Vector((s * 0.055 * H * L, 0, 0.5 * H))
        j["genou" + cote] = Vector((s * 0.06 * H * L, -0.01, 0.28 * H))
        j["cheville" + cote] = Vector((s * 0.062 * H * L, 0.01, 0.05 * H))
        j["orteil" + cote] = Vector((s * 0.065 * H * L, -0.13, 0.018 * H))
        j["epaule" + cote] = Vector((s * 0.115 * H * L, 0, 0.8 * H))
        j["coude" + cote] = Vector((s * 0.19 * H * L, 0.01, 0.63 * H))
        j["poignet" + cote] = Vector((s * 0.25 * H * L, 0, 0.47 * H))
        j["main" + cote] = Vector((s * 0.27 * H * L, -0.005, 0.42 * H))
    return j


OS_LISTE = [
    # (nom, début, fin, parent)
    ("Bassin", "bassin", "ventre", None),
    ("Ventre", "ventre", "poitrine", "Bassin"),
    ("Poitrine", "poitrine", "cou", "Ventre"),
    ("Cou", "cou", "tete", "Poitrine"),
    ("Tete", "tete", "sommet", "Cou"),
]
for _c in ("G", "D"):
    OS_LISTE += [
        ("Cuisse." + _c, "hanche" + _c, "genou" + _c, "Bassin"),
        ("Jambe." + _c, "genou" + _c, "cheville" + _c, "Cuisse." + _c),
        ("Pied." + _c, "cheville" + _c, "orteil" + _c, "Jambe." + _c),
        ("Epaule." + _c, "poitrine", "epaule" + _c, "Poitrine"),
        ("Bras." + _c, "epaule" + _c, "coude" + _c, "Epaule." + _c),
        ("AvantBras." + _c, "coude" + _c, "poignet" + _c, "Bras." + _c),
        ("Main." + _c, "poignet" + _c, "main" + _c, "AvantBras." + _c),
    ]


def creer_armature(p, j):
    arm_data = bpy.data.armatures.new("Squelette")
    arm = lier(bpy.data.objects.new("Squelette", arm_data))
    selectionner(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    for nom, a, b, parent in OS_LISTE:
        os_ = arm_data.edit_bones.new(nom)
        os_.head = j[a]
        os_.tail = j[b]
        if parent:
            os_.parent = arm_data.edit_bones[parent]
            os_.use_connect = (arm_data.edit_bones[parent].tail - os_.head).length < 1e-4
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


# ---------------------------------------------------------------------------
# Corps : maillage « squelette » + Skin
# ---------------------------------------------------------------------------

def creer_corps(p, j):
    H = p["taille"]
    L = p["large"]
    V = p.get("ventre", 1.0)
    # (point, rayon x, rayon y) : rayon x = largeur, rayon y = profondeur
    points = {}
    def pt(nom, pos, rx, ry=None):
        points[nom] = (pos, rx, ry if ry is not None else rx)

    pt("bassin", j["bassin"], 0.165 * H * L, 0.11 * H * V)
    pt("ventre", j["ventre"], 0.15 * H * L * V, 0.105 * H * V)
    pt("poitrine", j["poitrine"], 0.17 * H * L, 0.1 * H)
    pt("cou", j["cou"], 0.04 * H, 0.042 * H)
    pt("tete", j["tete"] + Vector((0, 0, -0.01 * H)), 0.035 * H)
    for c in ("G", "D"):
        pt("hanche" + c, j["hanche" + c], 0.075 * H * L)
        pt("genou" + c, j["genou" + c], 0.05 * H * L)
        pt("cheville" + c, j["cheville" + c], 0.034 * H)
        pt("orteil" + c, j["orteil" + c], 0.032 * H, 0.025 * H)
        pt("epaule" + c, j["epaule" + c], 0.05 * H * L)
        pt("coude" + c, j["coude" + c], 0.036 * H * L)
        pt("poignet" + c, j["poignet" + c], 0.028 * H)
        pt("main" + c, j["main" + c], 0.032 * H, 0.016 * H)

    aretes = [("bassin", "ventre"), ("ventre", "poitrine"), ("poitrine", "cou"), ("cou", "tete")]
    for c in ("G", "D"):
        aretes += [("bassin", "hanche" + c), ("hanche" + c, "genou" + c), ("genou" + c, "cheville" + c),
                   ("cheville" + c, "orteil" + c), ("poitrine", "epaule" + c), ("epaule" + c, "coude" + c),
                   ("coude" + c, "poignet" + c), ("poignet" + c, "main" + c)]
    noms = list(points)
    me = bpy.data.meshes.new("Corps")
    me.from_pydata([points[n][0] for n in noms], [(noms.index(a), noms.index(b)) for a, b in aretes], [])
    obj = lier(bpy.data.objects.new("Corps", me))
    selectionner(obj)
    skin = obj.modifiers.new("Skin", "SKIN")
    skin.branch_smoothing = 0.6
    skin.use_smooth_shade = True
    for i, n in enumerate(noms):
        _, rx, ry = points[n]
        obj.data.skin_vertices[0].data[i].radius = (rx, ry)
    obj.data.skin_vertices[0].data[noms.index("bassin")].use_root = True
    sub = obj.modifiers.new("Lissage", "SUBSURF")
    sub.levels = 2
    sub.render_levels = 2
    bpy.ops.object.modifier_apply(modifier="Skin")
    bpy.ops.object.modifier_apply(modifier="Lissage")
    bpy.ops.object.shade_smooth()
    return obj


def distance_segment(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def colorer_corps(obj, p, j):
    """Matériau par zone : chaussures, pantalon, veste, peau (mains, cou)."""
    mats = {
        "peau": materiau(f"{p['id']}_peau", p["peau"], 0.6),
        "veste": materiau(f"{p['id']}_veste", p["veste"], 0.85),
        "pantalon": materiau(f"{p['id']}_pantalon", p["pantalon"], 0.85),
        "chaussures": materiau(f"{p['id']}_chaussures", p["chaussures"], 0.5),
    }
    ordre = list(mats)
    for m in mats.values():
        obj.data.materials.append(m)
    H = p["taille"]
    L = p["large"]
    # Découpes nettes aux frontières de couleur (ourlet, chaussures, poignets).
    plans = [(Vector((0, 0, 0.075 * H)), Vector((0, 0, 1))), (Vector((0, 0, 0.47 * H)), Vector((0, 0, 1)))]
    for cote in ("G", "D"):
        axe = (j["main" + cote] - j["coude" + cote]).normalized()
        plans.append((j["poignet" + cote] + axe * 0.005 * H, axe))
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for co, no in plans:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no)
    bm.to_mesh(obj.data)
    bm.free()
    for f in obj.data.polygons:
        c = f.center
        zone = "veste"
        if c.z < 0.075 * H:
            zone = "chaussures"
        elif c.z < 0.47 * H and abs(c.x) < 0.19 * H * L:
            zone = "pantalon"
        elif c.z > 0.79 * H and Vector((c.x, c.y)).length < 0.05 * H:
            zone = "peau"
        for cote in ("G", "D"):
            axe = (j["main" + cote] - j["coude" + cote]).normalized()
            if (c - j["poignet" + cote]).dot(axe) > 0.005 * H and distance_segment(c, j["poignet" + cote], j["main" + cote]) < 0.06 * H:
                zone = "peau"
        f.material_index = ordre.index(zone)
    return mats


# ---------------------------------------------------------------------------
# Détails (rattachés aux os)
# ---------------------------------------------------------------------------

def forme(type_, nom, pos, echelle, mat, rot=(0, 0, 0), segments=24):
    if type_ == "sphere":
        bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, radius=1, location=pos)
    elif type_ == "cube":
        bpy.ops.mesh.primitive_cube_add(size=2, location=pos)
    elif type_ == "cylindre":
        bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=1, depth=2, location=pos)
    elif type_ == "tore":
        bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=0.12, location=pos, major_segments=24, minor_segments=8)
    o = bpy.context.active_object
    o.name = nom
    o.scale = echelle
    o.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if type_ in ("sphere", "tore"):
        bpy.ops.object.shade_smooth()
    o.data.materials.append(mat)
    return o


CORPS = {}


def surface(x, z, cote=-1):
    """Point et normale de la surface du corps (devant si cote=-1, dos si +1)."""
    c = CORPS["obj"]
    ok, pos, normale, _ = c.ray_cast(Vector((x, cote * 2.0, z)), Vector((0, -cote, 0)))
    if not ok:
        return Vector((x, 0, z)), Vector((0, cote, 0))
    return pos, normale


def plaquer(o, x, z, decal=0.0, cote=-1):
    """Pose la pièce o (construite à l'origine) contre le corps, orientée selon la normale."""
    pos, n = surface(x, z, cote)
    q = Vector((0, cote, 0)).rotation_difference(n)
    o.rotation_euler = q.to_euler()
    o.location = pos + n * decal
    selectionner(o)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    return o


def demi_largeur(z):
    c = CORPS["obj"]
    ok, pos, _, _ = c.ray_cast(Vector((0, 0, z)), Vector((1, 0, 0)))
    # Depuis l'intérieur : premier mur rencontré.
    return pos.x if ok else 0.15


def biseau(o, largeur=0.004):
    m = o.modifiers.new("Biseau", "BEVEL")
    m.width = largeur
    m.segments = 2
    selectionner(o)
    bpy.ops.object.modifier_apply(modifier="Biseau")


def tete_et_visage(p, j, mats, pieces):
    H = p["taille"]
    t = j["tete"] + Vector((0, 0, 0.035 * H))
    peau = mats["peau"]
    cheveux = materiau(f"{p['id']}_cheveux", p["cheveux"], 0.7)
    sombre = materiau(f"{p['id']}_sombre", "1c1714", 0.3)
    blanc = materiau(f"{p['id']}_blanc_oeil", "f1ece2", 0.3)
    r = 0.062 * H
    tete = forme("sphere", "Tete", t, (r * 0.88, r * 0.95, r * 1.12), peau)
    # Mâchoire et menton.
    pieces.append(("Tete", forme("sphere", "Machoire", t + Vector((0, -0.012 * H, -0.035 * H)), (r * 0.72, r * 0.78, r * 0.6), peau)))
    pieces.append(("Tete", tete))
    pieces.append(("Tete", forme("sphere", "Nez", t + Vector((0, -0.058 * H, -0.006 * H)), (0.012 * H, 0.02 * H, 0.018 * H), peau, rot=(math.radians(-15), 0, 0))))
    for s in (1, -1):
        pieces.append(("Tete", forme("sphere", "Oreille", t + Vector((s * 0.054 * H, 0.004 * H, 0)), (0.008 * H, 0.016 * H, 0.022 * H), peau)))
        oeil = t + Vector((s * 0.022 * H, -0.048 * H, 0.012 * H))
        pieces.append(("Tete", forme("sphere", "BlancOeil", oeil, (0.011 * H, 0.006 * H, 0.008 * H), blanc)))
        pieces.append(("Tete", forme("sphere", "Pupille", oeil + Vector((0, -0.005 * H, 0)), (0.005 * H, 0.003 * H, 0.005 * H), sombre)))
        sourcil = forme("cube", "Sourcil", oeil + Vector((0, -0.002 * H, 0.016 * H)), (0.011 * H, 0.003 * H, 0.0022 * H), cheveux,
                        rot=(0, math.radians(-8 * s), 0))
        pieces.append(("Tete", sourcil))
    # Bouche (sourire en coin pour Julo, ligne sévère pour Kranz).
    angle = math.radians(8) if p["id"] == "julo" else 0
    pieces.append(("Tete", forme("cube", "Bouche", t + Vector((0.003 * H, -0.054 * H, -0.03 * H)), (0.014 * H, 0.002 * H, 0.0016 * H),
                                 materiau(f"{p['id']}_levres", "8a4f3e", 0.5), rot=(0, angle, 0))))
    # Cheveux.
    style = p.get("cheveux_style", "court")
    calotte = forme("sphere", "Cheveux", t + Vector((0, 0.006 * H, 0.016 * H)), (r * 0.93, r * 1.0, r * 0.98), cheveux)
    # Retire le bas de la calotte (visage dégagé).
    selectionner(calotte)
    bm = bmesh.new()
    bm.from_mesh(calotte.data)
    def monde(v):
        return calotte.matrix_world @ v.co
    a_suppr = [v for v in bm.verts if (monde(v).z < t.z - 0.005 * H and monde(v).y < t.y + 0.02 * H) or monde(v).z < t.z - (0.045 if monde(v).y < t.y else 0.065) * H
               or (monde(v).y < t.y - 0.03 * H and monde(v).z < t.z + 0.028 * H)]
    bmesh.ops.delete(bm, geom=a_suppr, context="VERTS")
    bm.to_mesh(calotte.data)
    bm.free()
    sol = calotte.modifiers.new("Epaisseur", "SOLIDIFY")
    sol.thickness = 0.006 * H
    selectionner(calotte)
    bpy.ops.object.modifier_apply(modifier="Epaisseur")
    pieces.append(("Tete", calotte))
    if style == "meche":
        for i, (dx, dz, rx) in enumerate(((-0.02, 0.06, 18), (0.0, 0.066, 5), (0.022, 0.058, -15))):
            pieces.append(("Tete", forme("sphere", f"Meche{i}", t + Vector((dx * H, -0.03 * H, dz * H)), (0.014 * H, 0.03 * H, 0.012 * H), cheveux,
                                         rot=(math.radians(-35), math.radians(rx), 0))))
    elif style == "raie":
        pieces.append(("Tete", forme("sphere", "Raie", t + Vector((-0.02 * H, -0.03 * H, 0.055 * H)), (0.03 * H, 0.03 * H, 0.012 * H), cheveux,
                                     rot=(math.radians(-25), 0, 0))))
    if p.get("moustache") == "grosse":
        for s in (1, -1):
            pieces.append(("Tete", forme("sphere", "Moustache", t + Vector((s * 0.012 * H, -0.058 * H, -0.02 * H)), (0.016 * H, 0.007 * H, 0.0065 * H), cheveux,
                                         rot=(0, math.radians(-15 * s), 0))))
    if p.get("lunettes"):
        monture = materiau(f"{p['id']}_monture", "2a2622", 0.4)
        for s in (1, -1):
            pieces.append(("Tete", forme("tore", "Verre", t + Vector((s * 0.022 * H, -0.058 * H, 0.012 * H)), (0.013 * H, 0.009 * H, 0.012 * H), monture,
                                         rot=(math.radians(90), 0, 0))))
            pieces.append(("Tete", forme("cube", "Branche", t + Vector((s * 0.045 * H, -0.03 * H, 0.014 * H)), (0.0012 * H, 0.028 * H, 0.0012 * H), monture)))
        pieces.append(("Tete", forme("cube", "PontLunettes", t + Vector((0, -0.06 * H, 0.014 * H)), (0.006 * H, 0.0012 * H, 0.0012 * H), monture)))
    if p.get("lunettes_protection"):
        sangle = materiau(f"{p['id']}_sangle", "3b3530", 0.6)
        verre = materiau(f"{p['id']}_verre", "8fa3a8", 0.1)
        pieces.append(("Tete", forme("cylindre", "Sangle", t + Vector((0, 0.004 * H, 0.05 * H)), (r * 0.86, r * 0.93, 0.006 * H), sangle)))
        for s in (1, -1):
            pieces.append(("Tete", forme("cylindre", "Verre", t + Vector((s * 0.021 * H, -0.048 * H, 0.06 * H)), (0.014 * H, 0.014 * H, 0.008 * H), verre,
                                         rot=(math.radians(70), 0, 0))))
    if p.get("casquette"):
        c = materiau(f"{p['id']}_casquette", p["casquette"], 0.7)
        visiere = materiau(f"{p['id']}_visiere", "1d1d1b", 0.3)
        pieces.append(("Tete", forme("cylindre", "Casquette", t + Vector((0, 0.0 * H, 0.06 * H)), (r * 1.08, r * 1.18, 0.022 * H), c)))
        pieces.append(("Tete", forme("cylindre", "Bandeau", t + Vector((0, 0.004 * H, 0.04 * H)), (r * 0.98, r * 1.04, 0.009 * H), visiere)))
        pieces.append(("Tete", forme("cylindre", "Visiere", t + Vector((0, -0.058 * H, 0.035 * H)), (0.045 * H, 0.03 * H, 0.002 * H), visiere,
                                     rot=(math.radians(-12), 0, 0))))
    return pieces


def vetements(p, j, mats, pieces):
    H = p["taille"]
    L = p["large"]
    O = Vector((0, 0, 0))
    chemise = materiau(f"{p['id']}_chemise", p["chemise"], 0.85)
    accent = materiau(f"{p['id']}_accent", p["accent"], 0.6)
    zp = j["poitrine"].z
    # Col de veste (anneau qui cache la jonction cou / épaules).
    hc = j["cou"].z - 0.012 * H
    col = forme("tore", "Col", Vector((0, 0.004 * H, hc)), (0.05 * H, 0.047 * H, 0.09 * H), mats["veste"])
    pieces.append(("Poitrine", col))
    # Plastron de chemise puis revers en V par-dessus.
    pieces.append(("Poitrine", plaquer(forme("cube", "Plastron", O, (0.03 * H, 0.002 * H, 0.05 * H), chemise), 0, zp + 0.055 * H, 0.0005)))
    for s in (1, -1):
        rev = forme("cube", "Revers", O, (0.018 * H, 0.003 * H, 0.06 * H), mats["veste"], rot=(0, math.radians(22 * s), 0))
        pieces.append(("Poitrine", plaquer(rev, s * 0.036 * H, zp + 0.05 * H, 0.003)))
    # Boutons (fermeture de veste).
    for i in range(3):
        z = zp - (0.025 + i * 0.05) * H
        b = forme("cylindre", "Bouton", O, (0.0055 * H, 0.0055 * H, 0.002 * H), accent, rot=(math.radians(90), 0, 0), segments=12)
        pieces.append(("Ventre", plaquer(b, 0, z, 0.002)))
    if p.get("foulard"):
        pieces.append(("Cou", forme("tore", "Foulard", Vector((0, -0.004 * H, j["cou"].z + 0.004 * H)), (0.044 * H, 0.044 * H, 0.09 * H), accent)))
        pointe = forme("cube", "PointeFoulard", O, (0.017 * H, 0.004 * H, 0.017 * H), accent, rot=(0, math.radians(45), 0))
        pieces.append(("Poitrine", plaquer(pointe, 0, zp + 0.085 * H, 0.006)))
    if p.get("ceinturon"):
        ceinture = materiau(f"{p['id']}_ceinturon", p["ceinturon"], 0.5)
        zc = j["bassin"].z + 0.045 * H
        av, _ = surface(0, zc, -1)
        ar, _ = surface(0, zc, 1)
        lx = demi_largeur(zc)
        cy = (av.y + ar.y) / 2
        pieces.append(("Bassin", forme("cylindre", "Ceinturon", Vector((0, cy, zc)), (lx * 1.06 + 0.006, (ar.y - av.y) / 2 * 1.06 + 0.006, 0.012 * H), ceinture, segments=32)))
        pieces.append(("Bassin", plaquer(forme("cube", "Boucle", O, (0.013 * H, 0.003 * H, 0.01 * H), accent), 0, zc, 0.009)))
    if p.get("bretelles"):
        br = materiau(f"{p['id']}_bretelles", p["bretelles"], 0.7)
        for s in (1, -1):
            for i in range(12):
                z = j["bassin"].z + 0.05 * H + i * 0.0235 * H
                piece = forme("cube", "Bretelle", O, (0.009 * H, 0.003 * H, 0.016 * H), br)
                pieces.append(("Poitrine" if i > 5 else "Ventre", plaquer(piece, s * (0.065 - i * 0.002) * H, z, 0.001)))
    if p.get("poche_poitrine"):
        po = materiau(f"{p['id']}_poche", p["poche_poitrine"], 0.7)
        pieces.append(("Poitrine", plaquer(forme("cube", "Poche", O, (0.03 * H, 0.004 * H, 0.025 * H), po), -0.045 * H, zp, 0.003)))
    # Poignets de manche.
    poignet_mat = materiau(f"{p['id']}_poignet", p["veste"], 0.9)
    for c in ("G", "D"):
        axe = (j["main" + c] - j["coude" + c]).normalized()
        anneau = forme("tore", "Manchette", Vector((0, 0, 0)), (0.031 * H, 0.031 * H, 0.12 * H), poignet_mat)
        anneau.rotation_euler = Vector((0, 0, 1)).rotation_difference(axe).to_euler()
        anneau.location = j["poignet" + c]
        selectionner(anneau)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        pieces.append(("AvantBras." + c, anneau))
    # Rabats des poches basses.
    for s in (1, -1):
        rabat = forme("cube", "Rabat", O, (0.026 * H, 0.003 * H, 0.006 * H), mats["veste"])
        pieces.append(("Bassin", plaquer(rabat, s * 0.06 * H * L, j["bassin"].z - 0.005 * H, 0.002)))
    return pieces


def rattacher(arm, pieces):
    for os_nom, o in pieces:
        o.parent = arm
        o.parent_type = "BONE"
        o.parent_bone = os_nom
        # Garde la position monde (le parent osseux place l'origine au bout de l'os).
        bone = arm.data.bones[os_nom]
        mat_os = arm.matrix_world @ bone.matrix_local
        from mathutils import Matrix
        o.matrix_parent_inverse = (mat_os @ Matrix.Translation(Vector((0, bone.length, 0)))).inverted()


def animation_idle(arm, p):
    """Respiration et léger balancement, en boucle de 4 s (100 images à 25 i/s)."""
    scene = bpy.context.scene
    scene.render.fps = 25
    arm.animation_data_create()
    action = bpy.data.actions.new("Idle")
    arm.animation_data.action = action
    selectionner(arm)
    bpy.ops.object.mode_set(mode="POSE")
    pb = arm.pose.bones
    for os_nom in ("Poitrine", "Tete", "Bras.G", "Bras.D"):
        pb[os_nom].rotation_mode = "XYZ"
    for f, k in ((1, 0.0), (51, 1.0), (101, 0.0)):
        pb["Poitrine"].rotation_euler = (math.radians(-1.5 * k), 0, 0)
        pb["Poitrine"].keyframe_insert("rotation_euler", frame=f)
        pb["Tete"].rotation_euler = (math.radians(2 * k), math.radians(3 * k - 1.5), 0)
        pb["Tete"].keyframe_insert("rotation_euler", frame=f)
        for s, os_nom in ((1, "Bras.G"), (-1, "Bras.D")):
            pb[os_nom].rotation_euler = (math.radians(2 * k), 0, math.radians(s * 1.5 * k))
            pb[os_nom].keyframe_insert("rotation_euler", frame=f)
    bpy.ops.object.mode_set(mode="OBJECT")
    scene.frame_start = 1
    scene.frame_end = 100


# ---------------------------------------------------------------------------
# Construction, export et rendus
# ---------------------------------------------------------------------------

def construire(id_, p):
    vider_scene()
    p = dict(p, id=id_)
    j = articulations(p)
    arm = creer_armature(p, j)
    corps = creer_corps(p, j)
    CORPS["obj"] = corps
    mats = colorer_corps(corps, p, j)
    selectionner(corps)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    pieces = []
    tete_et_visage(p, j, mats, pieces)
    vetements(p, j, mats, pieces)
    rattacher(arm, pieces)
    animation_idle(arm, p)
    arm.name = id_
    # Godot : -Z vers l'avant. Blender -Y avant ; l'export glTF (Y haut) donne -Z avant.
    return arm


def exporter(id_, dossier):
    os.makedirs(dossier, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(check_existing=False, filepath=os.path.abspath(os.path.join(dossier, id_ + ".blend")), compress=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(os.path.join(dossier, id_ + ".glb")),
        export_format="GLB", export_apply=True, export_animations=True,
        export_skins=True, export_yup=True,
    )


def rendus(id_, p, dossier):
    os.makedirs(dossier, exist_ok=True)
    scene = bpy.context.scene
    H = p["taille"]
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = False
    scene.render.resolution_x = 600
    scene.render.resolution_y = 900
    scene.render.film_transparent = False
    monde = bpy.data.worlds.new("Fond")
    monde.use_nodes = True
    monde.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.76, 0.72, 1)
    monde.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    scene.world = monde
    bpy.ops.mesh.primitive_plane_add(size=6, location=(0, 0, 0))
    bpy.context.active_object.data.materials.append(materiau("sol_rendu", "d8d2c4", 0.9))
    soleil = bpy.data.objects.new("Soleil", bpy.data.lights.new("Soleil", "SUN"))
    soleil.data.energy = 3.0
    soleil.rotation_euler = (math.radians(50), 0, math.radians(-30))
    lier(soleil)
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = H * 1.18
    lier(cam)
    scene.camera = cam
    vues = {"face": 0, "trois_quarts": -35, "profil": -90, "dos": 180}
    for nom, angle in vues.items():
        a = math.radians(angle)
        d = 6.0
        cam.location = (math.sin(a) * d, -math.cos(a) * d, H * 0.52)
        cam.rotation_euler = (math.radians(90), 0, a)
        scene.render.filepath = os.path.abspath(os.path.join(dossier, f"{id_}_{nom}.png"))
        bpy.ops.render.render(write_still=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    def option(nom, defaut=None):
        return args[args.index(nom) + 1] if nom in args else defaut
    sortie = option("--sortie", "assets/personnages")
    dossier_rendus = option("--rendus")
    seulement = option("--seulement")
    ids = seulement.split(",") if seulement else list(PROFILS)
    for id_ in ids:
        p = PROFILS[id_]
        construire(id_, p)
        exporter(id_, sortie)
        if dossier_rendus:
            rendus(id_, p, dossier_rendus)
        print(f"Personnage {id_} : OK")


if __name__ == "__main__":
    main()
