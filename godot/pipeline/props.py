"""武器、載具、建築等模型：轉向、縮放、分件、減面、合併貼圖。用法：props.py [名稱...]"""
import json, os, sys
import numpy as np
from build import bake
from gltfio import Gltf, write
from segment import SRC, split

DST = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "prop")


def near(fr, to): return lambda c, lo, hi, nm: "body" if fr <= c[1] <= to else None


def spider(c, lo, hi, nm):
    if "BOTTOM" not in nm: return "body"
    if abs(c[0]) < 1.9 and abs(c[2]) < 1.9 and c[1] > 3.2 or np.hypot(c[0], c[2]) < 1.6: return "body"
    r = np.hypot(c[0], c[2]); q = ("R" if c[0] < 0 else "L") + ("F" if c[2] > 0 else "B")
    return ("leg_" if r < 3.9 and c[1] > 2.2 else "shin_") + q


def turret(c, lo, hi, nm): return "base" if c[1] < 3.6 else "gun"
def sentry(c, lo, hi, nm): return "base" if c[1] < 4.6 else "gun"
def htank(c, lo, hi, nm): return "gun" if lo[1] > 5.9 and abs(c[0]) < 4 and c[1] > 6.6 else "base"


# id, 旋轉角, 基準軸與長度, 原點（包圍盒比例 x,y,z）, 貼圖邊長, 三角形數, 其他
P = dict(
    rifle=("64a426", 0, "z", 5.6, (.5, .42, .36), 2048, 30000),
    gatling=("9166a5", 0, "z", 5.4, (.45, .3, .3), 2048, 32000),
    shotgun=("9b2cec", 90, "z", 4.8, (.5, .4, .3), 2048, 10000),
    beamrifle=("8fc3e9", 180, "z", 5.8, (.5, .3, .32), 2048, 30000),
    smg=("76421a", -90, "z", 3.9, (.5, .25, .4), 2048, 11000),
    bazooka=("dfd9c2", 0, "z", 6.0, (.5, .3, .42), 2048, 9000, dict(rule=lambda c, lo, hi, nm: "body" if c[1] < 8.6 or hi[1] < 8.6 else None)),
    railgun=("eb154e", 90, "z", 7.0, (.5, .4, .3), 2048, 10000),
    plasma=("a23c67", 0, "z", 5.6, (.5, .35, .38), 2048, 10000),
    blade=("0c1590", 0, "y", 6.6, (.5, .13, .5), 2048, 9000),
    pile=("616e46", 180, "z", 5.4, (.5, .35, .35), 2048, 40000),
    shield=("142c4e", 0, "y", 5.2, (.5, .55, .2), 2048, 8000),
    pod=("b75c29", 0, "z", 2.2, (.5, .1, .4), 1024, 6000, dict(rule=lambda c, lo, hi, nm: "body" if c[1] > 6.2 and hi[1] - lo[1] < 9 else None)),
    vls=("eecddc", 0, "z", 3.2, (.5, .1, .5), 2048, 13000, dict(rule=lambda c, lo, hi, nm: "body" if c[1] > 5.6 else None)),
    twincannon=("8d97fe", 0, "z", 4.6, (.5, .25, .35), 2048, 20000, dict(rule=lambda c, lo, hi, nm: "body" if c[1] > 3.6 else None)),
    laser=("90476f", 0, "z", 5.6, (.5, .3, .3), 2048, 40000),
    funnel=("e1d7f0", 0, "z", 1.7, (.5, .5, .5), 1024, 4000),
    turret=("8d97fe", 0, "y", 7.0, (.5, 0, .5), 2048, 20000, dict(rule=turret)),
    sentry=("17840b", -90, "y", 6.4, (.5, 0, .5), 2048, 9000, dict(rule=sentry)),
    tank=("7d2ad5", 0, "z", 11.0, (.5, 0, .5), 2048, 50000, dict(rule=htank)),
    drone=("6c520c", 0, "z", 4.2, (.5, .5, .5), 2048, 24000),
    vtol=("86d336", 0, "z", 26.0, (.5, .5, .5), 2048, 46000, dict(rule=lambda c, lo, hi, nm: None if "instr" in nm or "fixt" in nm else "body")),
    spider=("cc9531", 0, "y", 13.0, (.5, 0, .5), 4096, 90000, dict(rule=spider)),
    dash=("51e446", 0, "y", 1.0, (.5, .5, .5), 2048, 9000, dict(rule=lambda c, lo, hi, nm: None if c[1] > 7 and hi[1] - lo[1] > 2 and len(set(np.round([lo[2], hi[2]], 1))) == 1 else "body")),
    head_seraph=("431d2a", 0, "y", 1.55, (.5, .1, .5), 1024, 6000, dict(rule=lambda c, lo, hi, nm: "body" if c[1] > 8.75 and abs(c[0]) < 1.1 and hi[0] - lo[0] < 2.2 and hi[2] - lo[2] < 2.4 and abs(c[2]) < 2.5 else None)),
    b_glass=("1f341f", 0, "y", 46, (.5, 0, .5), 4096, 9999), b_low=("dcf171", 0, "y", 17, (.5, 0, .5), 4096, 9999), b_dark=("2dd3bd", 0, "y", 40, (.5, 0, .5), 4096, 9999),
    b_office=("be7583", 0, "y", 26, (.5, 0, .5), 4096, 9999), b_mall=("6488ad", 0, "y", 22, (.5, 0, .5), 4096, 9999), b_block=("38dbab", 0, "y", 24, (.5, 0, .5), 4096, 9999),
    b_twin=("4d2c3f", 0, "y", 66, (.5, 0, .5), 4096, 9999), b_tower=("f8c0a5", 0, "y", 104, (.5, 0, .5), 4096, 9999), b_flats=("14e3d5", 0, "y", 78, (.5, 0, .5), 4096, 9999),
    tanks=("74a794", 0, "y", 20, (.5, 0, .5), 2048, 11000), silo=("2771d6", 0, "y", 26, (.5, 0, .5), 2048, 9000), bunker=("ebe317", 0, "y", 15, (.5, 0, .5), 4096, 50000),
    barrier=("9c78bf", 0, "y", 3.4, (.5, 0, .5), 1024, 3000), hangar=("e68864", 0, "y", 20, (.5, 0, .5), 2048, 60000), entry=("f3b606", 0, "y", 9, (.5, 0, .5), 2048, 7000, dict(rule=lambda c, lo, hi, nm: None if hi[0] - lo[0] > 25 else "body")),
    depot=("0c37b0", 0, "y", 16, (.5, 0, .5), 2048, 2000),
    rock1=("ph_namaqualand_boulder_02", 0, "y", 10, (.5, .06, .5), 2048, 8000), rock2=("ph_namaqualand_boulder_03", 0, "y", 13, (.5, .06, .5), 2048, 8000), rock3=("ph_namaqualand_boulder_05", 0, "y", 11, (.5, .06, .5), 2048, 8000),
    cliff1=("ph_namaqualand_cliff_01", 0, "y", 26, (.5, .05, .5), 2048, 8000), cliff2=("ph_namaqualand_cliff_02", 0, "y", 24, (.5, .05, .5), 2048, 9000), butte=("ph_mountainside", 0, "y", 40, (.5, .04, .5), 2048, 8000),
    car=("ph_covered_car", 0, "z", 6.4, (.5, 0, .5), 1024, 6000), jersey=("ph_concrete_road_barrier", 0, "y", 1.6, (.5, 0, .5), 1024, 2500), lamp=("ph_street_lamp_01", 0, "y", 11, (.5, 0, .5), 1024, 6000),
    tree=("ph_quiver_tree_02", 0, "y", 15, (.5, .01, .5), 2048, 7000), log1=("ph_dead_quiver_trunk", 0, "y", 5, (.5, .1, .5), 2048, 5000), log2=("ph_dead_tree_trunk_02", 0, "y", 4, (.5, .1, .5), 2048, 7000), shrub=("ph_shrub_03", 0, "y", 2.6, (.5, .02, .5), 1024, 3000), sorrel=("ph_shrub_sorrel_01", 0, "y", 1.6, (.5, .02, .5), 1024, 1600),
    stones=("ph_namaqualand_stones_01", 0, "y", 1.6, (.5, .15, .5), 1024, 1800), boulders=("ph_namaqualand_boulders_01", 0, "y", 7, (.5, .06, .5), 2048, 6000), face=("ph_rock_face_02", 0, "y", 26, (.5, .04, .5), 2048, 9000), moon1=("ph_moon_rock_01", 0, "y", 9, (.5, .08, .5), 2048, 8000), moon2=("ph_moon_rock_03", 0, "y", 7, (.5, .08, .5), 2048, 5000),
    ruins=("690edb", 0, "y", 62, (.5, 0, .5), 4096, 60000, dict(rule=lambda c, lo, hi, nm: "r%d" % np.clip(round((c[0] + 16.4) / 6.5), 0, 5))),
)


def one(name):
    id, yaw, ax, L, org, S, tris, *o = P[name]; o = o[0] if o else {}; g = Gltf(f"{SRC}/{id}.glb"); F = g.flat()
    a = np.radians(yaw); c, s = round(np.cos(a)), round(np.sin(a)); R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    V = np.concatenate([p[1] @ R.T for p in F]); lo, hi = V.min(0), V.max(0); k = 10 / (hi[1] - lo[1]); ctr = np.array([(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]); segs = {}
    for nm, v, n, uv, f, m in F:
        q = (v @ R.T - ctr) * k; n = n @ R.T; lab = split(q, f) if "rule" in o else np.zeros(len(f), int)
        for i in range(lab.max() + 1):
            t = f[lab == i]; u, inv = np.unique(t, return_inverse=True); p = q[u]; r = o["rule"]((p.min(0) + p.max(0)) / 2, p.min(0), p.max(0), nm) if "rule" in o else "body"
            if r: segs.setdefault(r, []).append((p, n[u], uv[u], inv.reshape(-1, 3), m))
    out = {}
    for r, X in segs.items():
        off = np.cumsum([0] + [len(x[0]) for x in X]); out[r] = dict(v=np.concatenate([x[0] for x in X]), n=np.concatenate([x[1] for x in X]), uv=np.concatenate([x[2] for x in X]), f=np.concatenate([x[3] + b for x, b in zip(X, off)]), m=np.concatenate([np.full(len(x[3]), x[4]) for x in X]))
    V = np.concatenate([e["v"] for e in out.values()]); lo, hi = V.min(0), V.max(0); sc = L / (hi[2 if ax == "z" else 1] - lo[2 if ax == "z" else 1]); O = lo + (hi - lo) * np.array(org)
    for e in out.values(): e["v"] = (e["v"] - O) * sc
    os.makedirs(DST, exist_ok=True); res = bake(g, out, S, f"{DST}/{name}", tris, o.get("paint")); nodes = []
    for r, (v, n, uv, f) in res.items():
        b = (v.min(0) + v.max(0)) / 2; z = np.zeros(3)
        if r == "gun": z = np.array([0, v[:, 1].min() + .3 * np.ptp(v[:, 1]), 0])
        if r[0] == "r" and r[1:].isdigit(): z = np.array([b[0], 0, b[2]])
        if r.startswith("leg_"): i = np.argmin(np.hypot(v[:, 0], v[:, 2])); z = v[i]
        if r.startswith("shin_"): w = v[v[:, 1] > np.quantile(v[:, 1], .9)]; z = w[np.argmin(np.hypot(w[:, 0], w[:, 2]))]
        nodes.append((r, z, v - z, n, uv, f, name))
    write(f"{DST}/{name}.glb", nodes); W = np.concatenate([e["v"] for e in out.values()])
    return name, dict(min=W.min(0).round(2).tolist(), max=W.max(0).round(2).tolist(), id=id), {r: len(x[3]) for r, x in res.items()}


if __name__ == "__main__":
    from multiprocessing import Pool
    J = f"{DST}/props.json"; db = json.load(open(J)) if os.path.exists(J) else {}
    for n, j, t in Pool(4).imap(one, sys.argv[1:] or list(P)): db[n] = j; print(n, j["min"], j["max"], t, flush=True)
    json.dump(db, open(J, "w"), indent=1)
