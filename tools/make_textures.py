"""把 CC0 掃描素材（Poly Haven、ambientCG）加工成遊戲用貼圖。用法：npm run textures
來源套件較大，需要時才安裝：npm i --no-save aframe-enviropacks@0.10.0 fitout-assets@1.2.0
輸出：public/tex、public/sky"""
import base64, glob, io, json, os, re, struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

Image.MAX_IMAGE_PIXELS = None
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
ENV, FIT, OUT, SKY = f'{ROOT}/node_modules/aframe-enviropacks/asset', f'{ROOT}/node_modules/fitout-assets/models', f'{ROOT}/public/tex', f'{ROOT}/public/sky'
os.makedirs(OUT, exist_ok=True); os.makedirs(SKY, exist_ok=True)
rng = np.random.default_rng(7)

def load(p, n): return np.asarray(Image.open(p).convert('RGB').resize((n, n), Image.LANCZOS), np.float32) / 255
def fit(name, n):
    """fitout-assets 的材質是 base64 GLB：依序為 顏色、法線、ORM"""
    b = base64.b64decode(re.search(r'"([A-Za-z0-9+/=]{400,})"', open(f'{FIT}/{name}.js').read()).group(1))
    l = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + l]); d = b[20 + l + 8:]; r = []
    for im in j['images']:
        v = j['bufferViews'][im['bufferView']]; o = v.get('byteOffset', 0)
        r.append(np.asarray(Image.open(io.BytesIO(d[o:o + v['byteLength']])).convert('RGB').resize((n, n), Image.LANCZOS), np.float32) / 255)
    return r
def save(name, a, q=82): Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f'{OUT}/{name}.webp', quality=q, method=5)
def gray(a): return a @ np.array([.3, .59, .11], np.float32)
def tone(a, lo, hi, tint=(1, 1, 1), sat=0.):
    g = gray(a); g = (g - np.percentile(g, 2)) / (np.percentile(g, 98) - np.percentile(g, 2)); g = lo + np.clip(g, 0, 1) * (hi - lo)
    return g[..., None] * np.array(tint, np.float32) * (1 - sat) + a * sat
def flat(a, r=60):
    """去除大面積明暗，減少重複感（邊界環繞）"""
    m = np.asarray(Image.fromarray((np.tile(a, (3, 3, 1))[::4, ::4] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r / 4)).resize((a.shape[1] * 3, a.shape[0] * 3)), np.float32) / 255
    n = a.shape[0]; m = m[n:2 * n, n:2 * n]; return np.clip(a / np.maximum(m, .05) * a.mean((0, 1)), 0, 1)
def noise(n, c):
    s = rng.random((c, c)).astype(np.float32); s = np.pad(s, 2, mode='wrap'); k = n // c
    return np.asarray(Image.fromarray(s).resize(((c + 4) * k,) * 2, Image.BICUBIC))[2 * k:2 * k + n, 2 * k:2 * k + n]

# ── 地面、岩石、牆面 ──
N = 1024
def asphalt():
    c, n, _ = fit('wall.plaster-white', 512); c, n = np.tile(c, (2, 2, 1)), np.tile(n, (2, 2, 1)); g = rng.random((N, N)).astype(np.float32)  # 碎石顆粒
    cloud = noise(N, 4) * .5 + noise(N, 8) * .3 + noise(N, 32) * .2
    save('asphalt', tone(flat(c), .24, .40, (1, 1, 1.01)) * (.82 + cloud[..., None] * .36) * (.86 + .28 * g[..., None])); n = n * 2 - 1; n[..., :2] += (rng.random((N, N, 2)) - .5) * .5; save('asphalt_n', n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5, 80)
asphalt()
s = f'{ENV}/sandstone_cracks_2k_jpg/sandstone_cracks'; save('sand', load(f'{s}_diff_2k.jpg', N)); save('sand_n', load(f'{s}_nor_2k.jpg', N), 86)
r = f'{ENV}/rock_05_2k_jpg/rock_05'; rk = flat(load(f'{r}_diff_2k.jpg', N)); save('rock', rk * .55 + tone(rk, .2, .8) * .45); save('rock_n', load(f'{r}_nor_2k.jpg', N), 86)
s = f'{ENV}/Snow003_2K-JPG/Snow003_2K'; save('snow', load(f'{s}_Color.jpg', N)); save('snow_n', load(f'{s}_Normal.jpg', N), 86)
def tileable(n, name, lo, hi, tint, sat=0.):
    c, nn, _ = fit(n, 512); save(name, tone(c, lo, hi, tint, sat)); save(name + '_n', nn, 86)
g = f'{ENV}/aerial_grass_rock_2k_jpg/aerial_grass_rock'
save('grass', tone(flat(load(glob.glob(g + '_diff*')[0], N)), .2, .62, (.78, 1, .5))); save('grass_n', load(glob.glob(g + '_nor*')[0], N), 86)
m = f'{ENV}/Metal009_2K-JPG/Metal009_2K'; save('metal', tone(load(glob.glob(m + '_Color*')[0], N), .55, .9)); save('metal_n', load(glob.glob(m + '_Normal*')[0], N), 86)
tileable('wall.concrete', 'concrete', .42, .72, (1, .985, .96), .3)
tileable('wall.stone', 'paving', .5, .72, (1, .98, .95), .15)
tileable('wall.plaster-white', 'plaster', .5, .74, (1, .99, .97), .2)

# ── 建築外牆：8 欄 × 8 層，每格 4 公尺；alpha 為玻璃遮罩 ──
C = 128
def facade(name, wall, rep, tint, lo, hi, sat, layout):
    c, wn, _ = fit(wall, N // rep); base = np.tile(tone(flat(c, 40), lo, hi, tint, sat), (rep, rep, 1)); nrm = np.tile(wn, (rep, rep, 1)) * 2 - 1
    base = base * (.86 + .28 * (noise(N, 4) * .5 + noise(N, 16) * .5)[..., None]); streak = np.asarray(Image.fromarray(rng.random((8, 256)).astype(np.float32)).resize((N, N), Image.BICUBIC)); base *= (.93 + .1 * streak[..., None])
    H = np.zeros((N, N), np.float32); G = np.zeros((N, N), np.float32); A = base.copy()
    def rect(x, y, w, h, col=None, ht=None, glass=None):
        x, y, w, h = int(x), int(y), int(w), int(h); sl = np.s_[max(0, y):y + h, max(0, x):x + w]
        if col is not None: A[sl] = np.array(col, np.float32) * (.96 + .08 * rng.random())
        if ht is not None: H[sl] = ht
        G[sl] = 0 if glass is None else glass
    def pane(x, y, w, h, blind=.3):
        t = rng.random(); k = .5 + .7 * rng.random(); rect(x, y, w, h, (.10 * k, .145 * k, .18 * k), -5, 1)
        if t < blind: b = int(h * rng.uniform(.25, .95)); rect(x, y, w, b, np.array([.62, .6, .55]) * rng.uniform(.6, 1.05), -5, .45)
    for j in range(8):
        for i in range(8): layout(i, j, i * C, j * C, rect, pane)
    # 由高度算法線，並在窗框上緣與側邊烘入接觸陰影
    gy, gx = np.gradient(np.pad(H, 1, mode='wrap')); gx, gy = gx[1:-1, 1:-1], gy[1:-1, 1:-1]; nz = 1 - G * .98
    n = np.stack([nrm[..., 0] * nz * .8 - gx * .28, nrm[..., 1] * nz * .8 + gy * .28, np.ones((N, N), np.float32)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); save(name + '_n', n * .5 + .5, 86)
    top = np.zeros_like(H)
    for d, w in ((3, .5), (7, .3), (13, .2)): top += np.clip((np.roll(H, d, 0) - H) / 8, 0, 1) * w; top += np.clip((np.roll(H, d // 2 + 1, 1) - H) / 8, 0, 1) * w * .5
    A *= (1 - np.clip(top, 0, 1) * .6)[..., None]
    Image.fromarray((np.clip(np.dstack([A, G]), 0, 1) * 255).astype(np.uint8)).save(f'{OUT}/{name}.webp', quality=84, method=5, exact=True); return A, G
FR, DK = (.75, .76, .76), (.17, .18, .19)
def office(i, j, x, y, R, P):
    R(x, y + 34, C, 64, DK, -4)
    for k in range(3): P(x + 3 + k * 42.6, y + 37, 38, 58, .35)
    R(x, y + 98, C, 5, (.62, .61, .59), 4); R(x, y + 2, C, 2, (.36, .36, .35), -2)
    if i % 4 == 0: R(x, y, 12, C, (.56, .55, .53), 6)
def flats(i, j, x, y, R, P):
    if i % 4 in (1, 2):
        R(x + 6, y + 22, 116, 96, DK, -6); P(x + 10, y + 26, 52, 88, .5); P(x + 66, y + 26, 52, 88, .5); R(x, y + 116, C, 9, (.7, .69, .67), 9)
        for k in range(0, C, 8): R(x + k, y + 84, 2, 32, (.3, .32, .33), 5)
        R(x, y + 81, C, 4, (.3, .32, .33), 6)
    else:
        for k in (14, 72): R(x + k, y + 30, 44, 64, FR, -1); P(x + k + 4, y + 34, 17, 56, .45); P(x + k + 23, y + 34, 17, 56, .45); R(x + k - 4, y + 94, 52, 6, (.72, .71, .69), 5)
        if rng.random() < .35: R(x + 46, y + 100, 30, 22, (.78, .78, .76), 9); R(x + 51, y + 104, 14, 14, (.35, .36, .37), 6)
def curtain(i, j, x, y, R, P):
    R(x, y, C, C, (.42, .45, .47), 0)
    for k in range(2): P(x + 2 + k * 64, y + 26, 60, 98, .14); R(x + 2 + k * 64, y + 3, 60, 20, (.2, .26, .3), -2, .75)
    R(x + 63, y, 2, C, FR, 3); R(x - 1 if x else 0, y, 3, C, FR, 4)
def fins(i, j, x, y, R, P):
    for k in (12, 76): R(x + k, y + 12, 42, 104, DK, -7); P(x + k + 3, y + 15, 36, 62, .3); P(x + k + 3, y + 80, 36, 33, .2)
    R(x, y, 8, C, (.7, .67, .62), 8); R(x + 62, y, 8, C, (.7, .67, .62), 8)
facade('f_office', 'wall.concrete', 4, (1, .985, .95), .46, .74, .25, office)
facade('f_flats', 'wall.brick-white', 8, (1, .97, .93), .42, .72, .5, flats)
facade('f_curtain', 'wall.plaster-white', 4, (1, 1, 1), .5, .7, 0, curtain)
facade('f_fins', 'wall.plaster-white', 4, (1, .93, .82), .55, .78, .1, fins)
facade('f_brick', 'wall.brick-red', 8, (.86, .62, .52), .34, .62, .35, lambda i, j, x, y, R, P: flats(0, j, x, y, R, P))

# ── 樹葉叢 ──
S = 512; im = Image.new('RGBA', (S * 2, S * 2), (74, 96, 40, 0)); d = ImageDraw.Draw(im)
for k in range(1500):
    a, q = rng.random() * 6.283, abs(rng.normal(0, .42)); q = min(q, .95); x, y = S + np.cos(a) * q * S * .92, S + np.sin(a) * q * S * .92; L, W, t = rng.uniform(34, 62), rng.uniform(10, 18), rng.random() * 6.283
    v = .5 + .5 * k / 1500 + rng.uniform(-.14, .14); col = (int(98 * v + 18 * rng.random()), int(128 * v), int(48 * v), 255); ux, uy = np.cos(t), np.sin(t)
    d.polygon([(x - ux * L / 2, y - uy * L / 2), (x - uy * W / 2, y + ux * W / 2), (x + ux * L / 2, y + uy * L / 2), (x + uy * W / 2, y - ux * W / 2)], fill=col)
im.resize((S, S), Image.LANCZOS).save(f'{OUT}/leaf.webp', quality=82, method=5, exact=True)

# ── 天空：HDR 給光照（轉正太陽方位），高解析照片給可見天空 ──
def read_hdr(p):
    b = open(p, 'rb').read(); i = b.index(b'\n\n') + 2; e = b.index(b'\n', i); h, w = (int(v) for v in re.findall(rb'\d+', b[i:e])); i = e + 1; o = np.zeros((h, 4, w), np.uint8)
    for y in range(h):
        assert b[i] == 2 and b[i + 1] == 2; i += 4
        for c in range(4):
            x = 0
            while x < w:
                n = b[i]; i += 1
                if n > 128: o[y, c, x:x + n - 128] = b[i]; i += 1; x += n - 128
                else: o[y, c, x:x + n] = np.frombuffer(b, np.uint8, n, i); i += n; x += n
    o = o.transpose(0, 2, 1).astype(np.float32); return o[..., :3] * np.exp2(o[..., 3:] - 136)
def day_sky():
    src = 'abandoned_tank_farm_02'; a = read_hdr(f'{ENV}/hdris/{src}_2k.hdr'); h, w = a.shape[:2]; lum = gray(a); lum[h // 2:] = 0; y, x = np.unravel_index(lum.argmax(), lum.shape)
    # HDR：限制太陽亮度（太陽由方向光負責），RGBE 上下分格存成無損 PNG（上：RGB 尾數，下：指數）
    a = np.minimum(np.roll(a, w // 2 - x, 1), 30).reshape(h // 4, 4, w // 4, 4, 3).mean((1, 3)); e = np.ceil(np.log2(np.maximum(a.max(-1), 1e-9))); q = np.clip(a / np.exp2(e)[..., None] * 256, 0, 255).astype(np.uint8)
    Image.fromarray(np.vstack([q, np.repeat((e + 128).astype(np.uint8)[..., None], 3, 2)])).save(f'{SKY}/day-hdr.png')
    # 可見天空：去除電線；地平線 20° 以下的樹木與建物換成平滑霧色
    j = Image.open(f'{ENV}/backstops/{src}.jpg').convert('RGB'); jw, jh = j.size; j = Image.fromarray(np.roll(np.asarray(j), jw // 2 - int(x / w * jw), 1)).crop((0, 0, jw, jh // 2)).resize((4096, 1024), Image.LANCZOS).filter(ImageFilter.MedianFilter(11))
    a = np.asarray(j, np.float32) / 255; bl = np.asarray(Image.fromarray(np.tile(np.asarray(j), (1, 3, 1))).filter(ImageFilter.GaussianBlur(48)).crop((4096, 0, 8192, 1024)), np.float32) / 255
    u = np.abs(np.arange(4096) - 2048); k = np.clip((u - 640) / 200, 0, 1)[None, :, None]; a = a * (1 - k) + bl * k  # 電線所在方位改用柔化後的天空
    for l, r in ((-110, 400), (2380, 2760), (3160, 3520)):  # 樹木所在的方位：以左右兩側的天空內插
        n = r - l; f = np.linspace(0, 1, n)[None, :, None]; f = f * f * (3 - 2 * f); A, B = (a[540:, [(v + q) % 4096 for q in range(-24, 24)]].mean(1, keepdims=True) for v in (l - 24, r + 24)); a[540:, [v % 4096 for v in range(l, r)]] = (A * (1 - f) + B * f) * np.clip((np.arange(484) - 0) / 60, 0, 1)[:, None, None] + a[540:, [v % 4096 for v in range(l, r)]] * (1 - np.clip(np.arange(484) / 60, 0, 1))[:, None, None]
    c = 1024 - int(1024 * 21 / 90); row = a[c - 40:c].mean(0); k = 301; row = np.stack([np.convolve(np.pad(row[:, i], k // 2, mode='wrap'), np.ones(k) / k, 'valid') for i in range(3)], -1)
    t = np.clip((np.arange(1024) - (c - 90)) / 90, 0, 1)[:, None, None]; t = t * t * (3 - 2 * t); a = a * (1 - t) + row[None] * t
    d = np.clip((np.arange(1024) - c) / (1024 - c), 0, 1)[:, None, None]; a = a * (1 - d * .75) + np.array([.80, .87, .93]) * d * .75
    a += rng.uniform(-.004, .004, a.shape); Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f'{SKY}/day.webp', quality=88, method=5)
day_sky()
