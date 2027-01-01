"""地面與牆面材質（Poly Haven，CC0，2K 掃描）→ 兩張貼圖：X.webp＝底色（已乘上凹處陰影）＋透明層放高度；X_n.webp＝RG 法線、B 粗糙度。
另外產生機體近看用的細節圖 det.webp（RG 細刮痕與漆面起伏的法線、B 粗糙度變化）與天空。用法：ground.py <下載資料夾>"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from upscale import up
Image.MAX_IMAGE_PIXELS = None
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets"); S = sys.argv[1]
L = lambda n, m="RGB": np.asarray(Image.open(n).convert(m), np.float32) / 255
W = lambda a, n, q=90: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(f"{R}/{n}.webp", quality=q, method=4)
T = dict(asphalt="asphalt_02", paving="concrete_pavement", rubble="rocks_ground_02", sand="sand_03", rock="rock_face_03", gravel="dry_ground_rocks", snow="snow_02", crag="dark_rock", clump="snow_03", concrete="concrete_wall_004", metal="metal_plate_02")


def scan(n, s):
    a, m, arm, h = L(f"{S}/{s}_diff.jpg"), L(f"{S}/{s}_nor.jpg"), L(f"{S}/{s}_arm.jpg"), L(f"{S}/{s}_disp.jpg", "L")
    h = (h - np.percentile(h, 1)) / max(np.percentile(h, 99) - np.percentile(h, 1), 1e-3)
    W(np.dstack([a * (.35 + .65 * arm[..., :1]), np.clip(h, .02, 1)]), f"tex/{n}"); W(np.dstack([m[..., :2], arm[..., 1]]), f"tex/{n}_n", 92)


def bigger(n):  # 沒有更高解析來源的舊材質：AI 放大成兩倍，高度取自亮度
    a, m = L(f"{R}/tex/{n}.webp"), L(f"{R}/tex/{n}_n.webp")
    if m[..., 2].mean() < .9: return  # 已處理過
    if a.shape[0] < 2048: a = up(a, 2)
    if m.shape[0] < 2048: m = up(m, 2)
    g = a.mean(2); h = np.clip(.5 + (gaussian_filter(g, 1.5) - gaussian_filter(g, 40)) * 3, .02, 1); W(np.dstack([a, h]), f"tex/{n}"); W(np.dstack([m[..., :2], np.clip(.75 - (g - g.mean()) * 1.2, .2, 1)]), f"tex/{n}_n", 92)


def detail(N=1024):
    r = np.random.default_rng(7); fl = lambda s: (lambda x: x / x.std())(gaussian_filter(r.standard_normal((N, N)), s, mode="wrap"))
    h = fl(1.1) * .05 + fl(5) * .12 + fl(22) * .3; b = fl(14) * .09 + fl(60) * .12; from PIL import ImageDraw
    for k, (cnt, ln, amp, rg) in enumerate([(900, 60, .5, .16), (260, 190, .8, .25), (60, 420, 1.2, .3)]):
        im = Image.new("L", (N * 3, N * 3)); d = ImageDraw.Draw(im)
        for _ in range(cnt):
            x, y = r.uniform(N, 2 * N, 2); t = r.normal(.5, .5) if r.random() < .7 else r.uniform(0, np.pi); l = r.exponential(ln); p = [(x + np.cos(t) * l * u, y + np.sin(t) * l * u + np.sin(u * 3) * l * .03) for u in np.linspace(-.5, .5, 9)]
            for ox in (-N, 0, N):
                for oy in (-N, 0, N): d.line([(a + ox, c + oy) for a, c in p], fill=int(r.uniform(60, 255)), width=1 + k // 2)
        s = gaussian_filter(np.asarray(im, np.float32)[N:2 * N, N:2 * N] / 255, .6); h -= s * amp; b += s * rg
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5; z = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1); W(np.dstack([.5 - gx * z * .5, .5 + gy * z * .5, .5 + b]), "tex/det", 95)


def sky(n, s): a = Image.open(f"{S}/{s}_puresky.jpg").convert("RGB"); a.crop((0, 0, a.width, a.height // 2)).save(f"{R}/sky/{n}.webp", quality=93, method=4)


for n, s in T.items(): scan(n, s); print(n)
for n in ("hangar", "corrugated", "grass"): bigger(n); print(n)
detail()
for n, s in dict(city="kloofendal_48d_partly_cloudy", desert="kloofendal_38d_partly_cloudy", snow="table_mountain_1").items(): sky(n, s)
