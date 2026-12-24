"""Fabrique tous les sons du jeu par synthèse : aucun enregistrement extérieur, aucune licence.

Usage (Python 3 + numpy + scipy, ffmpeg avec libvorbis et libmp3lame) :
  python3 tools/sons/creer_sons.py                      # tout, dans assets/sons/
  python3 tools/sons/creer_sons.py --seulement pas_bois,tampon
  python3 tools/sons/creer_sons.py --apercu DOSSIER      # en plus : aperçus MP3 à écouter sur téléphone

Chaque son a sa graine : deux constructions donnent les mêmes octets (ffmpeg en mode bitexact).
Les niveaux sont réglés ici, dans les fichiers : le jeu les joue tous à 0 dB, sur les bus Ambiance et
Effets (volumes du menu Options). Les ambiances sont des boucles (raccord en fondu enchaîné), à
importer avec loop=true (voir les .import). Les sons placés dans l'espace (pas, objets) sont mono.

Techniques : bruit filtré (vent, papier, gravier), synthèse modale (bois, métal, marimba), corde
pincée de Karplus-Strong (pizzicato), frottement collé-glissé (grincements), réverbération par
convolution avec une réponse impulsionnelle de bruit amorti.
"""
import argparse
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100
RACINE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SORTIE = os.path.join(RACINE, "assets", "sons")


# --- Outils de base -----------------------------------------------------------------------------

def n_(sec):
    return int(round(sec * SR))


def tt(n):
    return np.arange(n) / SR


def db(v):
    return 10.0 ** (v / 20.0)


def _sos(kind, f, ordre):
    return signal.butter(ordre, f, btype=kind, fs=SR, output="sos")


def pb(x, fc, ordre=2):
    """Passe-bas."""
    return signal.sosfilt(_sos("lowpass", min(fc, SR * 0.45), ordre), x)


def ph(x, fc, ordre=2):
    """Passe-haut."""
    return signal.sosfilt(_sos("highpass", fc, ordre), x)


def bande(x, lo, hi, ordre=2):
    """Passe-bande."""
    return signal.sosfilt(_sos("bandpass", [lo, min(hi, SR * 0.45)], ordre), x)


def env_exp(n, tau, attaque=0.0008):
    e = np.exp(-tt(n) / tau)
    a = n_(attaque)
    if a > 1:
        e[:a] *= np.linspace(0.0, 1.0, a)
    return e


def queue(y, part=0.3):
    """Fin douce : les derniers part (fraction) du son descendent à zéro, sans coupure audible."""
    y = y.copy()
    k = max(2, int(len(y) * part))
    rampe = 0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, k))
    y[-k:] *= rampe[:, None] if y.ndim == 2 else rampe
    return y


def mode(n, f, tau, amp=1.0, phase=0.0):
    """Mode amorti : sinusoïde qui décroît (synthèse modale)."""
    t = tt(n)
    return amp * np.sin(2 * np.pi * f * t + phase) * np.exp(-t / tau)


def poser(dst, src, debut):
    """Ajoute src dans dst à partir de l'échantillon debut (coupe ce qui dépasse)."""
    if debut >= len(dst) or debut + len(src) <= 0:
        return
    if debut < 0:
        src = src[-debut:]
        debut = 0
    fin = min(len(dst), debut + len(src))
    morceau = src[: fin - debut]
    if fin - debut < len(src):
        morceau = fondu(morceau, 0.0, 0.006)
    dst[debut:fin] += morceau


def fondu(x, entree=0.002, sortie=0.01):
    x = x.copy()
    a, b = n_(entree), n_(sortie)
    forme = (lambda r: r[:, None]) if x.ndim == 2 else (lambda r: r)
    if a > 1:
        x[:a] *= forme(np.linspace(0.0, 1.0, a))
    if b > 1:
        x[-b:] *= forme(np.linspace(1.0, 0.0, b))
    return x


def crete(x, niveau_db):
    """Normalise la crête à niveau_db (dBFS)."""
    m = np.max(np.abs(x))
    return x if m < 1e-12 else x / m * db(niveau_db)


def efficace(x, niveau_db):
    """Normalise la valeur efficace (RMS) à niveau_db (dBFS)."""
    r = np.sqrt(np.mean(x ** 2))
    return x if r < 1e-12 else x / r * db(niveau_db)


def bruit_colore(rng, n, pente):
    """Bruit de spectre 1/f^pente (0 blanc, 0,5 rose, 1 brun), normalisé à ±1."""
    spectre = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1.0 / SR)
    f[0] = f[1]
    spectre = spectre / f ** pente
    # Rien sous 20 Hz : pas de dérive lente qui ferait claquer les filtres au début du son.
    spectre[f < 20.0] = 0.0
    x = np.fft.irfft(spectre, n)
    return x / max(np.max(np.abs(x)), 1e-12)


def lent(rng, n, frequence, lissage=None):
    """Signal de commande lent et lisse, entre -1 et 1 (rafales, dérives de hauteur)."""
    k = max(4, int(n / SR * frequence) + 4)
    points = rng.uniform(-1.0, 1.0, k)
    x = np.interp(np.arange(n), np.linspace(0, n, k), points)
    if lissage:
        x = pb(x, lissage, 2)
        x /= max(np.max(np.abs(x)), 1e-9)
    return x


def reverbe(x, rng, duree=0.5, tau=0.15, mouille=0.25, couleur=5000.0, pre=0.006):
    """Réverbération : convolution par un bruit amorti (pièce, puits, cave). Garde la queue."""
    n = n_(duree)
    ri = rng.standard_normal(n) * np.exp(-tt(n) / tau)
    ri = pb(ri, couleur, 2)
    ri[: n_(pre)] = 0.0
    ri /= np.sqrt(np.sum(ri ** 2)) + 1e-12
    humide = signal.fftconvolve(x, ri)
    sec = np.concatenate([x, np.zeros(len(humide) - len(x))])
    return sec + mouille * humide


def boucle(x, raccord):
    """Boucle sans à-coup : la fin (raccord secondes) se fond dans le début, longueur - raccord."""
    r = n_(raccord)
    corps = x[:-r].copy()
    a = np.sin(np.linspace(0.0, np.pi / 2, r)) ** 2
    if x.ndim == 1:
        corps[:r] = corps[:r] * a + x[-r:] * (1.0 - a)
    else:
        corps[:r] = corps[:r] * a[:, None] + x[-r:] * (1.0 - a[:, None])
    return corps


def grains(rng, n, debut, duree, nombre, lo, hi, forme=1.6, longueur_grain=0.003):
    """Nuée de petits chocs (gravier, papier) : impulsions au hasard filtrées dans une bande."""
    x = np.zeros(n)
    instants = debut + rng.gamma(forme, duree / (forme * 2.2), nombre)
    for t0 in instants:
        i = n_(t0)
        if 0 <= i < n:
            x[i] += rng.lognormal(0.0, 0.6) * rng.choice([-1.0, 1.0])
    noyau = rng.standard_normal(n_(longueur_grain)) * env_exp(n_(longueur_grain), longueur_grain / 3)
    return bande(np.convolve(x, noyau)[:n], lo, hi, 2)


def frottement(rng, duree, f_debut, f_fin, resonances, irregularite=0.04, rugosite=0.25):
    """Frottement collé-glissé (grincement de bois, de ressort, de gond) : un train d'impulsions à
    fréquence glissante et un peu irrégulière, filtré par les résonances de l'objet."""
    n = n_(duree)
    f = np.geomspace(f_debut, f_fin, n) * (1.0 + irregularite * lent(rng, n, 25.0))
    phase = np.cumsum(f) / SR
    x = np.zeros(n)
    idx = np.nonzero(np.diff(np.floor(phase)))[0]
    x[idx] = rng.uniform(1.0 - rugosite, 1.0, len(idx))
    y = np.zeros(n)
    for fc, q, g in resonances:
        y += g * bande(x, fc * (1 - 0.5 / q), fc * (1 + 0.5 / q), 2)
    return y


def ecrire_wav(chemin, x):
    x = np.asarray(x, dtype=np.float64)
    canaux = 1 if x.ndim == 1 else x.shape[1]
    donnees = np.clip(x, -1.0, 1.0)
    donnees = (donnees * 32767.0).round().astype("<i2")
    with wave.open(chemin, "wb") as w:
        w.setnchannels(canaux)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(donnees.tobytes())


def encoder(x, chemin, format_sortie="ogg"):
    """Vorbis (jeu) ou MP3 (aperçu), sans métadonnées variables : mêmes octets à chaque fois."""
    with tempfile.TemporaryDirectory() as d:
        wav = os.path.join(d, "son.wav")
        ecrire_wav(wav, x)
        codec = ["-c:a", "libvorbis", "-q:a", "5"] if format_sortie == "ogg" else ["-c:a", "libmp3lame", "-q:a", "4"]
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-map_metadata", "-1",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", *codec, chemin], check=True)


# --- Pas ----------------------------------------------------------------------------------------

def pas_gravier(graine):
    """Pas sur terre et gravier : talon sourd puis crissement de graviers, pied qui déroule."""
    rng = np.random.default_rng(graine)
    n = n_(0.42)
    x = np.zeros(n)
    talon = pb(rng.standard_normal(n_(0.08)), 260, 2) * env_exp(n_(0.08), 0.012)
    talon += mode(n_(0.08), rng.uniform(68, 88), 0.022, 0.8)
    poser(x, talon * 0.9, 0)
    x += grains(rng, n, 0.004, 0.16, int(rng.integers(55, 85)), 1400, 6500, longueur_grain=0.0025) * 0.55
    x += grains(rng, n, 0.01, 0.12, int(rng.integers(25, 40)), 500, 1800, longueur_grain=0.004) * 0.45
    deroule = rng.uniform(0.11, 0.16)
    x += grains(rng, n, deroule, 0.1, int(rng.integers(25, 45)), 1800, 7000, longueur_grain=0.002) * 0.3
    x = pb(x, 8500, 2)
    return fondu(crete(x, rng.uniform(-9.5, -8.0)), 0.0005, 0.04)


def pas_bois(graine):
    """Pas sur plancher : choc du talon dans les modes d'une planche, puis la pointe, plus léger."""
    rng = np.random.default_rng(graine)
    n = n_(0.5)
    x = np.zeros(n)

    def choc(force, aigu):
        m = n_(0.3)
        f0 = rng.uniform(105, 140) * aigu
        y = np.zeros(m)
        for rapport, tau, amp in [(1.0, 0.055, 1.0), (2.31, 0.04, 0.55), (3.93, 0.028, 0.35), (5.6, 0.018, 0.22), (8.1, 0.011, 0.12)]:
            y += mode(m, f0 * rapport * rng.uniform(0.97, 1.03), tau, amp, rng.uniform(0, np.pi))
        excitation = pb(rng.standard_normal(m), 3000, 2) * env_exp(m, 0.0025)
        y += excitation * 0.5 + mode(m, rng.uniform(55, 70), 0.03, 0.6)
        return y * force

    poser(x, choc(1.0, 1.0), 0)
    poser(x, choc(rng.uniform(0.3, 0.42), rng.uniform(1.15, 1.3)), n_(rng.uniform(0.09, 0.13)))
    if graine % 3 == 0:
        craque = frottement(rng, 0.09, 260, 330, [(900, 3, 1.0), (1700, 4, 0.5)]) * env_exp(n_(0.09), 0.03)
        poser(x, craque * 0.25, n_(0.16))
    x = reverbe(x, rng, 0.35, 0.07, 0.12, 4500)[:n]
    return fondu(crete(x, rng.uniform(-8.5, -7.0)), 0.0005, 0.05)


# --- Ambiances ----------------------------------------------------------------------------------

def vent(rng, n, rafale):
    """Vent sur la vallée : bruit brun dans trois bandes, rafales lentes ; l'aigu siffle aux rafales."""
    bas = bande(bruit_colore(rng, n, 1.0), 50, 260, 2)
    moyen = bande(bruit_colore(rng, n, 0.6), 220, 900, 2)
    haut = bande(bruit_colore(rng, n, 0.3), 900, 3200, 2)
    r = 0.55 + 0.45 * rafale
    return bas * (0.6 + 0.4 * r) + moyen * 0.55 * r ** 1.5 + haut * 0.18 * r ** 3


def feuilles(rng, n, rafale):
    """Bruissement de feuillage, surtout pendant les rafales."""
    x = ph(rng.standard_normal(n), 2200, 2)
    crepitement = np.abs(pb(rng.standard_normal(n), 40, 1)) ** 2
    crepitement /= np.max(crepitement)
    return pb(x, 9000, 2) * crepitement * np.clip(rafale, 0.0, 1.0) ** 2


def oiseau(rng, espece):
    """Chants courts, lointains (pas d'espèce réelle visée) : piaillement, gazouillis, deux notes."""
    if espece == 0:
        notes = []
        for _ in range(int(rng.integers(3, 6))):
            m = n_(0.045)
            f = np.linspace(rng.uniform(4200, 4800), rng.uniform(2900, 3300), m)
            notes.append((np.sin(2 * np.pi * np.cumsum(f) / SR) * np.hanning(m), rng.uniform(0.1, 0.14)))
    elif espece == 1:
        m = n_(rng.uniform(0.35, 0.5))
        base = rng.uniform(2600, 3100)
        f = base * (1 + 0.12 * np.sin(2 * np.pi * rng.uniform(18, 26) * tt(m))) * np.linspace(1.0, 1.08, m)
        notes = [(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.hanning(m) ** 0.7, 0.0)]
    else:
        notes = []
        h = rng.uniform(2000, 2400)
        for f0, d in [(h, 0.13), (h * 0.84, 0.2)]:
            m = n_(d)
            f = np.full(m, f0) * (1 + 0.01 * np.sin(2 * np.pi * 6 * tt(m)))
            notes.append((np.sin(2 * np.pi * np.cumsum(f) / SR) * np.hanning(m) ** 0.5, 0.09))
    total = sum(len(s) + n_(e) for s, e in notes) + 10
    y = np.zeros(total)
    i = 0
    for s, ecart in notes:
        poser(y, s + 0.12 * np.sin(2 * np.arcsin(np.clip(s, -1, 1))), i)
        i += len(s) + n_(ecart)
    return pb(y, 6000, 2)


def amb_camp():
    rng = np.random.default_rng(101)
    duree, raccord = 44.0, 3.0
    n = n_(duree)
    rafale = lent(rng, n, 0.18, 0.12)
    canaux = []
    commun = vent(rng, n, rafale)
    for c in range(2):
        propre = vent(rng, n, np.roll(rafale, n_(0.4) * (c + 1)))
        canaux.append(commun * 0.6 + propre * 0.4 + feuilles(rng, n, rafale) * 0.35)
    x = np.stack(canaux, axis=1)
    x = efficace(x, -27.0)
    t = rng.uniform(0.5, 3.0)
    while t < duree - 2.0:
        chant = oiseau(rng, int(rng.integers(0, 3)))
        chant = efficace(chant, -44.0 + rng.uniform(-4, 3))
        pan = rng.uniform(0.15, 0.85)
        loin = reverbe(chant, rng, 0.5, 0.12, 0.35, 5000)
        poser(x[:, 0], loin * np.sqrt(1 - pan), n_(t))
        poser(x[:, 1], loin * np.sqrt(pan), n_(t))
        t += rng.uniform(1.8, 6.5)
    return boucle(x, raccord)


def grincement_bois(rng, duree):
    y = frottement(rng, duree, rng.uniform(120, 170), rng.uniform(190, 260),
                   [(520, 3, 1.0), (1150, 4, 0.6), (2100, 5, 0.25)], 0.08)
    e = np.sin(np.linspace(0, np.pi, len(y))) ** 1.5 * (0.7 + 0.3 * lent(rng, len(y), 6.0))
    return crete(y, 0.0) * e


def amb_interieur():
    rng = np.random.default_rng(102)
    duree, raccord = 34.0, 3.0
    n = n_(duree)
    rafale = lent(rng, n, 0.18, 0.12)
    canaux = []
    for c in range(2):
        dehors = pb(vent(rng, n, np.roll(rafale, n_(0.3) * c)), 320, 2)
        piece = pb(bruit_colore(rng, n, 0.5), 450, 2) * 0.25
        canaux.append(dehors + piece)
    x = efficace(np.stack(canaux, axis=1), -37.0)
    for t in [4.5, 16.0, 26.5]:
        g = grincement_bois(rng, rng.uniform(0.35, 0.7))
        g = reverbe(g, rng, 0.4, 0.09, 0.3, 4000)
        g = efficace(g, -47.0)
        pan = rng.uniform(0.2, 0.8)
        poser(x[:, 0], g * np.sqrt(1 - pan), n_(t + rng.uniform(-1, 1)))
        poser(x[:, 1], g * np.sqrt(pan), n_(t + rng.uniform(-1, 1)))
    return boucle(x, raccord)


def goutte(rng):
    """Goutte d'eau qui tombe dans une flaque : sinus à hauteur montante très brève."""
    m = n_(0.09)
    f0 = rng.uniform(900, 1400)
    f = f0 * np.exp(np.linspace(0, np.log(rng.uniform(1.6, 2.1)), m))
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(m, 0.018, 0.001)
    return y


def amb_base():
    rng = np.random.default_rng(103)
    duree, raccord = 36.0, 3.0
    n = n_(duree)
    t = tt(n)
    module = 1.0 + 0.05 * lent(rng, n, 0.5, 0.3)
    bourdon = (np.sin(2 * np.pi * 50 * t) + 0.5 * np.sin(2 * np.pi * 100 * t) + 0.22 * np.sin(2 * np.pi * 150 * t)
               + 0.12 * np.sin(2 * np.pi * 200 * t)) * module
    canaux = []
    for c in range(2):
        souffle = bande(bruit_colore(rng, n, 0.4), 140, 950, 2) * (1 + 0.04 * np.sin(2 * np.pi * 11.5 * t + c))
        canaux.append(bourdon * 0.05 + souffle * 0.6 + pb(bruit_colore(rng, n, 1.0), 120, 2) * 0.4)
    x = efficace(np.stack(canaux, axis=1), -34.0)
    instant = rng.uniform(1.0, 3.0)
    while instant < duree - 1.0:
        g = efficace(reverbe(goutte(rng), rng, 1.2, 0.35, 0.6, 3500), -46.0 + rng.uniform(-3, 2))
        pan = rng.uniform(0.25, 0.75)
        poser(x[:, 0], g * np.sqrt(1 - pan), n_(instant))
        poser(x[:, 1], g * np.sqrt(pan), n_(instant))
        instant += rng.uniform(3.5, 8.0)
    for instant in [7.0, 21.0, 29.0]:
        tic = np.zeros(n_(0.2))
        for k, (f, tau) in enumerate([(1800, 0.02), (3900, 0.012)]):
            tic += mode(len(tic), f * rng.uniform(0.9, 1.1), tau, 1.0 / (k + 1))
        tic = efficace(reverbe(tic, rng, 0.8, 0.25, 0.5, 4000), -52.0)
        poser(x[:, 0], tic * 0.7, n_(instant))
        poser(x[:, 1], tic * 0.5, n_(instant))
    return boucle(x, raccord)


def tintement(rng, f0, force=1.0):
    """Métal fin (drisse contre le mât, outil) : modes inharmoniques."""
    m = n_(0.9)
    y = np.zeros(m)
    for rapport, tau, amp in [(1.0, 0.35, 1.0), (2.76, 0.22, 0.55), (5.4, 0.12, 0.3), (8.93, 0.07, 0.18)]:
        y += mode(m, f0 * rapport * rng.uniform(0.99, 1.01), tau, amp, rng.uniform(0, np.pi))
    y += ph(rng.standard_normal(m), 3000, 2) * env_exp(m, 0.002) * 0.3
    return queue(y) * force


def amb_drapeau():
    """Mât de la cour : la drisse tinte contre le mât par grappes, le drapeau claque aux rafales."""
    rng = np.random.default_rng(104)
    duree, raccord = 30.0, 2.0
    n = n_(duree)
    rafale = (lent(rng, n, 0.22, 0.15) + 1) / 2
    flottement = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(6.5 + 2.5 * rafale) / SR)
    drapeau = bande(rng.standard_normal(n), 180, 1400, 2) * flottement ** 3 * rafale ** 2
    x = efficace(drapeau, -34.0)
    instant = rng.uniform(0.5, 2.0)
    f0 = 1180.0
    while instant < duree - 1.0:
        for _ in range(int(rng.integers(2, 5))):
            poser(x, efficace(tintement(rng, f0 * rng.uniform(0.97, 1.03)), -30.0 + rng.uniform(-4, 1)), n_(instant))
            instant += rng.uniform(0.14, 0.42)
        instant += rng.uniform(2.0, 6.0)
    return boucle(x, raccord)


def amb_atelier():
    """L'établi de Boulon : petits coups, cliquet, lime, et de temps en temps un ressort qui saute."""
    rng = np.random.default_rng(105)
    duree, raccord = 28.0, 2.0
    n = n_(duree)
    x = efficace(pb(bruit_colore(rng, n, 0.8), 300, 2), -60.0)
    instant = 1.0
    sequence = ["coups", "lime", "cliquet", "coups", "ressort", "lime", "coups", "cliquet"]
    for quoi in sequence:
        if quoi == "coups":
            for _ in range(int(rng.integers(3, 6))):
                poser(x, efficace(tintement(rng, rng.uniform(2300, 3400)), -34.0 + rng.uniform(-3, 2)), n_(instant))
                instant += rng.uniform(0.18, 0.4)
        elif quoi == "lime":
            for _ in range(int(rng.integers(3, 5))):
                m = n_(0.36)
                coup = bande(rng.standard_normal(m), 2200, 6500, 2) * np.sin(np.linspace(0, np.pi, m)) ** 2
                poser(x, efficace(coup, -38.0), n_(instant))
                instant += 0.42
        elif quoi == "cliquet":
            for k in range(int(rng.integers(8, 13))):
                clic = mode(n_(0.03), rng.uniform(3800, 4400), 0.004) + mode(n_(0.03), 1700, 0.006, 0.5)
                poser(x, efficace(clic, -37.0), n_(instant + k * 0.045))
            instant += 0.7
        else:
            m = n_(0.45)
            f = 520 * np.exp(-tt(m) * 3.0) + 140
            boing = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.08 * np.sin(2 * np.pi * 32 * tt(m)))) / SR) * env_exp(m, 0.12)
            poser(x, efficace(boing, -36.0), n_(instant))
            instant += 0.6
        instant += rng.uniform(1.5, 3.0)
    return boucle(reverbe(x, rng, 0.8, 0.2, 0.25, 5000)[:n], raccord)


# --- Interface ----------------------------------------------------------------------------------

def ui_survol():
    rng = np.random.default_rng(201)
    m = n_(0.06)
    y = mode(m, 1250, 0.012) + mode(m, 2950, 0.006, 0.4) + bande(rng.standard_normal(m), 1500, 5000) * env_exp(m, 0.0015) * 0.3
    return fondu(crete(y, -24.0), 0.0003, 0.01)


def ui_valider():
    rng = np.random.default_rng(202)
    m = n_(0.18)
    y = mode(m, 820, 0.04) + mode(m, 1930, 0.025, 0.5) + mode(m, 3150, 0.014, 0.25)
    y += pb(rng.standard_normal(m), 2500, 2) * env_exp(m, 0.002) * 0.4 + mode(m, 160, 0.02, 0.3)
    return fondu(crete(y, -16.0), 0.0003, 0.02)


def rasclement(rng, duree, lo=1500, hi=8000, densite=1.0):
    """Froissement de papier : bruit aigu haché de crépitements."""
    m = n_(duree)
    crepite = np.abs(pb(rng.standard_normal(m), 90 * densite, 1)) ** 2.5
    crepite /= np.max(crepite) + 1e-9
    return bande(rng.standard_normal(m), lo, hi, 2) * crepite


def ui_suite():
    rng = np.random.default_rng(203)
    y = rasclement(rng, 0.07, 2500, 9000) * np.hanning(n_(0.07)) ** 0.5
    return fondu(crete(y, -21.0), 0.001, 0.01)


def carnet_ouvrir():
    rng = np.random.default_rng(204)
    m = n_(0.5)
    y = rasclement(rng, 0.5) * np.concatenate([np.linspace(0.2, 1, n_(0.1)), np.exp(-tt(m - n_(0.1)) / 0.12)])
    poser(y, mode(n_(0.1), 130, 0.02, 0.8) + pb(rng.standard_normal(n_(0.1)), 900, 2) * env_exp(n_(0.1), 0.01), 0)
    return fondu(crete(reverbe(y, rng, 0.25, 0.05, 0.12)[:m], -15.0), 0.001, 0.03)


def carnet_fermer():
    rng = np.random.default_rng(205)
    m = n_(0.35)
    y = rasclement(rng, 0.35, 1500, 7000) * env_exp(m, 0.06) * 0.6
    clap = pb(rng.standard_normal(n_(0.08)), 1800, 2) * env_exp(n_(0.08), 0.009) + mode(n_(0.08), 150, 0.02, 0.7)
    poser(y, clap, n_(0.12))
    return fondu(crete(reverbe(y, rng, 0.25, 0.05, 0.12)[:m], -15.0), 0.001, 0.03)


def marimba(rng, f, duree=1.2, force=1.0):
    """Lame de marimba, mailloche douce : fondamentale, partiel à 4f, attaque feutrée."""
    m = n_(duree)
    tau = 0.55 * (440.0 / f) ** 0.4
    y = mode(m, f, tau) + mode(m, 3.98 * f, tau * 0.18, 0.18) + mode(m, 9.2 * f, 0.03, 0.04)
    y += pb(rng.standard_normal(m), 2000, 2) * env_exp(m, 0.002) * 0.08
    return queue(y) * force


def crayon(rng, duree=0.5):
    """Coups de crayon sur le carnet (gribouillis rapide)."""
    m = n_(duree)
    traits = np.maximum(0.0, np.sin(2 * np.pi * np.cumsum(10.5 + 2.0 * lent(rng, m, 8.0)) / SR)) ** 1.5
    return bande(rng.standard_normal(m), 2800, 7500, 2) * traits * np.hanning(m) ** 0.3


def note(nom):
    noms = {"C": -9, "D": -7, "Eb": -6, "E": -5, "F": -4, "G": -2, "Ab": -1, "A": 0, "Bb": 1, "B": 2}
    lettre, octave = nom[:-1], int(nom[-1])
    return 440.0 * 2 ** ((noms[lettre] + 12 * (octave - 4)) / 12)


def indice():
    rng = np.random.default_rng(206)
    m = n_(1.5)
    y = np.zeros(m)
    poser(y, crayon(rng, 0.45) * 0.5, 0)
    poser(y, marimba(rng, note("C6"), 1.0, 0.8), n_(0.38))
    poser(y, marimba(rng, note("G6"), 1.0, 0.9), n_(0.52))
    y = reverbe(y, rng, 0.6, 0.15, 0.2)[:m]
    return fondu(crete(y, -13.0), 0.002, 0.2)


def preuve():
    rng = np.random.default_rng(207)
    m = n_(2.0)
    y = np.zeros(m)
    poser(y, crayon(rng, 0.45) * 0.5, 0)
    for k, nom in enumerate(["C6", "E6", "G6", "C7"]):
        poser(y, marimba(rng, note(nom), 1.3, 0.75 + 0.08 * k), n_(0.38 + 0.12 * k))
    y = reverbe(y, rng, 0.8, 0.2, 0.25)[:m]
    return fondu(crete(y, -12.0), 0.002, 0.3)


def coup_tampon(rng, grave=1.0):
    m = n_(0.4)
    y = np.zeros(m)
    manche = mode(m, 340 * grave, 0.02, 0.4) + mode(m, 820 * grave, 0.012, 0.25)
    f = (62 * grave) * np.exp(-tt(m) * 2.5)
    sourd = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(m, 0.07)
    claque = bande(rng.standard_normal(m), 900, 4500, 2) * env_exp(m, 0.006)
    poser(y, manche, 0)
    poser(y, sourd + claque * 0.6 + pb(rng.standard_normal(m), 400, 2) * env_exp(m, 0.015) * 0.5, n_(0.012))
    return queue(y)


def tampon():
    rng = np.random.default_rng(208)
    y = reverbe(coup_tampon(rng), rng, 0.35, 0.08, 0.15)[: n_(0.5)]
    return fondu(crete(y, -6.0), 0.0005, 0.06)


def tampon_triple():
    """« Pappel tamponne la fiche. Puis le registre. Puis, dans l'élan, la table. » : trois coups, de plus
    en plus appuyés ; le dernier tombe sur le bois de la table."""
    rng = np.random.default_rng(212)
    m = n_(1.3)
    y = np.zeros(m)
    poser(y, coup_tampon(rng) * 0.6, 0)
    poser(y, coup_tampon(rng, 0.95) * 0.8, n_(0.3))
    table = coup_tampon(rng, 0.8) + choc_bois(rng, 110, 1.2, 0.4)[: n_(0.4)]
    poser(y, table, n_(0.62))
    y = reverbe(y, rng, 0.4, 0.09, 0.15)[:m]
    return fondu(crete(y, -5.0), 0.0005, 0.1)


def refus():
    """« Refusé ! » : deux coups de tampon appuyés, plus graves (rien de punitif)."""
    rng = np.random.default_rng(209)
    m = n_(0.7)
    y = np.zeros(m)
    poser(y, coup_tampon(rng, 0.85), 0)
    poser(y, coup_tampon(rng, 0.8) * 0.75, n_(0.19))
    y = reverbe(y, rng, 0.35, 0.08, 0.15)[:m]
    return fondu(crete(y, -7.0), 0.0005, 0.08)


def pizz(rng, f, duree=0.9, force=1.0, brillance=0.5):
    """Pizzicato : corde pincée (Karplus-Strong)."""
    m = n_(duree)
    periode = max(2, int(round(SR / f)))
    tampon_c = pb(rng.uniform(-1, 1, periode * 4), 800 + 4000 * brillance, 1)[-periode:]
    y = np.zeros(m)
    y[:periode] = tampon_c
    perte = 0.5 * (0.994 + 0.004 * brillance)
    for i in range(periode, m):
        y[i] = perte * (y[i - periode] + y[i - periode - 1 if i - periode - 1 >= 0 else 0])
    y = ph(y, 60, 1)
    return queue(y * env_exp(m, duree / 3.0)) * force


def clarinette(rng, f, duree, force=1.0):
    """Anche douce : harmoniques impairs, vibrato léger, souffle."""
    m = n_(duree)
    t = tt(m)
    phase = 2 * np.pi * np.cumsum(f * (1 + 0.004 * np.sin(2 * np.pi * 5.2 * t))) / SR
    y = np.sin(phase) + 0.38 * np.sin(3 * phase) + 0.2 * np.sin(5 * phase) + 0.1 * np.sin(7 * phase)
    y += bande(rng.standard_normal(m), 1500, 5000) * 0.03
    e = np.minimum(1.0, t / 0.03) * np.minimum(1.0, (duree - t) / 0.06)
    return pb(y * np.clip(e, 0, 1), 3500, 2) * force


def cymbale(rng, duree, montee):
    m = n_(duree)
    t = tt(m)
    e = np.minimum(1.0, t / montee) ** 2 * np.exp(-np.maximum(0.0, t - montee) / 0.9)
    return queue(ph(rng.standard_normal(m), 5000, 2) * e, 0.5)


def mission():
    """Mission terminée : arpège de pizzicati et marimba, accord final (motif original)."""
    rng = np.random.default_rng(210)
    temps = 60.0 / 144 / 2
    m = n_(3.2)
    y = np.zeros(m)
    poser(y, pizz(rng, note("C3"), 1.0, 0.9, 0.3), 0)
    for k, nom in enumerate(["G4", "C5", "E5", "G5"]):
        poser(y, pizz(rng, note(nom), 0.6, 0.7, 0.6), n_(k * temps))
    final = n_(4 * temps + 0.06)
    for nom in ["C5", "E5", "G5", "C6"]:
        poser(y, marimba(rng, note(nom), 1.8, 0.5), final)
        poser(y, pizz(rng, note(nom), 1.4, 0.4, 0.5), final)
    poser(y, pizz(rng, note("C3"), 1.6, 1.0, 0.3), final)
    y = np.stack([reverbe(y, rng, 1.0, 0.3, 0.28)[:m], reverbe(y, rng, 1.0, 0.3, 0.28)[:m]], axis=1)
    return fondu(crete(y, -8.0), 0.002, 0.4)


def chapitre():
    """Chapitre terminé : motif d'espion en mineur au pizzicato, réponse à la clarinette et au marimba,
    résolution en majeur avec un souffle de cymbale (motif original)."""
    rng = np.random.default_rng(211)
    temps = 60.0 / 132 / 2
    m = n_(6.0)
    y = np.zeros(m)
    for k, nom in enumerate(["C4", "Eb4", "G4", "Ab4", "G4", "Eb4"]):
        poser(y, pizz(rng, note(nom), 0.5, 0.75, 0.55), n_(k * temps))
    for k, nom in enumerate(["C3", "G2", "C3"]):
        poser(y, pizz(rng, note(nom), 0.8, 0.8, 0.3), n_(k * 2 * temps))
    debut = 6 * temps
    for k, (nom, d) in enumerate([("C5", 1), ("D5", 1), ("Eb5", 1), ("G5", 2)]):
        poser(y, clarinette(rng, note(nom), d * temps * 0.95, 0.35), n_(debut + sum([1, 1, 1, 2][:k]) * temps))
        poser(y, marimba(rng, note(nom), 0.6, 0.35), n_(debut + sum([1, 1, 1, 2][:k]) * temps))
    final = n_(debut + 5 * temps + 0.08)
    for nom in ["C4", "E4", "G4", "C5", "E5"]:
        poser(y, marimba(rng, note(nom), 2.6, 0.4), final)
        poser(y, clarinette(rng, note(nom), 1.6, 0.12), final)
    poser(y, pizz(rng, note("C2"), 2.0, 1.0, 0.25), final)
    poser(y, cymbale(rng, 2.6, 0.35) * 0.06, final - n_(0.35))
    y = np.stack([reverbe(y, rng, 1.4, 0.4, 0.3)[:m], reverbe(y, rng, 1.4, 0.4, 0.3)[:m]], axis=1)
    return fondu(crete(y, -7.0), 0.002, 0.6)


# --- Objets -------------------------------------------------------------------------------------

def clic_metal(rng, f=3000.0, force=1.0):
    m = n_(0.05)
    return (mode(m, f * rng.uniform(0.95, 1.05), 0.006) + mode(m, f * 2.3, 0.003, 0.5)
            + ph(rng.standard_normal(m), 2500, 2) * env_exp(m, 0.0008) * 0.6) * force


def cadran():
    """Cadran de l'étagère (P02) : cliquet métallique puis butée."""
    rng = np.random.default_rng(301)
    m = n_(0.3)
    y = np.zeros(m)
    for k in range(3):
        poser(y, clic_metal(rng, 3200, 0.5), n_(k * 0.035))
    poser(y, clic_metal(rng, 1500, 1.0) + mode(n_(0.05), 900, 0.012, 0.6), n_(0.13))
    return fondu(crete(reverbe(y, rng, 0.3, 0.06, 0.12)[:m], -10.0), 0.0003, 0.05)


def meuble():
    """Le meuble à rayonnages pivote lentement (4 s) : grondement, raclement, craquements."""
    rng = np.random.default_rng(302)
    duree = 4.0
    m = n_(duree)
    t = tt(m)
    allure = np.sin(np.pi * t / duree) ** 0.8
    gronde = pb(bruit_colore(rng, m, 1.0), 180, 2) * allure
    racle = frottement(rng, duree, 38, 55, [(420, 2, 1.0), (980, 3, 0.5)], 0.25, 0.5) * allure * (0.6 + 0.4 * lent(rng, m, 3.0))
    y = gronde * 0.8 + racle * 0.6
    for debut in [0.6, 1.9, 3.0]:
        poser(y, grincement_bois(rng, rng.uniform(0.3, 0.5)) * 0.25, n_(debut))
    for _ in range(14):
        poser(y, clic_metal(rng, rng.uniform(1800, 2600), 0.035), n_(rng.uniform(0.3, 3.6)))
    y = reverbe(y, rng, 0.4, 0.09, 0.15)[:m]
    return fondu(crete(y, -9.0), 0.2, 0.3)


def meuble_fin():
    rng = np.random.default_rng(303)
    m = n_(0.6)
    y = mode(m, 72, 0.12) + mode(m, 160, 0.08, 0.6) + mode(m, 310, 0.05, 0.4) + mode(m, 640, 0.03, 0.2)
    y += pb(rng.standard_normal(m), 1200, 2) * env_exp(m, 0.01) * 0.6
    for _ in range(5):
        poser(y, clic_metal(rng, rng.uniform(1800, 2600), 0.1), n_(rng.uniform(0.03, 0.25)))
    return fondu(crete(reverbe(y, rng, 0.4, 0.09, 0.15)[:m], -7.0), 0.0005, 0.08)


def choc_bois(rng, f0=300.0, force=1.0, longueur=0.25):
    m = n_(longueur)
    y = np.zeros(m)
    for rapport, tau, amp in [(1.0, 0.04, 1.0), (2.4, 0.025, 0.5), (4.2, 0.015, 0.25)]:
        y += mode(m, f0 * rapport * rng.uniform(0.97, 1.03), tau, amp, rng.uniform(0, np.pi))
    y += pb(rng.standard_normal(m), 3000, 2) * env_exp(m, 0.002) * 0.4
    return queue(y) * force


def passage_service():
    """Trappe et échelle de la sortie de service : gond, barreaux, frottement des habits, puits."""
    rng = np.random.default_rng(304)
    m = n_(1.9)
    y = np.zeros(m)
    gond = frottement(rng, 0.45, 520, 760, [(1300, 4, 1.0), (2600, 5, 0.4)], 0.05) * np.hanning(n_(0.45))
    poser(y, gond * 0.35, 0)
    poser(y, choc_bois(rng, 140, 0.9, 0.4), n_(0.42))
    for k in range(4):
        instant = n_(0.7 + k * 0.28)
        poser(y, choc_bois(rng, rng.uniform(520, 640), 0.55), instant)
        poser(y, bande(rng.standard_normal(n_(0.15)), 600, 3000) * env_exp(n_(0.15), 0.04) * 0.15, instant)
    y = reverbe(y, rng, 0.9, 0.25, 0.35, 3500)[:m]
    return fondu(crete(y, -9.0), 0.002, 0.15)


def prendre():
    rng = np.random.default_rng(305)
    m = n_(0.3)
    y = rasclement(rng, 0.3, 700, 5000, 0.7) * np.hanning(m) ** 0.6 * 0.7
    poser(y, choc_bois(rng, 700, 0.25, 0.1), n_(0.05))
    return fondu(crete(y, -16.0), 0.002, 0.03)


def poser_objet():
    rng = np.random.default_rng(306)
    m = n_(0.3)
    y = choc_bois(rng, 190, 1.0, 0.3) + rasclement(rng, 0.3, 700, 4000, 0.6) * env_exp(m, 0.04) * 0.3
    return fondu(crete(y, -14.0), 0.0005, 0.03)


def punaise():
    rng = np.random.default_rng(307)
    m = n_(0.35)
    y = np.zeros(m)
    poser(y, clic_metal(rng, 4200, 0.4), 0)
    poser(y, pb(rng.standard_normal(n_(0.05)), 1100, 2) * env_exp(n_(0.05), 0.006) + mode(n_(0.05), 210, 0.012, 0.5), n_(0.02))
    poser(y, rasclement(rng, 0.2, 2000, 8000) * np.hanning(n_(0.2)) * 0.25, n_(0.06))
    return fondu(crete(y, -12.0), 0.0005, 0.03)


def banc():
    """Voie B de M03 : on s'assoit sur le banc, tic-tac, on se relève (le temps passe vite)."""
    rng = np.random.default_rng(308)
    m = n_(2.4)
    y = np.zeros(m)
    poser(y, grincement_bois(rng, 0.45) * 0.8, 0)
    for k in range(4):
        poser(y, choc_bois(rng, 1500 if k % 2 == 0 else 1150, 0.3, 0.12), n_(0.6 + k * 0.32))
    poser(y, grincement_bois(rng, 0.35) * 0.7, n_(1.95))
    y = reverbe(y, rng, 0.5, 0.1, 0.12)[:m]
    return fondu(crete(y, -12.0), 0.002, 0.1)


def porte_fermee():
    """Porte fermée : la poignée cliquette, le battant bute deux fois contre le chambranle."""
    rng = np.random.default_rng(309)
    m = n_(0.7)
    y = np.zeros(m)
    for k, instant in enumerate([0.0, 0.05, 0.24, 0.29]):
        poser(y, clic_metal(rng, 1900, 0.5), n_(instant))
        if k % 2 == 1:
            poser(y, choc_bois(rng, 115, 0.9, 0.3), n_(instant + 0.01))
    return fondu(crete(reverbe(y, rng, 0.3, 0.06, 0.12)[:m], -10.0), 0.0005, 0.05)


def lit_grince():
    """Le lit qui grince (titre du chapitre) : deux couinements de ressorts, aller et retour."""
    rng = np.random.default_rng(310)
    m = n_(0.8)
    y = np.zeros(m)
    for k, (a, b, d) in enumerate([(640, 980, 0.22), (900, 610, 0.26)]):
        cri = pb(frottement(rng, d, a, b, [(1900, 6, 1.0), (3400, 7, 0.5), (5200, 8, 0.15)], 0.03, 0.15), 5500, 2)
        poser(y, cri * np.hanning(n_(d)) ** 0.8, n_(k * 0.34))
        poser(y, mode(n_(0.3), 95, 0.08, 0.15), n_(k * 0.34))
    return fondu(crete(reverbe(y, rng, 0.3, 0.07, 0.12)[:m], -10.0), 0.002, 0.05)


def casier():
    """Casier métallique : loquet, gond qui couine, tôle qui résonne."""
    rng = np.random.default_rng(311)
    m = n_(1.0)
    y = np.zeros(m)
    poser(y, clic_metal(rng, 2400, 0.7), 0)
    gond = frottement(rng, 0.25, 900, 1250, [(2200, 5, 1.0), (4100, 6, 0.4)], 0.03) * np.hanning(n_(0.25))
    poser(y, gond * 0.35, n_(0.06))
    tole = sum(mode(m, f, tau, a) for f, tau, a in [(185, 0.25, 1.0), (430, 0.18, 0.6), (810, 0.12, 0.4), (1530, 0.07, 0.25)])
    poser(y, tole * 0.5 + pb(rng.standard_normal(m), 2000, 2) * env_exp(m, 0.004) * 0.4, n_(0.33))
    return fondu(crete(reverbe(y, rng, 0.3, 0.07, 0.12)[:m], -10.0), 0.0005, 0.1)


def papier():
    rng = np.random.default_rng(312)
    m = n_(0.45)
    y = rasclement(rng, 0.45, 1800, 8000) * np.sin(np.linspace(0, np.pi, m)) ** 0.7
    return fondu(crete(y, -16.0), 0.002, 0.03)


def tissu():
    rng = np.random.default_rng(313)
    m = n_(0.5)
    y = rasclement(rng, 0.5, 400, 3000, 0.6) * np.sin(np.linspace(0, np.pi, m))
    poser(y, pb(rng.standard_normal(n_(0.1)), 500, 2) * env_exp(n_(0.1), 0.02) * 0.6, n_(0.05))
    return fondu(crete(y, -15.0), 0.002, 0.03)


def coffre():
    rng = np.random.default_rng(314)
    m = n_(0.9)
    y = np.zeros(m)
    poser(y, grincement_bois(rng, 0.5) * 0.9, 0)
    poser(y, choc_bois(rng, 120, 0.8, 0.35), n_(0.5))
    return fondu(crete(reverbe(y, rng, 0.4, 0.1, 0.15)[:m], -11.0), 0.002, 0.08)


def bois():
    rng = np.random.default_rng(315)
    m = n_(0.45)
    y = np.zeros(m)
    poser(y, choc_bois(rng, 240, 1.0), 0)
    poser(y, choc_bois(rng, 250, 0.8), n_(0.16))
    return fondu(crete(reverbe(y, rng, 0.3, 0.07, 0.12)[:m], -12.0), 0.0005, 0.05)


def cliquetis():
    """« Du côté de l'établi, quelque chose cliquette » : mécanisme qui s'emballe, puis un « ding »."""
    rng = np.random.default_rng(316)
    m = n_(1.6)
    y = np.zeros(m)
    instant = 0.0
    while instant < 0.95:
        poser(y, clic_metal(rng, rng.uniform(2200, 3600), rng.uniform(0.3, 0.6)), n_(instant))
        instant += rng.uniform(0.035, 0.09) * (1.0 - 0.4 * instant)
    poser(y, tintement(rng, 2100, 0.7) * env_exp(n_(0.9), 0.25), n_(1.0))
    return fondu(crete(reverbe(y, rng, 0.5, 0.12, 0.18)[:m], -11.0), 0.0005, 0.15)


# --- Catalogue ----------------------------------------------------------------------------------

SONS = {
    "amb_camp": amb_camp, "amb_interieur": amb_interieur, "amb_base": amb_base,
    "amb_drapeau": amb_drapeau, "amb_atelier": amb_atelier,
    "ui_survol": ui_survol, "ui_valider": ui_valider, "ui_suite": ui_suite,
    "carnet_ouvrir": carnet_ouvrir, "carnet_fermer": carnet_fermer,
    "indice": indice, "preuve": preuve, "tampon": tampon, "tampon_triple": tampon_triple, "refus": refus,
    "mission": mission, "chapitre": chapitre,
    "cadran": cadran, "meuble": meuble, "meuble_fin": meuble_fin, "passage_service": passage_service,
    "prendre": prendre, "poser": poser_objet, "punaise": punaise, "banc": banc,
    "porte_fermee": porte_fermee, "lit_grince": lit_grince, "casier": casier, "papier": papier,
    "tissu": tissu, "coffre": coffre, "bois": bois, "cliquetis": cliquetis,
}
for _k in range(1, 7):
    SONS["pas_gravier_%d" % _k] = (lambda g: (lambda: pas_gravier(g)))(400 + _k)
    SONS["pas_bois_%d" % _k] = (lambda g: (lambda: pas_bois(g)))(500 + _k)

## Aperçus MP3 (pour écouter sur téléphone) : 1 s de silence entre deux sons. sommaire.txt donne
## l'instant où chaque son commence, pour pouvoir dire « le 12e est trop fort ».
APERCUS = {
    "apercu_ambiances": [("amb_camp", 12.0), ("amb_interieur", 10.0), ("amb_base", 10.0), ("amb_drapeau", 8.0), ("amb_atelier", 10.0)],
    "apercu_bruitages": ["pas_gravier_1", "pas_gravier_2", "pas_gravier_3", "pas_gravier_4", "pas_bois_1", "pas_bois_2",
                         "pas_bois_3", "pas_bois_4", "lit_grince", "casier", "tissu", "papier", "bois", "coffre", "cadran",
                         "meuble", "meuble_fin", "passage_service", "prendre", "poser", "porte_fermee", "banc", "punaise",
                         "cliquetis"],
    "apercu_interface": ["ui_survol", "ui_suite", "ui_valider", "carnet_ouvrir", "carnet_fermer", "indice", "preuve",
                         "tampon", "tampon_triple", "refus", "mission", "chapitre"],
}


def _stereo(x):
    return x if x.ndim == 2 else np.stack([x, x], axis=1)


def apercus(dossier, rendus):
    os.makedirs(dossier, exist_ok=True)
    sommaire = []
    for nom, liste in APERCUS.items():
        morceaux = []
        debut = 0
        sommaire.append(nom + ".mp3")
        for k, entree in enumerate(liste):
            sid, duree = entree if isinstance(entree, tuple) else (entree, None)
            x = _stereo(rendus[sid] if sid in rendus else SONS[sid]())
            if duree:
                x = fondu(x[: n_(duree)], 0.5, 1.0)
            secondes = debut // SR
            sommaire.append("  %2d. %d:%02d  %s" % (k + 1, secondes // 60, secondes % 60, sid))
            silence = np.zeros((n_(1.0 if not sid.startswith("pas_") else 0.35), 2))
            morceaux += [x, silence]
            debut += len(x) + len(silence)
        encoder(np.concatenate(morceaux), os.path.join(dossier, nom + ".mp3"), "mp3")
        print("aperçu", nom)
    with open(os.path.join(dossier, "sommaire.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(sommaire) + "\n")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--seulement", default="")
    p.add_argument("--apercu", default="")
    p.add_argument("--sortie", default=SORTIE)
    a = p.parse_args()
    voulus = [s for s in a.seulement.split(",") if s] or list(SONS)
    inconnus = [s for s in voulus if s not in SONS]
    if inconnus:
        sys.exit("sons inconnus : " + ", ".join(inconnus))
    os.makedirs(a.sortie, exist_ok=True)
    rendus = {}
    for sid in voulus:
        x = SONS[sid]()
        if not np.all(np.isfinite(x)):
            sys.exit("son invalide : " + sid)
        rendus[sid] = x
        encoder(x, os.path.join(a.sortie, sid + ".ogg"))
        print("%-18s %5.2f s  crête %6.1f dB  efficace %6.1f dB" % (
            sid, len(x) / SR, 20 * np.log10(np.max(np.abs(x)) + 1e-12), 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)))
    if a.apercu:
        apercus(a.apercu, rendus)


if __name__ == "__main__":
    main()
