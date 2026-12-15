"""Dessine un personnage .glb animé dans une image, sans fenêtre ni carte graphique (numpy + Pillow).

  py outils/voir_personnage.py modele.glb sortie.png "Walking:0.2:0,Walking:0.5:180"

Chaque vue est « clip:temps:angle » (angle 0 = de face, 180 = de dos) ; « repos:0:0 » = pose de repos.
Sert à contrôler un modèle (peau, cape, textures) quand on ne veut pas lancer le jeu.
"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image

TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NB = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, chemin):
        b = open(chemin, "rb").read()
        n = struct.unpack("<I", b[12:16])[0]
        self.d = json.loads(b[20:20 + n])
        self.bin = b[20 + n + 8:]
        d = self.d
        self.noms = [x.get("name", "") for x in d["nodes"]]
        self.parent = {c: i for i, x in enumerate(d["nodes"]) for c in x.get("children", [])}
        q = d["meshes"][0]["primitives"][0]
        a = q["attributes"]
        self.pos, self.nor, self.uv = (self.acc(a[k]).astype(float) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
        self.joints = self.acc(a["JOINTS_0"]).astype(int)
        self.poids = self.acc(a["WEIGHTS_0"]).astype(float)
        if self.poids.max() > 1.5:
            self.poids /= self.poids.max()
        self.poids /= np.maximum(self.poids.sum(1, keepdims=True), 1e-9)
        self.tri = self.acc(q["indices"]).reshape(-1, 3).astype(int)
        self.os = d["skins"][0]["joints"]
        self.inverse = self.acc(d["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float)

    def acc(self, i):
        a = self.d["accessors"][i]
        v = self.d["bufferViews"][a["bufferView"]]
        t, n = np.dtype(TYPES[a["componentType"]]), NB[a["type"]]
        debut = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        pas = v.get("byteStride", t.itemsize * n)
        if pas == t.itemsize * n:
            r = np.frombuffer(self.bin, t, a["count"] * n, debut)
        else:
            r = np.stack([np.frombuffer(self.bin, t, n, debut + k * pas) for k in range(a["count"])])
        return r.reshape(a["count"], n) if n > 1 else r

    def image(self, role="baseColorTexture"):
        m = self.d["materials"][0]["pbrMetallicRoughness"]
        src = self.d["images"][self.d["textures"][m[role]["index"]]["source"]]
        v = self.d["bufferViews"][src["bufferView"]]
        return Image.open(io.BytesIO(self.bin[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]))

    def locales(self, clip, temps):
        """Transformations locales de chaque nœud : liste de [translation, rotation, échelle]."""
        l = [[np.array(x.get("translation", [0, 0, 0]), float), np.array(x.get("rotation", [0, 0, 0, 1]), float),
              np.array(x.get("scale", [1, 1, 1]), float)] for x in self.d["nodes"]]
        for an in self.d.get("animations", []):
            if an["name"] != clip:
                continue
            for c in an["channels"]:
                s = an["samplers"][c["sampler"]]
                t, v = self.acc(s["input"]), self.acc(s["output"]).astype(float)
                k = int(np.clip(np.searchsorted(t, temps) - 1, 0, len(t) - 1))
                k2 = min(k + 1, len(t) - 1)
                f = 0.0 if k2 == k else float(np.clip((temps - t[k]) / (t[k2] - t[k]), 0, 1))
                a, b = v[k], v[k2]
                if c["target"]["path"] == "rotation":
                    if np.dot(a, b) < 0:
                        b = -b
                    r = a + (b - a) * f
                    l[c["target"]["node"]][1] = r / np.linalg.norm(r)
                else:
                    l[c["target"]["node"]][0 if c["target"]["path"] == "translation" else 2] = a + (b - a) * f
        return l

    def globales(self, l):
        g = {}

        def calc(i):
            if i not in g:
                t, q, e = l[i]
                x, y, z, w = q
                m = np.eye(4)
                m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                                      [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                                      [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * e
                m[:3, 3] = t
                g[i] = calc(self.parent[i]) @ m if i in self.parent else m
            return g[i]
        for i in range(len(self.noms)):
            calc(i)
        return g

    def poser(self, clip, temps, poids=None, joints=None):
        g = self.globales(self.locales(clip, temps))
        m = np.stack([g[j] @ self.inverse[k] for k, j in enumerate(self.os)])
        return peau(self.pos, m, self.joints if joints is None else joints, self.poids if poids is None else poids)


def peau(pos, m, joints, poids):
    h = np.concatenate([pos, np.ones((len(pos), 1))], 1)
    return np.einsum("vk,vkij,vj->vi", poids, m[joints], h)[:, :3]


def tampon(x, y, z, valeurs, tri, l, h):
    """Étale `valeurs` (par sommet) sur une image l × h : (image de flottants, pixels couverts)."""
    img = np.zeros((h, l, valeurs.shape[1]), np.float32)
    prof = np.full((h, l), -1e9, np.float32)
    for a, b, c in tri:
        xs, ys = x[[a, b, c]], y[[a, b, c]]
        x0, x1 = max(int(np.floor(xs.min())), 0), min(int(np.ceil(xs.max())), l - 1)
        y0, y1 = max(int(np.floor(ys.min())), 0), min(int(np.ceil(ys.max())), h - 1)
        d = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
        if x1 < x0 or y1 < y0 or abs(d) < 1e-9:
            continue
        gx, gy = np.arange(x0, x1 + 1)[None], np.arange(y0, y1 + 1)[:, None]
        w0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / d
        w1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / d
        w2 = 1 - w0 - w1
        pz = w0 * z[a] + w1 * z[b] + w2 * z[c]
        vus = (w0 >= -1e-5) & (w1 >= -1e-5) & (w2 >= -1e-5) & (pz > prof[y0:y1 + 1, x0:x1 + 1])
        if vus.any():
            prof[y0:y1 + 1, x0:x1 + 1][vus] = pz[vus]
            img[y0:y1 + 1, x0:x1 + 1][vus] = (w0[vus][:, None] * valeurs[a] + w1[vus][:, None] * valeurs[b]
                                             + w2[vus][:, None] * valeurs[c])
    return img, prof > -1e8


def dessiner(p, uv, tri, tex, angle=0.0, taille=(420, 620), cadre=(-1.0, -0.1, 2.0), couleurs=None):
    """Projection à plat, ombrage simple, tampon de profondeur. cadre = (gauche, bas, hauteur) en mètres."""
    a = np.radians(angle)
    r = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    q = p @ r.T
    l, h = taille
    e = h / cadre[2]
    x = l / 2 + q[:, 0] * e
    y = h - (q[:, 1] - cadre[1]) * e
    z = q[:, 2]
    img = np.full((h, l, 3), 150.0)
    prof = np.full((h, l), -1e9)
    v0, v1, v2 = q[tri[:, 0]], q[tri[:, 1]], q[tri[:, 2]]
    n = np.cross(v1 - v0, v2 - v0)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    lum = np.array([0.35, 0.55, 0.75])
    ombre = 0.55 + 0.75 * np.abs(n @ lum)
    th, tw = tex.shape[:2]
    for i, (a0, b0, c0) in enumerate(tri):
        xs, ys = x[[a0, b0, c0]], y[[a0, b0, c0]]
        x0, x1 = max(int(np.floor(xs.min())), 0), min(int(np.ceil(xs.max())), l - 1)
        y0, y1 = max(int(np.floor(ys.min())), 0), min(int(np.ceil(ys.max())), h - 1)
        if x1 < x0 or y1 < y0:
            continue
        d = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
        if abs(d) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / d
        w1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / d
        w2 = 1 - w0 - w1
        dedans = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        if not dedans.any():
            continue
        pz = w0 * z[a0] + w1 * z[b0] + w2 * z[c0]
        vus = dedans & (pz > prof[y0:y1 + 1, x0:x1 + 1])
        if not vus.any():
            continue
        prof[y0:y1 + 1, x0:x1 + 1][vus] = pz[vus]
        if couleurs is not None:
            c = couleurs[[a0, b0, c0]].mean(0) * ombre[i]
            img[y0:y1 + 1, x0:x1 + 1][vus] = c
        else:
            u = (w0 * uv[a0, 0] + w1 * uv[b0, 0] + w2 * uv[c0, 0])[vus] % 1.0
            v = (w0 * uv[a0, 1] + w1 * uv[b0, 1] + w2 * uv[c0, 1])[vus] % 1.0
            img[y0:y1 + 1, x0:x1 + 1][vus] = tex[(v * (th - 1)).astype(int), (u * (tw - 1)).astype(int)] * ombre[i] * 1.25
    return np.clip(img, 0, 255).astype(np.uint8)


def planche(g, vues, tex=None, couleurs=None, **k):
    if tex is None:
        tex = np.asarray(g.image().convert("RGB").resize((1024, 1024), Image.LANCZOS)).astype(float)
    return np.concatenate([dessiner(g.poser(c, float(t)), g.uv, g.tri, tex, float(a), couleurs=couleurs, **k)
                           for c, t, a in vues], 1)


# ---------------------------------------------------------------------------------------------------------
# Aperçu des tenues : les mêmes formules que shaders/personnages/tenue.gdshader, sous l'éclairage de l'écran
# de choix. C'est une estimation (ni ombres portées, ni halo, reflets du studio adoucis à la main).

def norme(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def doux(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lire_texture(t, uv):
    h, l = t.shape[:2]
    x, y = uv[..., 0] * l - 0.5, uv[..., 1] * h - 0.5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    p = lambda i, j: t[(y0 + j) % h, (x0 + i) % l]
    return (p(0, 0) * (1 - fx) + p(1, 0) * fx) * (1 - fy) + (p(0, 1) * (1 - fx) + p(1, 1) * fx) * fy


def studio(d, flou):
    """Reflets de shaders/personnages/studio.gdshader, dans le repère de la caméra (+Z vers elle)."""
    c = np.array([.03, .02, .05]) + (np.array([.13, .10, .18]) - np.array([.03, .02, .05])) * doux(-.4, 1., d[..., 1:2])
    az = np.arctan2(d[..., 0], d[..., 2])
    for centre, large, bas, haut, teinte in ((-.75, .28, -.15, .85, (2.6, 1.9, 1.15)), (.95, .13, -.5, .9, (1.3, 1.1, 1.9)),
                                             (2.3, .22, -.4, .8, (3.0, 2.1, 1.2)), (-2.3, .22, -.4, .8, (1.6, 1.2, 2.8))):
        e = np.abs((az - centre + np.pi) % (2 * np.pi) - np.pi)
        b = .06 + flou * .9
        m = (1 - doux(large - b / 2, large + b, e)) * doux(bas - b, bas + b, d[..., 1]) * (1 - doux(haut - b, haut + b, d[..., 1]))
        c = c + m[..., None] * np.array(teinte) * (large / (large + flou * .6))[..., None]
    return c


def hasard(p):
    f = lambda v: v - np.floor(v)
    q = f(np.stack([p[..., 0] * .1031, p[..., 1] * .1030, p[..., 0] * .0973], -1))
    q = q + (q * (q[..., [1, 0, 2]] + 33.33)).sum(-1, keepdims=True)
    return f((q[..., [0, 0, 1]] + q[..., [1, 2, 2]]) * q[..., [2, 1, 0]])


def couche(uv, grille, pixel, n, temps):
    g = uv * grille[..., None]
    h = hasard(np.floor(g))
    case_px = 1 / (grille * pixel)
    d = np.linalg.norm(g - np.floor(g) - .5 - (h[..., :2] - .5) * .5, axis=-1) * case_px
    pente = (h[..., [2, 0, 1]] - .5) * 1.5 + .1 * np.sin(temps * 1.3 + h * 40)
    eclat = np.maximum(norme(n + pente) @ np.array([-.228, .380, .896]), 0) ** 120
    return (1 - doux(.7, 1.7, d)) * eclat * (.25 + .75 * h[..., 2] ** 2) * doux(2., 4.5, case_px)


REGLAGES = {"or_teinte": (1., .78, .42), "or_plein": .16, "or_rugosite": .3, "reflet": (.35, .75, .55), "reflet_force": .16,
            "tissu_gain": 1.15, "tissu_rugosite": .52, "clair_rugosite": .42, "feu_gemme": 1., "paillettes": 1.,
            "paillette_teinte": (1., .9, .7), "lisere_force": .05, "tissu_lustre": .26,
            "neon": 3., "neon_trait": .0022, "neon_a": (1., .54, .12), "neon_b": (1., .25, .71)}


def lineaire(c):
    c = np.asarray(c, float)
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def apercu(g, masque, reglages=None, angle=0.0, taille=(460, 760), cadre=(0, -0.05, 2.0), clip="", temps=0.0):
    """Une vue éclairée. masque = None : matériau du modèle (avant) ; sinon image RVB en 0..1 (après)."""
    r = {**REGLAGES, **(reglages or {})}
    if not hasattr(g, "textures_lues"):
        d = g.d["materials"][0]
        t = {k: np.asarray(g.image(k).convert("RGB")) / 255.0 for k in ("baseColorTexture", "metallicRoughnessTexture")}
        src = g.d["bufferViews"][g.d["images"][g.d["textures"][d["normalTexture"]["index"]]["source"]]["bufferView"]]
        o = src.get("byteOffset", 0)
        t["relief"] = np.asarray(Image.open(io.BytesIO(g.bin[o:o + src["byteLength"]])).convert("RGB")) / 255.0
        g.textures_lues = t
    l, h = taille
    a = np.radians(angle)
    rot = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    q = (g.poser(clip, temps) if clip else g.pos) @ rot.T
    t0, t1, t2 = g.tri.T
    face = np.cross(q[t1] - q[t0], q[t2] - q[t0])
    nor = np.zeros_like(q)
    tan = np.zeros_like(q)
    du, dv = g.uv[t1] - g.uv[t0], g.uv[t2] - g.uv[t0]
    det = du[:, 0] * dv[:, 1] - du[:, 1] * dv[:, 0]
    tt = ((q[t1] - q[t0]) * dv[:, 1:2] - (q[t2] - q[t0]) * du[:, 1:2]) * np.sign(det)[:, None]
    for i in (t0, t1, t2):
        np.add.at(nor, i, face)
        np.add.at(tan, i, tt)
    e = h / cadre[2]
    b, plein = tampon(l / 2 + (q[:, 0] - cadre[0]) * e, h - (q[:, 1] - cadre[1]) * e, q[:, 2],
                      np.concatenate([g.uv, (g.nor @ rot.T) if not clip else norme(nor), norme(tan)], 1), g.tri, l, h)
    uv = b[..., :2].astype(float)
    n = norme(b[..., 2:5].astype(float))
    n = np.where(n[..., 2:3] < 0, -n, n)                   # double face
    ta = norme(b[..., 5:8] - n * (b[..., 5:8] * n).sum(-1, keepdims=True))
    bi = np.cross(n, ta)
    pixel = np.maximum(np.maximum(np.abs(np.gradient(uv, axis=0)).max(-1), np.abs(np.gradient(uv, axis=1)).max(-1)), 1e-5)
    base = lineaire(lire_texture(g.textures_lues["baseColorTexture"], uv))
    mat = lire_texture(g.textures_lues["metallicRoughnessTexture"], uv)
    creux = lire_texture(g.textures_lues["relief"], uv)[..., :2] * 2 - 1
    n = norme(ta * creux[..., :1] + bi * creux[..., 1:] + n * np.sqrt(np.maximum(0, 1 - (creux ** 2).sum(-1, keepdims=True))))
    alb, rug, met, spec, lueur = base, mat[..., 1], mat[..., 2], np.full((h, l), .5), np.zeros_like(base)
    if masque is not None:
        zones = lire_texture(masque, uv)
        m = zones[..., :3]
        mr, mg, mb = (m[..., i:i + 1] for i in range(3))
        fc = np.clip(n[..., 2:3], 0, 1)
        bord = (1 - fc) ** 3
        loin = doux(.0015, .006, pixel)[..., None]
        lum = base @ np.array([.2126, .7152, .0722])[:, None]
        clair = doux(.12, .4, lum)
        reflet, orr = lineaire(r["reflet"]), lineaire(r["or_teinte"])
        mel = lambda x, y, k: x * (1 - k) + y * k
        c_t = base * mel(r["tissu_gain"], 1, clair) + mel(reflet, base * .5, clair) * r["reflet_force"] * bord
        r_t = mel(r["tissu_rugosite"], r["clair_rugosite"], clair) + .1 * loin
        fil = doux(0, r["or_plein"], lum)
        c_o = mel(orr, np.minimum(base / np.maximum(lum, .02) * .5, 1), .4) * mel(.2, .95, fil)
        r_o = r["or_rugosite"] + .22 * (1 - fil) + .16 * loin
        tenue = m.sum(-1, keepdims=True)
        part = np.clip(tenue, 0, 1)
        ok = tenue > .02
        alb = np.where(ok, np.clip(base * (1 - part) + c_t * mg + c_o * mr + base * 1.2 * mb, 0, 1), base)
        met = np.where(ok, met[..., None] * (1 - np.clip(mg + mb, 0, 1)) * (1 - mr) + .92 * mr, met[..., None])[..., 0]
        rug = np.where(ok, rug[..., None] * (1 - part) + r_t * mg + r_o * mr + .08 * mb, rug[..., None])[..., 0]
        spec = np.where(ok, .5 * (1 - mg) + mel(r["tissu_lustre"], .5, clair) * mg + .4 * mb, .5)[..., 0]
        lu = (orr * mr + reflet * mg) * r["lisere_force"] * bord + c_o * .035 * mr + base * mb * r["feu_gemme"] * (.25 + 1.3 * fc ** 4)
        niv = np.log2(np.clip(.11 / pixel, 80, 420))
        bas = np.floor(niv)
        f = niv - bas
        p = couche(uv, 2 ** bas, pixel, n, temps) * (1 - f) + couche(uv + .37, 2 ** (bas + 1), pixel, n, temps) * f
        zone = doux(.5, .9, mg) * .75 + mr
        lu = lu + lineaire(r["paillette_teinte"]) * p[..., None] * zone * r["paillettes"] * 4
        if masque.shape[2] > 3:                            # couture néon
            portee, hauteur = .016, cadre[1] + (h - np.arange(h)[:, None, None]) / e
            ecart = np.abs(zones[..., 3:] - .5) * 2 * portee
            large = max(r['neon_trait'], .8 / e)
            trait = (1 - doux(large * .5, large * 1.4, ecart)) * mel(.55, 1, r['neon_trait'] / large)
            cote = (cadre[0] + (np.arange(l)[None, :, None] - l / 2) / e) * np.cos(a)
            teinte = mel(lineaire(r['neon_a']), lineaire(r['neon_b']), .5 + .5 * np.sin(hauteur * 3.2 + cote * 1.6 - temps * .8))
            souffle = .85 + .45 * (.5 + .5 * np.sin(hauteur * 5 - temps * 2.2)) ** 4
            lu = lu + teinte * r['neon'] * souffle * part * (trait + .14 * np.maximum(1 - ecart / portee, 0) ** 3) + .16 * r['neon'] * trait * part
        lueur = np.where(ok, lu, 0)
    # Éclairage : ambiante, deux lumières directionnelles et le studio en reflet.
    nv = np.clip(n[..., 2], .02, 1)
    f0 = (.16 * spec ** 2 * (1 - met))[..., None] + alb * met[..., None]
    diff = alb * (1 - met)[..., None]
    coul = diff * lineaire((.804, .718, .902)) * .75 + lueur
    al = np.maximum(rug, .05) ** 2
    for d, teinte, force in (((-.424, .53, .734), (1, .886, .69), 1.7), ((.836, .259, -.483), (.718, .549, 1), .8),
                             ((-.75, .30, -.59), (1, .78, .45), .6 if masque is not None else 0)):
        d = norme(np.array(d))
        nl = np.clip(n @ d, 0, 1)
        hh = norme(d + np.array([0, 0, 1.0]))
        nh = np.clip(n @ hh, 0, 1)
        dg = al ** 2 / np.maximum(np.pi * (nh ** 2 * (al ** 2 - 1) + 1) ** 2, 1e-6)
        vis = .5 / np.maximum(nl * np.sqrt(nv ** 2 * (1 - al ** 2) + al ** 2) + nv * np.sqrt(nl ** 2 * (1 - al ** 2) + al ** 2), 1e-4)
        fr = f0 + (1 - f0) * (1 - max(hh[2], 0)) ** 5
        coul = coul + (diff + np.pi * fr * (dg * vis)[..., None]) * nl[..., None] * lineaire(teinte) * force
    if masque is not None:
        refl = 2 * n[..., 2:3] * n - np.array([0, 0, 1.0])
        x = rug[..., None] * np.array([-1, -.0275, -.572, .022]) + np.array([1, .0425, 1.04, -.04])
        k = np.minimum(x[..., 0] ** 2, 2 ** (-9.28 * nv)) * x[..., 0] + x[..., 1]
        coul = coul + studio(refl, rug) * (f0 * (-1.04 * k + x[..., 2])[..., None] + (1.04 * k + x[..., 3])[..., None])
    if masque is not None and r.get('halo', 1):            # halo de l'image (glow), grossièrement
        import cv2
        vif = np.where(plein[..., None], np.maximum(coul - 1., 0), 0).astype(np.float32)
        coul = coul + sum(cv2.GaussianBlur(vif, (0, 0), s) for s in (3, 8, 18)) * .35
        plein = np.ones_like(plein) if r.get('halo') == 2 else plein
    filmique = lambda v: (v * (.22 * v + .03) + .002) / (v * (.22 * v + .3) + .06) - .002 / .06
    s = np.clip(filmique(np.maximum(coul, 0) * 2.0) / filmique(np.array(11.2 * 0.18)), 0, 1)
    s = np.where(s <= .0031308, s * 12.92, 1.055 * s ** (1 / 2.4) - .055)
    s[~plein] = (.16, .09, .23)
    return (s * 255).astype(np.uint8)


if __name__ == "__main__":
    if "--eclat" in sys.argv:
        # py outils/voir_personnage.py modele.glb sortie.png --eclat masque.png ['{"or_rugosite": 0.3}']
        # Avant (haut) et après (bas) : de face, de dos, visage de près.
        k = sys.argv.index("--eclat")
        modele = Glb(sys.argv[1])
        m = np.asarray(Image.open(sys.argv[k + 1]).convert("RGB")) / 255.0
        trait = sys.argv[k + 1].replace("_masque", "_coutures")       # rangé avec le masque pour l'aperçu
        if trait != sys.argv[k + 1] and os.path.exists(trait):
            m = np.dstack([m, np.asarray(Image.open(trait).convert("L")) / 255.0])
        regl = json.loads(sys.argv[k + 2]) if len(sys.argv) > k + 2 else {}
        vues = [dict(angle=20), dict(angle=180), dict(angle=0, cadre=(0, 1.36, .56), taille=(640, 640)),
                dict(angle=-40, cadre=(0, .95, .75), taille=(640, 640))]
        for v in vues[:2]:
            v.update(taille=(600, 640), clip="Short_Breathe_and_Look_Around" if "--pose" in sys.argv else "")
        rang = lambda q: np.concatenate([apercu(modele, q, regl, **v) for v in vues], 1)
        Image.fromarray(np.concatenate([rang(None), rang(m)], 0)).save(sys.argv[2])
    else:
        modele, vues = sys.argv[1], [v.split(":") for v in sys.argv[3].split(",")]
        Image.fromarray(planche(Glb(modele), vues)).save(sys.argv[2])
    print("écrit", sys.argv[2])
