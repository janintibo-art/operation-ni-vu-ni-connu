"""Fabrique les textures des objets du camp (PBR, raccordables, 1 m de côté = 1024 px).

Usage (Python 3 + numpy + Pillow, hors Blender) :
  python3 tools/blender/textures_objets.py assets/objets/textures

Pour chaque matériau : <nom>_couleur.jpg, <nom>_mr.jpg (vert = rugosité, bleu = métal, norme glTF)
et <nom>_normale.jpg (convention OpenGL, vert vers le haut, comme glTF et Godot).
Tout est calculé ici (bruit filtré par FFT, donc raccordable) : aucune image externe, aucune licence.
"""
import os
import sys

import numpy as np
from PIL import Image

N = 1024


def bruit(graine, sx, sy=None, beta=None):
    """Bruit raccordable : bruit blanc filtré (gaussienne anisotrope, sx/sy en pixels)."""
    sy = sx if sy is None else sy
    r = np.random.default_rng(graine)
    f = np.fft.fft2(r.standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None]
    fx = np.fft.fftfreq(N)[None, :]
    filtre = np.exp(-2 * (np.pi ** 2) * ((fx * sx) ** 2 + (fy * sy) ** 2))
    b = np.real(np.fft.ifft2(f * filtre))
    b -= b.min()
    return b / max(b.max(), 1e-9)


def fbm(graine, base, octaves=4, sy_rapport=1.0):
    total = np.zeros((N, N))
    amp, poids = 1.0, 0.0
    for o in range(octaves):
        s = base / (2 ** o)
        total += amp * bruit(graine + o, s, s * sy_rapport)
        poids += amp
        amp *= 0.5
    return total / poids


def lisse(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def melange(c1, c2, t):
    t = t[..., None]
    return np.array(c1) * (1 - t) + np.array(c2) * t


def normale(hauteur, force):
    gx = (np.roll(hauteur, -1, 1) - np.roll(hauteur, 1, 1)) * force
    gy = (np.roll(hauteur, -1, 0) - np.roll(hauteur, 1, 0)) * force
    n = np.stack([-gx, gy, np.ones_like(hauteur)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return (n * 0.5 + 0.5)


def ecrire(dossier, nom, couleur, rugosite, metal, haut, force):
    os.makedirs(dossier, exist_ok=True)
    c = (np.clip(couleur, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(c).save(os.path.join(dossier, nom + "_couleur.jpg"), quality=90)
    mr = np.zeros((N, N, 3), np.uint8)
    mr[..., 0] = 255
    mr[..., 1] = (np.clip(rugosite, 0, 1) * 255).astype(np.uint8)
    mr[..., 2] = (np.clip(metal, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(mr).save(os.path.join(dossier, nom + "_mr.jpg"), quality=90)
    nn = (normale(haut, force) * 255).astype(np.uint8)
    Image.fromarray(nn).save(os.path.join(dossier, nom + "_normale.jpg"), quality=92)


def bois(graine, clair, sombre, gris, rug):
    """Fil du bois le long de x (u) : veines ondulées, fibres fines, taches d'usure grisées."""
    y = np.arange(N)[:, None] / N * np.ones((1, N))
    ondule = fbm(graine, 160, 3, sy_rapport=0.3) * 1.2 + fbm(graine + 9, 400, 2, sy_rapport=0.25) * 1.5
    veines = np.sin(2 * np.pi * (y * 14 + ondule * 1.3)) * 0.5 + 0.5
    veines = veines ** 2.5
    fibres = bruit(graine + 20, 60, 1.2)
    fibres = np.clip((fibres - fibres.mean()) * 1.2 + 0.5, 0, 1)
    usure = lisse(0.68, 0.9, fbm(graine + 30, 50, 3))
    t = np.clip(veines * 0.8 + fibres * 0.2, 0, 1)
    c = melange(clair, sombre, t)
    c = c * (1 - usure[..., None] * 0.3) + np.array(gris) * usure[..., None] * 0.3
    c *= (0.9 + 0.2 * fbm(graine + 40, 120, 2))[..., None]
    r = rug + 0.08 * fibres - 0.1 * veines + 0.06 * usure
    haut = veines * 0.5 + fibres * 0.6
    return c, r, np.zeros((N, N)), haut


def metal_peint(graine, peinture):
    taches = fbm(graine, 60, 4)
    eclats = lisse(0.74, 0.78, fbm(graine + 5, 14, 4))
    rouille = lisse(0.6, 0.85, fbm(graine + 9, 90, 3)) * (1 - eclats)
    grain = bruit(graine + 12, 1.5)
    c = np.array(peinture) * (0.88 + 0.24 * taches)[..., None]
    c = c * (1 - rouille[..., None] * 0.5) + np.array([0.33, 0.17, 0.08]) * rouille[..., None] * 0.5
    c = c * (1 - eclats[..., None]) + np.array([0.16, 0.16, 0.17]) * eclats[..., None]
    r = 0.55 + 0.15 * taches + 0.2 * rouille - 0.2 * eclats + 0.05 * grain
    m = eclats * 0.9
    haut = (1 - eclats) * 0.6 + grain * 0.1
    return c, r, m, haut


def fonte(graine):
    taches = fbm(graine, 50, 5)
    rouille = lisse(0.62, 0.82, fbm(graine + 3, 70, 4))
    grain = bruit(graine + 6, 1.2)
    c = np.array([0.07, 0.07, 0.075]) * (0.8 + 0.5 * taches)[..., None]
    c = c * (1 - rouille[..., None] * 0.6) + np.array([0.28, 0.13, 0.06]) * rouille[..., None] * 0.6
    r = 0.6 + 0.25 * taches + 0.15 * rouille
    m = 0.85 - 0.6 * rouille
    haut = taches * 0.4 + grain * 0.3 + rouille * 0.3
    return c, r, m, haut


def tissage(graine, a, b, pas=6):
    x = np.arange(N)[None, :] * np.ones((N, 1))
    y = np.arange(N)[:, None] * np.ones((1, N))
    trame = (np.sin(2 * np.pi * x / pas) * np.sin(2 * np.pi * y / pas)) * 0.5 + 0.5
    duvet = fbm(graine, 3, 3)
    nuance = fbm(graine + 2, 100, 3)
    t = np.clip(trame * 0.15 + duvet * 0.85, 0, 1)
    c = melange(a, b, t) * (0.85 + 0.3 * nuance)[..., None]
    return c, 0.92 + 0.06 * duvet, np.zeros((N, N)), trame * 0.25 + duvet * 0.75


def laine(graine):
    return tissage(graine, [0.25, 0.25, 0.18], [0.36, 0.35, 0.26], pas=8)


def toile(graine):
    """Toile à matelas : rayures grises sur fond écru, le long de x."""
    c, r, m, h = tissage(graine, [0.72, 0.69, 0.6], [0.8, 0.77, 0.68], pas=4)
    y = np.arange(N)[:, None] / N * np.ones((1, N))
    bande = (np.mod(y * 12, 1.0) < 0.18) | ((np.mod(y * 12, 1.0) > 0.3) & (np.mod(y * 12, 1.0) < 0.34))
    salete = lisse(0.5, 0.9, fbm(graine + 7, 150, 3))
    c = np.where(bande[..., None], c * np.array([0.45, 0.5, 0.6]), c)
    c *= (1 - 0.25 * salete)[..., None]
    return c, r, m, h


def papier(graine):
    fibres = fbm(graine, 2, 3)
    jauni = fbm(graine + 1, 200, 2)
    c = np.array([0.82, 0.78, 0.64]) * (0.93 + 0.1 * fibres - 0.08 * jauni)[..., None]
    return c, 0.9 + 0.05 * fibres, np.zeros((N, N)), fibres * 0.2


def pierre(graine):
    """Moellons en rangs décalés (25 cm de haut), joints de mortier en creux."""
    x = np.arange(N)[None, :] / N * np.ones((N, 1))
    y = np.arange(N)[:, None] / N * np.ones((1, N))
    deform = (fbm(graine + 3, 60, 3) - 0.5) * 0.04
    y = y + deform
    rang = np.floor(y * 4)
    rg = np.random.default_rng(graine + 4)
    decal = rg.random(4)[rang.astype(int) % 4]
    nb = np.array([2.0, 3.0, 2.0, 3.0])[rang.astype(int) % 4]
    x = x + deform
    col = np.floor(np.mod(x + decal, 1.0) * nb)
    teinte = np.random.default_rng(graine).random((8, 8))[rang.astype(int) % 8, col.astype(int) % 8]
    fy = np.mod(y * 4, 1.0)
    fx = np.mod(np.mod(x + decal, 1.0) * nb, 1.0)
    bord = np.minimum(np.minimum(fy, 1 - fy) * 0.25, np.minimum(fx, 1 - fx) / nb)
    bosse = fbm(graine + 1, 20, 4)
    joint = 1 - lisse(0.006, 0.018, bord + (bosse - 0.5) * 0.01)
    mousse = lisse(0.6, 0.8, fbm(graine + 2, 90, 3))
    c = np.array([0.46, 0.44, 0.4]) * (0.75 + 0.4 * teinte + 0.2 * bosse)[..., None]
    c = c * (1 - mousse[..., None] * 0.35) + np.array([0.25, 0.3, 0.18]) * mousse[..., None] * 0.35
    c = c * (1 - joint[..., None]) + np.array([0.33, 0.31, 0.28]) * joint[..., None]
    haut = (1 - joint) * (0.6 + 0.4 * bosse)
    return c, 0.88 + 0.1 * bosse, np.zeros((N, N)), haut


def tole(graine):
    """Tôle galvanisée / aluminium terni (gamelles, abat-jour, gouttières)."""
    paillettes = bruit(graine, 6)
    taches = fbm(graine + 1, 80, 3)
    c = np.array([0.55, 0.57, 0.58]) * (0.8 + 0.25 * paillettes + 0.15 * taches)[..., None]
    return c, 0.4 + 0.25 * taches, 0.9 - 0.2 * taches, paillettes * 0.2


def linge(graine):
    return tissage(graine, [0.78, 0.76, 0.7], [0.86, 0.84, 0.78], pas=4)


def cuir(graine):
    grain = fbm(graine, 3, 3)
    use = lisse(0.55, 0.85, fbm(graine + 1, 60, 3))
    c = np.array([0.3, 0.17, 0.09]) * (0.85 + 0.3 * grain)[..., None]
    c = c * (1 - use[..., None] * 0.4) + np.array([0.45, 0.32, 0.2]) * use[..., None] * 0.4
    return c, 0.6 + 0.2 * grain + 0.1 * use, np.zeros((N, N)), grain


def bitume(graine):
    """Carton bitumé en lés de 90 cm (bandes le long de x), recouvrements en relief, poussière."""
    y = np.arange(N)[:, None] / N * np.ones((1, N))
    pos = np.mod(y / 0.25, 1.0)
    recouvrement = lisse(0.0, 0.04, pos) * 0.6 + 0.4
    grain = bruit(graine, 1.5)
    poussiere = lisse(0.45, 0.85, fbm(graine + 1, 70, 4))
    c = np.array([0.1, 0.1, 0.1]) * (0.8 + 0.4 * grain)[..., None]
    c = c * (1 - poussiere[..., None] * 0.5) + np.array([0.32, 0.3, 0.27]) * poussiere[..., None] * 0.5
    c *= (0.85 + 0.15 * recouvrement)[..., None]
    return c, 0.75 + 0.15 * grain + 0.1 * poussiere, np.zeros((N, N)), recouvrement * 0.8 + grain * 0.2


def verre(graine):
    traces = fbm(graine, 40, 4)
    c = np.array([0.2, 0.24, 0.26]) * (0.9 + 0.2 * traces)[..., None]
    return c, 0.05 + 0.25 * lisse(0.5, 0.9, traces), np.zeros((N, N)), traces * 0.02


def aiguilles(graine):
    """Rameaux de sapin : touffes d'aiguilles sombres, reflets plus clairs au bout des branches."""
    fines = bruit(graine, 1.2, 4.0)
    touffes = fbm(graine + 1, 12, 3)
    pointes = lisse(0.6, 0.85, fbm(graine + 2, 30, 3))
    t = np.clip(fines * 0.5 + touffes * 0.5, 0, 1)
    c = melange([0.07, 0.13, 0.08], [0.17, 0.26, 0.15], t)
    c = c * (1 - pointes[..., None] * 0.3) + np.array([0.28, 0.36, 0.18]) * pointes[..., None] * 0.3
    return c, 0.85 + 0.1 * fines, np.zeros((N, N)), touffes * 0.7 + fines * 0.3


def ecorce(graine):
    """Écorce à sillons verticaux (le long de x, donc de la hauteur du tronc)."""
    sillons = bruit(graine, 50, 4)
    sillons = lisse(0.35, 0.65, sillons)
    plaques = fbm(graine + 1, 10, 3)
    c = melange([0.13, 0.09, 0.07], [0.36, 0.28, 0.21], np.clip(sillons * 0.7 + plaques * 0.3, 0, 1))
    return c, 0.9 + 0.08 * plaques, np.zeros((N, N)), sillons * 0.8 + plaques * 0.2


def roche(graine):
    masse = fbm(graine, 60, 5)
    fissures = lisse(0.48, 0.5, bruit(graine + 1, 25)) * (1 - lisse(0.5, 0.52, bruit(graine + 1, 25)))
    lichen = lisse(0.62, 0.78, fbm(graine + 2, 30, 4))
    c = np.array([0.42, 0.41, 0.39]) * (0.7 + 0.5 * masse)[..., None]
    c = c * (1 - lichen[..., None] * 0.5) + np.array([0.5, 0.52, 0.32]) * lichen[..., None] * 0.5
    c *= (1 - fissures * 0.2)[..., None]
    return c, 0.8 + 0.15 * masse, np.zeros((N, N)), masse - fissures * 0.3


def terre(graine):
    mottes = fbm(graine, 8, 4)
    cailloux = lisse(0.8, 0.85, bruit(graine + 1, 3))
    humide = fbm(graine + 2, 80, 3)
    c = np.array([0.2, 0.14, 0.09]) * (0.7 + 0.5 * mottes - 0.2 * humide)[..., None]
    c = c * (1 - cailloux[..., None]) + np.array([0.45, 0.42, 0.38]) * cailloux[..., None]
    return c, 0.95 - 0.15 * humide, np.zeros((N, N)), mottes + cailloux * 0.5


def feuilles(graine):
    """Feuillage de potager (chou, poireau) : vert tendre, nervures claires le long de x."""
    y = np.arange(N)[:, None] / N * np.ones((1, N))
    nervures = lisse(0.9, 1.0, np.abs(np.sin(2 * np.pi * (y * 10 + fbm(graine, 80, 2) * 0.8))))
    nuance = fbm(graine + 1, 40, 3)
    c = melange([0.22, 0.38, 0.2], [0.42, 0.55, 0.32], nuance)
    c = c * (1 - nervures[..., None] * 0.4) + np.array([0.7, 0.78, 0.6]) * nervures[..., None] * 0.4
    return c, 0.55 + 0.2 * nuance, np.zeros((N, N)), nervures * 0.5 + nuance * 0.3


# --- Lot 6 : sol du camp et de la vallée (vus de haut, 1 m = 1024 px) --------

def cailloux(graine, nombre, r_min, r_max):
    """Galets posés au hasard (raccordables) : renvoie (hauteur 0-1, teinte par galet 0-1, masque)."""
    rg = np.random.default_rng(graine)
    haut = np.zeros((N, N))
    teinte = np.zeros((N, N))
    for _ in range(nombre):
        r = rg.uniform(r_min, r_max)
        cx, cy = rg.uniform(0, N, 2)
        e = rg.uniform(0.6, 1.0)
        a = rg.uniform(0, np.pi)
        k = int(r) + 2
        xs = (np.arange(int(cx) - k, int(cx) + k + 1)) % N
        ys = (np.arange(int(cy) - k, int(cy) + k + 1)) % N
        dx = np.arange(int(cx) - k, int(cx) + k + 1)[None, :] - cx
        dy = np.arange(int(cy) - k, int(cy) + k + 1)[:, None] - cy
        u = (dx * np.cos(a) + dy * np.sin(a)) / r
        v = (-dx * np.sin(a) + dy * np.cos(a)) / (r * e)
        d = np.clip(1 - (u * u + v * v), 0, 1)
        dome = np.sqrt(d)
        bloc = haut[np.ix_(ys, xs)]
        plus = dome > bloc
        haut[np.ix_(ys, xs)] = np.where(plus, dome, bloc)
        t = teinte[np.ix_(ys, xs)]
        teinte[np.ix_(ys, xs)] = np.where(plus & (d > 0), rg.random(), t)
    return haut, teinte, lisse(0.0, 0.15, haut)


def herbe(graine):
    """Herbe rase de montagne : brins fins, touffes, plaques sèches, un peu de terre qui perce."""
    brins = bruit(graine, 1.0)
    touffes = fbm(graine + 1, 14, 4)
    seche = lisse(0.45, 0.75, fbm(graine + 2, 30, 4)) * 0.6 + lisse(0.72, 0.9, bruit(graine + 4, 1.5)) * 0.4
    terre_nue = lisse(0.72, 0.84, fbm(graine + 3, 30, 4))
    t = np.clip(brins * 0.55 + touffes * 0.45, 0, 1)
    c = melange([0.15, 0.19, 0.09], [0.34, 0.38, 0.2], t)
    c = c * (1 - seche[..., None] * 0.55) + np.array([0.46, 0.43, 0.27]) * (0.75 + 0.4 * brins)[..., None] * seche[..., None] * 0.55
    c = c * (1 - terre_nue[..., None]) + np.array([0.27, 0.21, 0.14]) * (0.8 + 0.3 * touffes)[..., None] * terre_nue[..., None]
    haut = brins * 0.6 + touffes * 0.4 - terre_nue * 0.5
    return c, 0.9 + 0.08 * brins, np.zeros((N, N)), haut


def terre_battue(graine):
    """Terre battue du camp : tassée, gravillons épars, fissures fines, poussière plus claire."""
    grain = bruit(graine, 1.3)
    nuage = fbm(graine + 1, 90, 4)
    fissure = 1 - lisse(0.0, 0.012, np.abs(fbm(graine + 2, 50, 3) - 0.5))
    fissure *= lisse(0.55, 0.7, fbm(graine + 3, 200, 2)) * 0.5
    g, teinte, masque = cailloux(graine + 4, 900, 2.5, 7.0)
    c = np.array([0.4, 0.33, 0.24]) * (0.8 + 0.3 * nuage + 0.12 * grain)[..., None]
    pierre = melange([0.36, 0.33, 0.3], [0.58, 0.54, 0.48], teinte) * (0.75 + 0.35 * g)[..., None]
    c = c * (1 - masque[..., None]) + pierre * masque[..., None]
    c *= (1 - fissure * 0.45)[..., None]
    haut = grain * 0.25 + nuage * 0.2 + g * 0.6 - fissure * 0.4
    return c, 0.93 - 0.1 * masque, np.zeros((N, N)), haut


def gravier(graine):
    """Gravier des allées et de la route : galets serrés, terre fine dans les creux."""
    g, teinte, masque = cailloux(graine, 3200, 5.0, 14.0)
    fin = bruit(graine + 1, 1.2)
    nuage = fbm(graine + 2, 120, 3)
    fond = np.array([0.31, 0.27, 0.21]) * (0.8 + 0.3 * fin)[..., None]
    pierre = melange([0.33, 0.29, 0.24], [0.55, 0.5, 0.43], teinte) * (0.65 + 0.4 * g)[..., None]
    c = fond * (1 - masque[..., None]) + pierre * masque[..., None]
    c *= (0.88 + 0.2 * nuage)[..., None]
    return c, 0.85 - 0.08 * masque * g, np.zeros((N, N)), g * 0.8 + fin * 0.2


def boue(graine):
    """Boue humide au bord des flaques et dans les ornières : sombre, luisante par endroits."""
    mottes = fbm(graine, 10, 4)
    mouille = lisse(0.4, 0.7, fbm(graine + 1, 60, 3))
    traces = lisse(0.55, 0.7, fbm(graine + 2, 25, 3, sy_rapport=4.0))
    c = np.array([0.22, 0.17, 0.12]) * (0.75 + 0.4 * mottes - 0.25 * mouille)[..., None]
    rug = 0.85 - 0.55 * mouille + 0.05 * mottes
    return c, rug, np.zeros((N, N)), mottes * 0.7 - traces * 0.4


def photo_cantine(graine):
    """Photo sépia de la cantine (P02), plaquée en entier sur la photo encadrée (UV 0-1, pas raccordable).
    Au mur, de gauche à droite : une tasse, une plume, une clé. Devant, une longue table et des convives."""
    from PIL import ImageDraw, ImageFilter
    im = Image.new("L", (N, N), 150)
    d = ImageDraw.Draw(im)
    for y in range(N):
        d.line([(0, y), (N, y)], fill=int(176 - 30 * y / N))
    # Lambris bas, plinthe, plancher.
    d.rectangle([0, 600, N, 720], fill=112)
    for x in range(0, N, 46):
        d.line([(x, 600), (x, 720)], fill=92, width=3)
    d.rectangle([0, 592, N, 604], fill=88)
    d.rectangle([0, 720, N, N], fill=72)
    # Lampe suspendue au centre.
    d.line([(512, 0), (512, 70)], fill=60, width=4)
    d.polygon([(470, 110), (554, 110), (530, 70), (494, 70)], fill=70)
    d.ellipse([500, 104, 524, 124], fill=235)
    # Trois plaques peintes : tasse, plume, clé.
    for cx in (210, 512, 814):
        d.rectangle([cx - 118, 168, cx + 118, 424], fill=60)
        d.rectangle([cx - 108, 178, cx + 108, 414], fill=218)
        d.line([(cx, 150), (cx - 40, 168)], fill=70, width=3)
        d.line([(cx, 150), (cx + 40, 168)], fill=70, width=3)
        d.ellipse([cx - 6, 144, cx + 6, 156], fill=70)
    cx, cy = 210, 300
    d.polygon([(cx - 62, cy - 40), (cx + 50, cy - 40), (cx + 38, cy + 46), (cx - 50, cy + 46)], fill=42)
    d.ellipse([cx - 64, cy - 52, cx + 52, cy - 28], fill=42)
    d.ellipse([cx - 56, cy - 48, cx + 44, cy - 32], fill=150)
    d.ellipse([cx + 32, cy - 26, cx + 86, cy + 30], outline=42, width=14)
    d.ellipse([cx - 86, cy + 40, cx + 74, cy + 70], fill=42)
    for dx in (-24, 8):
        d.line([(cx + dx, cy - 64), (cx + dx + 10, cy - 84), (cx + dx, cy - 104)], fill=42, width=7)
    cx, cy = 512, 296
    plume = [(cx + 70, cy - 98), (cx + 46, cy - 40), (cx + 8, cy + 20), (cx - 40, cy + 68), (cx - 34, cy + 30),
             (cx - 8, cy - 26), (cx + 30, cy - 76)]
    d.polygon(plume, fill=42)
    d.line([(cx + 72, cy - 102), (cx - 66, cy + 104)], fill=30, width=6)
    for t in range(6):
        x0 = cx + 52 - t * 18
        y0 = cy - 70 + t * 26
        d.line([(x0, y0), (x0 - 26, y0 - 6)], fill=200, width=3)
    cx, cy = 814, 300
    d.ellipse([cx - 44, cy - 104, cx + 44, cy - 16], outline=42, width=18)
    d.rectangle([cx - 9, cy - 20, cx + 9, cy + 98], fill=42)
    d.rectangle([cx + 9, cy + 54, cx + 48, cy + 70], fill=42)
    d.rectangle([cx + 9, cy + 80, cx + 40, cy + 96], fill=42)
    # Longue table et convives (flous, comme pris sur le vif).
    convives = Image.new("L", (N, N), 0)
    dc = ImageDraw.Draw(convives)
    r = np.random.default_rng(graine)
    for i, x in enumerate((90, 250, 400, 610, 760, 930)):
        h = int(r.integers(-18, 18))
        dc.rounded_rectangle([x - 62, 640 + h, x + 62, 860], radius=40, fill=1)
        dc.ellipse([x - 34, 572 + h, x + 34, 650 + h], fill=1)
    masque = convives.filter(ImageFilter.GaussianBlur(4))
    im = Image.composite(Image.new("L", (N, N), 58), im, masque.point(lambda v: min(255, v * 255)))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 760, N, 800], fill=150)
    d.rectangle([0, 800, N, 816], fill=96)
    for x in (120, 500, 900):
        d.rectangle([x, 816, x + 26, N], fill=80)
    for x in (180, 330, 560, 700, 860):
        d.ellipse([x - 30, 752, x + 30, 772], fill=190)
    im = im.filter(ImageFilter.GaussianBlur(1.6))
    g = np.asarray(im, np.float64) / 255.0
    # Tirage ancien : sépia, vignettage, grain, rayures, bord blanc jauni.
    yy, xx = np.mgrid[0:N, 0:N] / (N - 1) - 0.5
    g *= 1.0 - 0.9 * (xx ** 2 + yy ** 2) ** 1.4
    g += (bruit(graine + 1, 1.0) - 0.5) * 0.12 + (fbm(graine + 2, 90, 3) - 0.5) * 0.12
    for _ in range(14):
        x0 = int(r.integers(0, N))
        g[:, max(0, x0 - 1):x0 + 1] += 0.06 * r.random()
    g = np.clip(g, 0, 1)
    c = np.stack([g * 1.02 + 0.05, g * 0.86 + 0.04, g * 0.62 + 0.03], -1)
    bord = 26
    c[:bord, :] = c[-bord:, :] = c[:, :bord] = c[:, -bord:] = np.array([0.86, 0.81, 0.68])
    rug = np.full((N, N), 0.42)
    rug[:bord, :] = rug[-bord:, :] = rug[:, :bord] = rug[:, -bord:] = 0.8
    return np.clip(c, 0, 1), rug, np.zeros((N, N)), bruit(graine + 3, 2.0) * 0.2


def liege(graine):
    """Panneau de liège (tableau des missions) : granulés clairs et sombres, raccordable."""
    grains = bruit(graine, 1.2)
    gros = bruit(graine + 1, 3.5)
    t = lisse(0.45, 0.75, grains * 0.6 + gros * 0.4)
    c = melange([0.66, 0.48, 0.3], [0.42, 0.27, 0.15], t)
    sombres = lisse(0.8, 0.9, bruit(graine + 2, 1.6))
    c = c * (1 - 0.45 * sombres[..., None])
    c *= (0.94 + 0.12 * fbm(graine + 3, 120, 2))[..., None]
    h = 0.6 * grains + 0.4 * gros - 0.3 * sombres
    return np.clip(c, 0, 1), 0.92 - 0.06 * grains, np.zeros((N, N)), h


def _police(noms, taille):
    from PIL import ImageFont
    for n in noms:
        for dossier in ("/usr/share/fonts/truetype/dejavu", "/usr/share/fonts/truetype/freefont",
                        "/usr/share/fonts/truetype/liberation"):
            try:
                return ImageFont.truetype(os.path.join(dossier, n), taille)
            except OSError:
                pass
    return ImageFont.load_default()


def plan_taupiniere(graine):
    """Plan dessiné à la main de la Taupinière, vu de dessus (nord en haut), sur papier jauni.
    Seules les 768 premières lignes servent (feuille 0,8 x 0,6 m) : voir plan_taupiniere() dans
    creer_objets.py. Repères en mètres du camp : x vers l'est, z vers le sud."""
    from PIL import ImageDraw, ImageFilter
    H = 768
    encre = Image.new("L", (N, N), 0)
    crayon = Image.new("L", (N, N), 0)
    rouge = Image.new("L", (N, N), 0)
    de, dc, dr = ImageDraw.Draw(encre), ImageDraw.Draw(crayon), ImageDraw.Draw(rouge)
    r = np.random.default_rng(graine)
    k, x0, z0 = 36.0, 196.0, 152.0

    def pt(x, z):
        return (x0 + (x + 25.0) * k, z0 + (z + 2.5) * k)

    def trait(d, a, b, w=4, tirets=0.0):
        (xa, ya), (xb, yb) = pt(*a), pt(*b)
        n = max(2, int(np.hypot(xb - xa, yb - ya) / 6))
        pts = []
        for i in range(n + 1):
            t = i / n
            pts.append((xa + (xb - xa) * t + r.normal(0, 0.7), ya + (yb - ya) * t + r.normal(0, 0.7)))
        if tirets <= 0:
            d.line(pts, fill=255, width=w, joint="curve")
            return
        pas = max(1, int(tirets / 6))
        for i in range(0, len(pts) - 1, 2 * pas):
            d.line(pts[i:i + pas + 1], fill=255, width=w)

    def rect(d, xa, za, xb, zb, w=4, tirets=0.0):
        for a, b in (((xa, za), (xb, za)), ((xb, za), (xb, zb)), ((xb, zb), (xa, zb)), ((xa, zb), (xa, za))):
            trait(d, a, b, w, tirets)

    def texte(d, x, z, t, police, centre=True):
        px, pz = pt(x, z)
        if centre:
            l, h0, rr, b = d.textbbox((0, 0), t, font=police)
            px -= (rr - l) / 2
            pz -= (b - h0) / 2
        d.text((px, pz), t, fill=255, font=police)

    titre = _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 58)
    sous = _police(["DejaVuSerif-Italic.ttf", "FreeSerifItalic.ttf"], 26)
    grand = _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 27)
    petit = _police(["DejaVuSerif-Italic.ttf", "FreeSerifItalic.ttf"], 23)
    de.text((512 - de.textlength("LA TAUPINIÈRE", font=titre) / 2, 22), "LA TAUPINIÈRE", fill=255, font=titre)
    t = "plan de service, à ne pas égarer"
    de.text((512 - de.textlength(t, font=sous) / 2, 90), t, fill=255, font=sous)
    # Surface : baraquements 6 et 7 (traits pleins), porte du B6 à l'est.
    trait(de, (-24, -1.5), (-8, -1.5), 5)
    trait(de, (-24, -1.5), (-24, 5.5), 5)
    trait(de, (-24, 5.5), (-8, 5.5), 5)
    trait(de, (-8, -1.5), (-8, 1.4), 5)
    trait(de, (-8, 2.6), (-8, 5.5), 5)
    texte(de, -15.0, 0.2, "BARAQUEMENT 6", grand)
    for i in range(4):
        for zz in (-0.9, 4.2):
            rect(de, -20.5 + i * 3.0, zz, -18.5 + i * 3.0, zz + 0.9, 2)
    trait(de, (-24, 10.5), (-8, 10.5), 5)
    trait(de, (-24, 10.5), (-24, 13.6), 5)
    trait(de, (-8, 10.5), (-8, 13.6), 5)
    texte(de, -10.2, 11.6, "BARAQ. 7", grand)
    # Réduit et étagère pivotante.
    trait(de, (-24, 1.14), (-21.4, 1.14), 3)
    trait(de, (-21.4, 1.14), (-21.4, 1.4), 3)
    trait(de, (-21.4, 2.92), (-21.4, 5.5), 3)
    rect(de, -21.35, 1.4, -20.9, 2.85, 3)
    dc.arc([pt(-21.4, 1.4)[0] - 1.45 * k, pt(-21.4, 1.4)[1] - 1.45 * k, pt(-21.4, 1.4)[0] + 1.45 * k,
            pt(-21.4, 1.4)[1] + 1.45 * k], 0, 90, fill=255, width=3)
    texte(dc, -20.0, 3.6, "étagère", petit)
    # Souterrain (tirets) : escalier, salle commune, échelle de service.
    rect(de, -23.65, 2.95, -22.35, 6.86, 4, 14)
    for i in range(1, 16):
        trait(de, (-23.55, 2.95 + i * 0.244), (-22.45, 2.95 + i * 0.244), 2)
    trait(dr, (-23.0, 3.4), (-23.0, 6.3), 3)
    trait(dr, (-23.0, 6.3), (-23.25, 5.9), 3)
    trait(dr, (-23.0, 6.3), (-22.75, 5.9), 3)
    rect(de, -23.65, 6.86, -13.65, 12.86, 5, 16)
    moyen = _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 24)
    texte(de, -20.0, 9.25, "SALLE", moyen)
    texte(de, -20.0, 9.95, "COMMUNE", moyen)
    rect(de, -17.2, 9.1, -14.8, 10.1, 2)
    rect(de, -19.55, 12.1, -17.75, 12.8, 2)
    texte(dc, -22.3, 12.0, "Boulon", petit, False)
    rect(de, -23.6, 8.1, -22.8, 10.3, 2)
    rect(de, -17.5, 6.86, -16.7, 7.66, 3)
    trait(de, (-17.5, 6.86), (-16.7, 7.66), 2)
    trait(de, (-16.7, 6.86), (-17.5, 7.66), 2)
    # Corde à linge entre les baraquements, la trappe juste au-dessus de l'échelle.
    trait(dc, (-20.05, 8.2), (-11.95, 8.2), 2)
    for i in range(7):
        xx = -19.4 + i * 1.1
        dc.polygon([pt(xx, 8.2), pt(xx + 0.5, 8.2), pt(xx + 0.25, 8.75)], outline=255)
    texte(dc, -11.0, 8.95, "corde à linge", petit)
    c0 = pt(-17.1, 7.26)
    dr.ellipse([c0[0] - 34, c0[1] - 34, c0[0] + 34, c0[1] + 34], outline=255, width=4)
    trait(dr, (-16.2, 6.8), (-13.0, 6.2), 3)
    texte(dr, -10.6, 6.15, "sortie de service", petit)
    texte(dc, -29.6, 5.6, "la 7e marche", petit, False)
    texte(dc, -29.6, 6.3, "grince !", petit, False)
    trait(dc, (-25.7, 5.95), (-23.8, 4.75), 2)
    # Rose des vents.
    cx, cy = 900, 210
    de.polygon([(cx, cy - 58), (cx - 14, cy), (cx + 14, cy)], fill=255)
    de.line([(cx, cy), (cx, cy + 40)], fill=255, width=4)
    de.text((cx - 12, cy - 100), "N", fill=255, font=grand)
    # Mise en couleur : encre bleu-noir, crayon gris, crayon rouge, sur papier jauni taché.
    encre = np.asarray(encre.filter(ImageFilter.GaussianBlur(0.8)), np.float64) / 255.0
    crayon = np.asarray(crayon.filter(ImageFilter.GaussianBlur(0.9)), np.float64) / 255.0
    rouge = np.asarray(rouge.filter(ImageFilter.GaussianBlur(0.9)), np.float64) / 255.0
    fibres = fbm(graine + 1, 2, 3)
    taches = lisse(0.62, 0.8, fbm(graine + 2, 140, 3))
    c = np.array([0.86, 0.81, 0.66]) * (0.95 + 0.07 * fibres - 0.12 * taches)[..., None]
    yy, xx = np.mgrid[0:N, 0:N]
    bordure = np.minimum(np.minimum(xx, N - 1 - xx), np.minimum(yy, H - 1 - yy)) / 60.0
    c *= (0.86 + 0.14 * np.clip(bordure, 0, 1))[..., None]
    grain = 0.75 + 0.25 * bruit(graine + 3, 1.0)
    c = melange(c, [0.12, 0.15, 0.27], encre * 0.95)
    c = melange(c, [0.42, 0.41, 0.4], crayon * 0.8 * grain)
    c = melange(c, [0.62, 0.12, 0.08], rouge * 0.85 * grain)
    c[H:, :] = np.array([0.8, 0.76, 0.62])
    h = fibres * 0.2 + encre * 0.05
    return np.clip(c, 0, 1), 0.86 - 0.08 * encre, np.zeros((N, N)), h


def affiches_m03(graine):
    """Planche des papiers imprimés de M03 (atlas 1024 px, origine en haut à gauche) :
    trois avis de service 341 x 487 px (feuilles 0,42 x 0,6 m) en haut, de gauche à droite atelier (Lune),
    cuisine (Soleil), administration (Étoile) ; en bas à gauche la circulaire HN-01, 362 x 512 px
    (feuille A4 0,21 x 0,297 m), tout à l'encre noire ; en bas à droite la double page du registre
    public des avis, 662 x 512 px. Régions reprises dans creer_objets.py (_affiche)."""
    from PIL import ImageDraw, ImageFilter
    encre = Image.new("L", (N, N), 0)
    rouge = Image.new("L", (N, N), 0)
    plume = Image.new("L", (N, N), 0)
    de, dr, dp = ImageDraw.Draw(encre), ImageDraw.Draw(rouge), ImageDraw.Draw(plume)
    r = np.random.default_rng(graine)
    titre = _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 27)
    service = _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 34)
    machine = _police(["DejaVuSansMono.ttf", "FreeMono.ttf"], 17)
    signe = _police(["DejaVuSerif-Italic.ttf", "FreeSerifItalic.ttf"], 18)

    def centre(d, x0, x1, y, t, police):
        d.text(((x0 + x1) / 2 - d.textlength(t, font=police) / 2, y), t, fill=255, font=police)

    def soleil(d, cx, cy, ray):
        d.ellipse([cx - ray * 0.48, cy - ray * 0.48, cx + ray * 0.48, cy + ray * 0.48], fill=255)
        for i in range(12):
            a = 2 * np.pi * i / 12
            b = np.pi / 12 * 0.55
            d.polygon([(cx + ray * np.cos(a), cy + ray * np.sin(a)),
                       (cx + ray * 0.6 * np.cos(a - b), cy + ray * 0.6 * np.sin(a - b)),
                       (cx + ray * 0.6 * np.cos(a + b), cy + ray * 0.6 * np.sin(a + b))], fill=255)

    def lune(d, cx, cy, ray):
        d.ellipse([cx - ray, cy - ray, cx + ray, cy + ray], fill=255)
        d.ellipse([cx - ray * 0.55, cy - ray * 1.05, cx + ray * 1.35, cy + ray * 0.85], fill=0)

    def etoile(d, cx, cy, ray):
        pts = []
        for i in range(10):
            a = -np.pi / 2 + np.pi * i / 5
            rr = ray if i % 2 == 0 else ray * 0.4
            pts.append((cx + rr * np.cos(a), cy + rr * np.sin(a)))
        d.polygon(pts, fill=255)

    def cadran_noir(d, cx, cy, ray):
        d.ellipse([cx - ray, cy - ray, cx + ray, cy + ray], fill=255)
        for i in range(12):
            a = 2 * np.pi * i / 12
            d.line([(cx + ray * 0.68 * np.cos(a), cy + ray * 0.68 * np.sin(a)),
                    (cx + ray * 0.86 * np.cos(a), cy + ray * 0.86 * np.sin(a))], fill=0, width=3)
        d.line([(cx, cy), (cx + ray * 0.5 * np.cos(-1.1), cy + ray * 0.5 * np.sin(-1.1))], fill=0, width=4)
        d.line([(cx, cy), (cx + ray * 0.62 * np.cos(2.5), cy + ray * 0.62 * np.sin(2.5))], fill=0, width=3)

    def tampon(cx, y, t):
        police = _police(["DejaVuSans-Bold.ttf", "FreeSansBold.ttf"], 15)
        w = dr.textlength(t, font=police)
        dr.rectangle([cx - w / 2 - 8, y - 4, cx + w / 2 + 8, y + 22], outline=255, width=3)
        dr.text((cx - w / 2, y), t, fill=255, font=police)

    # Les trois avis : emblème au tampon rouge, en-tête imprimé, texte tapé à la machine.
    avis = [("ATELIER", lune, ["À compter de ce jour,", "l'atelier ferme à la", "tombée de la nuit.", "",
                                "Outils rendus avant", "l'appel du soir.", "", "", "", ""], "Le chef d'atelier"),
            ("CUISINE", soleil, ["À compter de ce jour,", "soupe servie à 11 h 30.", "", "Les cuillères sont",
                                 "comptées deux fois :", "à la distribution", "et au retour.",
                                 "Si les comptes diffèrent,", "un troisième compte", "les départage."],
             "Le chef de cuisine"),
            ("ADMINISTRATION", etoile, ["À compter de ce jour,", "appel du matin à 6 h 15.", "",
                                        "Rondes de la cour :", "trois gardes au lieu", "de deux.", "", "", "", ""],
             "Par ordre.")]
    for k, (nom, embleme, lignes, fin) in enumerate(avis):
        x0, x1 = 341 * k, 341 * (k + 1)
        embleme(dr, (x0 + x1) / 2, 62, 40)
        centre(de, x0, x1, 112, "AVIS DE SERVICE", titre)
        police = service if nom != "ADMINISTRATION" else _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 25)
        centre(de, x0, x1, 146 if nom != "ADMINISTRATION" else 151, nom, police)
        de.line([(x0 + 40, 192), (x1 - 40, 192)], fill=255, width=2)
        y = 206
        for t in lignes:
            de.text((x0 + 34 + r.normal(0, 0.4), y + r.normal(0, 0.4)), t, fill=255, font=machine)
            y += 22
        de.text((x1 - 34 - de.textlength(fin, font=signe), 440), fin, fill=255, font=signe)
        tampon(x0 + 58, 438, "VU")

    # La circulaire HN-01 : tout à l'encre noire, sans signature, un cadran noir dans un coin.
    x0, x1, y0 = 0, 362, 512
    centre(de, x0, x1, y0 + 26, "CIRCULAIRE", _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 34))
    etoile(de, x0 + 92, y0 + 128, 38)
    de.text((x0 + 150, y0 + 96), "HN-01", fill=255, font=_police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 52))
    de.line([(x0 + 36, y0 + 186), (x1 - 36, y0 + 186)], fill=255, width=3)
    corps = _police(["DejaVuSerif.ttf", "FreeSerif.ttf"], 21)
    y = y0 + 206
    for t in ["À compter de ce jour,", "le service du camp", "est modifié :", "", "  appel avancé,", "  rondes renforcées."]:
        de.text((x0 + 40, y), t, fill=255, font=corps)
        y += 30
    de.text((x0 + 40, y0 + 412), "Diffusion restreinte.", fill=255, font=_police(["DejaVuSerif-Italic.ttf", "FreeSerifItalic.ttf"], 19))
    cadran_noir(de, x1 - 62, y0 + 448, 34)

    # Le registre public des avis (double page) : lignes, en-têtes imprimés, écritures à la plume.
    x0, x1, y0 = 362, 1024, 512
    milieu = (x0 + x1) // 2
    entete = _police(["DejaVuSerif-Bold.ttf", "FreeSerifBold.ttf"], 22)
    petit = _police(["DejaVuSerif.ttf", "FreeSerif.ttf"], 14)
    main = _police(["DejaVuSerif-Italic.ttf", "FreeSerifItalic.ttf"], 19)
    centre(de, x0, milieu, y0 + 22, "REGISTRE PUBLIC", entete)
    centre(de, milieu, x1, y0 + 22, "DES AVIS", entete)
    for xa, xb in ((x0 + 22, milieu - 14), (milieu + 14, x1 - 22)):
        de.text((xa + 4, y0 + 62), "N°", fill=255, font=petit)
        de.text((xa + 80, y0 + 62), "Emblème · Service · Objet", fill=255, font=petit)
        for i in range(12):
            yy = y0 + 84 + i * 34
            de.line([(xa, yy), (xb, yy)], fill=150, width=1)
        de.line([(xa + 72, y0 + 60), (xa + 72, y0 + 84 + 11 * 34)], fill=150, width=1)
    anciens = [("SL-02", "Soleil · Cuisine", "pain du dimanche"), ("LN-06", "Lune · Atelier", "graisse des scies"),
               ("HN-00", "Étoile · Administration", "tampons neufs")]
    nouveaux = [("LN-07", "Lune · Atelier", "fermeture à la nuit"), ("SL-03", "Soleil · Cuisine", "soupe, cuillères"),
                ("HN-01", "Étoile · Administration", "appel, rondes")]
    for page, (xa, entrees, barre) in enumerate(((x0 + 22, anciens, True), (milieu + 14, nouveaux, False))):
        y = y0 + 96
        for code, qui, objet in entrees:
            dp.text((xa + 4, y), code, fill=255, font=main)
            dp.text((xa + 80, y), qui, fill=255, font=main)
            dp.text((xa + 96, y + 34), objet, fill=255, font=main)
            if barre:
                dp.line([(xa, y + 12), (xa + 300, y + 16)], fill=255, width=2)
            y += 102
        dp.text((xa + 150 if page else xa + 120, y0 + 470), "ce jour" if page else "semaine passée", fill=255, font=main)

    # Mise en couleur : papier crème taché, encre noire, tampon rouge, plume bleu-noir.
    encre = np.asarray(encre.filter(ImageFilter.GaussianBlur(0.7)), np.float64) / 255.0
    rouge = np.asarray(rouge.filter(ImageFilter.GaussianBlur(0.9)), np.float64) / 255.0
    plume = np.asarray(plume.filter(ImageFilter.GaussianBlur(0.8)), np.float64) / 255.0
    fibres = fbm(graine + 1, 2, 3)
    taches = lisse(0.64, 0.82, fbm(graine + 2, 140, 3))
    c = np.array([0.87, 0.83, 0.7]) * (0.95 + 0.07 * fibres - 0.1 * taches)[..., None]
    yy, xx = np.mgrid[0:N, 0:N]
    for xa, xb, ya, yb in ((0, 341, 0, 487), (341, 682, 0, 487), (682, 1023, 0, 487), (0, 362, 512, 1024),
                           (362, 1024, 512, 1024)):
        dedans = (xx >= xa) & (xx < xb) & (yy >= ya) & (yy < yb)
        bord = np.minimum(np.minimum(xx - xa, xb - 1 - xx), np.minimum(yy - ya, yb - 1 - yy)) / 40.0
        c[dedans] *= (0.88 + 0.12 * np.clip(bord, 0, 1))[dedans][..., None]
    pli = np.exp(-((xx - 693) / 10.0) ** 2) * (yy >= 512)
    c *= (1 - 0.25 * pli)[..., None]
    grain = 0.78 + 0.22 * bruit(graine + 3, 1.0)
    c = melange(c, [0.07, 0.07, 0.08], encre * 0.96)
    c = melange(c, [0.66, 0.13, 0.1], rouge * 0.88 * grain)
    c = melange(c, [0.12, 0.16, 0.3], plume * 0.92)
    h = fibres * 0.2 + encre * 0.04
    return np.clip(c, 0, 1), 0.88 - 0.1 * encre, np.zeros((N, N)), h


MATERIAUX = {
    "bois_brut": lambda: bois(1, [0.42, 0.31, 0.2], [0.25, 0.17, 0.1], [0.45, 0.42, 0.38], 0.82),
    "bois_cire": lambda: bois(11, [0.5, 0.34, 0.19], [0.28, 0.16, 0.08], [0.4, 0.33, 0.25], 0.58),
    "bois_sombre": lambda: bois(21, [0.27, 0.19, 0.13], [0.14, 0.09, 0.06], [0.3, 0.28, 0.25], 0.75),
    "metal_peint": lambda: metal_peint(31, [0.27, 0.31, 0.26]),
    "fonte": lambda: fonte(41),
    "laine": lambda: laine(51),
    "toile": lambda: toile(61),
    "papier": lambda: papier(71),
    "pierre": lambda: pierre(81),
    "tole": lambda: tole(91),
    "linge": lambda: linge(101),
    "cuir": lambda: cuir(111),
    "bitume": lambda: bitume(121),
    "verre": lambda: verre(131),
    "bois_gris": lambda: bois(191, [0.55, 0.52, 0.46], [0.33, 0.3, 0.26], [0.62, 0.6, 0.55], 0.85),
    "lambris": lambda: bois(201, [0.52, 0.41, 0.29], [0.41, 0.31, 0.21], [0.5, 0.45, 0.38], 0.8),
    "aiguilles": lambda: aiguilles(141),
    "ecorce": lambda: ecorce(151),
    "roche": lambda: roche(161),
    "terre": lambda: terre(171),
    "feuilles": lambda: feuilles(181),
    "herbe": lambda: herbe(211),
    "terre_battue": lambda: terre_battue(221),
    "gravier": lambda: gravier(231),
    "boue": lambda: boue(241),
    "photo_cantine": lambda: photo_cantine(251),
    "liege": lambda: liege(261),
    "plan_taupiniere": lambda: plan_taupiniere(271),
    "affiches_m03": lambda: affiches_m03(281),
}

FORCE_NORMALE = {"bois_brut": 6, "bois_cire": 3, "bois_sombre": 5, "metal_peint": 4, "fonte": 6,
                 "laine": 3, "toile": 2, "papier": 1,
                 "pierre": 8, "tole": 2, "linge": 2, "cuir": 3,
                 "bitume": 4, "verre": 1, "aiguilles": 5, "ecorce": 8, "roche": 6, "terre": 5, "feuilles": 2, "bois_gris": 6, "lambris": 3,
                 "herbe": 4, "terre_battue": 4, "gravier": 7, "boue": 4, "photo_cantine": 1,
                 "liege": 4, "plan_taupiniere": 1, "affiches_m03": 1}


if __name__ == "__main__":
    dossier = sys.argv[1] if len(sys.argv) > 1 else "assets/objets/textures"
    seuls = sys.argv[2:]
    for nom, f in MATERIAUX.items():
        if seuls and nom not in seuls:
            continue
        c, r, m, h = f()
        ecrire(dossier, nom, c, r, m, h, FORCE_NORMALE[nom])
        print("texture", nom)
