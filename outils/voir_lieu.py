"""Dessine un lieu exporté par outils/voir_lieu.gd, en perspective, sans fenêtre ni carte graphique.

  py outils/voir_lieu.py lac sortie.png "152,3,12,156,2,-22" ["130,40,30,156,0,-22" …]

Chaque vue : position de l'œil puis point visé (x,y,z,cx,cy,cz). Couleurs simplifiées (une par matériau) :
sert à juger les formes, les tailles, les positions et la composition, pas le rendu final.
Ajouter « +promenade » pour superposer un autre lieu déjà exporté.
"""
import os, sys
import numpy as np
from PIL import Image

L, H = 960, 540


def charger(nom):
    b = open(os.path.join(os.environ["TEMP"], "life_lieu_%s.bin" % nom), "rb").read()
    o, tris, cols, lums = 0, [], [], []
    while o < len(b):
        nv, ni, nt, carte = np.frombuffer(b, np.int32, 4, o)
        lueur = np.frombuffer(b, np.float32, 1, o + 16)[0]
        o += 20
        v = np.frombuffer(b, np.float32, nv * 3, o).reshape(-1, 3); o += nv * 12
        i = np.frombuffer(b, np.int32, ni, o).reshape(-1, 3); o += ni * 4
        d = np.frombuffer(b, np.float32, nt * 15, o).reshape(-1, 15); o += nt * 60
        if ni == 0 or nt == 0:
            continue
        if carte == 1:          # touffes et grappes : des losanges plutôt que des carrés pleins
            v = v * np.array([0.6, 0.8, 0.6], np.float32)
        if carte == 2:          # aile de papillon : deux lobes
            a = np.linspace(0, 2 * np.pi, 13)[:-1]
            lobes = [np.stack([0.5 + 0.46 * np.cos(a) , 0.22 + 0.26 * np.sin(a), 0 * a], 1), np.stack([0.32 + 0.3 * np.cos(a), -0.24 + 0.22 * np.sin(a), 0 * a], 1)]
            v = np.concatenate(lobes).astype(np.float32)
            e = np.array([[0, k, k + 1] for k in range(1, 11)])
            i = np.concatenate([e, e + 12])
        m = d[:, :12].reshape(-1, 3, 4)
        p = np.einsum("tij,vj->tvi", m[:, :, :3], v) + m[:, None, :, 3]
        tris.append(p[:, i].reshape(-1, 3, 3))
        cols.append(np.repeat(d[:, 12:], len(i), 0))
        lums.append(np.full(len(i) * nt, lueur, np.float32))
    return np.concatenate(tris), np.concatenate(cols), np.concatenate(lums)


def couper(tri, col, lum, oeil, cote=5.0):
    """Coupe en quatre les grands triangles proches de l'œil (sinon ceux qui passent derrière disparaissent)."""
    for _ in range(5):
        grand = np.maximum.reduce([np.linalg.norm(tri[:, a] - tri[:, b], axis=1) for a, b in ((0, 1), (1, 2), (2, 0))])
        g = (grand > cote) & (np.linalg.norm(tri.mean(1) - oeil, axis=1) < grand + 40)
        if not g.any():
            break
        a, b, c = tri[g, 0], tri[g, 1], tri[g, 2]
        ab, bc, ca = (a + b) / 2, (b + c) / 2, (c + a) / 2
        neufs = np.concatenate([np.stack(x, 1) for x in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca))])
        tri = np.concatenate([tri[~g], neufs])
        col = np.concatenate([col[~g], np.tile(col[g], (4, 1))])
        lum = np.concatenate([lum[~g], np.tile(lum[g], 4)])
    return tri, col, lum


def rendre(tri, col, lum, oeil, cible, fov=62.0):
    tri, col, lum = couper(tri, col, lum, oeil)
    av = cible - oeil; av /= np.linalg.norm(av)
    dr = np.cross(av, [0, 1, 0]); dr /= np.linalg.norm(dr)
    ha = np.cross(dr, av)
    q = (tri - oeil) @ np.stack([dr, ha, av], 1)
    devant = (q[:, :, 2] > 0.25).all(1)
    q, c, l, t = q[devant], col[devant], lum[devant], tri[devant]
    f = H / 2 / np.tan(np.radians(fov) / 2)
    x, y, z = L / 2 + q[:, :, 0] / q[:, :, 2] * f, H / 2 - q[:, :, 1] / q[:, :, 2] * f, q[:, :, 2]
    vus = (x.max(1) > 0) & (x.min(1) < L) & (y.max(1) > 0) & (y.min(1) < H)
    x, y, z, c, l, t = x[vus], y[vus], z[vus], c[vus], l[vus], t[vus]
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    n *= np.where(((oeil - t[:, 0]) * n).sum(1, keepdims=True) < 0, -1, 1)
    soleil = np.array([0.53, 0.35, 0.78])
    ombre = 0.42 + 0.25 * np.clip(n[:, 1], 0, 1)[:, None] * [0.9, 0.9, 1.1] + 0.6 * np.clip(n @ soleil, 0, 1)[:, None] * [1.15, 0.95, 0.75]
    c = np.clip(c * (ombre * (1 - l[:, None]) + 1.15 * l[:, None]), 0, 1)
    brume = 1 - np.exp(-z.mean(1) / 260)[:, None]
    c = c * (1 - brume) + np.array([0.86, 0.62, 0.66]) * brume
    g = np.linspace(0, 1, H)[:, None, None]
    img = np.broadcast_to((np.array([0.50, 0.42, 0.70]) * (1 - g) + np.array([0.98, 0.70, 0.55]) * g), (H, L, 3)).copy()
    prof = np.full((H, L), 1e9)
    # sol à y = 0 (avec un quadrillage de 5 m) : le terrain n'est pas dans l'export
    yy, xx = np.mgrid[0:H, 0:L]
    rayon = ((xx + 0.5 - L / 2) / f)[..., None] * dr + ((H / 2 - yy - 0.5) / f)[..., None] * ha + av
    with np.errstate(divide="ignore", invalid="ignore"):
        d = (-0.02 - oeil[1]) / rayon[..., 1]
    s = (d > 0) & (d < 900)
    px, pz = oeil[0] + rayon[..., 0] * d, oeil[2] + rayon[..., 2] * d
    gris = ((np.floor(px / 5) + np.floor(pz / 5)) % 2)[..., None] * 0.04
    b = (1 - np.exp(-np.where(s, d, 0) / 260))[..., None]
    sol = (np.array([0.36, 0.46, 0.25]) + gris) * (1 - b) + np.array([0.86, 0.62, 0.66]) * b
    img[s] = sol[s]
    # L'eau est sous le sol : on lui laisse la place en dessinant le sol juste derrière elle.
    prof[s] = d[s] * 1.0 + 0.0
    eau = (np.abs(c - 0) >= 0).all(1) & (t[:, :, 1].max(1) < -0.2)
    z = np.where(eau[:, None], z * 0.70, z)
    aire = np.abs((x[:, 1] - x[:, 0]) * (y[:, 2] - y[:, 0]) - (x[:, 2] - x[:, 0]) * (y[:, 1] - y[:, 0]))
    petits = aire < 3.0
    cx, cy, cz = x[petits].mean(1).astype(int), y[petits].mean(1).astype(int), z[petits].mean(1)
    ok = (cx >= 0) & (cx < L) & (cy >= 0) & (cy < H)
    cx, cy, cz, cc = cx[ok], cy[ok], cz[ok], c[petits][ok]
    ordre = np.argsort(-cz)
    cx, cy, cz, cc = cx[ordre], cy[ordre], cz[ordre], cc[ordre]
    v = cz < prof[cy, cx]
    img[cy[v], cx[v]] = cc[v]
    prof[cy[v], cx[v]] = cz[v]
    for k in np.flatnonzero(~petits):
        xs, ys, iz = x[k], y[k], 1 / z[k]
        x0, x1 = max(int(xs.min()), 0), min(int(xs.max()) + 1, L - 1)
        y0, y1 = max(int(ys.min()), 0), min(int(ys.max()) + 1, H - 1)
        if x1 < x0 or y1 < y0:
            continue
        de = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
        if abs(de) < 1e-9:
            continue
        gx, gy = np.arange(x0, x1 + 1)[None] + 0.5, np.arange(y0, y1 + 1)[:, None] + 0.5
        w0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / de
        w1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / de
        w2 = 1 - w0 - w1
        zz = 1 / np.maximum(w0 * iz[0] + w1 * iz[1] + w2 * iz[2], 1e-9)
        pz = prof[y0:y1 + 1, x0:x1 + 1]
        m = (w0 >= 0) & (w1 >= 0) & (w2 >= 0) & (zz < pz)
        pz[m] = zz[m]
        img[y0:y1 + 1, x0:x1 + 1][m] = c[k]
    return Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))


if __name__ == "__main__":
    noms, sortie = sys.argv[1].split("+"), sys.argv[2]
    parts = [charger(n) for n in noms]
    tri, col, lum = (np.concatenate([p[k] for p in parts]) for k in range(3))
    vues = [np.array([float(a) for a in v.split(",")]) for v in sys.argv[3:]]
    images = [rendre(tri, col, lum, v[:3], v[3:]) for v in vues]
    planche = Image.new("RGB", (L, H * len(images)))
    for k, im in enumerate(images):
        planche.paste(im, (0, H * k))
    planche.save(sortie)
    print("écrit", sortie, "-", len(tri), "triangles")
