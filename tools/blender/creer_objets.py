"""Modèle les objets du camp C01 dans Blender et les exporte pour Godot (glTF + textures partagées).

Usage (Blender 4.x, avec numpy pour l'exporteur glTF) :
  python3 tools/blender/textures_objets.py assets/objets/textures
  blender -b -P tools/blender/creer_objets.py -- --sortie assets/objets [--blend sources/blender/objets_c01.blend]
  [--seulement cadran,ventilateur]

Chaque objet est construit pièce par pièce (planches, montants, cerclages, ferrures) avec des arêtes
chanfreinées, un dépliage UV au mètre (le fil du bois suit la grande longueur de chaque planche,
décalé au hasard pour que deux planches voisines ne se ressemblent pas) et des matériaux PBR
(couleur, rugosité/métal, normale) partagés par tous les objets.
Repère Blender : Z en haut, face avant vers -Y (devient +Z dans Godot), origine au sol, au centre.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

hasard = random.Random(7)


def args():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    return lambda n, d=None: a[a.index(n) + 1] if n in a else d


# --- Matériaux ---------------------------------------------------------------

NOMS_MATERIAUX = ["bois_brut", "bois_cire", "bois_sombre", "metal_peint", "fonte", "laine", "toile", "papier",
                  "pierre", "tole", "linge", "cuir", "bitume", "verre",
                  "aiguilles", "ecorce", "roche", "terre", "feuilles", "bois_gris", "lambris", "photo_cantine",
                  "liege", "plan_taupiniere", "affiches_m03"]
MATERIAUX = {}


def creer_materiaux(dossier_tex):
    for nom in NOMS_MATERIAUX:
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]

        def image(suffixe, couleur):
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = bpy.data.images.load(os.path.join(dossier_tex, "%s_%s.jpg" % (nom, suffixe)))
            if not couleur:
                n.image.colorspace_settings.name = "Non-Color"
            return n

        c = image("couleur", True)
        nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
        mr = image("mr", False)
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(mr.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
        nm = image("normale", False)
        carte = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nm.outputs["Color"], carte.inputs["Color"])
        nt.links.new(carte.outputs["Normal"], bsdf.inputs["Normal"])
        m.use_backface_culling = True
        if nom == "verre":
            bsdf.inputs["Alpha"].default_value = 0.3
            m.blend_method = "BLEND"
        MATERIAUX[nom] = m
    for nom, rug in (("couleur_sommets", 0.95), ("flaque", 0.05)):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = rug
        m.use_backface_culling = True
        MATERIAUX[nom] = m


# --- Pièces ------------------------------------------------------------------

class Objet:
    """Accumule des pièces dans un seul maillage (un appel de dessin par matériau)."""

    def __init__(self, nom):
        self.nom = nom
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.verify()
        self.mats = []

    def _index(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _fusion(self, bm, mat, matrice):
        bmesh.ops.transform(bm, matrix=matrice, verts=bm.verts)
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        bm.free()
        i = self._index(mat)
        for p in tmp.polygons:
            p.material_index = i
        self.bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)

    @staticmethod
    def _uv_boite(bm, longue, echelle=1.0):
        """Projection par face au mètre ; le fil (u) suit l'axe le plus long de la pièce."""
        uv = bm.loops.layers.uv.verify()
        d = (hasard.random() * 7.0, hasard.random() * 7.0)
        for f in bm.faces:
            n = f.normal
            ax = max(range(3), key=lambda k: abs(n[k]))
            autres = [k for k in range(3) if k != ax]
            if longue in autres:
                u_ax, v_ax = longue, [k for k in autres if k != longue][0]
            else:
                u_ax, v_ax = autres
            for l in f.loops:
                co = l.vert.co
                l[uv].uv = (co[u_ax] * echelle + d[0], co[v_ax] * echelle + d[1])

    def boite(self, centre, taille, mat, biseau=0.004, segments=1, rot=(0, 0, 0)):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(taille), verts=bm.verts)
        b = min(biseau, min(taille) * 0.45)
        if b > 0:
            bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=b, segments=segments,
                            affect="EDGES", profile=0.5)
        bm.normal_update()
        self._uv_boite(bm, max(range(3), key=lambda k: taille[k]))
        m = Matrix.Translation(Vector(centre)) @ Matrix.Rotation(rot[2], 4, "Z") \
            @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
        self._fusion(bm, mat, m)

    def cylindre(self, centre, rayon, hauteur, mat, segments=16, rayon_haut=None, axe="Z", bouts=True):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=bouts, cap_tris=False, segments=segments, radius1=rayon,
                              radius2=rayon if rayon_haut is None else rayon_haut, depth=hauteur)
        bm.normal_update()
        self._uv_boite(bm, 2 if hauteur > 2 * rayon else 0)
        r = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.pi / 2, 4, "Y"),
             "Y": Matrix.Rotation(math.pi / 2, 4, "X")}[axe]
        self._fusion(bm, mat, Matrix.Translation(Vector(centre)) @ r)

    def anneau(self, centre, r_ext, r_int, hauteur, mat, segments=24, axe="Z"):
        """Tube épais (cerclage, collerette) : faces extérieure, intérieure, dessus, dessous."""
        bm = bmesh.new()
        anneaux = []
        for z, r in [(-hauteur / 2, r_int), (-hauteur / 2, r_ext), (hauteur / 2, r_ext), (hauteur / 2, r_int)]:
            anneaux.append([bm.verts.new((r * math.cos(2 * math.pi * i / segments),
                                          r * math.sin(2 * math.pi * i / segments), z)) for i in range(segments)])
        for k in range(4):
            a, b = anneaux[k], anneaux[(k + 1) % 4]
            for i in range(segments):
                j = (i + 1) % segments
                bm.faces.new((a[i], a[j], b[j], b[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.normal_update()
        self._uv_boite(bm, 0)
        r = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(math.pi / 2, 4, "Y"),
             "Y": Matrix.Rotation(math.pi / 2, 4, "X")}[axe]
        self._fusion(bm, mat, Matrix.Translation(Vector(centre)) @ r)

    def plan(self, coins, uvs, mat):
        """Quadrilatère texturé en entier (UV données, ex. une photo) : coins dans le sens trigonométrique
        vus du côté visible."""
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new(c) for c in coins])
        uv = bm.loops.layers.uv.verify()
        for l, t in zip(f.loops, uvs):
            l[uv].uv = t
        bm.normal_update()
        self._fusion(bm, mat, Matrix.Identity(4))

    def tonneau(self, hauteur, r_bout, r_ventre, douelles, mat):
        """Douelles séparées (petit décalage de rayon et de fil) sur un profil bombé."""
        anneaux = 10
        for d in range(douelles):
            bm = bmesh.new()
            a0 = 2 * math.pi * d / douelles
            a1 = 2 * math.pi * (d + 1) / douelles
            dr = hasard.uniform(-0.002, 0.002)
            grille = []
            for k in range(anneaux + 1):
                z = hauteur * k / anneaux
                t = 2 * z / hauteur - 1
                r = r_bout + (r_ventre - r_bout) * (1 - t * t) + dr
                ligne = []
                for a in (a0, (a0 + a1) / 2, a1):
                    ligne.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
                grille.append(ligne)
            for k in range(anneaux):
                for i in range(2):
                    bm.faces.new((grille[k][i], grille[k][i + 1], grille[k + 1][i + 1], grille[k + 1][i]))
            bm.normal_update()
            self._uv_boite(bm, 2)
            self._fusion(bm, mat, Matrix.Identity(4))

    def finir(self, collection):
        me = bpy.data.meshes.new(self.nom)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(MATERIAUX[m])
        for p in me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new(self.nom, me)
        collection.objects.link(ob)
        return ob


# --- Objets ------------------------------------------------------------------

def lit_superpose(nom="lit_superpose", couverture_basse=True):
    o = Objet(nom)
    for x in (-0.96, 0.96):
        for y in (-0.41, 0.41):
            o.boite((x, y, 0.95), (0.08, 0.08, 1.9), "bois_brut", 0.008)
    for z0 in (0.42, 1.5):
        for y in (-0.42, 0.42):
            o.boite((0, y, z0), (1.84, 0.035, 0.15), "bois_brut", 0.005)
        for x in (-0.95, 0.95):
            o.boite((x, 0, z0), (0.035, 0.74, 0.15), "bois_brut", 0.005)
        for i in range(9):
            o.boite((-0.84 + i * 0.21, 0, z0 - 0.03), (0.09, 0.8, 0.02), "bois_sombre", 0.003)
        o.boite((0, 0, z0 + 0.055), (1.86, 0.8, 0.13), "toile", 0.04, 3)
        o.boite((-0.72, 0, z0 + 0.16), (0.34, 0.62, 0.1), "toile", 0.04, 3, rot=(0, 0.06, 0))
        o.boite((-0.96, 0, z0 + 0.26), (0.03, 0.74, 0.14), "bois_brut", 0.005)
    # Couverture pliée en bas, couverture étalée en haut.
    if couverture_basse:
        o.boite((0.62, 0, 0.42 + 0.16), (0.5, 0.78, 0.08), "laine", 0.025, 2)
    o.boite((0.18, 0, 1.5 + 0.135), (1.42, 0.84, 0.03), "laine", 0.012, 2)
    # Échelle au pied du lit.
    for z in (0.75, 1.0, 1.25):
        o.cylindre((0.985, 0, z), 0.016, 0.78, "bois_sombre", 8, axe="Y")
    return o


def casier():
    o = Objet("casier")
    o.boite((0, 0, 0.03), (0.46, 0.54, 0.06), "fonte", 0.004)
    o.boite((0, 0, 0.92), (0.5, 0.58, 1.72), "metal_peint", 0.008, 2)
    o.boite((0, 0.005, 1.79), (0.52, 0.6, 0.02), "metal_peint", 0.006)
    o.boite((0, -0.292, 0.92), (0.44, 0.012, 1.62), "metal_peint", 0.004)
    for zc in (1.55, 0.3):
        o.boite((0, -0.297, zc), (0.29, 0.004, 0.15), "fonte", 0.001)
        for i in range(6):
            o.boite((0, -0.302, zc - 0.06 + i * 0.024), (0.27, 0.012, 0.012), "metal_peint", 0.002,
                    rot=(math.radians(40), 0, 0))
    for z in (0.3, 0.92, 1.55):
        o.cylindre((-0.225, -0.3, z), 0.008, 0.07, "fonte", 8)
    o.boite((0.16, -0.302, 0.95), (0.05, 0.006, 0.16), "fonte", 0.002)
    o.boite((0.16, -0.318, 0.95), (0.02, 0.025, 0.12), "fonte", 0.004)
    o.boite((0.16, -0.31, 0.83), (0.03, 0.01, 0.05), "fonte", 0.002)
    o.boite((0.16, -0.325, 0.79), (0.04, 0.02, 0.045), "fonte", 0.006, 2)
    o.anneau((0.16, -0.325, 0.825), 0.016, 0.011, 0.006, "fonte", 12)
    o.boite((0, -0.3, 1.36), (0.13, 0.006, 0.06), "fonte", 0.002)
    o.boite((0, -0.304, 1.36), (0.11, 0.004, 0.042), "papier", 0.0)
    return o


def caisse():
    o = Objet("caisse")
    L, P, H = 0.8, 0.6, 0.6
    o.boite((0, 0, H / 2), (L - 0.04, P - 0.04, H - 0.04), "bois_sombre", 0.0)
    for i in range(3):
        z = 0.1 + i * 0.2
        for y in (-P / 2 + 0.01, P / 2 - 0.01):
            o.boite((0, y, z), (L - 0.02, 0.02, 0.185), "bois_brut", 0.004)
        for x in (-L / 2 + 0.01, L / 2 - 0.01):
            o.boite((x, 0, z), (0.02, P - 0.06, 0.185), "bois_brut", 0.004)
    for i in range(4):
        o.boite((-L / 2 + 0.1 + i * 0.2, 0, H - 0.01), (0.19, P - 0.02, 0.02), "bois_brut", 0.004)
    for x in (-L / 2 + 0.035, L / 2 - 0.035):
        for y in (-P / 2 - 0.005, P / 2 + 0.005):
            o.boite((x, y, H / 2), (0.07, 0.02, H), "bois_brut", 0.005)
    for y in (-P / 2 - 0.005, P / 2 + 0.005):
        o.boite((0, y, H / 2), (L - 0.14, 0.02, 0.07), "bois_brut", 0.005, rot=(0, math.atan2(H - 0.1, L - 0.14), 0))
    return o


def tonneau():
    o = Objet("tonneau")
    h = 0.9
    o.tonneau(h, 0.27, 0.31, 18, "bois_brut")
    o.cylindre((0, 0, h - 0.025), 0.262, 0.02, "bois_sombre", 18)
    o.cylindre((0, 0, 0.025), 0.262, 0.02, "bois_sombre", 18)
    for z in (0.05, 0.22, 0.68, 0.85):
        t = 2 * z / h - 1
        r = 0.27 + 0.04 * (1 - t * t)
        o.anneau((0, 0, z), r + 0.006, r - 0.004, 0.04, "fonte", 24)
    return o


def table():
    o = Objet("table")
    for i in range(4):
        o.boite((0, -0.375 + i * 0.25, 0.76), (2.4, 0.24, 0.04), "bois_cire", 0.004)
    for x in (-0.95, 0.95):
        o.boite((x, 0, 0.72), (0.07, 0.9, 0.05), "bois_brut", 0.006)
        o.boite((x, 0, 0.03), (0.08, 0.8, 0.06), "bois_brut", 0.006)
        for y in (-0.32, 0.32):
            o.boite((x, y, 0.37), (0.07, 0.07, 0.66), "bois_brut", 0.008)
    o.boite((0, 0, 0.25), (1.84, 0.05, 0.1), "bois_brut", 0.006)
    return o


def banc():
    o = Objet("banc")
    for y in (-0.08, 0.08):
        o.boite((0, y, 0.44), (2.2, 0.155, 0.04), "bois_brut", 0.005)
    for x in (-0.85, 0.85):
        o.boite((x, 0, 0.21), (0.045, 0.3, 0.42), "bois_brut", 0.006)
    o.boite((0, 0, 0.16), (1.66, 0.03, 0.09), "bois_brut", 0.005)
    return o


def poele():
    o = Objet("poele")
    o.boite((0, 0, 0.005), (0.8, 0.8, 0.01), "fonte", 0.002)
    for a in range(4):
        ang = math.pi / 4 + a * math.pi / 2
        o.cylindre((0.19 * math.cos(ang), 0.19 * math.sin(ang), 0.085), 0.022, 0.15, "fonte", 8, 0.03)
    o.cylindre((0, 0, 0.46), 0.25, 0.6, "fonte", 24)
    for z in (0.17, 0.75):
        o.anneau((0, 0, z), 0.275, 0.24, 0.04, "fonte")
    o.cylindre((0, 0, 0.785), 0.29, 0.03, "fonte", 24)
    o.cylindre((0, 0, 0.81), 0.12, 0.02, "fonte", 16)
    o.cylindre((0, 0, 0.83), 0.015, 0.03, "fonte", 8)
    o.boite((0, -0.245, 0.48), (0.2, 0.03, 0.16), "fonte", 0.006)
    o.boite((0.07, -0.268, 0.48), (0.06, 0.018, 0.014), "fonte", 0.003)
    o.boite((0, -0.245, 0.26), (0.18, 0.025, 0.06), "fonte", 0.005)
    o.cylindre((0, 0.12, 1.9), 0.065, 2.2, "fonte", 12)
    o.anneau((0, 0.12, 0.82), 0.085, 0.06, 0.04, "fonte", 16)
    o.anneau((0, 0.12, 1.3), 0.075, 0.06, 0.02, "fonte", 12)
    o.cylindre((0.09, 0.12, 1.3), 0.01, 0.07, "fonte", 6, axe="X")
    return o


def comptoir():
    o = Objet("comptoir")
    L = 4.5
    for i in range(4):
        o.boite((0, -0.36 + i * 0.24, 0.975), (L + 0.1, 0.235, 0.05), "bois_cire", 0.005)
    n = 30
    for i in range(n):
        o.boite((-L / 2 + (i + 0.5) * L / n, -0.38, 0.49), (L / n - 0.006, 0.022, 0.9), "bois_brut", 0.004)
    o.boite((0, -0.4, 0.04), (L, 0.03, 0.08), "bois_sombre", 0.004)
    o.boite((0, -0.36, 0.91), (L, 0.04, 0.07), "bois_sombre", 0.004)
    for x in (-L / 2 + 0.03, 0, L / 2 - 0.03):
        for y in (-0.33, 0.33):
            o.boite((x, y, 0.475), (0.06, 0.06, 0.95), "bois_brut", 0.006)
    for x in (-L / 2 + 0.01, L / 2 - 0.01):
        for i in range(5):
            o.boite((x, -0.24 + i * 0.15, 0.49), (0.02, 0.145, 0.9), "bois_brut", 0.004)
    for i in range(4):
        o.boite((0, -0.24 + i * 0.16, 0.42), (L - 0.1, 0.155, 0.025), "bois_brut", 0.004)
    return o


def etagere():
    o = Objet("etagere")
    L = 5.5
    for x in (-L / 2 + 0.03, 0, L / 2 - 0.03):
        for y in (-0.22, 0.22):
            o.boite((x, y, 1.1), (0.05, 0.05, 2.2), "bois_brut", 0.006)
        o.boite((x, 0, 0.12), (0.04, 0.44, 0.06), "bois_brut", 0.004)
        o.boite((x, 0.24, 1.1), (0.03, 0.03, 2.2), "bois_brut", 0.004, rot=(math.radians(0), 0, 0))
    for zs in (0.4, 0.95, 1.5, 2.05):
        for j in range(3):
            o.boite((0, -0.16 + j * 0.16, zs), (L, 0.155, 0.025), "bois_brut", 0.004)
    for x0 in (-L / 4, L / 4):
        o.boite((x0, 0.245, 1.1), (0.04, 0.015, 2.9), "bois_sombre", 0.003,
                rot=(0, math.atan2(L / 2 - 0.1, 2.0), 0))
    return o


def paquetage():
    o = Objet("paquetage")
    z = 0.0
    for i, (h, m) in enumerate([(0.09, "laine"), (0.08, "laine"), (0.07, "toile")]):
        dx = hasard.uniform(-0.01, 0.01)
        o.boite((dx, hasard.uniform(-0.01, 0.01), z + h / 2), (0.4 - i * 0.02, 0.3 - i * 0.01, h), m, 0.03, 2)
        z += h
    for x in (-0.11, 0.11):
        o.boite((x, 0, z / 2), (0.012, 0.31, z + 0.008), "papier", 0.004)
        o.boite((x, 0, z + 0.002), (0.012, 0.29, 0.008), "papier", 0.003)
    return o


def bureau():
    o = Objet("bureau")
    L, P, H = 2.2, 0.8, 0.78
    for i in range(3):
        o.boite((0, -P / 2 + (i + 0.5) * P / 3, H - 0.02), (L, P / 3 - 0.004, 0.04), "bois_cire", 0.004)
    o.boite((0, -P / 2 + 0.03, H / 2 + 0.05), (L - 0.04, 0.02, H - 0.24), "bois_sombre", 0.004)
    px = L / 2 - 0.25
    o.boite((px, 0, (H - 0.04) / 2), (0.46, P - 0.06, H - 0.04), "bois_sombre", 0.006)
    for i in range(3):
        z = 0.14 + i * 0.22
        o.boite((px, P / 2 - 0.025, z), (0.42, 0.02, 0.2), "bois_cire", 0.006)
        o.cylindre((px, P / 2 - 0.005, z + 0.03), 0.012, 0.02, "fonte", 8, axe="Y")
    for x in (-L / 2 + 0.05,):
        for y in (-P / 2 + 0.05, P / 2 - 0.05):
            o.boite((x, y, (H - 0.04) / 2), (0.06, 0.06, H - 0.04), "bois_sombre", 0.006)
    o.boite((-L / 2 + 0.05, 0, 0.12), (0.04, P - 0.1, 0.05), "bois_sombre", 0.004)
    o.boite((-0.3, 0.05, H + 0.003), (0.6, 0.42, 0.006), "laine", 0.002)
    return o


def classeur():
    o = Objet("classeur")
    o.boite((0, 0, 0.71), (0.5, 0.6, 1.38), "metal_peint", 0.008, 2)
    o.boite((0, 0, 0.02), (0.46, 0.56, 0.04), "fonte", 0.004)
    for i in range(4):
        z = 0.2 + i * 0.335
        o.boite((0, -0.302, z), (0.46, 0.012, 0.32), "metal_peint", 0.005)
        o.boite((0, -0.312, z + 0.07), (0.1, 0.006, 0.04), "fonte", 0.002)
        o.boite((0, -0.315, z + 0.07), (0.085, 0.004, 0.028), "papier", 0.0)
        o.boite((0, -0.322, z - 0.02), (0.12, 0.02, 0.018), "fonte", 0.006)
    return o


# --- Lot 2 : cour, affichage, petits objets ----------------------------------

def _panneau(nom, largeur, hauteur, centre_z, toit):
    """Panneau d'affichage sur deux poteaux, face vers -Y (le papier et le texte restent dans Godot)."""
    o = Objet(nom)
    haut = centre_z + hauteur / 2
    for x in (-largeur / 2 - 0.06, largeur / 2 + 0.06):
        o.boite((x, 0.04, (haut + 0.25) / 2), (0.09, 0.09, haut + 0.25), "bois_brut", 0.01)
        o.boite((x, 0.04, 0.015), (0.16, 0.16, 0.03), "pierre", 0.01)
    n = max(3, int(round(largeur / 0.16)))
    for i in range(n):
        o.boite((-largeur / 2 + (i + 0.5) * largeur / n, 0.0, centre_z), (largeur / n - 0.004, 0.04, hauteur),
                "bois_sombre", 0.004)
    for z in (centre_z - hauteur / 2 - 0.03, haut + 0.03):
        o.boite((0, -0.02, z), (largeur + 0.12, 0.05, 0.06), "bois_brut", 0.006)
    for x in (-largeur / 2 - 0.0, largeur / 2 + 0.0):
        o.boite((x, -0.02, centre_z), (0.05, 0.05, hauteur), "bois_brut", 0.006)
    o.boite((0, 0.05, centre_z - 0.15), (largeur, 0.04, 0.08), "bois_brut", 0.005)
    if toit:
        pente = math.radians(18)
        for i in range(4):
            y = -0.2 + i * 0.12
            o.boite((0, y, haut + 0.28 - (y + 0.2) * math.tan(pente) * -1 - 0.1), (largeur + 0.4, 0.125, 0.02),
                    "bois_sombre", 0.003, rot=(-pente, 0, 0))
        o.boite((0, 0.06, haut + 0.2), (largeur + 0.2, 0.06, 0.06), "bois_brut", 0.006)
    return o


def tableau_affectation():
    return _panneau("tableau_affectation", 1.6, 1.1, 1.6, True)


def plan_camp():
    return _panneau("plan_camp", 1.2, 0.9, 1.5, False)


def panneau_avis():
    return _panneau("panneau_avis", 2.4, 1.2, 1.5, True)


def puits():
    o = Objet("puits")
    o.anneau((0, 0, 0.42), 0.8, 0.6, 0.84, "pierre", 20)
    o.anneau((0, 0, 0.87), 0.84, 0.56, 0.07, "pierre", 20)
    o.cylindre((0, 0, 0.35), 0.61, 0.02, "fonte", 20)
    for x in (-0.72, 0.72):
        o.boite((x, 0, 1.6), (0.1, 0.12, 1.5), "bois_brut", 0.01)
    o.cylindre((0, 0, 1.75), 0.07, 1.32, "bois_sombre", 12, axe="X")
    o.boite((0.82, 0, 1.75), (0.03, 0.03, 0.25), "fonte", 0.004)
    o.cylindre((0.86, 0, 1.64), 0.015, 0.1, "fonte", 6, axe="X")
    o.cylindre((0.05, 0, 1.25), 0.008, 0.95, "linge", 6)
    o.cylindre((0.05, 0, 0.72), 0.12, 0.2, "bois_brut", 14, rayon_haut=0.14)
    o.anneau((0.05, 0, 0.66), 0.125, 0.115, 0.02, "fonte", 14)
    o.anneau((0.05, 0, 0.78), 0.145, 0.135, 0.02, "fonte", 14)
    pente = math.radians(32)
    for cote in (-1, 1):
        for i in range(5):
            d = 0.06 + i * 0.125
            o.boite((0, cote * d * math.cos(pente), 2.55 - d * math.sin(pente)), (1.95, 0.13, 0.025), "bois_sombre",
                    0.003, rot=(cote * pente, 0, 0))
    o.boite((0, 0, 2.56), (1.95, 0.06, 0.08), "bois_brut", 0.006)
    for x in (-0.72, 0.72):
        o.boite((x, 0, 2.35), (0.08, 0.9, 0.06), "bois_brut", 0.006)
    return o


def mat():
    o = Objet("mat")
    o.boite((0, 0, 0.2), (1.2, 1.2, 0.4), "pierre", 0.03, 2)
    o.boite((0, 0, 0.43), (0.5, 0.5, 0.06), "pierre", 0.02)
    o.cylindre((0, 0, 4.2), 0.1, 7.6, "bois_brut", 12, rayon_haut=0.065)
    o.cylindre((0, 0, 8.05), 0.09, 0.1, "bois_sombre", 12)
    o.boite((0.11, 0, 1.3), (0.03, 0.03, 0.18), "fonte", 0.005)
    o.cylindre((0.09, 0, 4.7), 0.006, 6.8, "linge", 5)
    o.cylindre((0, 0, 7.9), 0.03, 0.08, "fonte", 8, axe="X")
    return o


def abreuvoir():
    o = Objet("abreuvoir")
    L = 2.2
    o.boite((0, 0, 0.12), (L, 0.5, 0.04), "bois_sombre", 0.004)
    for y in (-0.23, 0.23):
        for z in (0.24, 0.4):
            o.boite((0, y, z), (L, 0.04, 0.155), "bois_sombre", 0.004)
    for x in (-L / 2 + 0.02, L / 2 - 0.02):
        o.boite((x, 0, 0.32), (0.04, 0.42, 0.36), "bois_sombre", 0.004)
    o.boite((0, 0, 0.38), (L - 0.06, 0.42, 0.01), "fonte", 0.0)
    for x in (-L / 2 + 0.25, L / 2 - 0.25):
        o.boite((x, 0, 0.05), (0.08, 0.6, 0.1), "bois_brut", 0.006)
        for y in (-0.27, 0.27):
            o.boite((x, y, 0.3), (0.05, 0.03, 0.5), "bois_brut", 0.004)
    for x in (-0.6, 0.6):
        o.boite((x, 0, 0.485), (0.05, 0.52, 0.012), "fonte", 0.002)
    return o


def lampadaire():
    o = Objet("lampadaire")
    o.cylindre((0, 0, 2.1), 0.08, 4.2, "bois_sombre", 10, rayon_haut=0.06)
    o.boite((0.3, 0, 4.1), (0.7, 0.06, 0.06), "bois_sombre", 0.006)
    o.boite((0.18, 0, 3.92), (0.04, 0.04, 0.42), "bois_sombre", 0.004, rot=(0, math.radians(-48), 0))
    o.cylindre((0.6, 0, 4.02), 0.012, 0.1, "fonte", 6)
    o.cylindre((0.6, 0, 3.94), 0.2, 0.08, "tole", 16, rayon_haut=0.05, bouts=True)
    o.cylindre((0.6, 0, 3.88), 0.045, 0.07, "linge", 10)
    o.cylindre((0, 0, 4.22), 0.075, 0.05, "tole", 10)
    return o


def tas_de_bois():
    o = Objet("tas_de_bois")
    for r in range(3):
        for i in range(6 - r):
            y = -0.475 + i * 0.19 + r * 0.095
            o.cylindre((hasard.uniform(-0.04, 0.04), y, 0.09 + r * 0.165), hasard.uniform(0.08, 0.095),
                       hasard.uniform(0.92, 1.02), "bois_sombre", 9, axe="X")
    return o


def petit_tas_de_bois():
    o = Objet("petit_tas_de_bois")
    for r in range(3):
        for i in range(4 - r):
            o.cylindre((0, -0.15 + i * 0.1 + r * 0.05, 0.05 + r * 0.085), 0.045, 0.55, "bois_sombre", 7, axe="X")
    return o


def corde_a_linge():
    o = Objet("corde_a_linge")
    L = 8.0
    for x in (-L / 2, L / 2):
        o.cylindre((x, 0, 1.1), 0.05, 2.2, "bois_brut", 8)
        o.boite((x, 0, 2.08), (0.05, 0.5, 0.05), "bois_brut", 0.005)
    n = 16
    for k in range(n):
        x0 = -L / 2 + k * L / n
        x1 = x0 + L / n
        t0, t1 = (x0 / (L / 2)), (x1 / (L / 2))
        z0 = 2.05 - 0.25 * (1 - t0 * t0)
        z1 = 2.05 - 0.25 * (1 - t1 * t1)
        lng = math.hypot(x1 - x0, z1 - z0)
        o.cylindre(((x0 + x1) / 2, 0, (z0 + z1) / 2), 0.006, lng, "linge", 4, axe="X")
    pieces = [(-3.2, 0.5, 0.75, "linge"), (-2.0, 0.6, 0.55, "laine"), (-0.8, 0.45, 0.8, "linge"),
              (0.4, 0.55, 0.6, "toile"), (1.6, 0.4, 0.5, "linge"), (2.8, 0.6, 0.7, "laine")]
    for x, larg, haut, m in pieces:
        t = x / (L / 2)
        z = 2.05 - 0.25 * (1 - t * t)
        o.boite((x, 0, z - haut / 2), (larg, 0.012, haut), m, 0.004, rot=(math.radians(hasard.uniform(-4, 4)), 0, 0))
        for dx in (-larg / 2 + 0.05, larg / 2 - 0.05):
            o.boite((x + dx, 0, z + 0.01), (0.012, 0.02, 0.06), "bois_cire", 0.002)
    return o


def armoire_rayonnages():
    """Le meuble à rayonnages du baraquement 6 (il pivotera en M02 : décor seulement ici)."""
    o = Objet("armoire_rayonnages")
    L, P, H = 1.4, 0.6, 2.2
    for x in (-L / 2 + 0.015, L / 2 - 0.015):
        o.boite((x, 0, H / 2), (0.03, P, H), "bois_cire", 0.004)
    o.boite((0, 0, H - 0.015), (L, P + 0.02, 0.03), "bois_cire", 0.006)
    o.boite((0, -P / 2 + 0.04, 0.05), (L - 0.06, 0.02, 0.1), "bois_sombre", 0.003)
    o.boite((0, 0, 0.1), (L - 0.06, P - 0.04, 0.02), "bois_cire", 0.003)
    n = 7
    for i in range(n):
        o.boite((-L / 2 + 0.03 + (i + 0.5) * (L - 0.06) / n, P / 2 - 0.01, H / 2), ((L - 0.06) / n - 0.003, 0.02, H - 0.03),
                "bois_sombre", 0.003)
    for k in range(3):
        z = 0.6 + k * 0.6
        o.boite((0, 0, z), (L - 0.06, P - 0.04, 0.025), "bois_cire", 0.003)
        x = -L / 2 + 0.08
        while x < L / 2 - 0.15:
            if hasard.random() < 0.7:
                ep = hasard.uniform(0.03, 0.06)
                h = hasard.uniform(0.2, 0.3)
                m = hasard.choice(["cuir", "toile", "laine", "papier"])
                o.boite((x + ep / 2, -0.02, z + 0.0125 + h / 2), (ep, hasard.uniform(0.16, 0.22), h), m, 0.004)
                x += ep + 0.004
            else:
                o.boite((x + 0.1, -0.02, z + 0.07), (0.18, 0.25, 0.12), "bois_brut", 0.006)
                x += 0.22
    return o


def gamelle():
    o = Objet("gamelle")
    o.cylindre((0, 0, 0.03), 0.07, 0.06, "tole", 16, rayon_haut=0.075)
    o.anneau((0, 0, 0.06), 0.078, 0.07, 0.006, "tole", 16)
    o.boite((0.1, 0, 0.055), (0.07, 0.018, 0.004), "tole", 0.001)
    return o


def tampon():
    o = Objet("tampon")
    o.boite((0, 0, 0.01), (0.07, 0.04, 0.02), "cuir", 0.003)
    o.boite((0, 0, 0.025), (0.06, 0.035, 0.012), "bois_cire", 0.003)
    o.cylindre((0, 0, 0.05), 0.008, 0.04, "bois_cire", 8)
    o.cylindre((0, 0, 0.08), 0.02, 0.03, "bois_cire", 10)
    o.boite((0.07, 0, 0.006), (0.08, 0.06, 0.012), "fonte", 0.003)
    return o


def registre():
    o = Objet("registre")
    o.boite((0, 0, 0.004), (0.35, 0.45, 0.008), "cuir", 0.002)
    o.boite((0.005, 0, 0.034), (0.33, 0.43, 0.052), "papier", 0.002)
    o.boite((0, 0, 0.064), (0.35, 0.45, 0.008), "cuir", 0.002)
    o.boite((-0.172, 0, 0.034), (0.012, 0.45, 0.068), "cuir", 0.004)
    o.boite((0.06, -0.1, 0.069), (0.1, 0.04, 0.002), "papier", 0.0)
    return o


OBJETS_LOT2 = [tableau_affectation, plan_camp, panneau_avis, puits, mat, abreuvoir, lampadaire, tas_de_bois,
               petit_tas_de_bois, corde_a_linge, armoire_rayonnages, gamelle, tampon, registre]


# --- Lot 3 : bâtiments et enceinte -------------------------------------------

def toit(l, p, nom):
    """Toit à deux pentes (28°) posé sur le haut des murs : origine = centre du bâtiment au niveau
    du haut des murs. Voligeage, carton bitumé, liteaux couvre-joints, bandeaux et faîtage."""
    o = Objet(nom)
    pente = math.radians(28)
    demi = p / 2 + 0.45
    lg = demi / math.cos(pente)
    L = l + 0.7
    for cote in (-1, 1):
        def place(d, z_dec, taille, mat, b=0.004):
            # d = distance le long de la pente depuis le faîtage ; z_dec = décalage perpendiculaire
            y = cote * d * math.cos(pente) - cote * z_dec * math.sin(pente) * 0
            z = (demi - d * math.cos(pente)) * math.tan(pente) + z_dec / math.cos(pente)
            o.boite((0 if taille[0] > 1 else taille[3], cote * d * math.cos(pente), z), taille[:3], mat, b,
                    rot=(-cote * pente, 0, 0))
        place(lg / 2, 0.0, (L, lg, 0.03, 0), "bois_sombre", 0.002)
        place(lg / 2, 0.025, (L, lg, 0.02, 0), "bitume", 0.002)
        n = int(L / 0.9)
        for i in range(n + 1):
            x = -L / 2 + i * L / n
            o.boite((x, cote * lg / 2 * math.cos(pente), (demi - lg / 2 * math.cos(pente)) * math.tan(pente) + 0.055),
                    (0.04, lg, 0.025), "bois_sombre", 0.004, rot=(-cote * pente, 0, 0))
        # Bandeau d'égout.
        o.boite((0, cote * (demi - 0.02), -0.02), (L + 0.04, 0.025, 0.16), "bois_sombre", 0.004)
        # Rives de pignon.
        for x in (-L / 2 - 0.012, L / 2 + 0.012):
            o.boite((x, cote * lg / 2 * math.cos(pente), (demi - lg / 2 * math.cos(pente)) * math.tan(pente) + 0.01),
                    (0.025, lg, 0.14), "bois_sombre", 0.004, rot=(-cote * pente, 0, 0))
    o.boite((0, 0, demi * math.tan(pente) + 0.05), (L + 0.05, 0.16, 0.12), "bois_sombre", 0.01)
    return o


def fenetre():
    """Fenêtre à petits carreaux pour une ouverture de 0,9 x 0,7 m dans un mur de 25 cm.
    Origine : centre de l'ouverture, au nu extérieur du mur ; face extérieure vers -Y."""
    o = Objet("fenetre")
    w, h, e = 0.9, 0.7, 0.25
    for x in (-w / 2 + 0.025, w / 2 - 0.025):
        o.boite((x, e / 2, 0), (0.05, e, h), "bois_cire", 0.004)
    for z in (-h / 2 + 0.025, h / 2 - 0.025):
        o.boite((0, e / 2, z), (w, e, 0.05), "bois_cire", 0.004)
    o.boite((0, 0.1, 0), (w - 0.1, 0.006, h - 0.1), "verre", 0.0)
    o.boite((0, 0.095, 0), (0.035, 0.03, h - 0.1), "bois_cire", 0.003)
    o.boite((0, 0.095, 0), (w - 0.1, 0.03, 0.035), "bois_cire", 0.003)
    for x in (-w / 2 - 0.035, w / 2 + 0.035):
        o.boite((x, -0.02, 0), (0.07, 0.05, h + 0.14), "bois_cire", 0.005)
    o.boite((0, -0.02, h / 2 + 0.035), (w + 0.14, 0.05, 0.07), "bois_cire", 0.005)
    o.boite((0, -0.06, -h / 2 - 0.03), (w + 0.2, 0.14, 0.05), "bois_cire", 0.006)
    for cote in (-1, 1):
        x0 = cote * (w / 2 + 0.07 + 0.225)
        for i in range(3):
            o.boite((x0 - 0.15 + i * 0.15, -0.05, 0), (0.145, 0.025, 0.72), "bois_sombre", 0.003)
        for z in (-0.25, 0.25):
            o.boite((x0, -0.068, z), (0.42, 0.012, 0.07), "bois_sombre", 0.003)
            o.boite((cote * (w / 2 + 0.08), -0.075, z), (0.14, 0.006, 0.02), "fonte", 0.002)
    return o


def _porte_vantail(o, centre, rot_z=0.0):
    """Vantail 1,1 x 2,1 m en planches verticales avec barres en Z (repère : -Y = extérieur)."""
    cx, cy, cz = centre
    c, s_ = math.cos(rot_z), math.sin(rot_z)

    def pt(x, y):
        return (cx + x * c - y * s_, cy + x * s_ + y * c, cz)

    for i in range(7):
        x = -0.55 + (i + 0.5) * 1.1 / 7
        px, py, _ = pt(x, 0)
        o.boite((px, py, cz), (1.1 / 7 - 0.004, 0.035, 2.1), "bois_sombre", 0.004, rot=(0, 0, rot_z))
    for z in (-0.75, 0.0, 0.75):
        px, py, _ = pt(0, -0.03)
        o.boite((px, py, cz + z), (1.02, 0.025, 0.11), "bois_brut", 0.004, rot=(0, 0, rot_z))
    for z in (-0.375, 0.375):
        px, py, _ = pt(0, -0.03)
        o.boite((px, py, cz + z), (0.12, 0.025, 0.85), "bois_brut", 0.004, rot=(0, math.radians(-50), rot_z))
    for z in (-0.75, 0.75):
        px, py, _ = pt(-0.35, -0.047)
        o.boite((px, py, cz + z), (0.45, 0.008, 0.04), "fonte", 0.002, rot=(0, 0, rot_z))
    px, py, _ = pt(0.42, -0.05)
    o.boite((px, py, cz), (0.03, 0.02, 0.14), "fonte", 0.004, rot=(0, 0, rot_z))


def porte(ouverte):
    """Encadrement + vantail pour une ouverture de 1,2 x 2,2 m. Origine : bas de l'ouverture au nu
    extérieur ; extérieur vers -Y. Ouverte : vantail rabattu contre le mur, à droite vu de dehors."""
    o = Objet("porte_ouverte" if ouverte else "porte_fermee")
    for x in (-0.64, 0.64):
        o.boite((x, -0.02, 1.15), (0.09, 0.06, 2.3), "bois_cire", 0.006)
    o.boite((0, -0.02, 2.29), (1.4, 0.06, 0.1), "bois_cire", 0.006)
    o.boite((0, -0.08, 2.36), (1.5, 0.14, 0.04), "bois_sombre", 0.005)
    o.boite((0, 0.125, 0.015), (1.2, 0.25, 0.03), "bois_brut", 0.004)
    o.boite((0, -0.25, 0.08), (1.4, 0.5, 0.16), "pierre", 0.02, 2)
    if ouverte:
        _porte_vantail(o, (1.22, -0.06, 1.08))
    else:
        _porte_vantail(o, (0, 0.05, 1.08))
        o.boite((0.42, -0.01, 1.0), (0.06, 0.02, 0.12), "fonte", 0.004)
        o.boite((0.42, -0.035, 0.92), (0.05, 0.025, 0.06), "fonte", 0.008, 2)
    return o


def cheminee():
    o = Objet("cheminee")
    o.cylindre((0, 0, 0.8), 0.1, 1.6, "tole", 12)
    o.cylindre((0, 0, 1.68), 0.24, 0.12, "tole", 12, rayon_haut=0.02)
    for a in range(3):
        ang = a * 2 * math.pi / 3
        o.boite((0.17 * math.cos(ang), 0.17 * math.sin(ang), 1.58), (0.015, 0.015, 0.14), "tole", 0.002)
    o.anneau((0, 0, 0.05), 0.22, 0.1, 0.04, "tole", 12)
    return o


def enseigne():
    """Planche d'enseigne 2,6 x 0,36 m (le texte reste dans Godot), avec deux équerres."""
    o = Objet("enseigne")
    for i in range(2):
        o.boite((0, 0, -0.09 + i * 0.18), (2.6, 0.035, 0.175), "bois_sombre", 0.004)
    for z in (-0.18, 0.18):
        o.boite((0, -0.022, z), (2.66, 0.012, 0.03), "bois_cire", 0.003)
    for x in (-1.1, 1.1):
        o.boite((x, 0.04, 0.0), (0.03, 0.07, 0.25), "fonte", 0.003)
    return o


def cloture_troncon():
    """Poteau + 3 m de clôture (6 fils barbelés) + bavolet incliné vers l'intérieur (+Y)."""
    o = Objet("cloture_troncon")
    h = 2.9
    o.boite((0, 0, h / 2), (0.13, 0.13, h), "bois_brut", 0.015)
    o.boite((0, 0.28, h + 0.17), (0.08, 0.7, 0.08), "bois_brut", 0.01, rot=(math.radians(45), 0, 0))
    o.boite((0, 0.12, h - 0.25), (0.06, 0.05, 0.6), "bois_brut", 0.006, rot=(math.radians(-25), 0, 0))
    fils = [(0.0, 0.3 + f * 0.43) for f in range(6)]
    fils += [(0.12 + i * 0.16, h + 0.12 + i * 0.16) for i in range(3)]
    for y, z in fils:
        o.cylindre((1.5, y, z), 0.004, 3.0, "fonte", 4, axe="X")
        for k in range(6):
            x = 0.25 + k * 0.5
            o.boite((x, y, z), (0.008, 0.05, 0.008), "fonte", 0.0, rot=(math.radians(35 + 50 * (k % 2)), 0, 0))
    return o


def cloture_poteau():
    o = Objet("cloture_poteau")
    o.boite((0, 0, 1.5), (0.15, 0.15, 3.0), "bois_brut", 0.015)
    o.boite((0, 0, 3.02), (0.18, 0.18, 0.04), "bois_sombre", 0.006)
    return o


def portail():
    o = Objet("portail")
    for x in (-2.6, 2.6):
        o.boite((x, 0, 1.8), (0.35, 0.35, 3.6), "bois_sombre", 0.02)
        o.boite((x, 0, 3.62), (0.42, 0.42, 0.06), "bois_sombre", 0.01)
    o.boite((0, 0, 3.55), (5.6, 0.3, 0.35), "bois_sombre", 0.015)
    for cote in (-1, 1):
        cx = cote * 1.25
        for i in range(12):
            x = cx - 1.2 + (i + 0.5) * 0.2
            o.boite((x, 0, 1.45), (0.196, 0.05, 2.6), "bois_brut", 0.004)
        for z in (0.35, 1.45, 2.55):
            o.boite((cx, 0.05, z), (2.3, 0.05, 0.14), "bois_sombre", 0.005)
        for z0 in (0.9, 2.0):
            o.boite((cx, 0.05, z0), (0.14, 0.05, 1.45), "bois_sombre", 0.005,
                    rot=(0, cote * math.radians(-52), 0))
        for z in (0.35, 2.55):
            o.boite((cote * 2.2, 0.085, z), (0.6, 0.012, 0.06), "fonte", 0.003)
        for f in range(3):
            o.cylindre((cx, 0, 2.85 + f * 0.15), 0.004, 2.3, "fonte", 4, axe="X")
        for k in range(3):
            o.boite((cx + cote * 1.17, 0, 2.95 + k * 0.0), (0.04, 0.04, 0.5), "bois_brut", 0.004)
    o.boite((0.04, -0.03, 1.4), (0.08, 0.03, 0.2), "fonte", 0.004)
    o.cylindre((0, 0.05, 3.8), 0.012, 0.2, "fonte", 6)
    o.cylindre((0, 0.05, 3.92), 0.18, 0.08, "tole", 14, rayon_haut=0.05)
    return o


def mirador():
    o = Objet("mirador")
    hp = 5.0
    for dx in (-1, 1):
        for dy in (-1, 1):
            o.boite((dx * 1.2, dy * 1.2, hp / 2), (0.2, 0.2, hp), "bois_brut", 0.02)
    ang = math.atan2(2.2, 2.4)
    for z0 in (1.25, 3.55):
        for cote, axe in ((-1, "x"), (1, "x"), (-1, "y"), (1, "y")):
            for sgn in (-1, 1):
                if axe == "x":
                    o.boite((0, cote * 1.32, z0), (0.08, 0.04, 3.2), "bois_brut", 0.006, rot=(0, sgn * ang, 0))
                else:
                    o.boite((cote * 1.32, 0, z0), (0.04, 0.08, 3.2), "bois_brut", 0.006, rot=(sgn * ang, 0, 0))
        for cote in (-1, 1):
            o.boite((0, cote * 1.32, z0 - 1.05), (2.6, 0.04, 0.12), "bois_brut", 0.005)
            o.boite((cote * 1.32, 0, z0 - 1.05), (0.04, 2.6, 0.12), "bois_brut", 0.005)
    for cote in (-1, 1):
        o.boite((0, cote * 1.2, hp - 0.05), (3.2, 0.14, 0.2), "bois_sombre", 0.008)
    for i in range(15):
        o.boite((-1.47 + (i + 0.5) * 0.196, 0, hp + 0.09), (0.19, 3.1, 0.04), "bois_brut", 0.004)
    for dx in (-1, 1):
        for dy in (-1, 1):
            o.boite((dx * 1.45, dy * 1.45, hp + 1.0), (0.12, 0.12, 1.85), "bois_brut", 0.01)
    for k in range(4):
        rot = k * math.pi / 2
        for j in range(5):
            z = hp + 0.25 + j * 0.19
            cx, cy = 1.5 * math.sin(rot), -1.5 * math.cos(rot)
            o.boite((cx, cy, z), (3.0, 0.03, 0.18), "bois_sombre", 0.003, rot=(0, 0, rot))
        o.boite((1.52 * math.sin(rot), -1.52 * math.cos(rot), hp + 1.22), (3.1, 0.12, 0.05), "bois_brut", 0.005,
                rot=(0, 0, rot))
    # Toit pyramidal en carton bitumé.
    bm_h = 1.0
    for k in range(4):
        rot = k * math.pi / 2
        pan = math.atan2(bm_h, 1.75)
        d = 0.875
        o.boite((d * math.sin(rot) * 1.0, -d * math.cos(rot), hp + 1.95 + bm_h / 2),
                (3.5, math.hypot(1.75, bm_h), 0.04), "bitume", 0.004, rot=(pan, 0, rot))
        o.boite((1.75 * math.sin(rot), -1.75 * math.cos(rot), hp + 1.93), (3.55, 0.03, 0.12), "bois_sombre", 0.004,
                rot=(0, 0, rot))
    o.cylindre((0, 0, hp + 1.95 + bm_h + 0.05), 0.06, 0.15, "tole", 8)
    # Projecteur.
    o.cylindre((1.05, -1.05, hp + 1.32), 0.03, 0.2, "fonte", 8)
    o.cylindre((1.05, -1.2, hp + 1.48), 0.2, 0.38, "tole", 16, rayon_haut=0.17, axe="Y")
    o.cylindre((1.05, -1.4, hp + 1.48), 0.17, 0.01, "verre", 16, axe="Y")
    # Échelle (côté +Y, vers l'intérieur du camp une fois tournée).
    for x in (-0.25, 0.25):
        o.boite((x, 1.42, hp / 2 + 0.05), (0.07, 0.07, hp), "bois_brut", 0.006, rot=(math.radians(-6), 0, 0))
    for j in range(16):
        z = 0.3 + j * 0.31
        o.cylindre((0, 1.42 + 0.0 - (z - hp / 2) * math.tan(math.radians(6)) * -1 * 0 , z), 0.022, 0.5, "bois_sombre", 6, axe="X")
    return o


TOITS = [(16, 7), (16, 8), (10, 7), (9, 6), (7, 5), (2.2, 2)]


def _nom_toit(l, p):
    return "toit_%sx%s" % (("%g" % l).replace(".", "_"), ("%g" % p).replace(".", "_"))


OBJETS_LOT3 = [fenetre, lambda: porte(True), lambda: porte(False), cheminee, enseigne, cloture_troncon, cloture_poteau, portail,
               mirador] + [(lambda l=l, p=p: toit(l, p, _nom_toit(l, p))) for l, p in TOITS]


# --- Lot 4 : nature et potager -----------------------------------------------

def _etage_sapin(o, z_haut, rayon, hauteur, branches, graine):
    """Un étage de branches : jupe étoilée qui retombe (dessus et dessous), légèrement irrégulière."""
    r = random.Random(graine)
    bm = bmesh.new()
    sommet = bm.verts.new((0, 0, z_haut))
    dessous = bm.verts.new((0, 0, z_haut - hauteur * 0.55))
    bord = []
    n = branches * 2
    dec = r.random() * math.pi
    for i in range(n):
        a = dec + 2 * math.pi * i / n
        pointe = i % 2 == 0
        rr = rayon * (r.uniform(0.9, 1.1) if pointe else r.uniform(0.55, 0.7))
        z = z_haut - hauteur * (r.uniform(0.95, 1.1) if pointe else 0.8)
        bord.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((sommet, bord[i], bord[j]))
        bm.faces.new((dessous, bord[j], bord[i]))
    bm.normal_update()
    o._uv_boite(bm, 2, 2.0)
    o._fusion(bm, "aiguilles", Matrix.Identity(4))


def sapin(nom, hauteur, largeur, etages, graine):
    o = Objet(nom)
    r = random.Random(graine)
    o.cylindre((0, 0, hauteur * 0.45), 0.2 * largeur / 2.2, hauteur * 0.9, "ecorce", 8, rayon_haut=0.04)
    base = hauteur * 0.22
    for k in range(etages):
        t = k / max(1, etages - 1)
        z = base + (hauteur - base) * (t * 0.92) + hauteur * 0.12
        ray = largeur * (1 - t) ** 1.1 * r.uniform(0.92, 1.05) + 0.25
        _etage_sapin(o, min(z, hauteur), ray, hauteur * 0.2 * (1 - 0.4 * t) + 0.4, r.choice([7, 8, 9]), graine * 31 + k)
    return o


def sapin_a():
    return sapin("sapin_a", 9.0, 2.4, 8, 1)


def sapin_b():
    return sapin("sapin_b", 11.0, 2.0, 9, 2)


def sapin_c():
    return sapin("sapin_c", 5.5, 1.8, 6, 3)


def _rocher(nom, taille, graine):
    o = Objet(nom)
    r = random.Random(graine)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    graines = [Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-1, 1))).normalized() for _ in range(6)]
    for v in bm.verts:
        d = v.co.normalized()
        bosse = sum(max(0.0, d.dot(g)) ** 3 * r.uniform(-0.25, 0.3) for g in graines)
        v.co = d * (1.0 + bosse + r.uniform(-0.04, 0.04))
        v.co.x *= taille[0]
        v.co.y *= taille[1]
        v.co.z = v.co.z * taille[2] + taille[2] * 0.6
        if v.co.z < 0:
            v.co.z *= 0.2
    bm.normal_update()
    o._uv_boite(bm, 0)
    o._fusion(bm, "roche", Matrix.Identity(4))
    return o


def rocher_a():
    return _rocher("rocher_a", (1.0, 0.8, 0.55), 4)


def rocher_b():
    return _rocher("rocher_b", (0.5, 0.45, 0.4), 5)


def souche():
    o = Objet("souche")
    o.cylindre((0, 0, 0.25), 0.32, 0.5, "ecorce", 12, rayon_haut=0.28)
    o.cylindre((0, 0, 0.505), 0.27, 0.01, "bois_brut", 12)
    for a in range(5):
        ang = a * 2 * math.pi / 5 + 0.3
        o.boite((0.38 * math.cos(ang), 0.38 * math.sin(ang), 0.06), (0.35, 0.1, 0.09), "ecorce", 0.03, 2,
                rot=(0, math.radians(15), ang))
    return o


def _chou(o, x, y, s):
    for k, (z, r_) in enumerate([(0.08, 0.14), (0.12, 0.11), (0.15, 0.08)]):
        o.cylindre((x, y, z * s), r_ * s, 0.06 * s, "feuilles", 7, rayon_haut=r_ * s * 0.7)
    for a in range(5):
        ang = a * 2 * math.pi / 5 + x
        o.boite((x + 0.13 * s * math.cos(ang), y + 0.13 * s * math.sin(ang), 0.06 * s), (0.2 * s, 0.12 * s, 0.012),
                "feuilles", 0.0, rot=(0, math.radians(-25), ang))


def potager():
    """Quatre planches de culture (6 m) : choux, poireaux, tuteurs et ficelle ; bordures en planches."""
    o = Objet("potager")
    r = random.Random(9)
    for i in range(4):
        y = -1.35 + i * 0.9
        o.boite((0, y, 0.06), (6.0, 0.55, 0.12), "terre", 0.05, 2)
        for cote in (-1, 1):
            o.boite((0, y + cote * 0.3, 0.08), (6.1, 0.025, 0.16), "bois_sombre", 0.004)
        for j in range(12):
            x = -2.75 + j * 0.5 + r.uniform(-0.05, 0.05)
            if i % 2 == 0:
                _chou(o, x, y + r.uniform(-0.04, 0.04), r.uniform(0.85, 1.2))
            else:
                for dy in (-0.1, 0.1):
                    o.cylindre((x, y + dy, 0.24), 0.018, 0.24, "linge", 5)
                    for a in range(3):
                        o.boite((x, y + dy, 0.45), (0.025, 0.012, 0.3), "feuilles", 0.0,
                                rot=(math.radians(r.uniform(-25, 25)), math.radians(r.uniform(-25, 25)), a))
    for x in (-3.0, 3.0):
        o.boite((x, -0.45, 0.55), (0.03, 0.03, 1.1), "bois_brut", 0.004)
    o.cylindre((0, -0.45, 1.05), 0.004, 6.0, "linge", 4, axe="X")
    return o


def arrosoir():
    o = Objet("arrosoir")
    o.cylindre((0, 0, 0.16), 0.13, 0.32, "tole", 14)
    o.anneau((0, 0, 0.32), 0.135, 0.12, 0.015, "tole", 14)
    o.cylindre((0.2, 0, 0.22), 0.018, 0.32, "tole", 8, rayon_haut=0.012, axe="X")
    o.cylindre((0.36, 0, 0.3), 0.04, 0.03, "tole", 10, axe="X")
    o.boite((0, 0, 0.4), (0.24, 0.02, 0.02), "tole", 0.004)
    for x in (-0.11, 0.11):
        o.boite((x, 0, 0.36), (0.02, 0.02, 0.1), "tole", 0.004)
    return o


def brouette():
    o = Objet("brouette")
    o.boite((0.1, 0, 0.42), (0.75, 0.55, 0.02), "bois_brut", 0.004)
    for cote in (-1, 1):
        o.boite((0.1, cote * 0.29, 0.52), (0.8, 0.02, 0.2), "bois_brut", 0.004, rot=(cote * math.radians(10), 0, 0))
    o.boite((0.5, 0, 0.53), (0.02, 0.6, 0.2), "bois_brut", 0.004)
    o.boite((-0.27, 0, 0.53), (0.02, 0.6, 0.2), "bois_brut", 0.004)
    for cote in (-1, 1):
        o.boite((-0.1, cote * 0.24, 0.38), (1.5, 0.05, 0.05), "bois_sombre", 0.006, rot=(0, math.radians(-12), 0))
        o.boite((-0.35, cote * 0.24, 0.17), (0.04, 0.04, 0.34), "bois_sombre", 0.004)
    o.cylindre((0.62, 0, 0.18), 0.18, 0.06, "bois_sombre", 14, axe="Y")
    o.cylindre((0.62, 0, 0.18), 0.015, 0.5, "fonte", 6, axe="Y")
    o.boite((0.48, 0, 0.36), (0.25, 0.32, 0.06), "terre", 0.03, 2)
    return o


OBJETS_LOT4 = [sapin_a, sapin_b, sapin_c, rocher_a, rocher_b, souche, potager, arrosoir, brouette]


# --- Lot 5 : coques des bâtiments -------------------------------------------

BARDAGE = {"planches": "bois_brut", "planches_sombres": "bois_sombre", "planches_admin": "bois_gris"}


def ouvertures_batiment(l, p, porte):
    """Mêmes ouvertures que _batiment() dans tools/construire_camp.gd (décalage de porte nul).
    Rend {côté: [(u0, u1, v0, v1)]}, u le long du mur (x pour n/s, y Blender pour e/o)."""
    o = {"n": [], "s": [], "e": [], "o": []}
    n_fen = int(l / 4.0)
    for i in range(n_fen):
        x = -l / 2 + (i + 0.5) * l / n_fen
        for cote in ("n", "s"):
            if cote == porte and abs(x) < 1.5:
                continue
            o[cote].append((x - 0.45, x + 0.45, 1.35, 2.05))
    o[porte].append((-0.6, 0.6, 0.0, 2.2))
    return o


def _place(ob, cote, l, p, u0, u1, v0, v1, d0, d1, mat, biseau=0.004):
    """Boîte dans le repère d'un mur : u le long, v en hauteur, d vers l'extérieur depuis le nu du mur."""
    if u1 - u0 < 0.005 or v1 - v0 < 0.005:
        return
    du, dv, dd = (u0 + u1) / 2, (v0 + v1) / 2, (d0 + d1) / 2
    lu, lv, ld = u1 - u0, v1 - v0, d1 - d0
    if cote == "s":
        ob.boite((du, -p / 2 - dd, dv), (lu, ld, lv), mat, biseau)
    elif cote == "n":
        ob.boite((du, p / 2 + dd, dv), (lu, ld, lv), mat, biseau)
    elif cote == "e":
        ob.boite((l / 2 + dd, du, dv), (ld, lu, lv), mat, biseau)
    else:
        ob.boite((-l / 2 - dd, du, dv), (ld, lu, lv), mat, biseau)


def _mur_perce(ob, cote, l, p, u_min, u_max, v0, v1, d0, d1, mat, trous, biseau=0.004):
    coupes = sorted({u_min, u_max} | {c for t in trous for c in (t[0], t[1]) if u_min < c < u_max})
    for a, b in zip(coupes, coupes[1:]):
        m = (a + b) / 2
        dans = [t for t in trous if t[0] <= m <= t[1] and t[2] < v1 and t[3] > v0]
        if not dans:
            _place(ob, cote, l, p, a, b, v0, v1, d0, d1, mat, biseau)
            continue
        t = dans[0]
        _place(ob, cote, l, p, a, b, v0, max(v0, t[2]), d0, d1, mat, biseau)
        _place(ob, cote, l, p, a, b, min(v1, t[3]), v1, d0, d1, mat, biseau)


def coque(nom, l, p, h, porte, murs):
    """Murs d'un bâtiment (les collisions restent dans Godot) : soubassement en moellons, ossature,
    clins horizontaux en relief, planches d'angle, pignons en planches verticales, plafond."""
    ob = Objet(nom)
    bardage = BARDAGE[murs]
    H = h + 0.3
    trous = ouvertures_batiment(l, p, porte)
    for cote in ("n", "s", "e", "o"):
        long_ = cote in ("n", "s")
        L = l if long_ else p
        # Soubassement (les grands côtés s'arrêtent avant les angles, couverts par les petits).
        u = (l / 2 - 0.25) if long_ else (p / 2 + 0.08)
        _mur_perce(ob, cote, l, p, -u, u, 0.0, 0.4, -0.25, 0.08, "pierre", trous[cote], 0.02)
        # Ossature (face intérieure visible depuis le dedans).
        u = l / 2 if long_ else p / 2 - 0.25
        _mur_perce(ob, cote, l, p, -u, u, 0.4, H, -0.25, 0.0, "bois_brut", trous[cote], 0.0)
        # Clins : rangs de 20 cm, chaque planche déborde un peu sur celle du dessous.
        v = 0.4
        rang = 0
        while v < H - 0.01:
            v1 = min(H, v + 0.21)
            dec = 0.006 * (rang % 2)
            _mur_perce(ob, cote, l, p, -L / 2, L / 2, v, v1, 0.0, 0.024 + dec, bardage, trous[cote], 0.006)
            v += 0.2
            rang += 1
        # Lambris intérieur : planches horizontales de 20 cm, sans chanfrein (léger décalage un rang sur deux).
        u = (l / 2 - 0.25) if long_ else (p / 2 - 0.25)
        v = 0.0
        rang = 0
        while v < h - 0.01:
            v1 = min(h, v + 0.2)
            dec = 0.004 * (rang % 2)
            _mur_perce(ob, cote, l, p, -u, u, v + 0.002, v1 - 0.002, -0.27 - dec, -0.25, "lambris", trous[cote], 0.0)
            v += 0.2
            rang += 1
    # Planches d'angle.
    for sx in (-1, 1):
        for sy in (-1, 1):
            ob.boite((sx * (l / 2 + 0.02), sy * (p / 2 + 0.02), (0.4 + H) / 2), (0.13, 0.13, H - 0.4), "bois_sombre",
                     0.008)
    # Pignons : planches verticales jointives + couvre-joints.
    pente = math.radians(28)
    for sx in (-1, 1):
        n = int(p / 0.2)
        for i in range(n):
            y0 = -p / 2 + i * p / n
            y1 = y0 + p / n
            hm = (p / 2 - max(abs(y0), abs(y1))) * math.tan(pente)
            hM = (p / 2 - min(abs(y0), abs(y1)) if y0 * y1 > 0 else p / 2) * math.tan(pente)
            hb = (hm + hM) / 2
            if hb < 0.03:
                continue
            ob.boite((sx * (l / 2 - 0.1), (y0 + y1) / 2, H + hb / 2 - 0.005), (0.2, p / n - 0.005, hb), bardage, 0.004)
            if i % 2 == 1:
                ob.boite((sx * (l / 2 + 0.008), y0, H + hb / 2 - 0.005), (0.02, 0.05, hb), bardage, 0.004)
    # Plafond en planches.
    ob.boite((0, 0, h + 0.0), (l - 0.5, p - 0.5, 0.04), "bois_sombre", 0.0)
    for i in range(int((l - 0.5) / 1.2)):
        x = -(l - 0.5) / 2 + (i + 0.5) * (l - 0.5) / int((l - 0.5) / 1.2)
        ob.boite((x, 0, h - 0.07), (0.1, p - 0.5, 0.12), "bois_sombre", 0.006)
    return ob


BATIMENTS = [(7, 5, 3, "e", "planches_admin"), (2.2, 2, 2.4, "o", "planches_sombres"), (10, 7, 3.2, "o", "planches"),
             (16, 7, 3, "e", "planches"), (16, 8, 3.6, "s", "planches_admin"), (10, 7, 3, "o", "planches"),
             (9, 6, 3, "o", "planches_sombres")]


def _nom_coque(l, p, h, porte, murs):
    f = lambda v: ("%g" % v).replace(".", "_")
    return "coque_%sx%sx%s_%s_%s" % (f(l), f(p), f(h), porte, murs)


OBJETS_LOT5 = [(lambda b=b: coque(_nom_coque(*b), *b)) for b in BATIMENTS]


# --- Lot 6 : relief lointain et flaques --------------------------------------
# Ces maillages portent une couleur par sommet (attribut « Col », exporté en COLOR_0) : le relief y
# range la teinte du terrain (rgb) et la part de forêt (alpha) ; les flaques, la part d'eau (rouge)
# et l'opacité du bord humide (alpha). Dans Godot, shaders/relief.gdshader et shaders/flaque.gdshader
# s'en servent ; dans Blender, le matériau « couleur_sommets » les montre telles quelles.

from mathutils import noise as _bruit


class Maillage:
    """Maillage lisse à couleurs par sommet (relief, flaques), un seul matériau."""

    def __init__(self, nom, mat="couleur_sommets"):
        self.nom = nom
        self.mat = mat
        self.bm = bmesh.new()
        self.col = self.bm.verts.layers.float_color.new("Col")

    def sommet(self, co, couleur):
        v = self.bm.verts.new(co)
        v[self.col] = couleur
        return v

    def finir(self, collection):
        me = bpy.data.meshes.new(self.nom)
        self.bm.normal_update()
        self.bm.to_mesh(me)
        self.bm.free()
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = me.color_attributes.find("Col")
        me.materials.append(MATERIAUX[self.mat])
        for p in me.polygons:
            p.use_smooth = True
        ob = bpy.data.objects.new(self.nom, me)
        collection.objects.link(ob)
        return ob


def _lisse(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


# Repère Godot (x, z) = Blender (x, -y). La route part plein sud (+z Godot) : vallée ouverte là.
CAP_VALLEE = math.pi / 2
R_RELIEF = [138.0, 146.0, 155.0, 165.0, 176.0, 188.0, 200.0, 213.0, 227.0, 242.0, 258.0, 275.0, 292.0,
            310.0, 328.0, 346.0, 364.0, 382.0, 400.0, 420.0, 440.0, 465.0, 490.0]
SEGMENTS_RELIEF = 240


def hauteur_relief(x, z):
    """Hauteur du relief (m) au point (x, z) du repère Godot. Nulle (un peu sous le sol) avant 140 m."""
    r = math.hypot(x, z)
    cap = math.atan2(z, x)
    ecart = math.atan2(math.sin(cap - CAP_VALLEE), math.cos(cap - CAP_VALLEE))
    vallee = math.exp(-(ecart * ecart) / (2 * 0.32 * 0.32))
    p = Vector((x / 90.0, z / 90.0, 3.7))
    collines = _lisse(140, 200, r) * (1 - 0.45 * _lisse(260, 330, r))
    h_col = collines * (16 + 30 * (0.5 + 0.5 * _bruit.noise(p))) * (1 - 0.8 * vallee)
    h_col += collines * 6 * _bruit.noise(Vector((x / 30.0, z / 30.0, 8.1)))
    q = Vector((x / 120.0, z / 120.0, 1.3))
    crete = _bruit.ridged_multi_fractal(q, 0.9, 2.1, 5, 1.0, 2.0)
    montagnes = _lisse(270, 360, r) * (1 - 0.35 * _lisse(440, 490, r))
    h_mont = montagnes * (40 + 75 * crete) * (1 - 0.35 * vallee)
    return h_col + h_mont - 0.6 * (1 - _lisse(138, 150, r))


def _couleur_relief(x, z, h, pente):
    """Teinte du terrain (couleurs linéaires, accordées au sol du camp) : prés, forêt (alpha),
    roche dans les pentes raides et en altitude, neige seulement sur les plus hauts sommets."""
    pres = Vector((0.055, 0.07, 0.022))
    alpage = Vector((0.09, 0.085, 0.04))
    roche = Vector((0.1, 0.098, 0.092))
    neige = Vector((0.62, 0.65, 0.7))
    n = 0.5 + 0.5 * _bruit.noise(Vector((x / 40.0, z / 40.0, 5.5)))
    foret = _lisse(0.38, 0.58, n) * (1 - _lisse(80, 115, h)) * (1 - _lisse(0.7, 0.95, pente))
    foret *= _lisse(150, 170, math.hypot(x, z))
    c = pres.lerp(alpage, _lisse(50, 100, h))
    c = c.lerp(roche, max(_lisse(95, 140, h), _lisse(0.6, 0.9, pente)))
    c = c.lerp(neige, _lisse(160, 185, h + 30 * (n - 0.5)) * (1 - _lisse(0.9, 1.2, pente) * 0.7))
    return (c.x, c.y, c.z, foret)


def relief_lointain():
    """Couronne de collines (140-300 m) et de montagnes (270-490 m) autour du camp, en un seul maillage."""
    o = Maillage("relief_lointain", "couleur_sommets")
    grille = []
    for r in R_RELIEF:
        ligne = []
        for i in range(SEGMENTS_RELIEF):
            a = 2 * math.pi * i / SEGMENTS_RELIEF
            x, z = r * math.cos(a), r * math.sin(a)
            h = hauteur_relief(x, z)
            d = 3.0
            gx = (hauteur_relief(x + d, z) - hauteur_relief(x - d, z)) / (2 * d)
            gz = (hauteur_relief(x, z + d) - hauteur_relief(x, z - d)) / (2 * d)
            pente = math.hypot(gx, gz)
            ligne.append(o.sommet((x, -z, h), _couleur_relief(x, z, h, pente)))
        grille.append(ligne)
    for k in range(len(R_RELIEF) - 1):
        for i in range(SEGMENTS_RELIEF):
            j = (i + 1) % SEGMENTS_RELIEF
            o.bm.faces.new((grille[k][i], grille[k][j], grille[k + 1][j], grille[k + 1][i]))
    o.bm.normal_update()
    for f in o.bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    return o


def _flaque(nom, rx, ry, graine, bords=28):
    """Flaque plate et irrégulière : eau au centre, auréole de boue humide qui s'efface dans le sol."""
    o = Maillage(nom, "flaque")
    g = Vector((graine * 1.7, graine * 0.3, 0.0))
    centre = o.sommet((0, 0, 0.004), (1, 0, 0, 1))
    anneaux = [(0.55, 0.004, (1, 0, 0, 1)), (0.85, 0.003, (1, 0, 0, 1)), (1.0, 0.002, (0, 0, 0, 1)),
               (1.35, 0.001, (0, 0, 0, 0))]
    grille = []
    for t, z, couleur in anneaux:
        ligne = []
        for i in range(bords):
            a = 2 * math.pi * i / bords
            n = _bruit.noise(g + Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, 0)))
            n2 = _bruit.noise(g + Vector((math.cos(a) * 3.1, math.sin(a) * 3.1, 2)))
            k = 1 + 0.28 * n + 0.1 * n2 if t <= 1.0 else 1 + 0.18 * n + 0.15 * n2
            ligne.append(o.sommet((rx * t * k * math.cos(a), ry * t * k * math.sin(a), z), couleur))
        grille.append(ligne)
    for i in range(bords):
        j = (i + 1) % bords
        o.bm.faces.new((centre, grille[0][i], grille[0][j]))
        for k in range(len(anneaux) - 1):
            o.bm.faces.new((grille[k][i], grille[k + 1][i], grille[k + 1][j], grille[k][j]))
    o.bm.normal_update()
    for f in o.bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    return o


def flaque_a():
    return _flaque("flaque_a", 1.1, 0.75, 1)


def flaque_b():
    return _flaque("flaque_b", 0.7, 0.5, 2)


def flaque_c():
    """Flaque allongée, pour le fond des ornières de la route."""
    return _flaque("flaque_c", 1.6, 0.32, 3)


OBJETS_LOT6 = [relief_lointain, flaque_a, flaque_b, flaque_c]


# --- Lot 7 : M02, l'étagère à cadrans du baraquement 6 et la Taupinière -------
# Chaque objet repart d'une graine à lui : on peut le refaire seul (--seulement) sans rien changer aux autres.
# Les grandes pièces de la base (réduit, escalier, salle) sont posées au centre du baraquement 6
# (Godot (-16, 0, 2)) : on les décrit en coordonnées Godot relatives à ce centre, converties par _g().

HAUTEURS_CADRANS = (1.60, 1.28, 0.96)
PLAQUE = 0.0235  # face avant du cadran (Blender : -y)


def _g(x, y, z):
    """Point Godot (x, y en haut, z vers le sud) -> Blender (x, -z, y)."""
    return (x, -z, y)


def _gboite(o, x0, x1, y0, y1, z0, z1, mat, biseau=0.004):
    """Boîte donnée par ses bornes dans le repère Godot."""
    o.boite(_g((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, z1 - z0, y1 - y0), mat, biseau)


def _gpoutre(o, a, b, ep, mat, biseau=0.006):
    """Pièce de section carrée d'un point Godot à l'autre (dans un plan vertical x = cte ou z = cte)."""
    pa, pb = Vector(_g(*a)), Vector(_g(*b))
    d = pb - pa
    c = (pa + pb) / 2
    if abs(d.x) < 1e-6:
        o.boite(c, (ep, d.length, ep), mat, biseau, rot=(math.atan2(d.z, d.y), 0, 0))
    else:
        o.boite(c, (d.length, ep, ep), mat, biseau, rot=(0, math.atan2(-d.z, d.x), 0))


def _piece(o, c, a, u, v, w, h, phi=0.0, ep=0.003, mat="fonte"):
    """Pièce d'emblème en relief sur la face d'un cadran : rectangle w x h (u à droite, v en haut),
    l'emblème entier étant tourné de a (sens trigonométrique vu de face) autour de son centre c."""
    ca, sa = math.cos(a), math.sin(a)
    x = c[0] + u * ca - v * sa
    z = c[1] + u * sa + v * ca
    o.boite((x, -PLAQUE - ep / 2, z), (w, ep, h), mat, 0.0, rot=(0, -(a + phi), 0))


def _rond(o, c, a, u, v, r_ext, r_int, ep=0.003, segments=16, mat="fonte"):
    ca, sa = math.cos(a), math.sin(a)
    p = (c[0] + u * ca - v * sa, -PLAQUE - ep / 2, c[1] + u * sa + v * ca)
    if r_int > 0:
        o.anneau(p, r_ext, r_int, ep, mat, segments, axe="Y")
    else:
        o.cylindre(p, r_ext, ep, mat, segments, axe="Y")


S = 1.1  # taille des emblèmes


def _tasse(o, c, a):
    _piece(o, c, a, -0.002 * S, 0.003 * S, 0.019 * S, 0.008 * S, ep=0.0030)
    _piece(o, c, a, -0.002 * S, -0.004 * S, 0.016 * S, 0.008 * S, ep=0.0028)
    _piece(o, c, a, -0.002 * S, 0.0075 * S, 0.021 * S, 0.002 * S, ep=0.0034)
    _rond(o, c, a, 0.0105 * S, 0.0005 * S, 0.0056 * S, 0.0032 * S, ep=0.0025)
    _piece(o, c, a, -0.001 * S, -0.0095 * S, 0.03 * S, 0.0025 * S, ep=0.0032)
    _piece(o, c, a, -0.0045 * S, 0.0125 * S, 0.0018 * S, 0.006 * S, phi=0.35, ep=0.0026)
    _piece(o, c, a, 0.0015 * S, 0.0135 * S, 0.0018 * S, 0.006 * S, phi=-0.35, ep=0.0026)


def _plume(o, c, a):
    phi = -0.5
    dx, dz = -math.sin(phi), math.cos(phi)
    for i, (t, w) in enumerate([(-0.006, 0.006), (-0.0025, 0.0085), (0.001, 0.0095), (0.0045, 0.0095),
                                (0.008, 0.0085), (0.0115, 0.0065), (0.015, 0.0035)]):
        _piece(o, c, a, t * dx * S, t * dz * S, w * S, 0.004 * S, phi=phi, ep=0.0026 + 0.0002 * (i % 2))
    _piece(o, c, a, 0.0, 0.0, 0.0012 * S, 0.032 * S, phi=phi, ep=0.0034)
    _piece(o, c, a, -0.0165 * dx * S, -0.0165 * dz * S, 0.0022 * S, 0.004 * S, phi=phi, ep=0.0032)


def _cle(o, c, a):
    _rond(o, c, a, 0.0, 0.0085 * S, 0.0065 * S, 0.0036 * S, ep=0.0030)
    _piece(o, c, a, 0.0, -0.0065 * S, 0.0028 * S, 0.018 * S, ep=0.0026)
    _piece(o, c, a, 0.0036 * S, -0.0128 * S, 0.0055 * S, 0.0028 * S, ep=0.0032)
    _piece(o, c, a, 0.0031 * S, -0.0083 * S, 0.0042 * S, 0.0024 * S, ep=0.0032)


def _roue(o, c, a):
    _rond(o, c, a, 0.0, 0.0, 0.0125 * S, 0.0098 * S, ep=0.0030, segments=20)
    _rond(o, c, a, 0.0, 0.0, 0.0032 * S, 0.0, ep=0.0034, segments=12)
    for j in range(8):
        b = j * math.pi / 4
        _piece(o, c, a, -0.0066 * S * math.sin(b), 0.0066 * S * math.cos(b), 0.0014 * S, 0.0072 * S, phi=b, ep=0.0026)


def cadran():
    """Cadran de l'étagère (P02) : quatre emblèmes à 90° (tasse en haut, puis plume, clé, roue dans le sens
    trigonométrique vu de face, ordre de PuzzleP02Cadrans.SYMBOLES). Origine au centre du dos."""
    hasard.seed(701)
    o = Objet("cadran")
    R = 0.08
    o.cylindre((0, -0.011, 0), R, 0.022, "bois_cire", 40, axe="Y")
    o.cylindre((0, -PLAQUE + 0.001, 0), R - 0.006, 0.002, "papier", 40, axe="Y")
    o.anneau((0, -PLAQUE, 0), R + 0.002, R - 0.007, 0.004, "fonte", 40, axe="Y")
    o.cylindre((0, -PLAQUE - 0.0075, 0), 0.017, 0.015, "bois_sombre", 24, axe="Y")
    o.cylindre((0, -PLAQUE - 0.016, 0), 0.011, 0.002, "fonte", 16, axe="Y")
    for k, f in enumerate((_tasse, _plume, _cle, _roue)):
        a = k * math.pi / 2
        f(o, (-0.047 * math.sin(a), 0.047 * math.cos(a)), a)
    for k in range(4):
        _piece(o, (0, 0), math.pi / 4 + k * math.pi / 2, 0.0, 0.062, 0.0025, 0.007, ep=0.002)
    for k in range(24):
        a = k * 2 * math.pi / 24
        o.boite((-(R + 0.001) * math.sin(a), -0.011, (R + 0.001) * math.cos(a)), (0.006, 0.018, 0.003), "bois_cire",
                0.0, rot=(0, -a, 0))
    return o


def montant_cadrans():
    """Montant vissé sur la face de l'étagère : platines des trois cadrans, index et chiffres I, II, III.
    Origine au sol, au milieu du dos (posé contre la face avant du meuble)."""
    hasard.seed(702)
    o = Objet("montant_cadrans")
    W, E, H0, H1 = 0.24, 0.03, 0.12, 2.16
    o.boite((0, -E / 2, (H0 + H1) / 2), (W, E, H1 - H0), "bois_cire", 0.004)
    for x in (-W / 2 + 0.014, W / 2 - 0.014):
        o.boite((x, -E - 0.005, (H0 + H1) / 2), (0.016, 0.01, H1 - H0 - 0.16), "bois_sombre", 0.003)
    o.boite((0, -E / 2 - 0.006, H1 - 0.035), (W + 0.02, E + 0.012, 0.07), "bois_sombre", 0.005)
    o.boite((0, -E / 2 - 0.006, H0 + 0.045), (W + 0.02, E + 0.012, 0.09), "bois_sombre", 0.005)
    for k, z in enumerate(HAUTEURS_CADRANS):
        o.cylindre((0, -E - 0.002, z), 0.095, 0.004, "fonte", 32, axe="Y")
        o.boite((0, -E - 0.0055, z + 0.093), (0.014, 0.003, 0.014), "fonte", 0.0, rot=(0, math.pi / 4, 0))
        n = k + 1
        zc = z + 0.128
        for i in range(n):
            o.boite(((i - (n - 1) / 2) * 0.009, -E - 0.0015, zc), (0.0035, 0.003, 0.024), "fonte", 0.0)
        for dz in (-0.0135, 0.0135):
            o.boite((0, -E - 0.0012, zc + dz), (n * 0.009 + 0.004, 0.0024, 0.003), "fonte", 0.0)
    return o


def ventilateur():
    """Ventilateur de bureau des années 30… sans fil ni prise (indice CL_FAN)."""
    hasard.seed(703)
    o = Objet("ventilateur")
    zc = 0.24
    o.cylindre((0, 0, 0.0125), 0.085, 0.025, "metal_peint", 28)
    o.cylindre((0, 0, 0.034), 0.06, 0.018, "metal_peint", 24, rayon_haut=0.04)
    o.boite((0, -0.062, 0.03), (0.02, 0.014, 0.012), "fonte", 0.002)
    o.cylindre((0, 0.01, 0.12), 0.011, 0.16, "fonte", 12)
    o.boite((0, 0.01, 0.2), (0.07, 0.022, 0.012), "fonte", 0.003)
    for x in (-0.034, 0.034):
        o.boite((x, 0.01, zc - 0.018), (0.008, 0.02, 0.05), "fonte", 0.002)
    o.cylindre((0, 0.02, zc), 0.05, 0.08, "metal_peint", 24, axe="Y")
    o.cylindre((0, 0.07, zc), 0.044, 0.02, "metal_peint", 20, axe="Y")
    o.cylindre((0, 0.085, zc), 0.008, 0.012, "fonte", 10, axe="Y")
    o.cylindre((0, -0.03, zc), 0.016, 0.022, "fonte", 16, axe="Y")
    for k in range(4):
        b = k * math.pi / 2 + 0.4
        o.boite((0.058 * math.cos(b), -0.038, zc + 0.058 * math.sin(b)), (0.078, 0.003, 0.046), "tole", 0.002,
                rot=(0.35, -b, 0))
    for r in (0.04, 0.075, 0.108):
        o.anneau((0, -0.0645, zc), r + 0.0016, r - 0.0016, 0.003, "fonte", 32, axe="Y")
    for k in range(12):
        b = k * math.pi / 6
        o.boite((0.074 * math.cos(b), -0.0645, zc + 0.074 * math.sin(b)), (0.07, 0.0025, 0.0025), "fonte", 0.0,
                rot=(0, -b, 0))
    o.anneau((0, -0.038, zc), 0.111, 0.107, 0.054, "fonte", 40, axe="Y")
    for r in (0.06, 0.1):
        o.anneau((0, -0.012, zc), r + 0.0015, r - 0.0015, 0.003, "fonte", 32, axe="Y")
    for k in range(8):
        b = k * math.pi / 4 + 0.2
        o.boite((0.075 * math.cos(b), -0.0125, zc + 0.075 * math.sin(b)), (0.065, 0.0025, 0.0025), "fonte", 0.0,
                rot=(0, -b, 0))
    o.cylindre((0, -0.067, zc), 0.018, 0.004, "metal_peint", 16, axe="Y")
    return o


def cadre_photo():
    """Photo de la cantine encadrée (indice CL_PHOTO). Origine au milieu du dos (accrochée au mur)."""
    hasard.seed(704)
    o = Objet("cadre_photo")
    T, B, E, P = 0.30, 0.03, 0.022, 0.18
    for z in (-(T - B) / 2, (T - B) / 2):
        o.boite((0, -E / 2, z), (T, E, B), "bois_sombre", 0.004)
    for x in (-(T - B) / 2, (T - B) / 2):
        o.boite((x, -E / 2, 0), (B, E, T - 2 * B + 0.002), "bois_sombre", 0.004)
    o.boite((0, -0.006, 0), (T - 2 * B + 0.004, 0.004, T - 2 * B + 0.004), "papier", 0.0)
    y = -0.0085
    o.plan([(-P / 2, y, -P / 2), (P / 2, y, -P / 2), (P / 2, y, P / 2), (-P / 2, y, P / 2)],
           [(0, 0), (1, 0), (1, 1), (0, 1)], "photo_cantine")
    o.boite((0, -0.002, 0), (T - 0.01, 0.003, T - 0.01), "bois_brut", 0.0)
    return o


def carte_poeme():
    """Carte punaisée sur l'étagère : le poème d'Enzo (texte posé dans Godot). Origine au milieu du dos."""
    hasard.seed(705)
    o = Objet("carte_poeme")
    o.boite((0, -0.001, 0), (0.2, 0.002, 0.26), "papier", 0.0)
    o.cylindre((0, -0.0035, 0.115), 0.0065, 0.003, "fonte", 12, axe="Y")
    return o


def _cloison(o, axe, a0, a1, f0, f1, h, porte=None):
    """Cloison en lambris sur les deux faces (planches verticales), lisse haute et plinthes.
    axe : 'x' (cloison le long de x, épaisseur en z de f0 à f1) ou 'z'. porte : (p0, p1, hauteur)."""
    def planche(b0, b1, y0, y1, c0, c1):
        if axe == "x":
            _gboite(o, b0, b1, y0, y1, c0, c1, "lambris", 0.004)
        else:
            _gboite(o, c0, c1, y0, y1, b0, b1, "lambris", 0.004)

    def morceaux(b0, b1, y0):
        n = max(1, round((b1 - b0) / 0.11))
        w = (b1 - b0) / n
        for i in range(n):
            for c0, c1 in ((f0, f0 + 0.018), (f1 - 0.018, f1)):
                planche(b0 + i * w, b0 + (i + 1) * w, y0, h, c0, c1)

    def bois(b0, b1, y0, y1, c0, c1, mat="bois_sombre"):
        if axe == "x":
            _gboite(o, b0, b1, y0, y1, c0, c1, mat, 0.004)
        else:
            _gboite(o, c0, c1, y0, y1, b0, b1, mat, 0.004)

    if porte:
        p0, p1, hp = porte
        segments = [(a0, p0), (p1, a1)]
        morceaux(p0, p1, hp)
        bois(p0, p1, hp, hp + 0.02, f0 + 0.002, f1 - 0.002)
        bois(p0 - 0.02, p0, 0, hp, f0 + 0.002, f1 - 0.002)
        bois(p1, p1 + 0.02, 0, hp, f0 + 0.002, f1 - 0.002)
    else:
        segments = [(a0, a1)]
    for b0, b1 in segments:
        morceaux(b0, b1, 0.0)
        bois(b0, b1, 0.0, 0.1, f0 - 0.012, f0)
        bois(b0, b1, 0.0, 0.1, f1, f1 + 0.012)
    bois(a0, a1, h, h + 0.04, f0 - 0.01, f1 + 0.01)


def reduit_taupiniere():
    """Réduit du coin sud-ouest du baraquement 6 : cloisons en lambris, ouverture fermée par l'étagère
    pivotante, chambranles côté chambrée, garde-corps le long de la trémie de l'escalier."""
    hasard.seed(706)
    o = Objet("reduit_taupiniere")
    H = 2.96
    _cloison(o, "x", -7.75, -5.40, -0.86, -0.78, H)
    _cloison(o, "z", -0.78, 3.25, -5.48, -5.40, H, porte=(-0.60, 0.92, 2.22))
    # Chambranles côté chambrée (cachent le jeu au bout de l'étagère fermée).
    _gboite(o, -5.40, -5.375, 0.0, 2.22, -0.75, -0.60, "bois_sombre", 0.005)
    _gboite(o, -5.40, -5.375, 0.0, 2.22, 0.80, 0.95, "bois_sombre", 0.005)
    _gboite(o, -5.40, -5.375, 2.22, 2.32, -0.75, 0.95, "bois_sombre", 0.005)
    # Garde-corps le long de la trémie (x = -6.32).
    for z in (1.0, 2.1, 3.2):
        _gboite(o, -6.35, -6.29, 0.0, 0.95, z - 0.03, z + 0.03, "bois_sombre", 0.006)
    _gboite(o, -6.36, -6.28, 0.95, 1.0, 0.97, 3.25, "bois_sombre", 0.008)
    _gboite(o, -6.34, -6.30, 0.48, 0.53, 1.03, 3.17, "bois_sombre", 0.005)
    return o


def escalier_taupiniere():
    """Escalier de la Taupinière : 16 marches et 17 contremarches de 20 cm (giron 23 cm), du plancher du
    baraquement 6 (y = 0) au sol de la base (y = -3,4), habillages, sablière sous le mur sud, plafond
    du couloir et linteau de l'entrée de la salle."""
    hasard.seed(707)
    o = Objet("escalier_taupiniere")
    X0, X1 = -7.62, -6.38
    Z0, RUN, RISE, N = 0.95, 0.23, 0.2, 16
    for k in range(1, N + 1):
        za = Z0 + RUN * (k - 1)
        _gboite(o, X0 + 0.04, X1 - 0.04, -RISE * k - 0.035, -RISE * k, za, za + RUN + 0.02, "bois_sombre", 0.006)
    for k in range(1, N + 2):
        za = Z0 + RUN * (k - 1)
        haut = -RISE * (k - 1) - (0.035 if k > 1 else 0.0)
        _gboite(o, X0 + 0.04, X1 - 0.04, -RISE * k, haut, za - 0.02, za, "bois_gris", 0.003)
    # Limons le long de la ligne des nez de marche, coupés sous le palier.
    za, ya = Z0 + RUN * 0.5, -RISE * 0.5
    zb, yb = Z0 + RUN * (N + 1), -RISE * (N + 1)
    alpha = math.atan2(ya - yb, zb - za)
    nz, ny = math.sin(alpha), math.cos(alpha)
    for xs in (X0 + 0.02, X1 - 0.02):
        a = (xs, ya + 0.06 * ny - 0.14 * ny, za + 0.06 * nz - 0.14 * nz)
        b = (xs, yb + 0.06 * ny - 0.14 * ny, zb + 0.06 * nz - 0.14 * nz)
        pa, pb = Vector(_g(*a)), Vector(_g(*b))
        d = pb - pa
        o.boite((pa + pb) / 2, (0.04, d.length, 0.28), "bois_sombre", 0.006, rot=(math.atan2(d.z, d.y), 0, 0))
    # Habillages en planches verticales, sans chanfrein : vus en enfilade, les rainures grésillent.
    for xa, xb in ((-7.65, -7.62), (-6.38, -6.35)):
        z = Z0
        while z < 4.85:
            w = min(0.2, 4.86 - z)
            _gboite(o, xa, xb, -3.4, 0.02, z, z + w, "lambris", 0.0)
            z += w
    # Nez du palier, sablière sous le mur sud et planche de rive.
    _gboite(o, -7.65, -6.35, -0.03, 0.025, 0.90, 0.97, "bois_sombre", 0.006)
    _gboite(o, -7.65, -6.35, -0.08, 0.0, 3.25, 3.50, "bois_sombre", 0.008)
    _gboite(o, -7.62, -6.38, -0.23, -0.08, 3.48, 3.51, "lambris", 0.004)
    # Plafond du couloir sous la cour et ses deux poutres.
    z = 3.5
    while z < 4.85:
        w = min(0.16, 4.86 - z)
        _gboite(o, -7.62, -6.38, -0.23, -0.20, z, z + w, "bois_sombre", 0.004)
        z += w
    for zb_ in (3.9, 4.45):
        _gboite(o, -7.62, -6.38, -0.35, -0.23, zb_ - 0.06, zb_ + 0.06, "bois_sombre", 0.008)
    # Linteau de la salle (face nord, de -1,06 à -0,20).
    y = -1.06
    while y < -0.21:
        h = min(0.18, -0.2 - y)
        _gboite(o, -7.62, -6.38, y, y + h, 4.86, 4.885, "lambris", 0.004)
        y += h
    # Main courante côté ouest, 0,9 m au-dessus des nez de marche, et ses consoles.
    pente = RISE / RUN
    za, zb = Z0 + 0.25, Z0 + RUN * (N + 1) - 0.2
    _gpoutre(o, (-7.56, 0.9 - pente * (za - Z0), za), (-7.56, 0.9 - pente * (zb - Z0), zb), 0.05, "bois_cire", 0.012)
    for t in (0.15, 0.5, 0.85):
        z = za + (zb - za) * t
        _gboite(o, -7.62, -7.575, 0.9 - pente * (z - Z0) - 0.06, 0.9 - pente * (z - Z0) - 0.02, z - 0.015, z + 0.015,
                "fonte", 0.003)
    # Sol au pied de l'escalier.
    _gboite(o, X0, X1, -3.43, -3.40, 4.63, 4.86, "bois_sombre", 0.004)
    return o


## Puits de la sortie de service dans le repère du baraquement 6 (x de -1,5 à -0,7, z de 4,86 à 5,66 :
## contre le mur nord de la salle). Échelle et trappe : echelle_service(), trappe_service().
PUITS_SERVICE = (-1.5, -0.7, 5.66)


def salle_taupiniere():
    """La salle de la Taupinière (10 x 6 m, 2,34 m sous plafond) : plancher, murs en lambris sur un fond
    de terre, poteaux, poutres, jambes de force, lisses hautes et plafond en planches."""
    hasard.seed(708)
    o = Objet("salle_taupiniere")
    X0, X1, Z0, Z1, Y0, Y1 = -7.65, 2.35, 4.86, 10.86, -3.4, -1.06
    z = Z0
    while z < Z1 - 0.01:
        w = min(0.2, Z1 - z)
        dy = hasard.uniform(-0.003, 0.0)
        _gboite(o, X0, X1, Y0 - 0.03 + dy, Y0 + dy, z, z + w, "bois_sombre", 0.004)
        z += w
    _gboite(o, X0, X1, Y0 - 0.08, Y0 - 0.04, Z0, Z1, "terre", 0.0)

    def mur(axe, a0, a1, f0, f1):
        a = a0
        while a < a1 - 0.01:
            w = min(0.2, a1 - a)
            if axe == "x":
                _gboite(o, a, a + w, Y0, Y1, f0, f1, "lambris", 0.004)
            else:
                _gboite(o, f0, f1, Y0, Y1, a, a + w, "lambris", 0.004)
            a += w

    mur("x", -6.35, X1, Z0 - 0.025, Z0)
    mur("x", X0, X1, Z1, Z1 + 0.025)
    mur("z", Z0, Z1, X0 - 0.025, X0)
    mur("z", Z0, Z1, X1, X1 + 0.025)
    _gboite(o, -6.35, X1, Y0, Y1, Z0 - 0.07, Z0 - 0.04, "terre", 0.0)
    _gboite(o, X0, X1, Y0, Y1, Z1 + 0.04, Z1 + 0.07, "terre", 0.0)
    _gboite(o, X0 - 0.07, X0 - 0.04, Y0, Y1, Z0, Z1, "terre", 0.0)
    _gboite(o, X1 + 0.04, X1 + 0.07, Y0, Y1, Z0, Z1, "terre", 0.0)
    # Plafond (planches le long de x) et fond de terre au-dessus, percés pour le puits de la sortie
    # de service (échelle contre le mur nord : PUITS_SERVICE).
    px0, px1, pz1 = PUITS_SERVICE
    z = Z0
    while z < Z1 - 0.01:
        w = min(0.2, Z1 - z)
        if z < pz1 - 0.01:
            _gboite(o, X0, px0, Y1, Y1 + 0.03, z, z + w, "bois_sombre", 0.004)
            _gboite(o, px1, X1, Y1, Y1 + 0.03, z, z + w, "bois_sombre", 0.004)
        else:
            _gboite(o, X0, X1, Y1, Y1 + 0.03, z, z + w, "bois_sombre", 0.004)
        z += w
    _gboite(o, X0, px0, Y1 + 0.04, Y1 + 0.07, Z0, Z1, "terre", 0.0)
    _gboite(o, px1, X1, Y1 + 0.04, Y1 + 0.07, Z0, Z1, "terre", 0.0)
    _gboite(o, px0, px1, Y1 + 0.04, Y1 + 0.07, pz1, Z1, "terre", 0.0)
    # Lisses hautes nord (coupée au puits) et sud, poutres nord-sud, poteaux et jambes de force.
    _gboite(o, -6.35, px0, Y1 - 0.14, Y1, Z0, Z0 + 0.12, "bois_sombre", 0.008)
    _gboite(o, px1, X1, Y1 - 0.14, Y1, Z0, Z0 + 0.12, "bois_sombre", 0.008)
    _gboite(o, X0, X1, Y1 - 0.14, Y1, Z1 - 0.12, Z1, "bois_sombre", 0.008)
    for xp in (-5.65, -3.65, -1.65, 0.35):
        _gboite(o, xp - 0.09, xp + 0.09, Y1 - 0.22, Y1, Z0, Z1, "bois_sombre", 0.01)
        for za, zb, sens in ((Z0, Z0 + 0.16, 1), (Z1 - 0.16, Z1, -1)):
            _gboite(o, xp - 0.08, xp + 0.08, Y0, Y1 - 0.14, za, zb, "bois_sombre", 0.01)
            zp = zb if sens > 0 else za
            _gpoutre(o, (xp, Y1 - 0.72, zp), (xp, Y1 - 0.22, zp + sens * 0.5), 0.1, "bois_sombre", 0.008)
    for xp, zp in ((-6.27, Z0 + 0.08), (X1 - 0.08, Z0 + 0.08), (X0 + 0.08, Z1 - 0.08), (X1 - 0.08, Z1 - 0.08)):
        _gboite(o, xp - 0.08, xp + 0.08, Y0, Y1 - 0.14, zp - 0.08, zp + 0.08, "bois_sombre", 0.01)
    # Linteau au-dessus de l'entrée (couloir de l'escalier).
    _gboite(o, -7.65, -6.35, Y1 - 0.16, Y1, Z0, Z0 + 0.16, "bois_sombre", 0.008)
    return o


def etabli():
    """L'établi de Boulon : plateau épais, étau, panneau à outils, poste de radio en réparation."""
    hasard.seed(709)
    o = Objet("etabli")
    L, P, H = 1.8, 0.7, 0.9
    for i in range(3):
        o.boite((0, -P / 2 + (i + 0.5) * P / 3, H - 0.03), (L, P / 3 - 0.004, 0.06), "bois_brut", 0.006)
    for x in (-L / 2 + 0.07, L / 2 - 0.07):
        for y in (-P / 2 + 0.07, P / 2 - 0.07):
            o.boite((x, y, (H - 0.06) / 2), (0.08, 0.08, H - 0.06), "bois_brut", 0.008)
        o.boite((x, 0, 0.15), (0.06, P - 0.14, 0.07), "bois_brut", 0.006)
    for y in (-P / 2 + 0.07, P / 2 - 0.07):
        o.boite((0, y, H - 0.12), (L - 0.14, 0.04, 0.1), "bois_brut", 0.006)
    for i in range(4):
        o.boite((0, -P / 2 + 0.12 + i * 0.13, 0.2), (L - 0.2, 0.12, 0.02), "bois_sombre", 0.003)
    # Panneau à outils.
    o.boite((0, P / 2 - 0.01, H + 0.45), (L, 0.02, 0.9), "bois_gris", 0.004)
    o.boite((0, P / 2 - 0.03, H + 0.91), (L + 0.04, 0.06, 0.04), "bois_sombre", 0.005)
    for x in (-L / 2 + 0.03, L / 2 - 0.03):
        o.boite((x, P / 2 - 0.03, H + 0.45), (0.05, 0.05, 0.94), "bois_sombre", 0.005)
    yf = P / 2 - 0.02
    # Marteau, scie, clés, tournevis, pince.
    o.boite((-0.7, yf - 0.012, H + 0.45), (0.022, 0.018, 0.3), "bois_cire", 0.004)
    o.boite((-0.7, yf - 0.018, H + 0.61), (0.11, 0.03, 0.032), "fonte", 0.004)
    o.boite((-0.42, yf - 0.006, H + 0.5), (0.13, 0.003, 0.42), "tole", 0.001, rot=(0, 0.06, 0))
    o.boite((-0.42, yf - 0.014, H + 0.74), (0.12, 0.024, 0.1), "bois_cire", 0.008)
    for i, lg in enumerate((0.16, 0.2, 0.24)):
        x = -0.12 + i * 0.07
        o.boite((x, yf - 0.006, H + 0.62 - lg / 2), (0.016, 0.006, lg), "fonte", 0.002)
        o.anneau((x, yf - 0.006, H + 0.62), 0.016, 0.009, 0.006, "fonte", 12, axe="Y")
    for i in range(4):
        x = 0.16 + i * 0.05
        o.cylindre((x, yf - 0.015, H + 0.64), 0.012, 0.1, "bois_cire", 10)
        o.cylindre((x, yf - 0.015, H + 0.52), 0.003, 0.14, "fonte", 6)
    for s_ in (-1, 1):
        o.boite((0.5, yf - 0.008, H + 0.55), (0.012, 0.008, 0.2), "fonte", 0.002, rot=(0, s_ * 0.12, 0))
    o.anneau((0.72, yf - 0.03, H + 0.55), 0.09, 0.07, 0.05, "fonte", 20, axe="Y")
    # Étau à l'avant gauche.
    o.boite((-0.72, -P / 2 + 0.06, H + 0.03), (0.12, 0.16, 0.06), "fonte", 0.006)
    o.boite((-0.72, -P / 2 + 0.01, H + 0.09), (0.14, 0.035, 0.08), "fonte", 0.006)
    o.boite((-0.72, -P / 2 + 0.09, H + 0.09), (0.14, 0.035, 0.08), "fonte", 0.006)
    o.cylindre((-0.72, -P / 2 - 0.04, H + 0.08), 0.008, 0.14, "fonte", 8, axe="Y")
    o.cylindre((-0.72, -P / 2 - 0.1, H + 0.08), 0.005, 0.16, "fonte", 8, axe="X")
    # Poste de radio ouvert, lampes, boutons, haut-parleur.
    o.boite((0.1, 0.02, H + 0.01), (0.38, 0.24, 0.02), "metal_peint", 0.003)
    o.boite((0.1, 0.13, H + 0.11), (0.38, 0.02, 0.2), "metal_peint", 0.003)
    o.boite((0.1, -0.09, H + 0.06), (0.38, 0.02, 0.1), "metal_peint", 0.003)
    for i, (x, y) in enumerate(((-0.02, 0.04), (0.06, 0.06), (0.14, 0.03), (0.22, 0.07))):
        o.cylindre((x, y, H + 0.065), 0.016, 0.09, "verre", 10)
        o.cylindre((x, y, H + 0.03), 0.019, 0.02, "fonte", 10)
    for x in (-0.03, 0.1, 0.23):
        o.cylindre((x, -0.104, H + 0.06), 0.014, 0.014, "bois_sombre", 12, axe="Y")
    o.cylindre((0.38, 0.0, H + 0.05), 0.06, 0.1, "toile", 16, axe="Y")
    # Boîte de vis, fer à souder, rouleau de fil, chiffon.
    o.boite((0.6, -0.12, H + 0.025), (0.14, 0.09, 0.05), "tole", 0.003)
    o.cylindre((0.45, -0.22, H + 0.012), 0.009, 0.22, "fonte", 8, axe="X")
    o.cylindre((0.6, -0.22, H + 0.014), 0.012, 0.1, "bois_cire", 10, axe="X")
    o.anneau((-0.35, -0.05, H + 0.02), 0.06, 0.035, 0.04, "fonte", 16)
    o.boite((-0.5, -0.18, H + 0.008), (0.18, 0.14, 0.016), "linge", 0.006, rot=(0, 0, 0.4))
    # Caisse et bidon sous l'établi.
    o.boite((-0.45, 0.0, 0.33), (0.4, 0.3, 0.24), "bois_brut", 0.006)
    o.cylindre((0.45, 0.05, 0.36), 0.11, 0.3, "tole", 16)
    return o


def tableau_missions():
    """Tableau des missions de la Taupinière (quest_board) : cadre, liège, bandeau et trois fiches
    punaisées (textes posés dans Godot, ils suivent la partie). Origine au milieu du dos."""
    hasard.seed(801)
    o = Objet("tableau_missions")
    W, H, B, E = 1.2, 0.85, 0.045, 0.032
    o.boite((0, -0.005, 0), (W, 0.01, H), "bois_brut", 0.002)
    o.boite((0, -0.016, 0), (W - 2 * B + 0.004, 0.012, H - 2 * B + 0.004), "liege", 0.0)
    for z in (-(H - B) / 2, (H - B) / 2):
        o.boite((0, -E / 2, z), (W, E, B), "bois_sombre", 0.005)
    for x in (-(W - B) / 2, (W - B) / 2):
        o.boite((x, -E / 2, 0), (B, E, H - 2 * B + 0.002), "bois_sombre", 0.005)
    o.boite((0, -0.0235, 0.29), (0.5, 0.003, 0.09), "papier", 0.0)
    o.cylindre((0, -0.027, 0.32), 0.008, 0.004, "fonte", 12, axe="Y")
    for x in (-0.37, 0.0, 0.37):
        o.boite((x, -0.0235, -0.07), (0.26, 0.003, 0.34), "papier", 0.0)
        o.cylindre((x, -0.027, 0.085), 0.008, 0.004, "fonte", 12, axe="Y")
    return o


def plan_taupiniere():
    """Plan dessiné de la Taupinière punaisé au mur (map_base), 0,8 x 0,6 m. Origine au milieu du dos."""
    hasard.seed(802)
    o = Objet("plan_taupiniere")
    L, H = 0.8, 0.6
    o.boite((0, -0.001, 0), (L, 0.002, H), "papier", 0.0)
    y = -0.0026
    o.plan([(-L / 2, y, -H / 2), (L / 2, y, -H / 2), (L / 2, y, H / 2), (-L / 2, y, H / 2)],
           [(0, 0.25), (1, 0.25), (1, 1), (0, 1)], "plan_taupiniere")
    for x in (-L / 2 + 0.03, L / 2 - 0.03):
        for z in (-H / 2 + 0.03, H / 2 - 0.03):
            o.cylindre((x, -0.005, z), 0.007, 0.004, "fonte", 12, axe="Y")
    return o


def coffre():
    """Le coffre de la Taupinière (chest_base) : planches, couvercle, ferrures, moraillon et cadenas.
    Origine au sol, au milieu ; face avant vers -y."""
    hasard.seed(803)
    o = Objet("coffre")
    L, P, H, C = 0.9, 0.5, 0.42, 0.1
    for i in range(3):
        z = 0.03 + (i + 0.5) * (H - 0.03) / 3
        h = (H - 0.03) / 3 - 0.004
        for y in (-P / 2 + 0.011, P / 2 - 0.011):
            o.boite((0, y, z), (L - 0.044, 0.022, h), "bois_cire", 0.004)
        for x in (-L / 2 + 0.011, L / 2 - 0.011):
            o.boite((x, 0, z), (0.022, P, h), "bois_cire", 0.004)
    o.boite((0, 0, 0.04), (L - 0.04, P - 0.04, 0.02), "bois_cire", 0.003)
    for x in (-L / 2 + 0.06, L / 2 - 0.06):
        for y in (-P / 2 + 0.06, P / 2 - 0.06):
            o.boite((x, y, 0.015), (0.08, 0.08, 0.03), "bois_sombre", 0.004)
    # Couvercle : trois planches et un cadre, légèrement débordant.
    for i in range(3):
        y = -P / 2 - 0.01 + (i + 0.5) * (P + 0.02) / 3
        o.boite((0, y, H + C - 0.012), (L + 0.02, (P + 0.02) / 3 - 0.004, 0.024), "bois_cire", 0.004)
    for y in (-P / 2 - 0.005, P / 2 + 0.005):
        o.boite((0, y, H + C / 2 - 0.012), (L + 0.02, 0.03, C - 0.024), "bois_cire", 0.004)
    for x in (-L / 2 - 0.005, L / 2 + 0.005):
        o.boite((x, 0, H + C / 2 - 0.012), (0.03, P + 0.02, C - 0.024), "bois_cire", 0.004)
    # Deux bandes de fer qui font le tour, équerres aux coins.
    for x in (-0.28, 0.28):
        o.boite((x, -P / 2 - 0.023, (H + C) / 2), (0.045, 0.004, H + C), "fonte", 0.001)
        o.boite((x, P / 2 + 0.023, (H + C) / 2), (0.045, 0.004, H + C), "fonte", 0.001)
        o.boite((x, 0, H + C + 0.002), (0.045, P + 0.05, 0.004), "fonte", 0.001)
    for x in (-L / 2 - 0.004, L / 2 + 0.004):
        for y in (-P / 2 - 0.004, P / 2 + 0.004):
            for z in (0.06, H + C - 0.05):
                o.boite((x, y, z), (0.05 if abs(x) < 0.4 else 0.006, 0.006 if abs(y) > 0.2 else 0.05, 0.08),
                        "fonte", 0.001)
    # Moraillon et cadenas, poignées latérales.
    o.boite((0, -P / 2 - 0.023, H + 0.03), (0.06, 0.006, 0.13), "tole", 0.001)
    o.boite((0, -P / 2 - 0.036, H - 0.04), (0.055, 0.02, 0.06), "fonte", 0.004)
    o.anneau((0, -P / 2 - 0.036, H + 0.005), 0.022, 0.015, 0.008, "fonte", 16, axe="Y")
    for x in (-L / 2 - 0.03, L / 2 + 0.03):
        o.anneau((x, 0, H * 0.7), 0.045, 0.036, 0.01, "fonte", 20, axe="X")
        o.boite((x - 0.012 * (1 if x > 0 else -1), 0, H * 0.7 + 0.045), (0.012, 0.05, 0.03), "fonte", 0.002)
    return o


def echelle_service():
    """Sortie de service de la salle (exit_service) : échelle contre le mur nord, montée jusqu'à la trappe
    à travers le plafond (habillage du puits en planches, dessous de la trappe). Repère Godot, origine au
    sol de la salle, au milieu du puits (0,8 x 0,8 m) ; le mur nord est en z = -0,4. Trappe à y = 3,3."""
    hasard.seed(804)
    o = Objet("echelle_service")
    D, HT = 0.4, 3.3
    for x in (-0.22, 0.22):
        _gboite(o, x - 0.03, x + 0.03, 0.0, HT, -0.36, -0.30, "bois_brut", 0.006)
    y = 0.26
    while y < HT - 0.15:
        _gboite(o, -0.19, 0.19, y, y + 0.035, -0.35, -0.31, "bois_brut", 0.005)
        y += 0.28
    for y in (0.6, 1.7, 2.9):
        for x in (-0.22, 0.22):
            _gboite(o, x - 0.025, x + 0.025, y, y + 0.06, -0.4, -0.36, "fonte", 0.002)
    # Habillage du puits au-dessus du plafond (2,34 m), planches sans chanfrein (vues en enfilade).
    H0 = 2.34
    a = -D
    while a < D - 0.01:
        w = min(0.2, D - a)
        _gboite(o, a, a + w, H0, HT, -D - 0.025, -D, "bois_sombre", 0.0)
        _gboite(o, a, a + w, H0, HT, D, D + 0.025, "bois_sombre", 0.0)
        _gboite(o, -D - 0.025, -D, H0, HT, a, a + w, "bois_sombre", 0.0)
        _gboite(o, D, D + 0.025, H0, HT, a, a + w, "bois_sombre", 0.0)
        a += w
    # Dessous de la trappe : planches, deux pentures, verrou et anneau.
    a = -D
    while a < D - 0.01:
        _gboite(o, -D, D, HT, HT + 0.04, a, a + 0.2, "bois_sombre", 0.003)
        a += 0.2
    for x in (-0.22, 0.22):
        _gboite(o, x - 0.02, x + 0.02, HT - 0.006, HT, -D, 0.15, "fonte", 0.001)
    _gboite(o, -0.1, 0.1, HT - 0.03, HT, 0.25, 0.29, "fonte", 0.003)
    o.anneau(_g(0.0, HT - 0.05, 0.15), 0.04, 0.032, 0.008, "fonte", 16, axe="Y")
    return o


def trappe_service():
    """Trappe de la sortie de service, au sol entre les baraquements 6 et 7, et son panneau dissuasif
    (texte posé dans Godot, sur la face x = -0,57 : 0,8 m de large, de y = 0,72 à 1,06). Repère Godot, origine au sol
    au milieu de la trappe ; charnières au nord (-z)."""
    hasard.seed(805)
    o = Objet("trappe_service")
    for z in (-0.46, 0.46):
        _gboite(o, -0.5, 0.5, 0.0, 0.05, z - 0.04, z + 0.04, "bois_sombre", 0.006)
    for x in (-0.46, 0.46):
        _gboite(o, x - 0.04, x + 0.04, 0.0, 0.05, -0.42, 0.42, "bois_sombre", 0.006)
    for i in range(4):
        z = -0.42 + i * 0.21
        _gboite(o, -0.42, 0.42, 0.012, 0.058, z + 0.003, z + 0.207, "bois_gris", 0.006)
    for x in (-0.25, 0.25):
        _gboite(o, x - 0.022, x + 0.022, 0.058, 0.064, -0.47, 0.12, "fonte", 0.001)
        o.cylindre(_g(x, 0.066, -0.47), 0.016, 0.06, "fonte", 10, axe="X")
    o.anneau(_g(0.0, 0.064, 0.3), 0.045, 0.036, 0.008, "fonte", 16, axe="Z")
    _gboite(o, -0.03, 0.03, 0.058, 0.07, 0.24, 0.28, "fonte", 0.002)
    # Panneau sur piquet à l'ouest de la trappe, tourné vers l'est (face avant en x = -0,57).
    _gboite(o, -0.645, -0.595, 0.0, 1.1, -0.025, 0.025, "bois_brut", 0.006)
    _gboite(o, -0.595, -0.57, 0.72, 1.06, -0.4, 0.4, "bois_gris", 0.005)
    return o


OBJETS_LOT8 = [tableau_missions, plan_taupiniere, coffre, echelle_service, trappe_service]


# --- Lot 9 (v29) : l'inspection du baraquement 6 ---------------------------------

def carnet_service():
    """Le carnet de service (service_book) : registre relié cuir, fermé, étiquette sur la couverture et
    signet. Origine au milieu du dessous."""
    hasard.seed(901)
    o = Objet("carnet_service")
    L, P = 0.21, 0.3
    o.boite((0, 0, 0.0025), (L, P, 0.005), "cuir", 0.0015)
    o.boite((0.004, 0, 0.0165), (L - 0.012, P - 0.01, 0.023), "papier", 0.001)
    o.boite((0, 0, 0.0305), (L, P, 0.005), "cuir", 0.0015)
    o.boite((-L / 2 + 0.004, 0, 0.0165), (0.01, P, 0.033), "cuir", 0.003)
    o.boite((0.015, 0.03, 0.0335), (0.11, 0.06, 0.001), "papier", 0.0)
    o.boite((0.06, -P / 2 - 0.02, 0.018), (0.008, 0.05, 0.0008), "linge", 0.0, rot=(0.5, 0, 0))
    return o


def tasse():
    """Une tasse en fer-blanc (cup) avec son anse. Origine au milieu du dessous."""
    hasard.seed(902)
    o = Objet("tasse")
    o.cylindre((0, 0, 0.045), 0.04, 0.09, "tole", 20, rayon_haut=0.043)
    o.anneau((0, 0, 0.088), 0.045, 0.039, 0.006, "fonte", 20)
    o.cylindre((0, 0, 0.003), 0.036, 0.006, "fonte", 20)
    o.anneau((0.058, 0, 0.05), 0.026, 0.019, 0.008, "tole", 14, axe="Y")
    return o


def couverture_pliee():
    """La couverture pliée au carré, à sa place sur le lit (blanket rangée). Origine au milieu du dessous."""
    hasard.seed(903)
    o = Objet("couverture_pliee")
    z = 0.0
    for i in range(4):
        h = 0.026
        o.boite((hasard.uniform(-0.006, 0.006), hasard.uniform(-0.006, 0.006), z + h / 2), (0.5, 0.36, h), "laine", 0.011, 2)
        z += h - 0.002
    o.boite((0.247, 0, z / 2), (0.012, 0.35, z - 0.006), "laine", 0.005, 2)
    return o


def couverture_froissee():
    """La couverture roulée en boule par terre (blanket avant l'inspection). Origine au milieu du dessous."""
    hasard.seed(904)
    o = Objet("couverture_froissee")
    # Plis tournés dans tous les sens ; relevés de 3,1 cm pour que le plus bas touche le sol (z = 0).
    for x, y, z, l, p, h, rx, ry, rz in [(0, 0, 0.06, 0.6, 0.42, 0.12, 0.05, -0.04, 0.2), (-0.12, 0.05, 0.15, 0.36, 0.3, 0.1, 0.3, 0.2, -0.4),
                                          (0.14, -0.06, 0.14, 0.3, 0.28, 0.09, -0.25, 0.3, 0.6), (0.02, 0.1, 0.2, 0.24, 0.2, 0.07, 0.5, -0.3, 1.1),
                                          (0.25, 0.12, 0.04, 0.22, 0.3, 0.06, 0.1, 0.4, -0.2)]:
        o.boite((x, y, z + 0.031), (l, p, h), "laine", 0.03, 2, rot=(rx, ry, rz))
    return o


def lit_superpose_defait():
    """Le lit 6-2 (celui du joueur) : la couchette du bas n'a pas sa couverture pliée. Elle traîne par terre
    (objet blanket) jusqu'à l'inspection de Kranz, puis revient pliée au pied du lit. Graine à lui : il
    se refait seul (--seulement) à l'identique."""
    hasard.seed(906)
    return lit_superpose("lit_superpose_defait", False)


def pupitre():
    """Le pupitre du baraquement 6 (bureau du chef de chambrée) : plateau, tiroir, pieds et entretoise.
    Origine au sol, au milieu ; face avant (tiroir) vers -y."""
    hasard.seed(905)
    o = Objet("pupitre")
    L, P, H = 1.1, 0.55, 0.76
    for i in range(3):
        o.boite((0, -P / 2 + (i + 0.5) * P / 3, H - 0.015), (L, P / 3 - 0.003, 0.03), "bois_cire", 0.004)
    for x in (-L / 2 + 0.04, L / 2 - 0.04):
        for y in (-P / 2 + 0.04, P / 2 - 0.04):
            o.boite((x, y, (H - 0.03) / 2), (0.045, 0.045, H - 0.03), "bois_sombre", 0.005)
    for y in (-P / 2 + 0.03, P / 2 - 0.03):
        o.boite((0, y, H - 0.075), (L - 0.12, 0.02, 0.09), "bois_sombre", 0.004)
    for x in (-L / 2 + 0.03, L / 2 - 0.03):
        o.boite((x, 0, H - 0.075), (0.02, P - 0.12, 0.09), "bois_sombre", 0.004)
    o.boite((0.2, -P / 2 + 0.018, H - 0.075), (0.42, 0.014, 0.075), "bois_cire", 0.004)
    o.cylindre((0.2, -P / 2 + 0.002, H - 0.075), 0.011, 0.02, "fonte", 8, axe="Y")
    o.boite((0, 0, 0.12), (L - 0.12, 0.03, 0.03), "bois_sombre", 0.004)
    for x in (-L / 2 + 0.04, L / 2 - 0.04):
        o.boite((x, 0, 0.12), (0.03, P - 0.1, 0.03), "bois_sombre", 0.004)
    return o


OBJETS_LOT9 = [carnet_service, tasse, couverture_pliee, couverture_froissee, pupitre, lit_superpose_defait]


# --- Lot 10 : les papiers imprimés de M03 (tableau des avis, table de Pappel) ---------------------------

# Régions de la planche affiches_m03 (pixels de l'atlas 1024, origine en haut à gauche) : voir
# affiches_m03() dans textures_objets.py.
ATLAS_M03 = 1024.0


def _affiche(nom, graine, region, L, H, au_mur=True):
    """Feuille imprimée de la planche affiches_m03. Au mur : origine au milieu du dos, face vers -y,
    une punaise à chaque coin (comme plan_taupiniere). À plat (au_mur=False) : posée sur une table,
    origine au milieu du dessous, face vers +z, le haut de la page vers +y."""
    hasard.seed(graine)
    o = Objet(nom)
    x0, y0, x1, y1 = region
    u0, u1 = x0 / ATLAS_M03, x1 / ATLAS_M03
    v0, v1 = 1 - y1 / ATLAS_M03, 1 - y0 / ATLAS_M03
    uvs = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
    if au_mur:
        o.boite((0, -0.001, 0), (L, 0.002, H), "papier", 0.0)
        y = -0.0026
        o.plan([(-L / 2, y, -H / 2), (L / 2, y, -H / 2), (L / 2, y, H / 2), (-L / 2, y, H / 2)], uvs, "affiches_m03")
        for x in (-L / 2 + 0.025, L / 2 - 0.025):
            for z in (-H / 2 + 0.025, H / 2 - 0.025):
                o.cylindre((x, -0.005, z), 0.007, 0.004, "fonte", 12, axe="Y")
    else:
        o.boite((0, 0, 0.0006), (L, H, 0.0012), "papier", 0.0)
        z = 0.0014
        o.plan([(-L / 2, -H / 2, z), (L / 2, -H / 2, z), (L / 2, H / 2, z), (-L / 2, H / 2, z)], uvs, "affiches_m03")
    return o


def avis_atelier():
    """Avis de service de l'atelier (notice_workshop), emblème Lune : 0,42 x 0,6 m, au tableau des avis."""
    return _affiche("avis_atelier", 1001, (0, 0, 341, 487), 0.42, 0.6)


def avis_cuisine():
    """Avis de service de la cuisine (notice_kitchen), emblème Soleil, le gag des cuillères comptées deux fois."""
    return _affiche("avis_cuisine", 1002, (341, 0, 682, 487), 0.42, 0.6)


def avis_administration():
    """Avis de service de l'administration (notice_admin), emblème Étoile."""
    return _affiche("avis_administration", 1003, (682, 0, 1023, 487), 0.42, 0.6)


def circulaire_hn01():
    """La circulaire à l'encre noire (circular_HN01), feuille A4 posée à plat sur la table de Pappel :
    Étoile, code HN-01, cadran noir dans un coin, pas de signature."""
    return _affiche("circulaire_hn01", 1004, (0, 512, 362, 1024), 0.21, 0.297, False)


def registre_public():
    """Le registre public des avis (public_registry), ouvert à plat sur la table de Pappel : couverture de
    cuir, deux blocs de pages, la double page de la planche affiches_m03 (« semaine passée » barrée à gauche,
    « ce jour » à droite avec HN-01) et un signet. Origine au milieu du dessous, le haut des pages vers +y."""
    hasard.seed(1005)
    o = Objet("registre_public")
    L, P = 0.44, 0.34
    o.boite((0, 0, 0.002), (L + 0.024, P + 0.018, 0.004), "cuir", 0.0015)
    for cote in (-1, 1):
        o.boite((cote * (L / 4 + 0.001), 0, 0.0095), (L / 2 - 0.004, P - 0.002, 0.011), "papier", 0.001)
    x0, y0, x1, y1 = (362, 512, 1024, 1024)
    u0, u1 = x0 / ATLAS_M03, x1 / ATLAS_M03
    v0, v1 = 1 - y1 / ATLAS_M03, 1 - y0 / ATLAS_M03
    z = 0.0152
    o.plan([(-L / 2, -P / 2, z), (L / 2, -P / 2, z), (L / 2, P / 2, z), (-L / 2, P / 2, z)],
           [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], "affiches_m03")
    o.boite((0.05, -P / 2 - 0.02, 0.0045), (0.01, 0.05, 0.0008), "linge", 0.0)
    return o


OBJETS_LOT10 = [avis_atelier, avis_cuisine, avis_administration, circulaire_hn01, registre_public]


OBJETS_LOT7 = [cadran, montant_cadrans, ventilateur, cadre_photo, carte_poeme, reduit_taupiniere, escalier_taupiniere,
               salle_taupiniere, etabli]


OBJETS = [lit_superpose, casier, caisse, tonneau, table, banc, poele, comptoir, etagere, paquetage, bureau, classeur] + OBJETS_LOT2 + OBJETS_LOT3 + OBJETS_LOT4 + OBJETS_LOT5 + OBJETS_LOT6 + OBJETS_LOT7 + OBJETS_LOT8 + OBJETS_LOT9 + OBJETS_LOT10


def main():
    a = args()
    racine = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    sortie = os.path.abspath(a("--sortie", os.path.join(racine, "assets/objets")))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    creer_materiaux(os.path.join(sortie, "textures"))
    coll = bpy.context.scene.collection
    bilan = []
    x = 0.0
    # --seulement cadran,ventilateur : ne refait que ces objets (fonctions nommées : lots 1, 2, 4, 6, 7, 8, 9 et 10).
    seulement = [n for n in (a("--seulement") or "").split(",") if n]
    for f in OBJETS:
        if seulement and f.__name__ not in seulement:
            continue
        ob = f().finir(coll)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        dims = ob.dimensions
        bilan.append("%-14s %6d triangles  %.2f x %.2f x %.2f m  %d matériaux"
                     % (ob.name, tris, dims.x, dims.y, dims.z, len(ob.data.materials)))
        for o2 in bpy.context.scene.objects:
            o2.select_set(False)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.gltf(filepath=os.path.join(sortie, ob.name + ".gltf"), export_format="GLTF_SEPARATE",
                                  export_texture_dir="textures", use_selection=True, export_apply=True,
                                  export_yup=True, export_materials="EXPORT", export_colors=True)
        ob.location.x = x
        x += dims.x + 0.8
    blend = a("--blend")
    if blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(blend))
        bpy.ops.file.make_paths_relative()
        bpy.ops.wm.save_mainfile()
    print("\n".join(bilan))


main()
