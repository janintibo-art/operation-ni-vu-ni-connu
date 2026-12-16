"""Julo — étape A2 du cahier qualité V2 : ébauche anatomique sur base MakeHuman (MPFB2, CC0).

Prérequis :
  - Blender 5.x (testé : module Python « bpy » 5.3.1) ;
  - l'extension MPFB2 installée (dépôt makehumancommunity/mpfb2, dossier src/mpfb, version 2.0.18),
    activée sous le nom « bl_ext.user_default.mpfb ».
Usage :
  blender -b -P tools/blender/julo_base_mpfb.py -- --sortie DOSSIER [--rendus DOSSIER]
  (ou python avec le module bpy : python tools/blender/julo_base_mpfb.py -- ...)

Produit :
  - julo_base.blend : corps de Julo (MakeHuman modifié), yeux, dents, langue extraits des aides,
    squelette « game_engine » (53 os, 5 doigts par main), clés de forme d'expression (unités faciales
    MakeHuman séparées gauche/droite) et 8 expressions réglées en pourcentages ;
  - rendus en gris neutre : 4 vues en pose A, silhouette noire, gros plans du visage, planche des
    8 expressions.
Ce n'est PAS le personnage final : pas encore de vêtements, cheveux, textures ni retouches à la main.
Licence de la base : CC0 (MakeHuman / MPFB2 assets). Le code MPFB (GPL) sert d'outil, il n'est pas livré.
"""
import importlib
import math
import os
import sys

import bpy
import addon_utils
from mathutils import Vector

EXT = "bl_ext.user_default.mpfb"

# Réglages globaux MakeHuman (0..1). Âge : 0,5 = 25 ans, 1,0 = 90 ans -> 32 ans ≈ 0,554.
MACROS_JULO = {
    "gender": 1.0, "age": 0.554, "muscle": 0.62, "weight": 0.46,
    "proportions": 0.75, "height": 0.5,
    "caucasian": 1.0, "african": 0.0, "asian": 0.0,
}
TAILLE_JULO = 1.78  # m, sol -> sommet du crâne

# Retouches de forme (cibles MakeHuman, poids -1..1 : négatif = cible « decr/down/in »).
# Intention (fiche 03) : visage légèrement anguleux, pommettes, mâchoire nette, nez droit un peu long,
# sourcils mobiles, épaules souples, athlétique ordinaire.
FORMES_JULO = {
    "head/head-square": 0.25,
    "head/head-oval": 0.35,
    "head/head-scale-vert-incr": 0.15,
    "cheek/l-cheek-bones-incr": 0.5, "cheek/r-cheek-bones-incr": 0.45,
    "cheek/l-cheek-volume-decr": 0.35, "cheek/r-cheek-volume-decr": 0.35,
    "chin/chin-prominent-incr": 0.35,
    "chin/chin-width-decr": 0.15,
    "chin/chin-jaw-drop-incr": 0.2,
    "nose/nose-scale-vert-incr": 0.3,
    "nose/nose-hump-incr": 0.15,
    "nose/nose-width1-decr": 0.2,
    "nose/nose-point-width-decr": 0.25,
    "eyebrows/eyebrows-trans-down": 0.25,
    "eyebrows/eyebrows-angle-up": 0.2,
    "mouth/mouth-scale-horiz-incr": 0.15,
    "mouth/mouth-lowerlip-volume-incr": 0.2,
    "mouth/mouth-laugh-lines-in": 0.25,
    "neck/neck-scale-horiz-incr": 0.15,
    # Stylisation « film d'animation » : yeux un peu plus grands, regard plus ouvert.
    "eyes/l-eye-scale-incr": 0.4, "eyes/r-eye-scale-incr": 0.4,
    "eyes/l-eye-height2-incr": 0.25, "eyes/r-eye-height2-incr": 0.25,
    "torso/torso-vshape-incr": 0.25,
    "torso/torso-scale-depth-incr": 0.1,
}

# 8 expressions minimales (cahier 02 §7) à partir des unités faciales (suffixe G/D = demi-visage).
UNITES = ["eye-left-closure", "eye-right-closure", "eye-left-opened-up", "eye-right-opened-up",
          "eye-left-slit", "eye-right-slit", "eyebrows-left-down", "eyebrows-right-down",
          "eyebrows-left-up", "eyebrows-right-up", "eyebrows-left-inner-up", "eyebrows-right-inner-up",
          "eyebrows-left-extern-up", "eyebrows-right-extern-up",
          "mouth-open", "mouth-corner-puller", "mouth-compression", "mouth-depression",
          "mouth-depression-retraction", "mouth-elevation", "mouth-pursing", "mouth-upward-retraction",
          "mouth-retraction", "mouth-protusion", "mouth-parling",
          "nose-left-elevation", "nose-right-elevation", "nose-compression"]
UNITES_A_SEPARER = ["mouth-corner-puller", "mouth-upward-retraction", "mouth-depression",
                    "mouth-retraction", "mouth-compression"]

EXPRESSIONS = {
    "1_neutre": {},
    "2_sourire": {"mouth-corner-puller": 0.75, "mouth-retraction": 0.15, "eye-left-slit": 0.25, "eye-right-slit": 0.25},
    "3_rire": {"mouth-open": 0.55, "mouth-corner-puller": 1.0, "mouth-upward-retraction": 0.45,
               "eye-left-slit": 0.6, "eye-right-slit": 0.6, "eyebrows-left-extern-up": 0.3, "eyebrows-right-extern-up": 0.3},
    "4_inquietude": {"eyebrows-left-inner-up": 1.0, "eyebrows-right-inner-up": 1.0, "mouth-depression": 0.45,
                     "mouth-compression": 0.25, "eye-left-opened-up": 0.2, "eye-right-opened-up": 0.2},
    "5_surprise": {"eyebrows-left-up": 1.0, "eyebrows-right-up": 1.0, "eye-left-opened-up": 0.8,
                   "eye-right-opened-up": 0.8, "mouth-open": 0.45, "mouth-protusion": 0.2},
    "6_agacement": {"eyebrows-left-down": 0.85, "eyebrows-right-down": 0.85, "mouth-compression": 0.6,
                    "nose-left-elevation": 0.35, "nose-right-elevation": 0.35, "mouth-depression": 0.25,
                    "eye-left-slit": 0.2, "eye-right-slit": 0.2},
    "7_concentration": {"eyebrows-left-down": 0.4, "eyebrows-right-down": 0.4, "eye-left-slit": 0.4,
                        "eye-right-slit": 0.4, "mouth-pursing": 0.3, "mouth-compression": 0.2},
    # Signature de Julo : sourire en coin + sourcil levé d'un côté (regard de côté = os des yeux plus tard).
    "8_sourire_en_coin": {"mouth-corner-puller.G": 1.0, "mouth-upward-retraction.G": 0.3,
                          "eyebrows-left-up": 0.85, "eyebrows-right-down": 0.2, "eye-right-slit": 0.3},
}


def charger_mpfb():
    addon_utils.enable(EXT, default_set=True)
    m = lambda nom: importlib.import_module(EXT + "." + nom)  # noqa: E731
    return (m("services.humanservice").HumanService, m("services.targetservice").TargetService,
            m("entities.objectproperties").HumanObjectProperties, m("services.locationservice").LocationService)


def hauteur(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    zs = [(ev.matrix_world @ v.co).z for v in ev.data.vertices]
    return max(zs) - min(zs)


def creer_corps(HS, TS, HOP, LS):
    h = HS.create_human()
    h.name = "Julo_corps"
    for k, v in MACROS_JULO.items():
        HOP.set_value(k, v, entity_reference=h)
    TS.reapply_macro_details(h)
    cibles = LS.get_mpfb_data("targets")
    for nom, poids in FORMES_JULO.items():
        chemin = os.path.join(cibles, nom + ".target.gz")
        if not os.path.exists(chemin):
            print("Cible absente, ignorée :", nom)
            continue
        TS.load_target(h, chemin, weight=poids)
    # Ajuste le réglage de taille par dichotomie pour atteindre 1,78 m.
    bas, haut = 0.0, 1.0
    for _ in range(9):
        milieu = (bas + haut) / 2
        HOP.set_value("height", milieu, entity_reference=h)
        TS.reapply_macro_details(h)
        if hauteur(h) < TAILLE_JULO:
            bas = milieu
        else:
            haut = milieu
    print(f"Julo : hauteur {hauteur(h):.3f} m (réglage taille {milieu:.3f})")
    return h


def ajouter_expressions(h, TS, LS):
    dossier = os.path.join(LS.get_mpfb_data("targets"), "expression", "units", "caucasian")
    for u in UNITES:
        TS.load_target(h, os.path.join(dossier, u + ".target.gz"), weight=0.0, name="u_" + u)
        if u in UNITES_A_SEPARER:
            # Demi-visage : copies limitées aux groupes « Left » / « Right » de MakeHuman.
            base = h.data.shape_keys.key_blocks["u_" + u]
            for suffixe, groupe in ((".G", "Left"), (".D", "Right")):
                base.value = 1.0
                h.active_shape_key_index = list(h.data.shape_keys.key_blocks).index(base)
                k = h.shape_key_add(name="u_" + u + suffixe, from_mix=False)
                k.data.foreach_set("co", [c for p in base.data for c in p.co])
                k.vertex_group = groupe
                k.value = 0.0
                base.value = 0.0


AMPLITUDE = 1.35  # les unités MakeHuman sont réalistes : on les pousse pour la lisibilité comique.


def regler_expression(h, nom):
    kb = h.data.shape_keys.key_blocks
    for k in kb:
        if k.name.startswith("u_"):
            k.slider_max = 2.0
            k.value = 0.0
    for u, v in EXPRESSIONS[nom].items():
        kb["u_" + u].value = v * AMPLITUDE


def extraire_aide(h, groupe, nom, mat):
    """Copie de la géométrie d'aide (yeux, dents, langue) en objet séparé, déformée par les cibles."""
    dg = bpy.context.evaluated_depsgraph_get()
    # Sans le masque et à expression neutre.
    masque = h.modifiers.get("Hide helpers") or next((m for m in h.modifiers if m.type == "MASK"), None)
    if masque:
        masque.show_viewport = masque.show_render = False
    dg.update()
    me = bpy.data.meshes.new_from_object(h.evaluated_get(dg))
    if masque:
        masque.show_viewport = masque.show_render = True
    obj = bpy.data.objects.new(nom, me)
    bpy.context.scene.collection.objects.link(obj)
    gi = h.vertex_groups[groupe].index
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    deform = bm.verts.layers.deform.verify()
    garder = set()
    for v, vo in zip(bm.verts, h.data.vertices):
        if any(g.group == gi and g.weight > 0.5 for g in vo.groups):
            garder.add(v.index)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in garder], context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.materials.clear()
    me.materials.append(mat)
    obj.matrix_world = h.matrix_world
    for p in me.polygons:
        p.use_smooth = True
    return obj


def mat_simple(nom, couleur, rugosite=0.6):
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*couleur, 1)
    b.inputs["Roughness"].default_value = rugosite
    return m


def mat_oeil():
    """Sclère, iris brun et pupille selon la direction depuis le centre de l'œil (-Y = devant)."""
    m = bpy.data.materials.new("Julo_oeil")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.15
    tc = nt.nodes.new("ShaderNodeTexCoord")
    norm = nt.nodes.new("ShaderNodeVectorMath")
    norm.operation = "NORMALIZE"
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.inputs[1].default_value = (0, -1, 0)
    rampe = nt.nodes.new("ShaderNodeValToRGB")
    r = rampe.color_ramp
    r.interpolation = "EASE"
    r.elements[0].position = 0.86
    r.elements[0].color = (0.86, 0.84, 0.8, 1)
    r.elements[1].position = 0.875
    r.elements[1].color = (0.2, 0.12, 0.06, 1)
    e = r.elements.new(0.955)
    e.color = (0.32, 0.2, 0.1, 1)
    e2 = r.elements.new(0.962)
    e2.color = (0.02, 0.02, 0.02, 1)
    nt.links.new(tc.outputs["Object"], norm.inputs[0])
    nt.links.new(norm.outputs[0], dot.inputs[0])
    nt.links.new(dot.outputs["Value"], rampe.inputs[0])
    nt.links.new(rampe.outputs[0], b.inputs["Base Color"])
    return m


def centrer_origine(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")


# ---------------------------------------------------------------------------
# Rendus
# ---------------------------------------------------------------------------

def preparer_rendu():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 64
    try:
        sc.cycles.use_denoising = True
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        sc.cycles.use_denoising = False
    sc.view_settings.view_transform = "AgX"
    monde = bpy.data.worlds.new("Fond")
    monde.use_nodes = True
    monde.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.62, 0.62, 1)
    monde.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    sc.world = monde
    bpy.ops.mesh.primitive_plane_add(size=8)
    sol = bpy.context.active_object
    sol.name = "Sol_rendu"
    sol.data.materials.append(mat_simple("sol", (0.5, 0.5, 0.5), 0.9))
    cle = bpy.data.objects.new("Cle", bpy.data.lights.new("Cle", "AREA"))
    cle.data.energy = 320
    cle.data.size = 3
    cle.location = (-2.5, -3.5, 3.2)
    cle.rotation_euler = (math.radians(55), 0, math.radians(-35))
    sc.collection.objects.link(cle)
    contre = bpy.data.objects.new("Contre", bpy.data.lights.new("Contre", "AREA"))
    contre.data.energy = 180
    contre.data.size = 2
    contre.location = (2.5, 3, 2.6)
    contre.rotation_euler = (math.radians(-55), 0, math.radians(140))
    sc.collection.objects.link(contre)
    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def viser(cam, angle_deg, cible, distance, ortho=None, focale=85):
    a = math.radians(angle_deg)
    cam.location = Vector((math.sin(a) * distance, -math.cos(a) * distance, cible.z)) + Vector((cible.x, cible.y, 0))
    cam.rotation_euler = (math.radians(90), 0, a)
    if ortho:
        cam.data.type = "ORTHO"
        cam.data.ortho_scale = ortho
    else:
        cam.data.type = "PERSP"
        cam.data.lens = focale


def rendre(chemin, x, y):
    sc = bpy.context.scene
    sc.render.resolution_x = x
    sc.render.resolution_y = y
    sc.render.filepath = chemin
    bpy.ops.render.render(write_still=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    opt = lambda n, d=None: args[args.index(n) + 1] if n in args else d  # noqa: E731
    sortie = os.path.abspath(opt("--sortie", "sources/blender"))
    rendus = opt("--rendus")
    os.makedirs(sortie, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    HS, TS, HOP, LS = charger_mpfb()
    h = creer_corps(HS, TS, HOP, LS)
    yeux = []
    for cote, groupe in (("G", "helper-l-eye"), ("D", "helper-r-eye")):
        o = extraire_aide(h, groupe, "Oeil." + cote, mat_oeil())
        centrer_origine(o)
        yeux.append(o)
    bouche = mat_simple("Julo_bouche", (0.45, 0.16, 0.14), 0.5)
    for groupe, nom in (("helper-upper-teeth", "Dents_haut"), ("helper-lower-teeth", "Dents_bas")):
        extraire_aide(h, groupe, nom, mat_simple("Julo_dents", (0.85, 0.82, 0.74), 0.3))
    extraire_aide(h, "helper-tongue", "Langue", bouche)
    rig = HS.add_builtin_rig(h, "game_engine")
    rig.name = "Julo_squelette"
    for o in bpy.data.objects:
        if o.name.startswith(("Oeil", "Dents", "Langue")):
            mw = o.matrix_world.copy()
            o.parent = rig
            o.parent_type = "BONE"
            o.parent_bone = "head"
            o.matrix_world = mw
    ajouter_expressions(h, TS, LS)
    argile = mat_simple("Julo_argile", (0.36, 0.34, 0.32), 0.55)
    h.data.materials.clear()
    h.data.materials.append(argile)
    for p in h.data.polygons:
        p.material_index = 0
        p.use_smooth = True
    sub = h.modifiers.new("Lissage", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 1
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(sortie, "julo_base.blend"), compress=True)

    if not rendus:
        return
    os.makedirs(rendus, exist_ok=True)
    cam = preparer_rendu()
    H = hauteur(h)
    centre = Vector((0, 0, H * 0.5))
    for nom, angle in (("face", 0), ("trois_quarts", -35), ("profil", -90), ("dos", 180)):
        viser(cam, angle, centre, 8, ortho=H * 1.12)
        rendre(os.path.join(rendus, f"A2_julo_{nom}.png"), 700, 1050)
    # Silhouette noire (test d'identité sans couleur ni accessoire).
    noir = mat_simple("noir", (0, 0, 0), 1.0)
    noir.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.0
    anciens = {o.name: list(o.data.materials) for o in bpy.data.objects if o.type == "MESH" and o.name != "Sol_rendu"}
    for nom_o in anciens:
        o = bpy.data.objects[nom_o]
        o.data.materials.clear()
        o.data.materials.append(noir)
    bpy.data.objects["Sol_rendu"].hide_render = True
    bpy.context.scene.world.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    bpy.context.scene.world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    bpy.context.scene.view_settings.view_transform = "Standard"
    for nom, angle in (("face", 0), ("profil", -90)):
        viser(cam, angle, centre, 8, ortho=H * 1.12)
        rendre(os.path.join(rendus, f"A2_julo_silhouette_{nom}.png"), 500, 750)
    for nom_o, mats in anciens.items():
        o = bpy.data.objects[nom_o]
        o.data.materials.clear()
        for m in mats:
            o.data.materials.append(m)
    bpy.data.objects["Sol_rendu"].hide_render = False
    bpy.context.scene.world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.62, 0.62, 1)
    bpy.context.scene.world.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    bpy.context.scene.view_settings.view_transform = "AgX"
    # Gros plans du visage et planche des expressions.
    oeil = bpy.data.objects["Oeil.G"].matrix_world.translation
    visage = Vector((0, 0, oeil.z - 0.03))
    for nom, angle in (("face", 0), ("trois_quarts", -30), ("profil", -90)):
        viser(cam, angle, visage, 1.3, focale=105)
        rendre(os.path.join(rendus, f"A2_julo_visage_{nom}.png"), 800, 800)
    for nom in EXPRESSIONS:
        regler_expression(h, nom)
        viser(cam, -18, visage, 1.1, focale=105)
        rendre(os.path.join(rendus, f"A2_julo_expression_{nom}.png"), 500, 500)
    regler_expression(h, "1_neutre")
    print("Julo base : OK")


if __name__ == "__main__":
    main()
