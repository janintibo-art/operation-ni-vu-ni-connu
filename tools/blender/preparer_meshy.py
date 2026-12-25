"""Prépare un personnage exporté de Meshy (GLB avec squelette Mixamo) pour le jeu.

Usage (Blender 4.x avec numpy pour l'import/export glTF) :
  blender -b -P tools/blender/preparer_meshy.py -- --entree sources/meshy/julo_meshy_original.glb \
      --id julo --taille 1.78 --triangles 45000 --sortie assets/personnages [--blend sources/blender]
      [--squelette oie]

Étapes : supprime les objets parasites (Icosphere), remet la pose de repos, met à l'échelle du book
(échelle portée par l'objet squelette, pour ne pas fausser les animations), réduit le maillage au budget
de triangles (décimation, poids et UV conservés), ajoute une animation « Idle » (respiration, 8 s),
garde les animations Meshy (Walking, Running), exporte le GLB (Godot fabrique les LOD à l'import).

Oie (M. Piston, v37) : --squelette oie. Meshy lui a fait un squelette d'animal sans animation
(Bone_000 à Bone_027) : les os sont renommés selon leur rôle (OS_OIE) et l'Idle est celui d'une oie
(cou qui ondule, coups de tête, queue, bec, ailes).
"""
import math
import os
import sys

import bpy
from mathutils import Euler

## Squelette Meshy de l'oie « Sir Waddles » (lu dans le GLB : position des os au repos).
## G = gauche de l'oie (+X dans Blender, l'oie regardant -Y).
OS_OIE = {
    "Bone_000": "Bassin", "Bone_001": "Corps",
    "Bone_016": "Cou_1", "Bone_015": "Cou_2", "Bone_014": "Cou_3", "Bone_013": "Cou_4",
    "Bone_012": "Cou_5", "Bone_011": "Cou_6", "Bone_010": "Tete", "Bone_025": "Huppe",
    "Bone_026": "Bec_haut", "Bone_027": "Bec_bas",
    "Bone_020": "Aile_G_1", "Bone_019": "Aile_G_2", "Bone_018": "Aile_G_3", "Bone_017": "Aile_G_4",
    "Bone_024": "Aile_D_1", "Bone_023": "Aile_D_2", "Bone_022": "Aile_D_3", "Bone_021": "Aile_D_4",
    "Bone_004": "Patte_G_1", "Bone_003": "Patte_G_2", "Bone_002": "Patte_G_3",
    "Bone_007": "Patte_D_1", "Bone_006": "Patte_D_2", "Bone_005": "Patte_D_3",
    "Bone_009": "Queue_1", "Bone_008": "Queue_2",
}


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return lambda n, d=None: a[a.index(n) + 1] if n in a else d


def triangles(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def hauteur(o):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg)
    zs = [(ev.matrix_world @ v.co).z for v in ev.data.vertices]
    return max(zs) - min(zs)


def idle(arm, duree_s=8, fps=30):
    """Respiration lente + léger balancement de tête, boucle propre."""
    sc = bpy.context.scene
    sc.render.fps = fps
    act = bpy.data.actions.new("Idle")
    arm.animation_data_create()
    arm.animation_data.action = act
    n = duree_s * fps
    bones = arm.pose.bones
    cles = {"mixamorig:Spine1": (1.2, 0, 0), "mixamorig:Spine2": (1.0, 0, 0),
            "mixamorig:Neck": (-0.8, 0, 0), "mixamorig:Head": (-0.6, 2.0, 0.8),
            "mixamorig:LeftArm": (0, 0, 1.2), "mixamorig:RightArm": (0, 0, -1.2)}
    for nom in cles:
        if nom in bones:
            bones[nom].rotation_mode = "XYZ"
    for i in range(0, 9):
        f = 1 + i * n // 8
        phase = 2 * math.pi * i / 8
        souffle = math.sin(phase * 2)  # 2 respirations par boucle
        regard = math.sin(phase)
        for nom, (ax, ay, az) in cles.items():
            if nom not in bones:
                continue
            pb = bones[nom]
            k = regard if nom == "mixamorig:Head" else souffle
            pb.rotation_euler = (math.radians(ax * souffle), math.radians(ay * k), math.radians(az * k))
            pb.keyframe_insert("rotation_euler", frame=f)
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
    act.use_fake_user = True
    return act


def renommer_os(arm, noms):
    """Renomme les os (Blender renomme avec eux les groupes de sommets du maillage)."""
    for ancien, nouveau in noms.items():
        if ancien in arm.data.bones:
            arm.data.bones[ancien].name = nouveau


def idle_oie(arm, duree_s=8, fps=30):
    """Idle de l'oie, boucle de 8 s : respiration, cou qui ondule, deux coups de tête (à gauche puis
    à droite, tête penchée), queue qui frétille, deux « couac » du bec, ailes qui se secouent.
    Angles en degrés autour des axes du squelette au repos : X = gauche de l'oie (tangage, positif =
    vers le bas), Y = arrière (roulis), Z = haut (lacet, positif = vers la gauche de l'oie)."""
    sc = bpy.context.scene
    sc.render.fps = fps
    act = bpy.data.actions.new("Idle")
    arm.animation_data_create()
    arm.animation_data.action = act
    cles = {}
    # Respiration : le corps se soulève deux fois toutes les 4 s.
    cles["Corps"] = [(t * 0.5, (1.2 if (t % 2) else 0.0, 0.0, 0.0)) for t in range(0, 17)]
    # Cou : une onde lente le long des six vertèbres (lacet) et un léger hochement (tangage).
    for i in range(1, 7):
        k = []
        for j in range(0, 17):
            t = j * 0.5
            lacet = 2.0 * math.sin(2 * math.pi * t / 4.0 + i * 0.6)
            tangage = 1.2 * math.sin(2 * math.pi * t / (8.0 / 3.0) + i * 0.4)
            k.append((t, (tangage, 0.0, lacet)))
        cles["Cou_%d" % i] = k
    # Tête : regarde à gauche, revient, regarde à droite en penchant la tête, revient.
    cles["Tete"] = [(0.0, (0, 0, 0)), (1.2, (0, 0, 0)), (1.45, (-4, 0, 32)), (3.0, (-4, 0, 32)),
                    (3.3, (0, 0, 0)), (4.5, (0, 0, 0)), (4.75, (0, 14, -24)), (6.0, (0, 14, -24)),
                    (6.3, (0, 0, 0)), (8.0, (0, 0, 0))]
    # Deux « couac » : le bec s'ouvre deux fois.
    bec = [(0.0, 0), (6.5, 0), (6.62, 1), (6.75, 0), (6.9, 1), (7.05, 0), (8.0, 0)]
    cles["Bec_bas"] = [(t, (16 * o, 0, 0)) for t, o in bec]
    cles["Bec_haut"] = [(t, (-4 * o, 0, 0)) for t, o in bec]
    # La queue frétille.
    cles["Queue_1"] = [(0.0, (0, 0, 0)), (2.0, (0, 0, 0)), (2.15, (0, 0, 12)), (2.3, (0, 0, -12)),
                       (2.45, (0, 0, 12)), (2.6, (0, 0, -12)), (2.75, (0, 0, 0)), (8.0, (0, 0, 0))]
    # Les ailes se secouent (symétriques : roulis opposé à gauche et à droite).
    ailes = [(0.0, 0), (7.3, 0), (7.42, 4), (7.54, -3), (7.66, 4), (7.8, 0), (8.0, 0)]
    cles["Aile_G_1"] = [(t, (0, a, 0)) for t, a in ailes]
    cles["Aile_D_1"] = [(t, (0, -a, 0)) for t, a in ailes]
    for nom, liste in cles.items():
        if nom not in arm.pose.bones:
            continue
        pb = arm.pose.bones[nom]
        pb.rotation_mode = "QUATERNION"
        b = arm.data.bones[nom].matrix_local.to_3x3().normalized()
        bi = b.inverted()
        for t, (rx, ry, rz) in liste:
            r = Euler((math.radians(rx), math.radians(ry), math.radians(rz)), "XYZ").to_matrix()
            pb.rotation_quaternion = (bi @ r @ b).to_quaternion()
            pb.keyframe_insert("rotation_quaternion", frame=1 + round(t * fps))
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
    act.use_fake_user = True
    return act


def main():
    opt = args()
    entree = os.path.abspath(opt("--entree"))
    id_ = opt("--id", "perso")
    taille = float(opt("--taille", "1.75"))
    budget = int(opt("--triangles", "45000"))
    sortie = os.path.abspath(opt("--sortie", "assets/personnages"))
    dossier_blend = opt("--blend")
    squelette = opt("--squelette", "mixamo")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=entree)
    for o in list(bpy.data.objects):
        if o.type == "MESH" and o.name.startswith("Icosphere"):
            bpy.data.objects.remove(o)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    corps = next(o for o in bpy.data.objects if o.type == "MESH")
    corps.name = id_ + "_corps"
    arm.name = id_
    actions = [a for a in bpy.data.actions]
    if arm.animation_data:
        arm.animation_data.action = None
    if squelette == "oie":
        renommer_os(arm, OS_OIE)
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()
    h0 = hauteur(corps)
    arm.scale = arm.scale * (taille / h0)
    bpy.context.view_layer.update()
    t0 = triangles(corps)
    if t0 > budget:
        dec = corps.modifiers.new("Decimation", "DECIMATE")
        dec.ratio = budget / t0
        # Le visage garde sa densité (sinon les coutures d'UV se fendent autour du nez et de la bouche).
        if "mixamorig:Head" in corps.vertex_groups:
            dec.vertex_group = "mixamorig:Head"
            dec.invert_vertex_group = True
            dec.vertex_group_factor = 1.0
        bpy.context.view_layer.objects.active = corps
        bpy.ops.object.modifier_move_to_index(modifier="Decimation", index=0)
        bpy.ops.object.modifier_apply(modifier="Decimation")
    print(f"MESHY {id_} : hauteur {h0:.3f} -> {hauteur(corps):.3f} m, triangles {t0} -> {triangles(corps)}")
    for a in actions:
        a.name = a.name.replace("_" + "SmartRigArmature", "").replace("_SmartRigArmature", "")
        a.use_fake_user = True
    if squelette == "oie":
        idle_oie(arm)
    else:
        idle(arm)
    # Une piste NLA par animation, pour que l'export glTF les sorte toutes.
    for a in bpy.data.actions:
        piste = arm.animation_data.nla_tracks.new()
        piste.name = a.name
        piste.strips.new(a.name, 1, a)
        piste.mute = True
    arm.animation_data.action = None
    os.makedirs(sortie, exist_ok=True)
    if dossier_blend:
        os.makedirs(dossier_blend, exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(dossier_blend, id_ + ".blend")), compress=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(sortie, id_ + ".glb"), export_format="GLB",
                              export_animations=True, export_animation_mode="NLA_TRACKS",
                              export_skins=True, export_yup=True)
    print("ACTIONS", [a.name for a in bpy.data.actions])


if __name__ == "__main__":
    main()
