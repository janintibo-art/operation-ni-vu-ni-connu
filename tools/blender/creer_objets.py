"""Modèle les objets du camp C01 dans Blender et les exporte pour Godot (glTF + textures partagées).

Usage (Blender 4.x, avec numpy pour l'exporteur glTF) :
  python3 tools/blender/textures_objets.py assets/objets/textures
  blender -b -P tools/blender/creer_objets.py -- --sortie assets/objets [--blend sources/blender/objets_c01.blend]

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
                  "pierre", "tole", "linge", "cuir"]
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

    def anneau(self, centre, r_ext, r_int, hauteur, mat, segments=24):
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
        self._fusion(bm, mat, Matrix.Translation(Vector(centre)))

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

def lit_superpose():
    o = Objet("lit_superpose")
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


OBJETS = [lit_superpose, casier, caisse, tonneau, table, banc, poele, comptoir, etagere, paquetage, bureau, classeur] + OBJETS_LOT2


def main():
    a = args()
    racine = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    sortie = os.path.abspath(a("--sortie", os.path.join(racine, "assets/objets")))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    creer_materiaux(os.path.join(sortie, "textures"))
    coll = bpy.context.scene.collection
    bilan = []
    x = 0.0
    for f in OBJETS:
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
                                  export_yup=True, export_materials="EXPORT")
        ob.location.x = x
        x += dims.x + 0.8
    blend = a("--blend")
    if blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(blend))
        bpy.ops.file.make_paths_relative()
        bpy.ops.wm.save_mainfile()
    print("\n".join(bilan))


main()
