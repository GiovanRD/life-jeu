"""Dessine un personnage .glb animé dans une image, sans fenêtre ni carte graphique (numpy + Pillow).

  py outils/voir_personnage.py modele.glb sortie.png "Walking:0.2:0,Walking:0.5:180"

Chaque vue est « clip:temps:angle » (angle 0 = de face, 180 = de dos) ; « repos:0:0 » = pose de repos.
Sert à contrôler un modèle (peau, cape, textures) quand on ne veut pas lancer le jeu.
"""
import io, json, struct, sys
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


if __name__ == "__main__":
    modele, sortie, vues = sys.argv[1], sys.argv[2], [v.split(":") for v in sys.argv[3].split(",")]
    Image.fromarray(planche(Glb(modele), vues)).save(sortie)
    print("écrit", sortie)
