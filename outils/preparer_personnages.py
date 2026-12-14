"""Prépare les personnages jouables à partir des .glb animés de Meshy :

  py outils/preparer_personnages.py

- allège les textures (2048 px, JPEG de bonne qualité) sans toucher au maillage ;
- détache la cape et la robe des jambes, et leur ajoute des rangées d'os « tissu_<colonne>_<rang> »
  que scripts/personnages/tissu.gd fait bouger comme du vrai tissu ;
- ajoute l'os « mixamorig:Spine1 » quand il manque (les poses du jeu s'en servent).
"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from voir_personnage import Glb

ICI = os.path.dirname(os.path.abspath(__file__))
SOURCES = os.path.join(ICI, "..", "..", "documents", "visuels")
SORTIE = os.path.join(ICI, "..", "modeles", "personnages")
TAILLE_TEXTURE = 2048


def doux(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Atelier(Glb):
    def __init__(self, chemin):
        super().__init__(chemin)
        self.vues = []
        for v in self.d["bufferViews"]:
            o = v.get("byteOffset", 0)
            self.vues.append(bytes(self.bin[o:o + v["byteLength"]]))
        self.repos = self.globales(self.locales("", 0))
        # poids par os (dense) : plus simple à redistribuer
        self.dense = np.zeros((len(self.pos), len(self.os)))
        np.add.at(self.dense, (np.arange(len(self.pos))[:, None], self.joints), self.poids)
        self.nom_os = [self.noms[j] for j in self.os]

    def rang(self, nom):
        return self.nom_os.index(nom)

    def ajouter_os(self, nom, parent, monde):
        """Nouvel os droit (axes du monde) placé en `monde`, enfant du nœud nommé `parent`."""
        n = len(self.d["nodes"])
        p = self.noms.index(parent)
        local = np.linalg.inv(self.repos[p])
        m = np.eye(4)
        m[:3, 3] = monde
        l = local @ m
        r = l[:3, :3]
        w = np.sqrt(max(0.0, 1 + r[0, 0] + r[1, 1] + r[2, 2])) / 2
        if w > 0.05:
            q = [(r[2, 1] - r[1, 2]) / (4 * w), (r[0, 2] - r[2, 0]) / (4 * w), (r[1, 0] - r[0, 1]) / (4 * w), w]
        else:
            val, vec = np.linalg.eigh(r + r.T)
            q = list(vec[:, -1]) + [0.0]
        q = (np.array(q) / np.linalg.norm(q)).tolist()
        self.d["nodes"].append({"name": nom, "translation": l[:3, 3].tolist(), "rotation": q})
        self.d["nodes"][p].setdefault("children", []).append(n)
        self.noms.append(nom)
        self.parent[n] = p
        self.repos[n] = m
        self.os.append(n)
        self.nom_os.append(nom)
        self.inverse = np.concatenate([self.inverse, np.linalg.inv(m)[None]])
        self.dense = np.concatenate([self.dense, np.zeros((len(self.pos), 1))], 1)
        return len(self.os) - 1

    def ajouter_spine1(self):
        if "mixamorig:Spine1" in self.noms:
            return
        a, b = self.noms.index("mixamorig:Spine"), self.noms.index("mixamorig:Spine2")
        moitie = np.array(self.d["nodes"][b]["translation"]) / 2
        n = len(self.d["nodes"])
        self.d["nodes"].append({"name": "mixamorig:Spine1", "translation": moitie.tolist(), "children": [b]})
        e = self.d["nodes"][a]["children"]
        e[e.index(b)] = n
        self.d["nodes"][b]["translation"] = moitie.tolist()
        for an in self.d["animations"]:
            for c in an["channels"]:
                if c["target"]["node"] == b and c["target"]["path"] == "translation":
                    i = an["samplers"][c["sampler"]]["output"]
                    self.remplacer(i, (self.acc(i) - moitie).astype(np.float32))
        self.noms.append("mixamorig:Spine1")
        self.parent[n], self.parent[b] = a, n
        self.repos = self.globales(self.locales("", 0))
        self.os.append(n)
        self.nom_os.append("mixamorig:Spine1")
        self.inverse = np.concatenate([self.inverse, np.linalg.inv(self.repos[n])[None]])
        self.dense = np.concatenate([self.dense, np.zeros((len(self.pos), 1))], 1)

    def remplacer(self, i, valeurs):
        a = self.d["accessors"][i]
        self.vues.append(valeurs.tobytes())
        a.update(bufferView=len(self.vues) - 1, byteOffset=0, count=len(valeurs),
                 componentType={"float32": 5126, "uint8": 5121}[valeurs.dtype.name])
        a.pop("sparse", None)
        if "min" in a:
            a["min"], a["max"] = np.atleast_1d(valeurs.min(0)).tolist(), np.atleast_1d(valeurs.max(0)).tolist()

    def poser_chaines(self, masse, u, hauteurs, place, parent, tour, prefixe="tissu", chaine=True):
        """Crée les os de tissu et y reporte `masse` (part de poids à confier au tissu, par sommet).
        u : colonne (réelle) de chaque sommet ; place(colonne, hauteur) -> point ; parent(colonne) -> nom d'os."""
        nb = int(tour)
        ids = []
        for c in range(nb):
            p, rangs = parent(c), []
            for k, h in enumerate(hauteurs):
                nom = "%s_%d_%d" % (prefixe, c, k)
                rangs.append(self.ajouter_os(nom, p, place(c, h)))
                if chaine:
                    p = nom
            ids.append(rangs)
        y = self.pos[:, 1]
        h = np.array(hauteurs)
        milieux = (h[:-1] + h[1:]) / 2        # l'os k porte le morceau entre les rangs k et k+1
        v = np.clip(np.interp(-y, -milieux, np.arange(len(milieux))), 0, len(milieux) - 1)
        k0 = np.minimum(v.astype(int), len(milieux) - 2)
        fv = v - k0
        c0 = np.floor(u).astype(int)
        fu = u - c0
        ids = np.array(ids)
        boucle = self.boucle
        for dc, pc in ((0, 1 - fu), (1, fu)):
            c = (c0 + dc) % nb if boucle else np.clip(c0 + dc, 0, nb - 1)
            for dk, pk in ((0, 1 - fv), (1, fv)):
                np.add.at(self.dense, (np.arange(len(y)), ids[c, k0 + dk]), masse * pc * pk)

    def textures(self):
        m = self.d["materials"][0]
        normale = self.d["textures"][m["normalTexture"]["index"]]["source"]
        for i, im in enumerate(self.d["images"]):
            img = Image.open(io.BytesIO(self.vues[im["bufferView"]])).convert("RGB")
            if img.width > TAILLE_TEXTURE:
                img = img.resize((TAILLE_TEXTURE, TAILLE_TEXTURE), Image.LANCZOS)
            f = io.BytesIO()
            img.save(f, "JPEG", quality=95 if i == normale else 92, subsampling=0)
            self.vues[im["bufferView"]] = f.getvalue()
            im["mimeType"] = "image/jpeg"

    def enregistrer(self, chemin):
        ordre = np.argsort(-self.dense, 1)[:, :4]
        w = np.take_along_axis(self.dense, ordre, 1)
        w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
        a = self.d["meshes"][0]["primitives"][0]["attributes"]
        self.remplacer(a["JOINTS_0"], ordre.astype(np.uint8))
        self.remplacer(a["WEIGHTS_0"], w.astype(np.float32))
        self.remplacer(self.d["skins"][0]["inverseBindMatrices"],
                       self.inverse.transpose(0, 2, 1).reshape(-1, 16).astype(np.float32))
        self.d["skins"][0]["joints"] = self.os
        self.textures()
        # on ne garde que les morceaux encore utilisés
        utiles, sortie, vues = {}, b"", []
        for o in self.d["accessors"] + self.d["images"]:
            i = o["bufferView"]
            if i not in utiles:
                sortie += b"\0" * (-len(sortie) % 4)
                v = {"buffer": 0, "byteOffset": len(sortie), "byteLength": len(self.vues[i])}
                if i < len(self.d["bufferViews"]):
                    v.update({k: x for k, x in self.d["bufferViews"][i].items() if k in ("byteStride", "target")})
                utiles[i] = len(vues)
                vues.append(v)
                sortie += self.vues[i]
            o["bufferView"] = utiles[i]
        sortie += b"\0" * (-len(sortie) % 4)
        self.d["bufferViews"], self.d["buffers"] = vues, [{"byteLength": len(sortie)}]
        j = json.dumps(self.d, separators=(",", ":")).encode()
        j += b" " * (-len(j) % 4)
        with open(chemin, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(sortie)))
            f.write(struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(sortie), 0x004E4942) + sortie)
        print("%s : %.1f Mo, %d os" % (os.path.basename(chemin), os.path.getsize(chemin) / 1e6, len(self.os)))


def jambe(n):
    return any(k in n for k in ("UpLeg", "Leg", "Foot", "Toe"))


def seigneur():
    """Le seigneur à la cape : 7 colonnes de 7 os, accrochées au dos et (aux bords) aux bras."""
    g = Atelier(os.path.join(SOURCES, "Meshy_AI_The_Gilded_Sovereign_20261214_animate.glb"))
    g.boucle = False
    x, y, z = g.pos.T
    cape_os = [i for i, n in enumerate(g.nom_os) if n.startswith("Bone_") and 14 <= int(n[5:]) <= 31]
    jambes = [i for i, n in enumerate(g.nom_os) if jambe(n)]
    epee = g.dense[:, g.rang("Bone_012")] > 0.25
    part = g.dense[:, cape_os].sum(1)
    # La cape est derrière les jambes : limite arrière relevée sur des coupes horizontales du modèle.
    creux = np.interp(y, [0.0, 0.1, 0.2, 0.35, 0.55, 0.7, 0.8, 1.0, 1.25], [0.2, 0.12, 0.08, 0.086, 0.075, 0.1, 0.111, 0.113, 0.095])
    rond = np.where(y > 0.7, np.sqrt(np.clip(1 - (x / 0.215) ** 2, 0, 1)), 1.0)
    derriere = z < -creux * rond
    cote = np.abs(x) > np.interp(y, [0.1, 0.35, 0.55, 0.8, 1.0, 1.25], [0.16, 0.172, 0.175, 0.215, 0.215, 0.23])
    cape = (y > 0.1) & (y < 1.45) & ~epee & (derriere | cote) & ((part > 0.02) | (y < 0.75))
    # En bas : tout ce qui est hors du cylindre d'une jambe (botte, revers) est de la cape.
    ecart = np.hypot(np.abs(x) - 0.111, z - np.interp(y, [0.1, 0.35, 0.55, 0.7], [-0.015, -0.01, 0.025, 0.03]))
    rayon = np.interp(y, [0.1, 0.2, 0.33, 0.37, 0.51, 0.54, 0.7], [0.07, 0.066, 0.076, 0.096, 0.099, 0.086, 0.1])
    bas = (y > 0.1) & (y < 0.6) & ~epee
    cape = np.where(bas, (ecart > rayon) & ((z < 0.03) | (np.abs(x) > 0.21)), cape)
    # Vote entre voisins : pas de sommet isolé du mauvais côté de la limite.
    cle = np.unique(np.round(g.pos * 20000).astype(int), axis=0, return_inverse=True)[1].ravel()
    nb_cle = cle.max() + 1
    aretes = cle[np.concatenate([g.tri[:, [0, 1]], g.tri[:, [1, 2]], g.tri[:, [2, 0]]])]
    voix = np.zeros(nb_cle)
    voix[cle] = cape
    for _ in range(8):
        somme, poids = voix * 1.5, np.full(nb_cle, 1.5)
        for a, b in ((0, 1), (1, 0)):
            np.add.at(somme, aretes[:, a], voix[aretes[:, b]])
            np.add.at(poids, aretes[:, a], 1.0)
        voix = (somme / poids > 0.5).astype(float)
    cape = np.where((y > 0.1) & (y < 0.75) & ~epee, voix[cle] > 0.5, cape)    # les pans de la tunique, pris à moitié dans la cape, reviennent au corps
    corps = ~cape & (part > 0)
    g.dense[corps & (y >= 0.72), g.rang("mixamorig:Hips")] += part[corps & (y >= 0.72)]
    botte = corps & (y < 0.72)      # une botte est rigide : toute à sa jambe (ou à son pied)
    for i in (i for i, n in enumerate(g.nom_os) if n.endswith("Hips")):
        g.dense[botte & (y < 0.5), i] = 0
    for cote_os, v in (("Left", botte & (x > 0) & (y < 0.56)), ("Right", botte & (x <= 0) & (y < 0.56)),
                       ("LeftUp", botte & (x > 0) & (y >= 0.56)), ("RightUp", botte & (x <= 0) & (y >= 0.56))):
        g.dense[v, g.rang("mixamorig:%sLeg" % cote_os)] += np.maximum(0, 1 - g.dense[v][:, [i for i in range(len(g.os)) if i not in cape_os]].sum(1))    # une botte ne suit que sa propre jambe (sinon elle s'étire vers l'autre en courant)
    for cote_os, autre in (("Left", x < -0.005), ("Right", x > 0.005)):
        for i in jambes:
            if cote_os in g.nom_os[i]:
                v = autre & ~cape & (y < 0.78)
                j = g.rang(g.nom_os[i].replace(cote_os, "Right" if cote_os == "Left" else "Left"))
                g.dense[v, j] += g.dense[v, i]
                g.dense[v, i] = 0
    masse = np.where(cape, part + g.dense[:, jambes].sum(1), 0.0)
    g.dense[:, cape_os] = 0
    g.dense[np.ix_(cape, jambes)] = 0
    # sous le bras, la cape pend : elle ne suit plus la rotation du bras
    bras = [i for i, n in enumerate(g.nom_os) if any(k in n for k in ("Arm", "Hand"))]
    garde = doux(1.18, 1.40, y)
    enleve = g.dense[:, bras].sum(1) * (1 - garde) * cape
    g.dense[:, bras] *= np.where(cape, garde, 1.0)[:, None]
    masse += enleve
    nb, hauteurs = 7, [1.38, 1.18, 0.97, 0.76, 0.55, 0.34, 0.13]
    demi = lambda h: np.interp(h, [0.13, 0.3, 0.45, 0.6, 1.0, 1.3, 1.4], [0.30, 0.42, 0.52, 0.50, 0.46, 0.42, 0.40])
    u = np.clip((x / demi(y) + 1) / 2 * (nb - 1), 0, nb - 1 - 1e-6)
    pc = g.pos[cape]

    def place(c, h):
        but = (2 * c / (nb - 1) - 1) * demi(h)
        d = ((pc[:, 0] - but) / 0.05) ** 2 + ((pc[:, 1] - h) / 0.04) ** 2
        w = np.exp(-d / 2) + 1e-12
        return np.array([but, h, (pc[:, 2] * w).sum() / w.sum()])

    g.poser_chaines(masse, u, hauteurs, place, lambda c: "mixamorig:LeftArm" if c == nb - 1 else
                    "mixamorig:RightArm" if c == 0 else "mixamorig:Spine2", nb)
    print("cape : %d sommets" % cape.sum())
    g.ajouter_spine1()
    g.enregistrer(os.path.join(SORTIE, "seigneur.glb"))


def robe(source, sortie, taille, hauteurs, chaussures=None, manches=None, nb=12):
    """Une robe longue : `nb` colonnes d'os tout autour, accrochées au bassin. Les jambes ne la tirent plus.
    taille : hauteurs (début, fin) où le tissu prend le relais du corps ; chaussures(x, y, z) : sommets qui
    suivent un peu les pieds ; manches(x, y, z) : sommets de manche tirés à tort par les jambes."""
    g = Atelier(os.path.join(SOURCES, source))
    g.boucle = True
    g.pos = g.pos.astype(np.float32)
    x, y, z = g.pos.T                  # vues sur g.pos : elles suivent ses changements
    jambes = [i for i, n in enumerate(g.nom_os) if jambe(n)]
    if manches is not None:
        for cote, v in (("Left", manches(x, y, z) & (x > 0)), ("Right", manches(x, y, z) & (x < 0))):
            g.dense[v, g.rang("mixamorig:%sForeArm" % cote)] += g.dense[v][:, jambes].sum(1)
            g.dense[np.ix_(v, jambes)] = 0
    chaussure = chaussures(x, y, z) if chaussures is not None else np.zeros(len(x), bool)
    # Les chaussures sont soudées au bas de la robe : elles bougent un peu, sans jamais la déchirer.
    g.dense[np.ix_(chaussure, jambes)] *= 0.3
    g.dense[chaussure, g.rang("mixamorig:Hips")] += 1 - g.dense[chaussure].sum(1)
    part = g.dense[:, jambes].sum(1) * ~chaussure
    g.dense[np.ix_(~chaussure, jambes)] = 0
    tissu = part > 0.3

    # Milieu de la robe à chaque hauteur (la traîne recule, la taille est plus en avant).
    niveaux = np.linspace(0.0, taille[0], 14)
    milieux = []
    for h in niveaux:
        zz = z[tissu & (np.abs(y - h) < 0.06)]
        milieux.append((zz.min() + zz.max()) / 2 if len(zz) else milieux[-1])
    cz = np.interp(y, niveaux, milieux)
    angle = np.arctan2(x, z - cz)            # 0 devant, +90° à gauche du personnage
    rayon = np.hypot(x, z - cz)

    # Le dessous est un disque plat qui ferme la robe : on le creuse en suivant l'intérieur de la paroi,
    # toujours nettement en dessous d'elle, pour que l'ourlet puisse onduler.
    ns, pas = 36, 0.04
    case = ((angle + np.pi) / (2 * np.pi) * ns).astype(int) % ns
    paroi = np.zeros((ns, 10))
    for k in range(10):
        v = tissu & (y >= k * pas) & (y < (k + 1) * pas)
        np.maximum.at(paroi[:, k], case[v], rayon[v])
    paroi = np.minimum.accumulate(np.where(paroi > 0, paroi, 9.0), 1)
    paroi = np.minimum(paroi, np.minimum(np.roll(paroi, 1, 0), np.roll(paroi, -1, 0)))
    plat = np.where((y < 0.03) & ~chaussure & tissu & (rayon < 0.85 * paroi[case, 0]))[0]
    for i in plat:
        y[i] += 0.8 * pas * max(0, (rayon[i] < 0.72 * paroi[case[i]]).sum() - 1)
    g.remplacer(g.d["meshes"][0]["primitives"][0]["attributes"]["POSITION"], g.pos)

    s = doux(taille[0], taille[1], y)
    g.dense[:, g.rang("mixamorig:Hips")] += part * (1 - s)
    u = (angle / (2 * np.pi) * nb) % nb
    p, ap, rp = g.pos[tissu], angle[tissu], rayon[tissu]

    def place(c, h):
        a = 2 * np.pi * c / nb
        e = (ap - a + np.pi) % (2 * np.pi) - np.pi
        w = np.exp(-(e / 0.2) ** 2 / 2 - ((p[:, 1] - h) / 0.04) ** 2 / 2) + 1e-12
        w *= rp > 0.6 * np.interp(h, niveaux, [rayon[tissu & (np.abs(y - n) < 0.06)].max(initial=0.1) for n in niveaux]) * 0.6
        r = (rp * w).sum() / w.sum()
        return np.array([np.sin(a) * r, h, np.interp(h, niveaux, milieux) + np.cos(a) * r])

    g.poser_chaines(part * s, u, hauteurs, place, lambda c: "mixamorig:Hips", nb)
    print("robe : %d sommets, dessous creusé : %d" % (tissu.sum(), len(plat)))
    if manches is not None:
        poser_manches(g, x, y, z)
    g.ajouter_spine1()
    g.enregistrer(os.path.join(SORTIE, sortie))


def poser_manches(g, x, y, z):
    """Grandes manches (modèle bras écartés) : 4 colonnes de 4 os pendues le long de chaque bras."""
    g.boucle = False
    colonnes, hauteurs = [0.26, 0.42, 0.58, 0.74], [1.40, 1.16, 0.92, 0.68]
    for lettre, cote, sens in (("g", "Left", 1), ("d", "Right", -1)):
        bras = [i for i, n in enumerate(g.nom_os) if cote in n and any(k in n for k in ("Arm", "Hand"))]
        main = [i for i in bras if "Hand" in g.nom_os[i]]
        v = (x * sens > 0.2) & (y < 1.42) & (g.dense[:, bras].sum(1) > 0.3)
        v &= ~((g.dense[:, main].sum(1) > 0.5) & (y > 1.30))
        garde = np.where(v, doux(1.33, 1.41, y), 1.0)
        masse = g.dense[:, bras].sum(1) * (1 - garde)
        g.dense[:, bras] *= garde[:, None]
        profondeur = float(z[v].mean())
        u = np.clip((x * sens - colonnes[0]) / (colonnes[1] - colonnes[0]), 0, len(colonnes) - 1 - 1e-6)
        g.poser_chaines(masse, u, hauteurs, lambda c, h: np.array([sens * colonnes[c], h, profondeur]),
                        lambda c: "mixamorig:%s%s" % (cote, "Arm" if colonnes[c] < 0.45 else "ForeArm"),
                        len(colonnes), "manche_" + lettre, False)
        print("manche %s : %d sommets" % (lettre, v.sum()))


def niham():
    robe("niham.glb", "niham.glb", (1.02, 0.86), [0.98, 0.82, 0.66, 0.50, 0.35, 0.20, 0.05],
         chaussures=lambda x, y, z: (y < 0.16) & (np.abs(x) < 0.10) & (z > 0.14))


def miss_tea():
    robe("Meshy_AI_Gilded_Empress_of_Candlelight_20261214_animate.glb", "miss_tea.glb", (1.17, 1.02),
         [1.12, 0.95, 0.77, 0.59, 0.41, 0.23, 0.05],
         manches=lambda x, y, z: (y > 0.62) & (np.abs(x) > 0.43))


if __name__ == "__main__":
    seigneur()
    niham()
    miss_tea()
