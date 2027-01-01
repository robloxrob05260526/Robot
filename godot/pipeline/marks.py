"""機體標誌：產生字元與徽記圖集 assets/tex/mark.webp，並量測每台機體可貼標誌的平整位置與塗裝亮度，寫入 data/marks.json。
用法：python3 pipeline/marks.py <@iconify-json/game-icons 的 icons.json>（需要 numpy、Pillow、fonttools 與系統上的 node + playwright）"""
import base64, io, json, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image
from gltfio import Gltf
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); C = 128
CHARS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"; KANJI = "零鋼鬼龍隼武影雷狼炎王誅"
EMB = "wolf-head eagle-emblem hawk-emblem dragon-head oni samurai-helmet spartan-helmet death-skull crossed-sabres shark-jaws scorpion bear-head bull-horns lightning-helix trident crowned-skull".split()
SPLIT = "0689ABDOPQR"  # 模板字的連接橋


def atlas(icons):
    ic = json.load(open(icons))["icons"]; b = lambda f: base64.b64encode(open(f"{R}/assets/font/{f}.ttf", "rb").read()).decode(); cells = []
    for i, c in enumerate(CHARS + KANJI):
        k = i >= len(CHARS); cells.append(f'<div class="{"k" if k else "c"}"><span>{c}</span>{"<i></i>" if c in SPLIT and not k else ""}</div>')
    cells += [f'<div><svg viewBox="0 0 512 512">{ic[e]["body"]}</svg></div>' for e in EMB]
    html = f'''<meta charset="utf-8"><style>@font-face{{font-family:n;src:url(data:font/ttf;base64,{b("barlow")})}}@font-face{{font-family:k;src:url(data:font/ttf;base64,{b("tc900")})}}
body{{margin:0;background:#000;color:#fff;width:{C * 8}px;display:grid;grid-template-columns:repeat(8,{C}px)}}div{{width:{C}px;height:{C}px;position:relative;display:grid;place-items:center;overflow:hidden}}
.c span{{font:700 128px/1 n;transform:scaleX(1.16)}}.k span{{font:900 104px/1 k}}i{{position:absolute;left:60px;width:8px;top:0;height:100%;background:#000}}svg{{width:112px;height:112px;color:#fff}}</style>''' + "".join(cells)
    with tempfile.TemporaryDirectory() as d:
        open(f"{d}/a.html", "w").write(html); open(f"{d}/a.js", "w").write(f"const {{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch();const p=await b.newPage({{viewport:{{width:{C * 8},height:{C * 8}}}}});await p.goto('file://{d}/a.html');await p.evaluate(()=>document.fonts.ready);await p.screenshot({{path:'{d}/a.png'}});await b.close()}})()")
        subprocess.run(["node", f"{d}/a.js"], check=True); Image.open(f"{d}/a.png").convert("L").convert("RGB").save(f"{R}/assets/tex/mark.webp", quality=92)


def tris(g):
    """{節點: (頂點, 三角形)}，頂點以關節為原點"""
    o = {}
    for n in g.j["nodes"]:
        V, F, k = [], [], 0
        for p in g.j["meshes"][n["mesh"]]["primitives"]:
            v = np.asarray(g.acc(p["attributes"]["POSITION"]), float); V.append(v); F.append(np.asarray(g.acc(p["indices"])).reshape(-1, 3).astype(int) + k); k += len(v)
        o[n["name"]] = np.concatenate(V), np.concatenate(F)
    return o


def spot(v, f, d, up, cap, st=.05):
    """從 d 方向看，找最大的平整方塊；回傳 [中心, 右, 上, 法線, 邊長]"""
    d = np.array(d, float); d /= np.linalg.norm(d); up = np.array(up, float); up -= d * (up @ d); up /= np.linalg.norm(up); r = np.cross(up, d); B = np.stack([r, up, d]); q = v @ B.T; t = q[f]; n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); L = np.linalg.norm(n, axis=1) + 1e-9; nz = n[:, 2] / L
    lo = q[:, :2].min(0); W, H = (np.ceil((q[:, :2].max(0) - lo) / st).astype(int) + 1); Z = np.full((W, H), -1e9); N = np.zeros((W, H)); m = L > 1e-7; t, nz = t[m], nz[m]
    for k in range(len(t)):
        a = (t[k, :, :2] - lo) / st; x0, y0 = np.floor(a.min(0)).astype(int); x1, y1 = np.ceil(a.max(0)).astype(int) + 1; X, Y = np.mgrid[x0:min(x1, W), y0:min(y1, H)]; e = a[1] - a[0]; g = a[2] - a[0]; D = e[0] * g[1] - e[1] * g[0]
        if abs(D) < 1e-6: continue
        px, py = X - a[0, 0], Y - a[0, 1]; u = (px * g[1] - py * g[0]) / D; w = (e[0] * py - e[1] * px) / D; i = (u >= -.02) & (w >= -.02) & (u + w <= 1.02); z = t[k, 0, 2] + u * (t[k, 1, 2] - t[k, 0, 2]) + w * (t[k, 2, 2] - t[k, 0, 2]); b = i & (z > Z[X, Y]); Z[X[b], Y[b]] = z[b]; N[X[b], Y[b]] = abs(nz[k])
    c0 = np.array([W, H]) / 2; best = None
    for s in np.arange(.5, cap + .01, .1)[::-1]:
        w = int(s / st)
        for x in range(0, W - w, 2):
            for y in range(0, H - w, 2):
                z = Z[x:x + w, y:y + w]; ok = z > -1e8
                if ok.mean() < .9: continue
                md = np.median(z[ok]); fl = (ok & (abs(z - md) < .16) & (N[x:x + w, y:y + w] > .72)).mean(); sc = fl * s ** .6 - .05 * np.linalg.norm(np.array([x, y]) + w / 2 - c0) * st + .12 * (md - q[:, 2].min()) / (np.ptp(q[:, 2]) + 1e-6)
                if fl > .62 and (best is None or sc > best[0]): best = sc, x + w / 2, y + w / 2, md, s
    if best is None: return None
    _, x, y, z, s = best; c = np.array([lo[0] + x * st, lo[1] + y * st, z]) @ B; rd = lambda a: [round(float(k), 3) for k in a]
    return dict(o=rd(c), r=rd(r), u=rd(up), n=rd(d), s=round(float(s), 2), q=round(float(best[0]), 2))


def mech(m):
    J = json.load(open(f"{R}/assets/mech/mechs.json"))[m]["joints"]; T = tris(Gltf(f"{R}/assets/mech/{m}.glb")); o = {}
    for sd, x in (("R", -1.), ("L", 1.)):
        a = np.subtract(J["elb_" + sd], J["sho_" + sd]); a /= np.linalg.norm(a); up = np.array([-a[0], -a[1], 0]) if abs(a[2]) < .7 else np.array([0, 1., 0]); up /= np.linalg.norm(up); d = np.array([x, 2 * abs(up[0]), 0]); d -= up * (d @ up)
        for p in ("uarm", "farm"):
            if p + "_" + sd in T and (r := spot(*T[p + "_" + sd], d, up, 1.7)): o["arm" + sd] = dict(r, p=p + "_" + sd); break
        L = [dict(r, p=p + "_" + sd) for p in ("thigh", "shin") if p + "_" + sd in T and (r := spot(*T[p + "_" + sd], [x * .25, .1, 1], [0, 1, 0], 1.3))]
        if L: o["leg" + sd] = max(L, key=lambda r: r["q"])
    for k, d in (("chest", [0, .15, 1]), ("back", [0, .1, -1])):
        if r := spot(*T["torso"], d, [0, 1, 0], 1.9): o[k] = dict(r, p="torso")
    return m, o


def lum(k):
    a, n = (np.asarray(Image.open(f"{R}/assets/{k}_{c}.webp").convert("RGB").resize((512, 512)), float) / 255 for c in "an"); l = a ** 2.2 @ [.3, .55, .15]; m = n[..., 2]; ok = l > .002; w = lambda q: float((l * q * ok).sum() / ((q * ok).sum() + 1e-6))
    return [round(w(m), 4), round(w(1 - m), 4), 0 if m[ok].mean() > .1 else 1]


if __name__ == "__main__":
    from multiprocessing import Pool
    if len(sys.argv) > 1: atlas(sys.argv[1])
    ms = list(json.load(open(f"{R}/assets/mech/mechs.json"))); ps = "rifle beamrifle gatling shotgun plasma smg bazooka railgun blade pile shield pod funnel twincannon vls laser head_seraph".split(); out = {"spot": {}, "lum": {}}
    for m, o in Pool(4).imap(mech, ms): out["spot"][m] = o; print(m, {k: (v["p"], v["s"], v["q"]) for k, v in o.items()}, flush=True)
    for k in [f"mech/{m}" for m in ms] + [f"prop/{p}" for p in ps]: out["lum"][k] = lum(k)
    json.dump(out, open(f"{R}/data/marks.json", "w"), separators=(",", ":"))
