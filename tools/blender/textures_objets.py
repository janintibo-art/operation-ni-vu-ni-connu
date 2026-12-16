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
    "aiguilles": lambda: aiguilles(141),
    "ecorce": lambda: ecorce(151),
    "roche": lambda: roche(161),
    "terre": lambda: terre(171),
    "feuilles": lambda: feuilles(181),
}

FORCE_NORMALE = {"bois_brut": 6, "bois_cire": 3, "bois_sombre": 5, "metal_peint": 4, "fonte": 6,
                 "laine": 3, "toile": 2, "papier": 1,
                 "pierre": 8, "tole": 2, "linge": 2, "cuir": 3,
                 "bitume": 4, "verre": 1, "aiguilles": 5, "ecorce": 8, "roche": 6, "terre": 5, "feuilles": 2}


if __name__ == "__main__":
    dossier = sys.argv[1] if len(sys.argv) > 1 else "assets/objets/textures"
    seuls = sys.argv[2:]
    for nom, f in MATERIAUX.items():
        if seuls and nom not in seuls:
            continue
        c, r, m, h = f()
        ecrire(dossier, nom, c, r, m, h, FORCE_NORMALE[nom])
        print("texture", nom)
