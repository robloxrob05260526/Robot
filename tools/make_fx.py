"""以體積雲模擬光線行進，產生寫實特效圖集 public/tex/fx.webp（8×8 格，每格 256 px）。用法：npm run fx
R＝受光（光源在上方），G＝熱度，B＝不透明度。
0–35 爆炸逐格、36–51 煙團、52–55 槍口正面、56–59 槍口側面、60 柔光、61 火花、62 塵土噴濺、63 閃光"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
S, D = 256, 80
_n = None

def noise():
    """可循環的 3D fbm（128³），值域約 0–1"""
    global _n
    if _n is None:
        r = np.random.default_rng(7); out = np.zeros((128,) * 3, np.float32); a = 1.0
        for f in (4, 8, 16, 32, 64):
            g = r.random((f,) * 3, np.float32); z = np.arange(128, dtype=np.float32) * f / 128
            Z, Y, X = np.meshgrid(z, z, z, indexing='ij'); out += a * map_coordinates(g, [Z, Y, X], order=1, mode='grid-wrap'); a *= 0.55
        out = gaussian_filter(out, 0.6, mode='wrap'); _n = (out - out.min()) / (out.max() - out.min()); _n = np.clip((_n - 0.5) * 1.5 + 0.5, 0, 1)
    return _n

def fbm(x, y, z, f, off):
    k = 128 * f; return map_coordinates(noise(), [(z * k + off[0]) % 128, (y * k + off[1]) % 128, (x * k + off[2]) % 128], order=1, mode='grid-wrap')

def grid():
    a = np.linspace(-1, 1, S, dtype=np.float32); d = np.linspace(-1, 1, D, dtype=np.float32); return np.meshgrid(d, -a, a, indexing='ij')  # z(前→後), y(上為正), x

def march(rho, heat, k=9.0, kl=5.5):
    """由前往後累積；自陰影沿 +Y 與些微 +X 方向"""
    dz, dy = 2 / D, 2 / S; tau_l = np.cumsum(rho, axis=1) * dy; tau_f = np.cumsum(rho, axis=0) * dz
    li = 0.62 * np.exp(-kl * tau_l) + 0.38 * np.exp(-kl * 0.6 * tau_f); da = 1 - np.exp(-k * rho * dz); T = np.cumprod(1 - da, axis=0); T0 = np.concatenate([np.ones((1, S, S), np.float32), T[:-1]])
    w = T0 * da; A = w.sum(0); lit = (w * li).sum(0) / np.maximum(A, 1e-3); em = (w * heat).sum(0)
    lit = np.where(A > 0.01, lit, 0.55); m = np.clip(A * 8, 0, 1); lit = lit * m + 0.55 * (1 - m)
    a = np.linspace(-1, 1, S); X, Y = np.meshgrid(a, a); edge = np.clip((1 - np.maximum(abs(X), abs(Y))) * 9, 0, 1)
    return np.stack([lit, em * edge, A * edge], -1)

def blast(i):
    t = i / 35; z, y, x = grid(); r = np.random.default_rng(3); R = 0.34 + 0.5 * (1 - (1 - t) ** 3); rise = 0.16 * t
    f = np.full_like(x, -9.0)
    for j in range(15):  # 多顆翻滾的火球，外緣再以雜訊撕開
        v = r.normal(size=3); v /= np.linalg.norm(v); v[1] = abs(v[1]) * 0.8 - 0.18; q = r.uniform(0.45, 1.0) * R * 0.62; s = r.uniform(0.36, 0.6) * R
        f = np.maximum(f, 1 - np.sqrt((x - v[0] * q) ** 2 + (y - v[1] * q - rise) ** 2 + (z - v[2] * q) ** 2) / s)
    k = 1 / (0.55 + 0.6 * R); n = fbm(x * k, (y - rise * 1.6) * k, z * k, 0.42, (11, 40 + t * 9, 5)); m = fbm(x * k, (y - rise * 2) * k, z * k, 1.1, (70, 20 + t * 16, 33))
    d = f + (n - 0.5) * 1.5 + (m - 0.5) * 0.95; rho = np.clip(d * 3.6, 0, 1) * (1.3 - 0.85 * t ** 1.5) * np.clip(1.35 - t * 0.8 - (1 - n) * t * 0.95, 0.0, 1)
    h = np.clip(1.18 - t * 2.3 + (n - 0.5) * 2.2 + (m - 0.5) * 1.1 + np.clip(d, 0, 1) * 0.45 * (1 - t), 0, 1.0); h = h * np.clip(1.6 - t * 2.1, 0, 1)
    return march(rho, h, 10 - 3 * t, 8)

def puff(i):
    z, y, x = (q * 1.22 for q in grid()); r = np.random.default_rng(100 + i); f = np.full_like(x, -9.0)
    for j in range(9):
        v = r.normal(size=3) * 0.2; s = r.uniform(0.3, 0.5); f = np.maximum(f, 1 - np.sqrt((x - v[0]) ** 2 + (y - v[1]) ** 2 + (z - v[2]) ** 2) / s)
    o = r.uniform(0, 128, 3); n = fbm(x, y, z, 0.4, o); m = fbm(x, y, z, 1.15, o[::-1]); d = f + (n - 0.5) * 1.55 + (m - 0.5) * 0.6
    return march(np.clip(d * 1.7, 0, 1) * 0.62, np.zeros_like(x), 7, 7)

def flat(i):
    a = np.linspace(-1, 1, S, dtype=np.float32); X, Y = np.meshgrid(a, -a); r = np.hypot(X, Y); an = np.arctan2(Y, X); g = np.random.default_rng(500 + i); o = g.uniform(0, 128, 3); H = np.zeros_like(X); A = None; L = np.full_like(X, 0.55)
    if i < 56:  # 槍口正面：破碎外翻的燃氣
        ca, sa = np.cos(an), np.sin(an); lobe = fbm(ca * 0.5, sa * 0.5, X * 0, 0.7, o); fine = fbm(X, Y, r, 1.0, o[::-1]); e = 0.34 + 0.95 * np.clip(lobe - 0.32, 0, 1) + (fine - 0.5) * 0.5; H = np.clip(1.25 * (1 - r / np.maximum(e, 0.05)), 0, 1) ** 0.8 * (0.45 + 0.9 * fine)
    elif i < 60:  # 槍口側面：自左緣噴出的火舌
        u = (X + 0.96) / 1.9; w = 0.05 + 0.30 * np.clip(u, 0, 1) ** 0.6 * np.clip(1.08 - u, 0, 1) ** 0.7; n = fbm(X * 0.6, Y, X * 0, 0.75, o); m = fbm(X * 0.8, Y * 1.3, X * 0, 1.7, o[::-1]); c = Y + (n - 0.5) * 0.30 * u
        H = np.clip(1.35 - np.abs(c) / np.maximum(w, 0.01) + (m - 0.5) * 1.3 - u * 0.55, 0, 1) * (u > 0) * np.clip((1 - u) * 5, 0, 1) * np.clip(u * 14, 0, 1)
    elif i == 60: H = np.clip(np.exp(-r * r * 9) * 0.75 + np.exp(-r * 4.2) * 0.4 - 0.02, 0, 1) * np.clip((1 - r) * 3, 0, 1)
    elif i == 61: H = np.exp(-(Y / 0.055) ** 2) * np.clip(1 - np.abs(X), 0, 1) ** 0.6 * np.clip(0.45 + 0.55 * (X + 1) / 2, 0, 1)
    elif i == 62:  # 向上噴起的碎土
        A = np.zeros_like(X)
        for _ in range(420):
            t = g.uniform(-0.75, 0.75); d = g.random() ** 0.7; px, py = np.sin(t) * d * 1.5 * 0.62, -0.95 + d * 1.75 * np.cos(t); s = g.uniform(0.006, 0.030) * (1.2 - d * 0.6); el = np.hypot((X - px) / 1.0, (Y - py) / g.uniform(1, 2.2)); A = np.maximum(A, np.clip((s - el) / 0.007, 0, 1))
        n = fbm(X, Y, X * 0, 0.8, o); col = np.clip(1 - np.abs(X) / (0.12 + 0.42 * (Y + 1)), 0, 1) * np.clip(1.1 - (Y + 1) * 0.62, 0, 1) * np.clip(n * 1.8 - 0.35, 0, 1); A = np.maximum(A, col * 0.85); L = 0.3 + 0.5 * n
    else: H = np.clip(np.exp(-r * r * 26) * 1.0 + np.exp(-r * 6) * 0.35 + np.exp(-(Y / 0.02) ** 2) * np.exp(-np.abs(X) * 4) * 0.25, 0, 1) * np.clip((1 - r) * 4, 0, 1)
    return np.stack([L, np.clip(H, 0, 1), np.clip(H, 0, 1) if A is None else A], -1)

def cell(i): return blast(i) if i < 36 else puff(i) if i < 52 else flat(i)

if __name__ == '__main__':
    noise(); out = np.zeros((2048, 2048, 3), np.uint8)
    with ProcessPoolExecutor() as ex:
        for i, c in enumerate(ex.map(cell, range(64))): out[(i // 8) * S:(i // 8 + 1) * S, (i % 8) * S:(i % 8 + 1) * S] = np.clip(c, 0, 1) * 255
    im = Image.fromarray(out); im.save(f'{ROOT}/public/tex/fx.webp', quality=88, method=6, use_sharp_yuv=True); print(os.path.getsize(f'{ROOT}/public/tex/fx.webp') // 1024, 'KB')
    if len(sys.argv) > 1: im.save(sys.argv[1])
