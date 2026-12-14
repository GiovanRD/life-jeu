"""Fabrique tous les sons de la démo « Le Réveil de la Chrysalide » (audio/demo/) par synthèse.

Musique adaptative : 5 pistes de même longueur, jouées ensemble et en boucle (ré majeur, 92 battements
par minute, 16 mesures) ; on les fait entrer une à une avec les paliers (voir scripts/demo/son.gd) :
  musique_0 : nappe et célesta (place endormie, écran titre)
  musique_1 : + harpe en arpèges          (palier 1, les lanternes)
  musique_2 : + basse et percussions douces (palier 2, la fontaine)
  musique_3 : + mélodie de flûte          (palier 3, les glycines)
  musique_4 : + cordes et chœur           (palier 4, les vitraux)
et musique_final (le final, sans boucle).

Effets : captures, élan, sauts, atterrissage, paliers, interface, feu d'artifice, eau…

Lancer depuis le dossier projet :  py outils/composer_demo.py      (il faut numpy)
"""
import wave
from pathlib import Path

import numpy as np

DOSSIER = Path(__file__).resolve().parent.parent / "audio" / "demo"
SR = 44100
rng = np.random.default_rng(2026)

# ------------------------------------------------------------------ outils


def hz(midi):
    return 440.0 * 2.0 ** ((np.asarray(midi, dtype=float) - 69.0) / 12.0)


def temps(duree):
    return np.arange(int(SR * duree)) / SR


def enveloppe(n, attaque, decroissance, maintien=0.0, relache=0.0):
    """Attaque linéaire puis décroissance exponentielle (sons percussifs) ou maintien + relâche."""
    t = np.arange(n) / SR
    e = np.where(t < attaque, t / max(attaque, 1e-5), 1.0)
    if maintien > 0.0:
        fin = attaque + maintien
        e = np.where(t > fin, np.clip(1.0 - (t - fin) / max(relache, 1e-5), 0.0, 1.0), e)
    else:
        e = e * np.exp(-np.maximum(t - attaque, 0.0) / max(decroissance, 1e-5))
    return e


def passe_bas(x, coupure):
    """Filtre passe-bas à un pôle (coupure fixe ou tableau)."""
    coupure = np.broadcast_to(np.asarray(coupure, dtype=float), x.shape)
    a = 1.0 - np.exp(-2.0 * np.pi * coupure / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def passe_bas_rapide(x, coupure):
    """Passe-bas par FFT (coupure fixe, adoucie) : beaucoup plus rapide sur les longs signaux."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    g = 1.0 / np.sqrt(1.0 + (f / coupure) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * g, n)


def passe_haut_rapide(x, coupure):
    n = len(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    g = 1.0 - 1.0 / np.sqrt(1.0 + (f / coupure) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * g, n)


def reverb(x, duree=2.2, humide=0.3, brillance=6000.0, graine=1):
    """Réverbération par convolution avec un bruit à décroissance exponentielle (stéréo en sortie)."""
    r = np.random.default_rng(graine)
    n = int(SR * duree)
    t = np.arange(n) / SR
    sorties = []
    for canal in range(2):
        ir = r.standard_normal(n) * np.exp(-t * 6.9 / duree)
        ir = passe_bas_rapide(ir, brillance)
        ir[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
        taille = len(x) + n
        y = np.fft.irfft(np.fft.rfft(x, taille) * np.fft.rfft(ir, taille), taille)[: len(x) + n]
        sec = np.concatenate([x, np.zeros(n)])
        sorties.append(sec * (1.0 - humide) + y * humide * 0.9)
    return np.stack(sorties, axis=1)


def normaliser(x, crete=0.89):
    m = np.max(np.abs(x)) + 1e-9
    return x * (crete / m)


def ecrire(nom, x, crete=0.89):
    DOSSIER.mkdir(parents=True, exist_ok=True)
    x = normaliser(x, crete)
    if x.ndim == 1:
        x = x[:, None]
    # Petite rampe de sortie pour éviter les clics.
    r = min(len(x), int(0.004 * SR))
    x[-r:] *= np.linspace(1, 0, r)[:, None]
    donnees = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(str(DOSSIER / f"{nom}.wav"), "wb") as f:
        f.setnchannels(x.shape[1])
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(donnees.tobytes())
    print(f"  {nom}.wav  {len(x) / SR:.2f} s")


def cloche(f0, duree, brillance=1.0, decroissance=1.2):
    """Cloche / célesta : partiels inharmoniques qui décroissent à des vitesses différentes."""
    t = temps(duree)
    x = np.zeros_like(t)
    for rapport, amp, dec in [(1.0, 1.0, 1.0), (2.0, 0.5, 0.7), (2.76, 0.35 * brillance, 0.45),
                              (5.4, 0.22 * brillance, 0.25), (8.93, 0.12 * brillance, 0.15)]:
        x += amp * np.sin(2 * np.pi * f0 * rapport * t) * np.exp(-t / (decroissance * dec))
    x *= np.minimum(1.0, t / 0.002)
    return x


def corde_pincee(f0, duree, brillance=0.5, graine=0):
    """Harpe : algorithme de Karplus-Strong."""
    r = np.random.default_rng(graine)
    n = int(SR * duree)
    periode = max(2, int(SR / f0))
    tampon = r.uniform(-1, 1, periode)
    tampon = passe_bas_rapide(np.tile(tampon, 4), 2000 + 8000 * brillance)[:periode]
    y = np.zeros(n)
    for i in range(n):
        j = i % periode
        y[i] = tampon[j]
        tampon[j] = 0.996 * 0.5 * (tampon[j] + tampon[(j + 1) % periode])
    return y


def flute(f0, duree, vibrato=5.2):
    t = temps(duree)
    v = 1.0 + 0.006 * np.sin(2 * np.pi * vibrato * t) * np.minimum(1.0, t / 0.4)
    phase = 2 * np.pi * np.cumsum(f0 * v) / SR
    x = np.sin(phase) + 0.25 * np.sin(2 * phase) + 0.08 * np.sin(3 * phase)
    souffle = passe_bas_rapide(rng.standard_normal(len(t)), 3000) * 0.04
    return (x + souffle) * enveloppe(len(t), 0.08, 0, maintien=max(duree - 0.25, 0.01), relache=0.2)


def nappe(frequences, duree, coupure=1800.0, desaccord=0.004):
    """Nappe douce : dents de scie légèrement désaccordées, filtrées."""
    t = temps(duree)
    x = np.zeros_like(t)
    for f0 in frequences:
        for d in (-desaccord, 0.0, desaccord):
            phase = (f0 * (1 + d) * t + rng.random()) % 1.0
            x += (2 * phase - 1) * 0.33
    return passe_bas_rapide(x, coupure)


def choeur(frequences, duree):
    """Chœur « ah » : sinus riches filtrés par deux formants."""
    t = temps(duree)
    x = np.zeros_like(t)
    for f0 in frequences:
        v = 1 + 0.004 * np.sin(2 * np.pi * (4.5 + rng.random()) * t + rng.random() * 6)
        phase = 2 * np.pi * np.cumsum(f0 * v) / SR
        for k in range(1, 14):
            fk = f0 * k
            gain = np.exp(-((fk - 800) / 300) ** 2) + 0.6 * np.exp(-((fk - 1150) / 400) ** 2) + 0.15
            x += gain * np.sin(k * phase) / k
    return x


def bruit(duree):
    return rng.standard_normal(int(SR * duree))


def placer(piste, son, debut, gain=1.0):
    a = int(debut * SR)
    if a >= len(piste):
        return
    b = min(len(piste), a + len(son))
    piste[a:b] += son[: b - a] * gain


# ------------------------------------------------------------------ musique

BPM = 92.0
TEMPS = 60.0 / BPM
MESURE = 4 * TEMPS
MESURES = 16
DUREE = MESURES * MESURE
N = int(SR * DUREE)
# Ré majeur : D - Bm - G - A, deux fois, puis D - F#m - G - A, G - A - D - D.
ACCORDS = [
    [50, 54, 57], [47, 50, 54], [43, 47, 50], [45, 49, 52],
    [50, 54, 57], [47, 50, 54], [43, 47, 50], [45, 49, 52],
    [50, 54, 57], [42, 45, 49], [43, 47, 50], [45, 49, 52],
    [43, 47, 50], [45, 49, 52], [50, 54, 57], [50, 54, 57],
]
PENTA = [62, 64, 66, 69, 71, 74, 76, 78, 81, 83, 86]   # ré majeur pentatonique


def boucler(x):
    """Rend une piste stéréo bouclable : la queue de réverbération revient au début."""
    tete = x[:N].copy()
    queue = x[N:]
    tete[: len(queue)] += queue[: N]
    return tete


def piste_nappe():
    p = np.zeros(N + SR * 3)
    for m, acc in enumerate(ACCORDS):
        f = hz(np.array(acc) + 12)
        s = nappe(f, MESURE + 1.2, coupure=1400) * enveloppe(int(SR * (MESURE + 1.2)), 0.7, 0, MESURE - 0.2, 1.2)
        placer(p, s, m * MESURE, 0.22)
    # Célesta : quelques notes de la gamme, rares et douces.
    for m in range(MESURES):
        for k in range(2):
            if rng.random() < 0.7:
                note = PENTA[rng.integers(3, len(PENTA))] + 12
                placer(p, cloche(hz(note), 2.5, 0.6, 0.9), m * MESURE + (k * 2 + rng.integers(0, 2)) * TEMPS, 0.10)
    return boucler(reverb(p, 3.5, 0.45, 5000, graine=1))


def piste_harpe():
    p = np.zeros(N + SR * 3)
    for m, acc in enumerate(ACCORDS):
        notes = [acc[0] + 12, acc[1] + 12, acc[2] + 12, acc[0] + 24, acc[2] + 12, acc[1] + 12, acc[0] + 24, acc[1] + 24]
        for k, note in enumerate(notes):
            placer(p, corde_pincee(hz(note), 1.6, 0.4, graine=m * 8 + k), m * MESURE + k * TEMPS / 2, 0.16)
    return boucler(reverb(p, 2.6, 0.35, 6500, graine=2))


def piste_rythme():
    p = np.zeros(N + SR * 3)
    for m, acc in enumerate(ACCORDS):
        # Basse ronde sur les temps 1 et 3.
        for k, b in enumerate([0, 2, 3]):
            t = temps(TEMPS * (2 if k == 0 else 1))
            f0 = hz(acc[0] - 12)
            s = (np.sin(2 * np.pi * f0 * t) + 0.3 * np.sin(4 * np.pi * f0 * t)) * enveloppe(len(t), 0.01, 0.6)
            placer(p, s, m * MESURE + b * TEMPS, 0.32)
        # Tambour sur cadre (grave) et grelots.
        for b in range(4):
            if b in (0, 2):
                t = temps(0.5)
                s = np.sin(2 * np.pi * (70 + 60 * np.exp(-t * 30)) * t) * enveloppe(len(t), 0.002, 0.18)
                placer(p, s, m * MESURE + b * TEMPS, 0.35)
            for c in range(2):
                g = passe_haut_rapide(bruit(0.12), 7000) * enveloppe(int(0.12 * SR), 0.002, 0.03)
                placer(p, g, m * MESURE + (b + c * 0.5) * TEMPS, 0.05 if c else 0.08)
    return boucler(reverb(p, 1.6, 0.18, 7000, graine=3))


def piste_melodie():
    p = np.zeros(N + SR * 3)
    # Une phrase de 4 mesures en pentatonique, variée sur les 16.
    phrase = [(74, 1.5), (76, 0.5), (78, 1), (81, 1), (78, 2), (76, 1), (74, 1),
              (71, 1.5), (74, 0.5), (76, 2), (78, 1), (76, 1), (74, 4)]
    debut = 0.0
    for repetition in range(2):
        for note, duree in phrase:
            n = note + (12 if repetition == 1 and note < 76 else 0)
            placer(p, flute(hz(n), duree * TEMPS + 0.1), debut, 0.20)
            debut += duree * TEMPS
    return boucler(reverb(p, 3.0, 0.4, 7000, graine=4))


def piste_cordes():
    p = np.zeros(N + SR * 3)
    for m, acc in enumerate(ACCORDS):
        f = hz(np.array(acc) + 12)
        d = MESURE + 1.0
        s = choeur(f, d) * enveloppe(int(SR * d), 0.9, 0, MESURE - 0.4, 1.0)
        placer(p, s, m * MESURE, 0.07)
        c = nappe(hz(np.array(acc) + 24), d, coupure=3500, desaccord=0.006) * enveloppe(int(SR * d), 0.5, 0, MESURE - 0.3, 1.0)
        placer(p, c, m * MESURE, 0.10)
    return boucler(reverb(p, 4.0, 0.5, 6000, graine=5))


def musique_final():
    duree = 26.0
    p = np.zeros(int(SR * (duree + 4)))
    progression = [[50, 54, 57], [43, 47, 50], [47, 50, 54], [45, 49, 52], [50, 54, 57]]
    longueurs = [4.0, 4.0, 4.0, 4.0, 10.0]
    t0 = 0.0
    for acc, d in zip(progression, longueurs):
        f = hz(np.array(acc) + 12)
        placer(p, choeur(f, d + 1.5) * enveloppe(int(SR * (d + 1.5)), 0.6, 0, d - 0.3, 1.5), t0, 0.10)
        placer(p, nappe(hz(np.array(acc) + 24), d + 1.5, 4000) * enveloppe(int(SR * (d + 1.5)), 0.4, 0, d - 0.3, 1.5), t0, 0.12)
        for k in range(int(d * 2)):
            note = acc[k % 3] + 24 + (12 if k % 4 == 3 else 0)
            placer(p, corde_pincee(hz(note), 1.4, 0.6, graine=k + int(t0)), t0 + k * 0.5, 0.15)
        t = temps(1.2)
        placer(p, np.sin(2 * np.pi * (55 + 40 * np.exp(-t * 8)) * t) * enveloppe(len(t), 0.003, 0.5), t0, 0.5)
        t0 += d
    # Envolée de cloches à l'ouverture des ailes.
    for k, note in enumerate([74, 76, 78, 81, 83, 86, 88, 90, 93]):
        placer(p, cloche(hz(note), 3.0, 0.8), 16.0 + k * 0.12, 0.14)
    melodie = [(78, 1), (81, 1), (83, 2), (81, 1), (78, 1), (76, 2), (74, 1), (76, 1), (78, 2), (81, 4)]
    t1 = 8.0
    for note, d in melodie:
        placer(p, flute(hz(note), d * 0.62 + 0.1), t1, 0.22)
        t1 += d * 0.62
    return reverb(p, 4.0, 0.45, 7000, graine=6)


# ------------------------------------------------------------------ effets


def effets():
    # Captures : une note claire (sa hauteur suit le combo, voir son.gd) avec un scintillement.
    t = temps(1.2)
    scintille = passe_haut_rapide(bruit(1.2), 6000) * enveloppe(len(t), 0.001, 0.08) * 0.25
    ecrire("note", reverb(cloche(hz(81), 1.2, 0.8, 0.5) + scintille, 1.2, 0.25, 9000, 10))
    ecrire("attraper", reverb(cloche(hz(86), 0.9, 1.2, 0.35) * 0.8 + scintille[: int(0.9 * SR)] * 1.5, 1.0, 0.2, 9000, 11))
    s = np.zeros(int(SR * 1.6))
    for k, note in enumerate([81, 85, 88, 93, 97]):
        placer(s, cloche(hz(note), 1.0, 1.0, 0.4), k * 0.045, 0.5)
    ecrire("attraper_irise", reverb(s, 1.4, 0.3, 10000, 12))
    s = np.zeros(int(SR * 3.5))
    for note in [62, 66, 69, 74, 78, 81]:
        placer(s, cloche(hz(note), 3.2, 0.9, 1.4), 0.0, 0.35)
    t = temps(1.5)
    placer(s, np.sin(2 * np.pi * (45 + 60 * np.exp(-t * 6)) * t) * enveloppe(len(t), 0.003, 0.5), 0, 0.9)
    placer(s, passe_bas_rapide(bruit(1.2), 2500) * enveloppe(int(1.2 * SR), 0.3, 0.3), 0, 0.15)
    ecrire("attraper_legendaire", reverb(s, 3.0, 0.4, 8000, 13))

    # Mouvements.
    t = temps(0.45)
    x = bruit(0.45)
    balayage = 800 + 5000 * np.sin(np.pi * t / 0.45)
    ecrire("elan", passe_bas(x, balayage) * enveloppe(len(t), 0.03, 0.12))
    t = temps(0.25)
    ecrire("saut", passe_bas(bruit(0.25), 2500 + 3000 * t / 0.25) * enveloppe(len(t), 0.01, 0.06) * 0.7)
    s = np.zeros(int(SR * 0.8))
    placer(s, passe_bas(bruit(0.3), 5000) * enveloppe(int(0.3 * SR), 0.005, 0.06), 0, 0.5)
    for k, note in enumerate([86, 90, 93]):
        placer(s, cloche(hz(note), 0.5, 1.0, 0.2), k * 0.03, 0.3)
    ecrire("double_saut", reverb(s, 0.8, 0.2, 9000, 14))
    t = temps(2.0)
    vent = passe_bas(bruit(2.0), 900 + 400 * np.sin(2 * np.pi * 0.7 * t))
    ecrire("planer", vent * enveloppe(len(t), 0.4, 0, 1.0, 0.6) * 0.6)
    t = temps(0.35)
    coup = np.sin(2 * np.pi * (60 + 50 * np.exp(-t * 40)) * t) * enveloppe(len(t), 0.002, 0.08)
    ecrire("atterrir", coup + passe_bas(bruit(0.35), 1800) * enveloppe(len(t), 0.002, 0.04) * 0.6)
    t = temps(0.12)
    ecrire("pas", passe_haut_rapide(passe_bas_rapide(bruit(0.12), 4500), 900) * enveloppe(len(t), 0.001, 0.02), 0.5)

    # Paliers et monument.
    s = np.zeros(int(SR * 4.0))
    for k, note in enumerate([62, 69, 74, 78, 81, 86]):
        placer(s, cloche(hz(note), 3.5, 0.7, 1.3), k * 0.09, 0.3)
    placer(s, choeur(hz(np.array([62, 66, 69, 74])), 3.5) * enveloppe(int(3.5 * SR), 0.4, 0, 1.8, 1.3), 0.1, 0.06)
    t = temps(1.6)
    placer(s, np.sin(2 * np.pi * (40 + 50 * np.exp(-t * 5)) * t) * enveloppe(len(t), 0.004, 0.6), 0, 0.8)
    ecrire("palier", reverb(s, 3.5, 0.4, 7000, 15))
    t = temps(1.0)
    phase = 2 * np.pi * np.cumsum(hz(74 + 24 * (t / 1.0) ** 1.5)) / SR
    gliss = np.sin(phase) * enveloppe(len(t), 0.05, 0, 0.6, 0.35) * 0.4
    gliss += passe_haut_rapide(bruit(1.0), 7000) * enveloppe(len(t), 0.2, 0, 0.5, 0.3) * 0.2
    ecrire("lumiere_vers_monument", reverb(gliss, 1.5, 0.35, 9000, 16))

    # Interface.
    t = temps(0.08)
    ecrire("ui_clic", np.sin(2 * np.pi * 1800 * t) * enveloppe(len(t), 0.001, 0.015) + passe_haut_rapide(bruit(0.08), 4000) * enveloppe(len(t), 0.001, 0.006) * 0.4, 0.6)
    t = temps(0.35)
    phase = 2 * np.pi * np.cumsum(500 + 1200 * t / 0.35) / SR
    ecrire("ui_apparition", reverb(np.sin(phase) * enveloppe(len(t), 0.01, 0.08) * 0.6 + passe_bas(bruit(0.35), 3000) * enveloppe(len(t), 0.05, 0.06) * 0.3, 0.6, 0.2, 9000, 17), 0.6)
    s = np.zeros(int(SR * 2.0))
    for k, note in enumerate([62, 66, 69, 74, 78, 81, 86, 90]):
        placer(s, corde_pincee(hz(note), 1.5, 0.6, graine=40 + k), k * 0.05, 0.4)
    ecrire("banniere", reverb(s, 2.0, 0.3, 8000, 18))
    s = np.zeros(int(SR * 3.0))
    for k, note in enumerate([74, 78, 81, 86]):
        placer(s, cloche(hz(note), 2.5, 0.8, 0.9), k * 0.14, 0.35)
        placer(s, flute(hz(note), 0.5), k * 0.14, 0.15)
    ecrire("record", reverb(s, 2.5, 0.35, 8000, 19))
    s = np.zeros(int(SR * 1.2))
    for k, note in enumerate([76, 71]):
        placer(s, cloche(hz(note), 0.8, 0.4, 0.3), k * 0.12, 0.35)
    ecrire("combo_perdu", reverb(s, 1.0, 0.25, 6000, 20))

    # Feu d'artifice : sifflement qui monte, puis détonation et crépitements.
    s = np.zeros(int(SR * 3.5))
    t = temps(1.0)
    phase = 2 * np.pi * np.cumsum(1500 + 1800 * t) / SR
    placer(s, np.sin(phase) * enveloppe(len(t), 0.2, 0, 0.6, 0.2) * 0.15 + passe_haut_rapide(bruit(1.0), 3000) * 0.05, 0)
    t = temps(2.0)
    placer(s, passe_bas_rapide(bruit(2.0), 1500) * enveloppe(len(t), 0.002, 0.25) + np.sin(2 * np.pi * (50 + 40 * np.exp(-t * 10)) * t) * enveloppe(len(t), 0.002, 0.4), 1.0, 0.9)
    for k in range(60):
        c = passe_haut_rapide(bruit(0.03), 3000) * enveloppe(int(0.03 * SR), 0.001, 0.006)
        placer(s, c, 1.15 + rng.random() * 1.6, 0.15 + 0.15 * rng.random())
    ecrire("feu_artifice", reverb(s, 2.5, 0.35, 7000, 21))
    t = temps(0.7)
    ecrire("eclaboussure", passe_bas(bruit(0.7), 3500 * np.exp(-t * 3) + 500) * enveloppe(len(t), 0.005, 0.15))

    # Ambiances en boucle : la fontaine qui coule, et le vent doux sur la place.
    duree = 8.0
    t = temps(duree)
    eau = passe_bas_rapide(bruit(duree), 2500) * 0.5 + passe_haut_rapide(bruit(duree), 5000) * 0.15
    eau *= 1.0 + 0.25 * passe_bas_rapide(bruit(duree), 3)
    ecrire("fontaine", np.stack([eau, np.roll(eau, 2000)], axis=1), 0.6)
    vent = passe_bas_rapide(bruit(duree), 500) * (1.0 + 0.5 * np.sin(2 * np.pi * t / duree))
    ecrire("vent", np.stack([vent, np.roll(vent, 7000)], axis=1), 0.5)


if __name__ == "__main__":
    print("Musique :")
    ecrire("musique_0", piste_nappe(), 0.5)
    ecrire("musique_1", piste_harpe(), 0.45)
    ecrire("musique_2", piste_rythme(), 0.45)
    ecrire("musique_3", piste_melodie(), 0.42)
    ecrire("musique_4", piste_cordes(), 0.42)
    ecrire("musique_final", musique_final(), 0.85)
    print("Effets :")
    effets()
