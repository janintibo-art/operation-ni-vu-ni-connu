"""Prépare un personnage exporté de Meshy (GLB avec squelette Mixamo) pour le jeu.

Usage (Blender 4.x avec numpy pour l'import/export glTF) :
  blender -b -P tools/blender/preparer_meshy.py -- --entree sources/meshy/julo_meshy_original.glb \
      --id julo --taille 1.78 --triangles 45000 --sortie assets/personnages [--blend sources/blender]

Étapes : supprime les objets parasites (Icosphere), remet la pose de repos, met à l'échelle du book
(échelle portée par l'objet squelette, pour ne pas fausser les animations), réduit le maillage au budget
de triangles (décimation, poids et UV conservés), ajoute une animation « Idle » (respiration, 8 s),
garde les animations Meshy (Walking, Running), exporte le GLB (Godot fabrique les LOD à l'import).
"""
import math
import os
import sys

import bpy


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


def main():
    opt = args()
    entree = os.path.abspath(opt("--entree"))
    id_ = opt("--id", "perso")
    taille = float(opt("--taille", "1.75"))
    budget = int(opt("--triangles", "45000"))
    sortie = os.path.abspath(opt("--sortie", "assets/personnages"))
    dossier_blend = opt("--blend")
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
    arm.animation_data.action = None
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
