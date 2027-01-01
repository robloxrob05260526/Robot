"""把整台機甲模型拆成可動部位。用法：segment.py 名稱...；加 --view 輸出部位著色圖。"""
import os, pickle, sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from gltfio import Gltf
from specs import M

SRC = os.environ.get("MECH_SRC", os.path.expanduser("~/obj/glb"))
OUT = os.environ.get("MECH_TMP", "/tmp/mech")
SEG = ["hips", "torso", "head", "launcher", "uarm", "farm", "gun", "thigh", "shin", "foot"]
SIDED = {"uarm", "farm", "gun", "thigh", "shin", "foot"}


def split(v, f):
    """以重合頂點為連通條件拆成獨立零件"""
    _, w = np.unique(np.round(v, 3), axis=0, return_inverse=True)
    w = w.ravel(); n = w.max() + 1; a = w[f]
    g = coo_matrix((np.ones(len(f) * 2), (np.r_[a[:, 0], a[:, 1]], np.r_[a[:, 1], a[:, 2]])), (n, n))
    return connected_components(g, False)[1][a[:, 0]]


def run(name):
    S = M[name]; g = Gltf(f"{SRC}/{S['id']}.glb"); P = g.flat()
    V = np.concatenate([p[1] for p in P]); lo, hi = V.min(0), V.max(0); s = 10 / (hi[1] - lo[1])
    c = np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2])
    y0 = S.get("y0", 0); k = S["h"] / (10 - y0); off = np.array([S["cx"], y0, S["cz"]]); parts = {}
    for nm, v, n, uv, f, m in P:
        q = (v - c) * s; lab = split(q, f)
        for i in range(lab.max() + 1):
            t = f[lab == i]; u, inv = np.unique(t, return_inverse=True); p = q[u]
            a, b = p.min(0), p.max(0); d = np.array([S["cx"], 0, S["cz"]])
            r = S["rule"](((a + b) / 2 - d), a - d, b - d, nm)
            if r is None: continue
            if r in SIDED: r += "_L" if (a[0] + b[0]) / 2 - S["cx"] > 0 else "_R"
            parts.setdefault(r, []).append(((p - off) * k, n[u], uv[u], inv.reshape(-1, 3), m))
    if "cut" in S:  # 融合在一起的手臂以水平面切開
        a, b, h = S["cut"]
        for sd in "LR":
            keep = []
            for p, n, u, t, m in parts[f"{a}_{sd}"]:
                up = p[t][:, :, 1].mean(1) > (h - y0) * k
                for sel, dst in ((up, f"{b}_{sd}"), (~up, None)):
                    if sel.any():
                        w, inv = np.unique(t[sel], return_inverse=True); e = (p[w], n[w], u[w], inv.reshape(-1, 3), m)
                        (parts.setdefault(dst, []) if dst else keep).append(e)
            parts[f"{a}_{sd}"] = keep
    out = {}
    for r, L in parts.items():
        o = 0; F = []
        for x in L: F.append(x[3] + o); o += len(x[0])
        out[r] = dict(v=np.concatenate([x[0] for x in L]), n=np.concatenate([x[1] for x in L]), uv=np.concatenate([x[2] for x in L]), f=np.concatenate(F), m=np.concatenate([np.full(len(x[3]), x[4]) for x in L]))
    J = {}
    for j in ("hip", "knee", "ankle", "sho", "elb", "hand"):
        x, y, z = S[j]
        for sd, sg in (("R", -1), ("L", 1)): J[f"{j}_{sd}"] = (np.array([sg * x + S["cx"], y, z]) - off) * k
    for j in ("waist", "neck"): J[j] = (np.array(S[j]) + [S["cx"], 0, 0] - off) * k
    for key, grp in (("mir_leg", ("thigh", "shin", "foot")), ("mir_arm", ("uarm", "farm", "gun"))):
        if key in S:
            a = S[key]; b = "L" if a == "R" else "R"
            for q in grp:
                if f"{q}_{a}" not in out: continue
                e = out[f"{q}_{a}"]; fl = np.array([-1, 1, 1])
                out[f"{q}_{b}"] = dict(v=e["v"] * fl, n=e["n"] * fl, uv=e["uv"], f=e["f"][:, ::-1], m=e["m"])
    os.makedirs(OUT, exist_ok=True)
    pickle.dump(dict(name=name, seg=out, J=J), open(f"{OUT}/{name}.pkl", "wb"))
    return name, {r: len(x["f"]) for r, x in out.items()}


COL = dict(hips=(240, 200, 60), torso=(90, 130, 200), head=(240, 60, 200), launcher=(120, 220, 220), uarm=(230, 90, 60), farm=(90, 200, 90), gun=(150, 90, 230), thigh=(200, 130, 60), shin=(60, 190, 180), foot=(200, 60, 100))


def view(name):
    from PIL import Image, ImageDraw
    d = pickle.load(open(f"{OUT}/{name}.pkl", "rb")); S = 44; W = 620; ims = []
    for ax, dp, sg in ((0, 2, 1), (2, 0, -1)):
        im = Image.new("RGB", (W, 500), "white"); D = ImageDraw.Draw(im); T = []
        for r, e in d["seg"].items():
            b = r.split("_")[0].strip("*"); 
            if dp == 0 and r.endswith("_L"): continue
            col = np.array(COL.get(b, (150, 150, 150)), float) * (0.8 if r.endswith("_L") else 1); v, f = e["v"], e["f"]
            fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
            vs = fn[:, dp] * (1 if dp == 2 else -1); L = np.clip(fn @ np.array([.3, .6, .6] if dp == 2 else [-.6, .6, .4]), 0, 1) * .6 + .45
            xy = np.stack([v[:, ax] * sg * S + W / 2, 480 - v[:, 1] * S], 1)[f]; z = v[f][:, :, dp].mean(1) * (1 if dp == 2 else -1)
            T += [(z[i], xy[i], col * L[i]) for i in np.nonzero(vs > 0)[0]]
        T.sort(key=lambda t: t[0])
        for z, p, q in T: D.polygon([tuple(x) for x in p], fill=tuple(int(min(255, x)) for x in q))
        for j, p in d["J"].items():
            if dp == 0 and j.endswith("_L"): continue
            x, y = p[ax] * sg * S + W / 2, 480 - p[1] * S; D.ellipse([x - 4, y - 4, x + 4, y + 4], fill="black", outline="white"); D.text((x + 5, y - 5), j[:2], fill="black")
        for y in range(11): D.line([(0, 480 - y * S), (8, 480 - y * S)], fill="blue"); D.text((10, 474 - y * S), str(y), fill="blue")
        for x in range(-6, 7): D.text((W / 2 + x * S, 485), str(x * sg), fill="red")
        ims.append(im)
    R = Image.new("RGB", (W * 2, 500))
    for i, im in enumerate(ims): R.paste(im, (i * W, 0))
    R.save(f"{OUT}/seg_{name}.png")


def job(n):
    r = run(n)
    if "--view" in sys.argv: view(n)
    return r


if __name__ == "__main__":
    from multiprocessing import Pool
    for r in Pool(4).imap(job, [a for a in sys.argv[1:] if a[0] != "-"] or list(M)): print(*r)
