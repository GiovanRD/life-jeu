"""Compose les sons courts des jeux du casino (audio/casino/*.wav).

Tout est calculé ici, rien n'est téléchargé. Usage : py outils/composer_casino.py
Les volumes d'écoute sont réglés dans scripts/casino/ecran_casino.gd (VOLUMES).
"""
import pathlib
import wave

import numpy as np

TAUX = 44100
SORTIE = pathlib.Path(__file__).resolve().parent.parent / "audio" / "casino"
hasard = np.random.default_rng(7)


def temps(duree):
    return np.arange(int(TAUX * duree)) / TAUX


def note(freq, duree, chute=6.0, partiels=((1, 1.0),), attaque=0.002):
    """Son frappé : des partiels qui s'éteignent, les plus aigus d'abord."""
    t = temps(duree)
    s = sum(a * np.sin(2 * np.pi * freq * k * t) * np.exp(-t * chute * (0.6 + 0.4 * k)) for k, a in partiels)
    return s * np.minimum(t / attaque, 1.0)


def glisse(f1, f2, duree, chute=6.0):
    t = temps(duree)
    f = f2 + (f1 - f2) * np.exp(-t / duree * 5)
    return np.sin(2 * np.pi * np.cumsum(f) / TAUX) * np.exp(-t * chute) * np.minimum(t / 0.002, 1.0)


def bruit(duree, bas, haut, chute):
    """Souffle filtré entre deux fréquences."""
    n = int(TAUX * duree)
    spectre = np.fft.rfft(hasard.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / TAUX)
    spectre *= 1 / (1 + (bas / np.maximum(f, 1)) ** 4) / (1 + (f / haut) ** 4)
    s = np.fft.irfft(spectre, n)
    t = temps(duree)
    return s / np.abs(s).max() * np.exp(-t * chute) * np.minimum(t / 0.001, 1.0)


def poser(duree, *morceaux):
    """Mélange des (début en secondes, volume, son)."""
    piste = np.zeros(int(TAUX * duree))
    for debut, volume, s in morceaux:
        i = int(debut * TAUX)
        s = s[: len(piste) - i]
        piste[i : i + len(s)] += s * volume
    return piste


CLOCHE = ((1, 1.0), (2.01, 0.45), (3.02, 0.25), (4.1, 0.12))
PIECE = ((1, 1.0), (2.42, 0.6), (4.17, 0.35))


def arpege(notes, pas, duree, chute=5.0):
    return poser(duree, *[(i * pas, 0.8, note(f, duree - i * pas, chute, CLOCHE)) for i, f in enumerate(notes)])


SONS = {
    "clic": lambda: poser(0.06, (0, 0.8, note(1500, 0.05, 90)), (0, 0.4, bruit(0.03, 1500, 7000, 160))),
    "jeton": lambda: poser(0.16, (0, 0.8, note(2350, 0.12, 45, PIECE)), (0.028, 0.55, note(2900, 0.12, 55, PIECE)), (0, 0.5, bruit(0.04, 1200, 6000, 120))),
    "carte": lambda: poser(0.17, (0, 0.9, bruit(0.15, 900, 5200, 26)), (0.055, 0.5, bruit(0.05, 300, 1600, 80))),
    "bille": lambda: poser(0.07, (0, 0.8, note(3300, 0.06, 80, PIECE)), (0, 0.3, bruit(0.02, 2000, 9000, 200))),
    "cran": lambda: poser(0.06, (0, 0.9, note(950, 0.05, 95, ((1, 1), (2.7, 0.5)))), (0, 0.5, bruit(0.02, 900, 6000, 220))),
    "bumper": lambda: poser(0.24, (0, 0.9, glisse(620, 190, 0.22, 16)), (0, 0.5, note(1250, 0.2, 22, CLOCHE)), (0, 0.4, bruit(0.03, 400, 4000, 130))),
    "batteur": lambda: poser(0.11, (0, 0.9, glisse(240, 90, 0.1, 34)), (0, 0.5, bruit(0.04, 300, 2600, 90))),
    "rouleau": lambda: poser(0.18, (0, 1.0, glisse(210, 95, 0.16, 24)), (0, 0.4, note(1400, 0.1, 50, PIECE)), (0, 0.5, bruit(0.05, 300, 3000, 80))),
    "levier": lambda: poser(0.42, (0, 0.6, bruit(0.16, 500, 2400, 14)), (0.13, 0.9, glisse(260, 110, 0.2, 18)), (0.14, 0.4, note(820, 0.22, 20, PIECE)),
                            (0.27, 0.3, note(1150, 0.12, 40, PIECE))),
    "piece": lambda: poser(0.34, (0, 0.7, note(1975, 0.1, 20, PIECE)), (0.065, 0.9, note(2637, 0.27, 15, PIECE))),
    "cible": lambda: poser(0.26, (0, 0.8, note(1318, 0.25, 15, CLOCHE)), (0.05, 0.6, note(1760, 0.2, 18, CLOCHE))),
    "lancer": lambda: poser(0.40, (0, 0.8, glisse(140, 520, 0.36, 8)), (0, 0.5, bruit(0.36, 400, 3200, 9))),
    # Do majeur qui monte ; le gros gain ajoute une octave et des étincelles.
    "gain": lambda: arpege([1046.5, 1318.5, 1568.0, 2093.0], 0.085, 0.95),
    "gros_gain": lambda: poser(1.9, (0, 0.9, arpege([784, 1046.5, 1318.5, 1568, 2093, 2637], 0.095, 1.9, 3.2)), (0.6, 0.5, arpege([1046.5, 1318.5, 1568], 0.0, 1.3, 2.6)),
                               *[(0.62 + i * 0.07, 0.16, note(f, 0.4, 14, PIECE)) for i, f in enumerate([3136, 4186, 3520, 4699, 3951, 5274, 4186])]),
    # Deux notes douces qui descendent : on ne se moque pas du joueur.
    "perdu": lambda: poser(0.6, (0, 0.8, note(392, 0.5, 9, ((1, 1), (2, 0.2)), 0.008)), (0.14, 0.8, note(329.6, 0.46, 8, ((1, 1), (2, 0.2)), 0.008))),
}


def main():
    SORTIE.mkdir(parents=True, exist_ok=True)
    for nom, composer in SONS.items():
        s = composer()
        fin = int(0.012 * TAUX)
        s[-fin:] *= np.linspace(1, 0, fin)
        s = np.tanh(s * 1.1 / np.abs(s).max())
        s = s / np.abs(s).max() * 0.82
        with wave.open(str(SORTIE / f"{nom}.wav"), "wb") as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(TAUX)
            f.writeframes((s * 32767).astype("<i2").tobytes())
        print(f"{nom:10s} {len(s) / TAUX:.2f} s  efficace {np.sqrt((s ** 2).mean()):.3f}")


if __name__ == "__main__":
    main()
