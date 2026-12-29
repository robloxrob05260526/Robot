"""把 Unity Labs 的模擬序列圖與 Kenney 粒子包（皆 CC0）合成遊戲用的特效貼圖。用法：fx_atlas.py <解壓後的素材目錄>
fx_hd：高解析爆炸 5×5（預乘 alpha）
fx_ex：左上 黑煙爆炸 5×5、右上 灰煙爆炸 5×5、左下 噴焰 8×4（循環）、右下 火球 8×8（循環，只有發光）
fx_sp：左上 煙團 4×4；其餘三格為 48 個粒子圖（亮度，預乘）
fx_arc：可沿 x 重複的電弧／光束條紋，四列"""
import os, sys
import numpy as np
from PIL import Image
S = sys.argv[1]; O = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/tex")
def load(n, c, r):
    a = np.asarray(Image.open(f"{S}/{n}-flipbooks/{n}_{c}x{r}.tga")).astype(np.float32) / 255
    return np.dstack([a, a.max(2)]) if a.shape[2] == 3 else a
def cells(a, c, r):
    h, w = a.shape[0] / r, a.shape[1] / c
    return [a[int(y * h):int((y + 1) * h), int(x * w):int((x + 1) * w)] for y in range(r) for x in range(c)]
def rs(a, w, h): return np.dstack([np.asarray(Image.fromarray(a[..., i]).resize((w, h), Image.LANCZOS)) for i in range(a.shape[2])]).clip(0, 1)
def edge(a, m):  # 格子邊緣淡出，避免取樣滲到鄰格
    h, w = a.shape[:2]; y = np.minimum(np.arange(h), np.arange(h)[::-1]) / (h * m); x = np.minimum(np.arange(w), np.arange(w)[::-1]) / (w * m)
    return a * (np.clip(y, 0, 1)[:, None] * np.clip(x, 0, 1)[None])[..., None]
def sheet(fr, c, r, W, H, m=.03):
    o = np.zeros((H, W, 4), np.float32)
    for i, f in enumerate(fr[:c * r]):
        x0, x1, y0, y1 = round(i % c * W / c), round((i % c + 1) * W / c), round(i // c * H / r), round((i // c + 1) * H / r); o[y0:y1, x0:x1] = edge(rs(f, x1 - x0, y1 - y0), m)
    return o
def save(a, n, q=92): Image.fromarray((a.clip(0, 1) * 255 + .5).astype(np.uint8), "RGBA" if a.shape[2] == 4 else "RGB").save(f"{O}/{n}.webp", quality=q, method=6, exact=True); print(n, a.shape, os.path.getsize(f"{O}/{n}.webp") // 1024, "KB")
prem = lambda a: np.dstack([a[..., :3] * a[..., 3:] if a[..., :3].max() > 0 and (a[..., :3] > a[..., 3:] + .02).mean() > .02 else a[..., :3], a[..., 3]])

save(sheet(cells(prem(load("Explosion02HD", 5, 5)), 5, 5), 5, 5, 2048, 2048), "fx_hd")
ex = np.zeros((2048, 2048, 4), np.float32)
ex[:1024, :1024] = sheet(cells(prem(load("Explosion00", 5, 5)), 5, 5), 5, 5, 1024, 1024); ex[:1024, 1024:] = sheet(cells(prem(load("Explosion01-light", 5, 5)), 5, 5), 5, 5, 1024, 1024)
ex[1024:, :1024] = sheet(cells(prem(load("Flame02", 16, 4)), 16, 4)[::2], 8, 4, 1024, 1024, .015)
fb = load("FireBall04", 8, 8); fb[..., 3] *= .25; ex[1024:, 1024:] = sheet(cells(fb, 8, 8), 8, 8, 1024, 1024); save(ex, "fx_ex")

def ken(n): a = np.asarray(Image.open(f"{S}/kenney_particlePack/{K[n]}").convert("RGBA")).astype(np.float32) / 255; l = a[..., :3].max(2) * a[..., 3]; return np.dstack([l, l, l, l])
K = {}
for d, _, fs in os.walk(f"{S}/kenney_particlePack"):
    for f in fs:
        if f.endswith(".png") and "Rotated" not in f: K.setdefault(f[:-4], os.path.relpath(os.path.join(d, f), f"{S}/kenney_particlePack"))
g = np.linspace(-1, 1, 256); X, Y = np.meshgrid(g, g); R = np.hypot(X, Y)
glow = np.exp(-R * R * 7) * .55 + np.exp(-R * R * 60) * .45; spark = np.exp(-(Y * 5.5) ** 2) * np.clip(1 - np.abs(X), 0, 1) ** .7
P = [f"muzzle_0{i}" for i in range(1, 6)] + [f"spark_0{i}" for i in range(1, 8)] + [f"trace_0{i}" for i in range(1, 6)] + [f"twirl_0{i}" for i in (1, 2, 3)] + ["slash_01", "slash_02", "slash_04"] + [f"scorch_0{i}" for i in (1, 2, 3)] + [f"star_0{i}" for i in (1, 4, 5, 6, 7, 8, 9)] + ["flare_01", "light_01"] + [f"dirt_0{i}" for i in (1, 2, 3)] + ["fire_01", "fire_02"] + [f"flame_0{i}" for i in (1, 2, 3, 4)] + ["smoke_09", "smoke_10"]
im = [ken(n) for n in P] + [np.dstack([glow] * 4).astype(np.float32), np.dstack([spark] * 4).astype(np.float32)]; print(len(im), {n: 16 + i for i, n in enumerate(P + ["GLOW", "SPARK"])})
c1, c2, w1, w3 = (cells(prem(load(n, 8, 8)), 8, 8) for n in ("Cloud01", "Cloud02", "WispySmoke01", "WispySmoke03"))
def norm(f):  # 煙團裁到內容並拉到可用的亮度範圍
    a = f[..., 3]; ys, xs = np.where(a > .02); s = max(np.ptp(ys), np.ptp(xs)) // 2 + 3; cy, cx = (ys.min() + ys.max()) // 2, (xs.min() + xs.max()) // 2; q = np.pad(f, ((s, s), (s, s), (0, 0)))[cy:cy + 2 * s, cx:cx + 2 * s]; al = q[..., 3:]; l = q[..., :3] / np.maximum(al, .02); m = np.percentile(l[al[..., 0] > .1], 97); return np.dstack([(l / m).clip(0, 1) * al, al])
smoke = [norm(s[i]) for s, idx in ((c1, (0, 14, 30, 50)), (c2, (4, 20, 38, 58)), (w1, (6, 22, 40, 58)), (w3, (8, 24, 40, 56))) for i in idx]
sp = np.zeros((2048, 2048, 4), np.float32); sp[:1024, :1024] = sheet(smoke, 4, 4, 1024, 1024, .04)
for q, (x, y) in enumerate(((1024, 0), (0, 1024), (1024, 1024))): sp[y:y + 1024, x:x + 1024] = sheet(im[q * 16:q * 16 + 16], 4, 4, 1024, 1024, .02)
save(sp, "fx_sp")

def strip(n, rot):  # 裁成橫條並讓兩端接得起來
    a = ken(n)[..., 0]; a = np.rot90(a) if rot else a; a = rs(a[128:384, :, None], 576, 128)[..., 0]; k = np.linspace(0, 1, 64)[None]; b = a[:, :512].copy(); b[:, :64] = a[:, :64] * k + a[:, 512:576] * (1 - k); return b
h = lambda s: np.random.default_rng(s)
def flow(s):  # 光束內的流動條紋
    r = h(s); x = np.arange(512) / 512 * 2 * np.pi; o = np.zeros((128, 512)); y = np.linspace(-1, 1, 128)[:, None]
    for _ in range(26): f = r.integers(1, 7); c = r.normal(0, .28); o += np.exp(-((y - c - .06 * np.sin(x * r.integers(1, 5) + r.random() * 6)) * r.uniform(14, 40)) ** 2) * (.5 + .5 * np.sin(x * f + r.random() * 6)) ** 2
    return o / o.max()
arc = np.concatenate([strip("spark_07", 0), strip("spark_06", 1), strip("spark_05", 1), flow(3)]); save(np.dstack([arc] * 3), "fx_arc")
