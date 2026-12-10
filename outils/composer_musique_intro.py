"""Compose la musique de l'intro (audio/intro/musique_intro.wav), calée sur la voix de 63 s.

Nappes douces en ré majeur, clochettes de célesta, glissandos aux moments clés. Pendant
« Mais au nord… l'Oubli », l'harmonie s'assombrit et un vent froid monte. Puis le papillon se pose :
grande montée lumineuse et retour du ré majeur pendant le recul de la caméra, et un dernier carillon
pour le titre.

Lancer :  py outils/composer_musique_intro.py   (depuis le dossier projet ; il faut numpy)
Les repères (secondes) sont ceux de scripts/intro.gd.
"""
import wave
from pathlib import Path

import numpy as np

SR = 24000
DUREE = 92.0
POSE = 66.5        # le papillon se pose
TITRE = 79.5       # le titre apparaît
N = int(SR * DUREE)
t = np.arange(N) / SR
rng = np.random.default_rng(2026)

nappe = np.zeros(N)
cloches = np.zeros(N)
grave = np.zeros(N)
air = np.zeros(N)


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def fenetre(debut, fin, montee, descente):
    """Enveloppe douce (sinus²) : 0 avant debut, 1 entre les rampes, 0 après fin."""
    e = np.zeros(N)
    a, b = int(debut * SR), min(N, int(fin * SR))
    if b <= a:
        return e
    x = t[a:b]
    m = np.clip((x - debut) / max(montee, 1e-3), 0, 1)
    d = np.clip((fin - x) / max(descente, 1e-3), 0, 1)
    e[a:b] = np.sin(m * np.pi / 2) ** 2 * np.sin(d * np.pi / 2) ** 2
    return e


ACCORDS = {
    "Dmaj9": [38, 50, 57, 61, 64, 66],
    "Bm9": [35, 47, 54, 57, 61, 62],
    "Gmaj7": [31, 43, 50, 54, 59, 61],
    "Asus2": [33, 45, 52, 59, 64],
    "Gm9": [31, 43, 50, 55, 58, 57],
    "Ebmaj7": [27, 39, 46, 50, 55, 57],
    "Dhaut": [38, 50, 57, 62, 64, 66, 69, 73],
}

# (début, fin, accord, éclat) : chaque nappe déborde sur la suivante pour un fondu enchaîné.
GRILLE = [
    (0.0, 8.0, "Dmaj9", 0.8), (6.0, 14.0, "Bm9", 0.8), (12.0, 20.0, "Gmaj7", 0.85),
    (18.0, 25.0, "Asus2", 0.9), (23.0, 31.0, "Dmaj9", 1.0), (29.5, 37.0, "Bm9", 0.9),
    (35.5, 43.0, "Gmaj7", 0.9), (41.5, 48.5, "Dmaj9", 1.0), (47.0, 54.0, "Asus2", 0.9),
    (53.0, 59.0, "Gm9", 0.7), (57.5, 65.0, "Ebmaj7", 0.6),
    (POSE - 0.3, 73.5, "Dhaut", 1.25), (72.0, 78.5, "Gmaj7", 1.1), (77.5, DUREE, "Dhaut", 1.2),
]


def note_nappe(midi, debut, fin, amp, brillance):
    f = hz(midi)
    env = fenetre(debut, fin, 2.5, 3.0)
    a, b = int(max(0, debut) * SR), min(N, int(fin * SR))
    x = t[a:b]
    son = np.zeros_like(x)
    for desaccord in (-0.0013, 0.0, 0.0011):
        phase = rng.uniform(0, 2 * np.pi)
        son += np.sin(2 * np.pi * f * (1 + desaccord) * x + phase)
        son += brillance * 0.22 * np.sin(2 * np.pi * 2 * f * (1 + desaccord) * x + phase)
        son += brillance * 0.07 * np.sin(2 * np.pi * 3 * f * (1 + desaccord) * x + phase)
    trem = 1.0 + 0.18 * np.sin(2 * np.pi * rng.uniform(0.12, 0.25) * x + rng.uniform(0, 6))
    nappe[a:b] += son * trem * env[a:b] * amp


for debut, fin, nom, eclat in GRILLE:
    notes = ACCORDS[nom]
    for i, m in enumerate(notes):
        basse = i == 0
        amp = (0.10 if basse else 0.05) * eclat
        note_nappe(m, debut, fin + 1.5, amp, 0.4 if basse else eclat)


def cloche(midi, debut, amp, duree=2.2):
    f = hz(midi)
    a = int(debut * SR)
    b = min(N, a + int(duree * 2.5 * SR))
    if a >= N:
        return
    x = t[a:b] - debut
    son = np.zeros_like(x)
    for rang, poids in ((1.0, 1.0), (2.0, 0.32), (3.0, 0.1), (4.07, 0.05)):
        son += poids * np.sin(2 * np.pi * f * rang * x) * np.exp(-x / (duree / rang ** 0.7))
    son *= np.clip(x / 0.004, 0, 1)
    cloches[a:b] += son * amp


def tons(nom, bas=74, haut=93):
    classes = {m % 12 for m in ACCORDS[nom]}
    return [m for m in range(bas, haut + 1) if m % 12 in classes]


# Clochettes éparses, jamais pendant l'Oubli ; plus présentes après la pose.
for debut, fin, nom, eclat in GRILLE:
    if nom in ("Gm9", "Ebmaj7"):
        continue
    densite = 0.55 if fin <= 53 else 1.1
    temps = debut + 1.0
    while temps < min(fin, DUREE - 6):
        cloche(rng.choice(tons(nom)), temps, rng.uniform(0.05, 0.11) * (0.8 if fin <= 53 else 1.2))
        temps += rng.uniform(0.6, 1.6) / densite


def glissando(debut, nom, nombre, pas, amp, bas=74):
    hauteurs = tons(nom, bas, bas + 30)
    for i in range(nombre):
        cloche(hauteurs[min(i, len(hauteurs) - 1)], debut + i * pas, amp * (0.7 + 0.3 * i / nombre))


glissando(22.6, "Dmaj9", 7, 0.07, 0.12)               # « … les LIFE »
glissando(42.1, "Dmaj9", 9, 0.06, 0.13, 79)           # « … un papillon d'or »
glissando(POSE - 0.5, "Dhaut", 14, 0.055, 0.17, 69)   # il se pose
for m, decal in ((74, 0.0), (81, 0.02), (90, 0.05), (88, 0.4)):   # carillon du titre
    cloche(m, TITRE + decal, 0.16, 3.5)

# Graves : pédale de ré tenue, et le grondement sourd de l'Oubli (deux notes qui battent).
grave += 0.10 * np.sin(2 * np.pi * hz(26) * t) * fenetre(0.0, 53.5, 6.0, 3.0)
grave += 0.13 * (np.sin(2 * np.pi * hz(26) * t) + 0.8 * np.sin(2 * np.pi * hz(26) * 1.006 * t)) * fenetre(53.0, POSE + 0.5, 3.0, 1.0)
grave += 0.12 * np.sin(2 * np.pi * hz(26) * t) * fenetre(POSE - 0.2, DUREE, 0.3, 8.0)

# Vent froid (bruit filtré) qui monte avec l'Oubli, puis souffle ascendant jusqu'à la pose.
bruit = rng.standard_normal(N)
spectre = np.fft.rfft(bruit)
freqs = np.fft.rfftfreq(N, 1 / SR)
vent = np.fft.irfft(spectre * np.exp(-((freqs - 500) / 350) ** 2), N)
vent /= np.abs(vent).max()
air += 0.09 * vent * fenetre(53.0, POSE + 0.3, 6.0, 0.6) * (1 + 0.5 * np.sin(2 * np.pi * 0.3 * t))
# Scintillement aigu qui monte de deux octaves dans les 4 s avant la pose.
k = np.clip((t - (POSE - 4.0)) / 4.0, 0, 1)
f_montee = hz(81) * 2 ** (2 * k)
phase = 2 * np.pi * np.cumsum(f_montee) / SR
air += 0.05 * np.sin(phase) * (0.5 + 0.5 * np.sin(2 * np.pi * 11 * t)) * fenetre(POSE - 4.0, POSE + 0.2, 3.5, 0.15)
# Voile de lumière très aigu sur les passages clairs (l'« air » féerique).
for m in (93, 97, 100):
    air += 0.012 * np.sin(2 * np.pi * hz(m) * t + rng.uniform(0, 6)) * (0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(0.05, 0.1) * t)) \
        * (fenetre(0.0, 53.0, 8.0, 4.0) + fenetre(POSE, DUREE, 2.0, 8.0))

mix = nappe + cloches + grave + air

# Réverbération de cathédrale (queue de 5 s), par convolution.
lg = int(5.0 * SR)
tr = np.arange(lg) / SR
ir = rng.standard_normal(lg) * np.exp(-tr / 1.25)
ir_spectre = np.fft.rfft(ir)
ir = np.fft.irfft(ir_spectre * np.exp(-np.fft.rfftfreq(lg, 1 / SR) / 4000), lg)   # queue plus sombre
ir[: int(0.02 * SR)] *= np.linspace(0, 1, int(0.02 * SR))
ir /= np.sqrt((ir ** 2).sum())
taille = 1 << int(np.ceil(np.log2(N + lg)))
humide = np.fft.irfft(np.fft.rfft(mix, taille) * np.fft.rfft(ir, taille), taille)[:N]
mix = 0.75 * mix + 0.55 * humide

# Nuances : discrète sous la voix, pleine après la pose, fondu final.
nuance = 0.5 + 0.5 * np.clip((t - 62.5) / (POSE - 62.5), 0, 1)
nuance *= np.clip(t / 3.0, 0, 1) * np.clip((DUREE - t) / 7.0, 0, 1)
mix *= nuance
mix *= 0.85 / np.abs(mix).max()

sortie = Path(__file__).resolve().parent.parent / "audio" / "intro" / "musique_intro.wav"
with wave.open(str(sortie), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype("<i2").tobytes())
print("écrit", sortie, f"{DUREE:.0f} s")
