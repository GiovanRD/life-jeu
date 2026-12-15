"""Calcule les masques des tenues : où sont le métal, le tissu et les gemmes de chaque personnage.

  py outils/preparer_tenues.py [yuston niham seigneur miss_tea]

Écrit modeles/personnages/tenues/<id>_masque.png (1024 px), lu par shaders/personnages/tenue.gdshader :
  rouge = métal (broderies, bijoux, boucles), vert = tissu (cuir : un tiers), bleu = gemme.
Noir = peau, visage, cheveux : le shader les laisse exactement comme dans le modèle.
Les .glb ne sont jamais modifiés. Le classement part de la couleur, de la carte métal/rugosité du modèle et de
la position du point sur le corps (en mètres, modèle debout, +Z devant).
"""
import os, sys
import cv2
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from voir_personnage import Glb, tampon

ICI = os.path.dirname(os.path.abspath(__file__))
MODELES = os.path.join(ICI, "..", "modeles")
SORTIE = os.path.join(MODELES, "personnages", "tenues")
TAILLE = 1024
# Boîte du visage : hauteurs (bas, haut) et demi-largeur, en mètres.
VISAGES = {"yuston": (1.70, 9, 9), "seigneur": (1.69, 9, 9), "niham": (1.63, 1.83, 0.052), "miss_tea": (1.63, 1.83, 0.06)}


def rampe(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def etaler(m, n):
    return cv2.dilate(m.astype(np.uint8), np.ones((2 * n + 1, 2 * n + 1), np.uint8)) > 0


def rogner(m, n):
    return cv2.erode(m.astype(np.uint8), np.ones((2 * n + 1, 2 * n + 1), np.uint8)) > 0


class Atlas:
    """Tout ce qu'on sait de chaque point de la texture."""

    def __init__(self, chemin):
        g = Glb(chemin)
        lire = lambda role: cv2.resize(np.asarray(g.image(role).convert("RGB")), (TAILLE, TAILLE),
                                       interpolation=cv2.INTER_AREA).astype(np.float32)
        self.alb, mr = lire("baseColorTexture"), lire("metallicRoughnessTexture")
        self.rug, self.met = mr[..., 1], mr[..., 2]
        p, self.plein = tampon(g.uv[:, 0] * TAILLE - 0.5, g.uv[:, 1] * TAILLE - 0.5, np.zeros(len(g.uv)), g.pos, g.tri,
                               TAILLE, TAILLE)
        # Les triangles minuscules passent entre les points de la texture : on y note aussi leurs sommets,
        # leurs milieux d'arêtes et leur centre.
        poids = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1], [.5, .5, 0], [0, .5, .5], [.5, 0, .5], [1 / 3] * 3])
        ou = np.clip((np.einsum("kj,tjc->tkc", poids, g.uv[g.tri]) * TAILLE).astype(int), 0, TAILLE - 1)
        pos = np.einsum("kj,tjc->tkc", poids, g.pos[g.tri])
        vide = ~self.plein[ou[..., 1], ou[..., 0]]
        p[ou[..., 1][vide], ou[..., 0][vide]] = pos[vide]
        self.plein[ou[..., 1][vide], ou[..., 0][vide]] = True
        self.uv_tri, self.centres = g.uv[g.tri], pos[:, -1]
        self.x, self.y, self.z = p[..., 0], p[..., 1], p[..., 2]
        self.ax = np.abs(self.x)
        # Teinte lue sur une couleur un peu adoucie : les pixels sombres isolés n'ont pas de teinte sûre.
        r, v, b = (cv2.GaussianBlur(self.alb, (0, 0), 1.0)[..., i] for i in range(3))
        self.lum = self.alb @ np.array([0.30, 0.59, 0.11], np.float32)
        self.lum_douce = 0.30 * r + 0.59 * v + 0.11 * b
        self.roux = (r - v) / np.maximum(r, 8)         # peau et cheveux : fort ; or : moyen ; tissu blanc : faible
        self.chaud = r - b
        self.vert = v - np.maximum(r, b)
        self.vert_rouge = np.minimum(v - r, (v - b) * 4)


def boite(a, x=(-9, 9), y=(-9, 9), z=(-9, 9)):
    return (a.x >= x[0]) & (a.x <= x[1]) & (a.y >= y[0]) & (a.y <= y[1]) & (a.z >= z[0]) & (a.z <= z[1])


def yuston(a):
    capuche = (a.y < 1.70) & (a.roux < 0.10) & (a.lum_douce < 80) & ((a.ax > 0.085) | (a.z < 0.0))
    tete = (a.y > 1.635) | ((a.y > 1.52) & (a.ax < 0.10) & (a.z > -0.02) & (a.lum_douce > 62) & (a.roux > 0.17))
    tete |= boite(a, (-0.075, 0.075), (1.59, 9), (0.02, 9))
    broche = boite(a, (-0.06, 0.06), (1.49, 1.575), (0.10, 9))
    mains = (a.ax > 0.60) & (a.roux > 0.20) & (a.lum_douce > 70)
    protege = (tete & ~broche & ~capuche) | mains
    gemme = (a.vert > 14) & (a.lum > 22)
    blanc = (a.lum_douce > 125) & (a.roux < 0.17)
    metal = rampe(44, 72, a.lum) * rampe(14, 26, a.chaud) * (a.roux < 0.34) * ~blanc * ~capuche
    cuir = (a.y < 0.46) | ((a.ax > 0.44) & (a.lum_douce < 90)) | (boite(a, (-0.15, 0.2), (0.9, 1.5), (0.02, 9)) & (a.roux > 0.10))
    cuir &= (a.roux > 0.06) & (a.lum_douce < 100)
    return protege, metal, np.where(cuir, 0.33, 1.0), gemme


def niham(a):
    cheveux = (a.roux > 0.285) & (a.y > 1.10) & (a.lum_douce < 110)
    tete = (a.y > 1.585) & (a.ax < 0.11) & (a.z > 0.13) & (a.lum_douce > 60) & ((a.roux > 0.12) | (a.ax < 0.055))
    peau = (a.roux > 0.15) & (a.lum_douce > 118) & (a.y > 1.36) & (a.ax < 0.14) & (a.z > 0.1)
    peau = rogner(etaler(peau, 4), 4)                       # les ombres et la chaîne posées sur la peau en font partie
    peau |= (a.ax > 0.60) & (a.y > 1.45) & (a.roux > 0.19) & (a.lum_douce > 75)                # mains
    peau |= boite(a, (-0.12, 0.12), (-1, 0.18), (0.1, 9)) & (a.roux > 0.165) & (a.lum_douce > 135)        # pieds
    broche = boite(a, (-0.034, 0.14), (1.495, 1.58), (0.19, 9)) & (a.lum_douce < 165)
    boucles = (a.x > 0.055) & (a.y > 1.62) & (a.y < 1.735) & (a.roux < 0.27) & (a.lum_douce < 140)
    peigne = (a.y > 1.725) & (a.y < 1.845) & (a.roux < 0.275) & (((a.ax > 0.07) & (a.y > 1.775)) | (a.z < 0.06))        # peigne et bandeau
    protege = (cheveux | tete | peau | (a.y > 1.655)) & ~broche & ~boucles & ~peigne
    # Mèches fines : les quelques pixels sans teinte sûre, au milieu des cheveux, restent des cheveux.
    reste = (a.plein & ~protege & ~boucles & (a.y > 1.30)).astype(np.uint8)
    _, n, stats, _ = cv2.connectedComponentsWithStats(reste, connectivity=4)
    protege |= (stats[:, cv2.CC_STAT_AREA] < 90)[n] & (n > 0) & ~peigne
    devant = boite(a, (-0.034, 0.034), (0.85, 1.6), (0.2, 9)) | boite(a, (-0.07, 0.07), (0, 0.12), (0.2, 9)) | peigne | boucles
    gemme = rogner(etaler((a.vert_rouge > 9) & (a.lum > 14) & devant, 1), 1) & (a.roux < 0.05)
    gemme |= (((a.x - 0.004) / 0.0105) ** 2 + ((a.y - 1.540) / 0.015) ** 2 < 1) & (a.z > 0.2)        # la broche, à moitié dans l'ombre
    creme = (a.lum_douce > 135) & (a.roux < 0.16)
    metal = rampe(42, 74, a.lum) * rampe(12, 26, a.chaud) * (a.roux < 0.31) * ~creme
    return protege, metal, np.ones_like(metal), gemme


def seigneur(a):
    mou = (a.met < 90) & (a.rug > 95)                       # peau, cheveux (et chemise) : ni métal, ni cuir
    mou &= (a.lum_douce > 62) | (a.y > 1.55) | ((a.ax < 0.10) & (a.y > 1.38))        # plus sombre : cuir usé
    chemise = mou & (a.ax > 0.36) & (a.ax < 0.62) & (a.roux < 0.22)
    gemme = (a.vert > 26) & (a.lum > 24)
    protege = (mou & ~chemise & ~gemme) | (a.y > 1.70)
    metal = rampe(24, 46, a.lum) * rampe(14, 26, a.chaud) * (a.met > 110)
    cuir = (a.met < 110) & ~chemise
    return protege, metal, np.where(cuir, 0.33, 1.0), gemme


def miss_tea(a):
    mou = a.met < 75
    collier = boite(a, (-0.07, 0.07), (1.43, 1.60), (0.0, 9)) & (a.met > 26) & (a.chaud / np.maximum(a.alb[..., 0], 8) > 0.56)
    visage = boite(a, (-0.062, 0.062), (1.62, 1.86), (0.12, 9))
    meches = (a.ax > 0.07) & (a.ax < 0.14) & (a.y > 1.49) & (a.y < 1.612) & (a.z > 0.0)        # boucles de cheveux
    protege = (mou & ~collier) | visage | meches
    metal = rampe(40, 78, a.lum) * np.maximum(rampe(135, 175, a.met), collier)
    gemme = (a.lum_douce > 175) & (a.ax < 0.04) & (a.y > 1.20) & (a.y < 1.56) & (a.met > 75)        # perles
    return protege, metal, np.ones_like(metal), gemme


def fabriquer(nom):
    a = Atlas(os.path.join(MODELES, "yuston.glb") if nom == "yuston" else os.path.join(MODELES, "personnages", nom + ".glb"))
    protege, metal, tissu, gemme = globals()[nom](a)
    protege &= a.plein
    # Une tache isolée de quelques pixels n'est pas une gemme.
    nb, etiquettes, stats, _ = cv2.connectedComponentsWithStats((gemme & a.plein & ~protege).astype(np.uint8), connectivity=8)
    gemme = (stats[:, cv2.CC_STAT_AREA] >= 6)[etiquettes] & (etiquettes > 0)
    gemme = cv2.GaussianBlur(gemme.astype(np.float32), (0, 0), 0.8)
    metal = metal * (1 - gemme)
    tissu = tissu * (1 - metal) * (1 - gemme)
    m = np.stack([metal, tissu, gemme], -1).astype(np.float32)
    # La peau et les cheveux gardent une marge d'un pixel, et les vides entre les morceaux prennent la valeur
    # la plus proche : rien ne déborde quand la texture est lue de loin.
    m[etaler(protege, 1)] = 0
    # Le visage (toute la tête pour les hommes) est revu triangle par triangle : rien ne doit y toucher.
    bas, haut, large = VISAGES[nom]
    c = a.centres
    tete = (c[:, 1] > bas) & (c[:, 1] < haut) & (np.abs(c[:, 0]) < large) & ((c[:, 2] > 0.02) | (haut > 1.9))
    points = np.zeros((TAILLE, TAILLE), bool)
    for s, e in ((0, 1), (1, 2), (2, 0)):                   # le long de chaque arête, même très fine
        for t in np.linspace(0, 1, 40):
            q = np.clip(((a.uv_tri[tete, s] * (1 - t) + a.uv_tri[tete, e] * t) * TAILLE).astype(int), 0, TAILLE - 1)
            points[q[:, 1], q[:, 0]] = True
    m[etaler(points, 1)] = 0
    a.plein |= points
    _, proche = cv2.distanceTransformWithLabels((~a.plein).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
    ou = np.zeros(proche.max() + 1, int)
    ou[proche[a.plein]] = np.flatnonzero(a.plein)
    m = m.reshape(-1, 3)[ou[proche]]
    os.makedirs(SORTIE, exist_ok=True)
    cv2.imwrite(os.path.join(SORTIE, nom + "_masque.png"), np.round(np.clip(m, 0, 1)[..., ::-1] * 255).astype(np.uint8))
    n = a.plein.sum()
    print("%-9s métal %4.1f %%  tissu %4.1f %%  gemmes %4.2f %%  intact (peau, cheveux) %4.1f %%" % (
        nom, *(100 * m.reshape(TAILLE, TAILLE, 3)[a.plein].sum(0) / n), 100 * (m.reshape(TAILLE, TAILLE, 3)[a.plein].sum(1) < 0.01).sum() / n))


if __name__ == "__main__":
    for nom in sys.argv[1:] or ["yuston", "niham", "seigneur", "miss_tea"]:
        fabriquer(nom)
