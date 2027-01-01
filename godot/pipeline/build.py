"""拆件 → 減面 → 合併材質圖集 → 輸出 Godot 用 GLB 與三張貼圖。
貼圖：a = 底色；o = R 自發光、G 粗糙度、B 金屬度；n = RG 法線、B 塗裝遮罩。"""
import ctypes, json, os, pickle, sys
import numpy as np
from meshoptimizer.simplifier import lib as mo  # 套件的 Python 包裝漏宣告參數型別，直接呼叫 C 函式
from PIL import Image
from gltfio import Gltf, write
from segment import OUT, SRC, run
from specs import M
from upscale import up

C, SZ = ctypes, ctypes.c_size_t
mo.meshopt_simplifyWithAttributes.restype = SZ


def reduce_ix(ix, v, at, w, count, err, opt=0):
    ptr = lambda a, t: a.ctypes.data_as(C.POINTER(t)); dst = np.zeros_like(ix)
    c = mo.meshopt_simplifyWithAttributes(ptr(dst, C.c_uint), ptr(ix, C.c_uint), SZ(len(ix)), ptr(v, C.c_float), SZ(len(v)), SZ(v.shape[1] * 4), ptr(at, C.c_float), SZ(at.shape[1] * 4), ptr(w, C.c_float), SZ(len(w)), None, SZ(count), C.c_float(err), C.c_uint(opt), None)
    return dst[:c]


DST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "mech")
ORG = dict(hips="waist", torso="waist", launcher="waist", head="neck", uarm="sho", farm="elb", gun="elb", thigh="hip", shin="knee", foot="ankle")
# 塗裝遮罩：('hue', 色相, 容差, 最低飽和) 或 ('light', 最低亮度, 最高飽和)
PAINT = dict(titan=("hue", 355, 25, .3), kaino=("hue", 42, 18, .35), samurai=("hue", 358, 22, .4), alien=("light", .55, .25), walker=("light", .22, .35), heavy=("hue", 55, 30, .2), missiler=("hue", 355, 22, .25), shogun=("hue", 5, 18, .45), raider=("hue", 35, 28, .5))


def simplify(v, n, uv, f, target):
    """保留法線與 UV 接縫的減面；target 為三角形數"""
    v, n, uv = v.astype(np.float32), n.astype(np.float32), uv.astype(np.float32)
    _, i0, inv = np.unique(np.round(np.concatenate([v, n * .02, uv], 1), 4), axis=0, return_index=True, return_inverse=True); f = inv.ravel()[f]; v, n, uv = v[i0], n[i0], uv[i0]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    if len(f) > target:
        at = np.ascontiguousarray(np.concatenate([n, uv], 1), np.float32); ix = np.ascontiguousarray(f.astype(np.uint32).ravel()); w = np.array([.5, .5, .5, .8, .8], np.float32); v = np.ascontiguousarray(v)
        d = reduce_ix(ix, v, at, w, target * 3, .02)
        if len(d) > target * 3 * 1.35: d = reduce_ix(ix, v, at, w * .3, target * 3, .08)
        if len(d) > target * 3 * 1.35: d = reduce_ix(ix, v, at, w * .3, target * 3, .04, 32 | 8)  # 硬邊模型：允許跨接縫合併
        f = d.reshape(-1, 3).astype(np.int64)
    u, inv = np.unique(f, return_inverse=True)
    return v[u], n[u], uv[u], inv.reshape(-1, 3)


def pack(sizes, S):
    """由大到小的四元切分裝箱（尺寸皆為 2 的冪）"""
    free, pos = [(0, 0, S)], {}
    for i, s in sorted(enumerate(sizes), key=lambda t: -t[1]):
        c = [q for q in free if q[2] >= s]
        if not c: return None
        q = min(c, key=lambda t: t[2]); free.remove(q)
        while q[2] > s:
            h = q[2] // 2; free += [(q[0] + h, q[1], h), (q[0], q[1] + h, h), (q[0] + h, q[1] + h, h)]; q = (q[0], q[1], h)
        pos[i] = q
    return pos


def atlas(g, mats, area, S, paint=None):
    sizes = [int(2 ** np.clip(np.round(np.log2(S * np.sqrt(a / sum(area)) * .95)), 6, np.log2(S))) for a in area]
    while (p := pack(sizes, S)) is None: sizes[int(np.argmax(sizes))] //= 2
    grow = True
    while grow:
        grow = False
        for i in np.argsort(area)[::-1]:
            t = list(sizes); t[i] *= 2
            if t[i] <= S and (q := pack(t, S)): sizes, p, grow = t, q, True
    A, O, N = (np.zeros((S, S, 3), np.float32) for _ in range(3))
    N[..., :2] = .5
    for i, m in enumerate(mats):
        x, y, s = p[i]; M_ = g.j["materials"][m] if m >= 0 else {}; pb = M_.get("pbrMetallicRoughness", {})

        def tx(t, mode="RGB"):
            im = g.tex(t)
            if im is None: return None
            im = im.convert(mode)
            if s > im.width and im.width >= 128: im = Image.fromarray((up(np.asarray(im, np.float32) / 255) * 255 + .5).astype(np.uint8))  # 原圖不夠大：AI 放大四倍再縮到需要的尺寸
            return np.asarray(im.resize((s, s), Image.LANCZOS if im.width > s else Image.BICUBIC), np.float32) / 255

        sg = M_.get("extensions", {}).get("KHR_materials_pbrSpecularGlossiness", {})
        fac = np.array(pb.get("baseColorFactor", sg.get("diffuseFactor", [1, 1, 1, 1]))[:3], np.float32) ** (1 / 2.2)
        a = tx(pb.get("baseColorTexture") or sg.get("diffuseTexture")); a = np.ones((s, s, 3), np.float32) * fac if a is None else a * fac
        r = tx(pb.get("metallicRoughnessTexture")); rf, mf = pb.get("roughnessFactor", 1), pb.get("metallicFactor", 1)
        o = np.zeros((s, s, 3), np.float32); o[..., 1] = (r[..., 1] if r is not None else 1) * rf; o[..., 2] = (r[..., 2] if r is not None else 1) * mf
        if not pb: o[..., 1:] = (.6, .2)
        ao = tx(M_.get("occlusionTexture"))
        if ao is not None: a *= .45 + .55 * ao[..., :1]
        e = tx(M_.get("emissiveTexture")); ef = np.array(M_.get("emissiveFactor", [0, 0, 0]), np.float32)
        if ef.max() > 0:
            e = (np.ones_like(a) if e is None else e) * ef ** (1 / 2.2); k = np.clip(e.max(2) * 1.4 - .25, 0, 1); o[..., 0] = k; a = a * (1 - k[..., None]) + e * k[..., None]
        n = tx(M_.get("normalTexture"))
        if n is not None: N[y:y + s, x:x + s, :2] = n[..., :2]
        A[y:y + s, x:x + s] = np.clip(a, 0, 1); O[y:y + s, x:x + s] = np.clip(o, 0, 1)
    if paint:
        mx, mn = A.max(2), A.min(2); d = mx - mn + 1e-6; sat = d / np.maximum(mx, 1e-3)
        if paint[0] == "hue":
            R, G, B = A[..., 0], A[..., 1], A[..., 2]
            h = np.where(mx == R, (G - B) / d % 6, np.where(mx == G, (B - R) / d + 2, (R - G) / d + 4)) * 60
            q = np.abs((h - paint[1] + 180) % 360 - 180); k = np.clip((paint[2] * 1.4 - q) / (paint[2] * .4), 0, 1) * np.clip((sat - paint[3]) / .12 + 1, 0, 1) * np.clip(mx / .12 - .5, 0, 1)
        else: k = np.clip((mx - paint[1]) / .12 + .5, 0, 1) * np.clip((paint[2] - sat) / .1 + .5, 0, 1)
        N[..., 2] = k * (O[..., 0] < .3)
    return p, A, O, N


def save(base, A, O, N):
    for k, t in (("a", A), ("o", O), ("n", N)):
        im = Image.fromarray((t * 255 + .5).astype(np.uint8))
        if k == "o": im = im.resize((im.width // 2,) * 2, Image.BOX)
        im.save(f"{base}_{k}.webp", quality=88 if k == "a" else 90, method=4)


def tri_area(v, f): return np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1).sum()


def bake(g, segs, S, base, tris, paint=None):
    """segs: {名稱: dict(v,n,uv,f,m)}；回傳減面並改寫 UV 後的同結構"""
    mats = sorted({int(x) for e in segs.values() for x in np.unique(e["m"])})
    area = [sum(tri_area(e["v"], e["f"][e["m"] == m]) for e in segs.values()) + 1e-6 for m in mats]
    p, A, O, N = atlas(g, mats, area, S, paint); save(base, A, O, N)
    tot = sum(len(e["f"]) for e in segs.values()); ar = {k: tri_area(e["v"], e["f"]) for k, e in segs.items()}; At = sum(ar.values()); out = {}
    for k, e in segs.items():
        n = len(e["f"]); tg = int(tris * (.55 * n / tot + .45 * ar[k] / At)) if tot > tris else n
        uv = e["uv"].astype(np.float64).copy(); V, NN, U, F = [], [], [], []; o = 0
        for i, m in enumerate(mats):
            f = e["f"][e["m"] == m]
            if not len(f): continue
            u, inv = np.unique(f, return_inverse=True); f = inv.reshape(-1, 3); t = uv[u]
            if t.min() < -.02 or t.max() > 1.02:  # 平鋪貼圖：逐三角形移回 0..1
                c = np.floor(t[f].mean(1) + 1e-6); u = u[f.ravel()]; t = t[f.ravel()] - np.repeat(c, 3, 0); f = np.arange(len(u)).reshape(-1, 3)
            x, y, s = p[i]; h = 1.5 / s; t = np.clip(t, h, 1 - h); t = (t * s + [x, y]) / S
            V.append(e["v"][u]); NN.append(e["n"][u]); U.append(t); F.append(f + o); o += len(u)
        out[k] = simplify(np.concatenate(V), np.concatenate(NN), np.concatenate(U), np.concatenate(F), max(tg, 60))
    return out


# 刀劍：刀尖方向、刃面方向、握把離柄端的比例、成對時只留 x 大於此值的一把
BLADE = {"greatsword": ((0, -1, 0), (1, 0, 0), .17, None), "katana": ((0, -.2, -.98), (0, -1, .2), .13, 0), "tachi": ((.15, -.97, -.18), (1, .15, 0), .12, -5.75)}


def blade(e, tip, edge, grip, x0):
    """轉成刀尖朝 +Y、刃朝 +Z、原點在握把"""
    if x0 is not None: f = e["f"]; k = e["v"][f][:, :, 0].mean(1) > x0; e = dict(e, f=f[k], m=e["m"][k])
    y = np.array(tip, float); y /= np.linalg.norm(y); z = np.array(edge, float); z -= y * (z @ y); z /= np.linalg.norm(z); R = np.stack([np.cross(y, z), y, z]); u = np.unique(e["f"]); q = e["v"] @ R.T
    lo, hi = q[u].min(0), q[u].max(0); o = np.array([(lo[0] + hi[0]) / 2, lo[1] + (hi[1] - lo[1]) * grip, (lo[2] + hi[2]) / 2]); return dict(e, v=q - o, n=e["n"] @ R.T)


def mech(name):
    run(name); d = pickle.load(open(f"{OUT}/{name}.pkl", "rb")); g = Gltf(f"{SRC}/{M[name]['id']}.glb"); os.makedirs(DST, exist_ok=True)
    segs = {k: blade(v, *BLADE[k[1:]]) if k[1:] in BLADE else v for k, v in d["seg"].items()}; body = {k: v for k, v in segs.items() if k[0] != "*"}
    r = bake(g, segs, 4096, f"{DST}/{name}", M[name]["tris"], PAINT.get(name)); nodes, J = [], d["J"]
    for k, (v, n, uv, f) in r.items():
        q = k.split("_"); o = np.zeros(3) if k[1:] in BLADE else (v.min(0) + v.max(0)) / 2 if k[0] == "*" else J[ORG[q[0]] + ("_" + q[1] if len(q) > 1 else "")]
        nodes.append((k.strip("*") if k[0] != "*" else "w_" + k[1:], o, v - o, n, uv, f, name))
    write(f"{DST}/{name}.glb", nodes)
    box = np.concatenate([e["v"] for e in body.values()])
    return name, dict(joints={k: [round(float(x), 3) for x in v] for k, v in J.items()}, min=box.min(0).round(2).tolist(), max=box.max(0).round(2).tolist()), {k: len(x[3]) for k, x in r.items()}


if __name__ == "__main__":
    from multiprocessing import Pool
    J = f"{DST}/mechs.json"; db = json.load(open(J)) if os.path.exists(J) else {}
    for n, j, t in Pool(4).imap(mech, sys.argv[1:] or list(M)): db[n] = j; print(n, sum(t.values()), t, flush=True)
    json.dump(db, open(J, "w"), indent=1)
