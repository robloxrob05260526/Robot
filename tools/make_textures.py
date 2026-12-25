"""把 CC0 掃描素材（Poly Haven、ambientCG）加工成遊戲用貼圖。用法：npm run textures（先跑 npm run assets、npm run models）
輸出：public/tex、public/sky"""
import glob, os, re, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageFilter

Image.MAX_IMAGE_PIXELS = None
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC, OUT, SKY = os.environ.get('ASSETS', f'{ROOT}/.cache/assets'), f'{ROOT}/public/tex', f'{ROOT}/public/sky'
LUM = np.array([.3, .59, .11], np.float32)

def load(p, n, mode='RGB'): return np.asarray(Image.open(f'{SRC}/{p}.jpg').convert(mode).resize((n, n), Image.LANCZOS), np.float32) / 255
def u8(a): return Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
def save(name, a, q=82): u8(a).save(f'{OUT}/{name}.webp', quality=q, method=5, exact=a.shape[-1] == 4)
def flat(a, r=.06):
    """去除大面積明暗，減少重複感（邊界環繞）；在 1/8 尺寸上模糊"""
    n = a.shape[0]; s = np.asarray(u8(a).resize((n // 8,) * 2, Image.BOX)); m = Image.fromarray(np.tile(s, (3, 3, 1))).filter(ImageFilter.GaussianBlur(n * r / 8)).crop((n // 8, n // 8, n // 4, n // 4)).resize((n, n), Image.BICUBIC)
    return np.clip(a / np.maximum(np.asarray(m, np.float32) / 255, .05) * a.mean((0, 1)), 0, 1)
def grade(a, lum, sat=1., tint=(1, 1, 1), con=1.):
    """調整平均亮度、飽和度、色調與對比，讓不同來源的掃描在同一光照下協調"""
    g = (a @ LUM)[..., None]; a = g + (a - g) * sat; a = a * np.array(tint, np.float32); a = a * (lum / (a @ LUM).mean()); return np.clip(lum + (a - lum) * con, 0, 1)

def surface(name, col, nor, n, nn, lum, fl=0, q=80, **k):
    a = load(col, n); save(name, grade(flat(a, fl) if fl else a, lum, **k), q); save(name + '_n', load(nor, nn), 84)
P, A = lambda n: (f'{n}/diff', f'{n}/nor'), lambda n: (f'{n}/2K-JPG_Color', f'{n}/2K-JPG_NormalGL')
SURF = [  # 名稱、來源、顏色與法線尺寸、平均亮度、其他調色
    ('asphalt', *P('asphalt_02'), 2048, 1024, .32, .1, 74), ('paving', *P('concrete_pavement'), 1024, 1024, .60, .1, 80, dict(sat=.45)), ('sand', *P('aerial_sand'), 2048, 2048, .66, .12, 74, dict(tint=(1.14, .97, .8), sat=1.15)),
    ('rock', *P('rock_face_03'), 1024, 1024, .44, .15, 80, dict(sat=.8)), ('snow', *P('snow_02'), 1024, 1024, .91, .08, 80, dict(sat=.4, tint=(.985, 1, 1.02), con=.55)), ('grass', *A('Grass004'), 1024, 1024, .33, .1, 76, dict(sat=.8)),
    ('concrete', *P('concrete_wall_008'), 1024, 1024, .59, 0, 82, dict(sat=.3)), ('metal', *P('green_metal_rust'), 1024, 1024, .74, .2, 82, dict(sat=.12, con=1.2)),
    ('corrugated', *A('CorrugatedSteel005'), 1024, 1024, .70, .2, 82, dict(sat=.3)), ('hangar', *P('hangar_concrete_floor'), 2048, 1024, .52, .15, 74, dict(sat=.3, con=1.3)),
]
def do_surface(s): surface(*s[:8], **(s[8] if len(s) > 8 else {}))

def do_facade(s):
    """實景外牆：alpha 為玻璃遮罩（取自粗糙度），並平移到以窗間牆為邊界，讓建築轉角落在牆面上"""
    name, src, cols, rows, lum, sat, tint = s; n = 2048; c, m = A(src); a, nr, ro = load(c, n), load(m, n), load(f'{src}/2K-JPG_Roughness', n, 'L'); g = np.clip((.2 - ro) / .08, 0, 1)
    def shift(p, k): d = n / k; v = np.array([p[(np.arange(k) * d + o).astype(int) % n].mean() for o in range(int(d))]); w = np.convolve(np.tile(v, 3), np.ones(9) / 9, 'same')[int(d):2 * int(d)]; best = np.flatnonzero(w <= w.min() + .02); return int(best[len(best) // 2])
    x, y = shift(g.mean(0), cols), shift(g.mean(1), rows); a, nr, g = (np.roll(v, (-y, -x), (0, 1)) for v in (a, nr, g)); wall = g < .5
    w = a[wall]; k = lum / (w @ LUM).mean(); b = grade(a, (a @ LUM).mean() * k, sat, tint); a = np.where(wall[..., None], b, np.clip(a * 1.15, 0, 1)); ao = f'{SRC}/{src}/2K-JPG_AmbientOcclusion.jpg'
    if os.path.exists(ao): a *= .35 + .65 * np.roll(load(f'{src}/2K-JPG_AmbientOcclusion', n, 'L'), (-y, -x), (0, 1))[..., None]
    o = np.dstack([a, g]); save(name, o, 78); save(name + '_1k', o.reshape(1024, 2, 1024, 2, 4).mean((1, 3)), 80); save(name + '_n', np.asarray(u8(nr).resize((1024, 1024), Image.LANCZOS), np.float32) / 255, 84); print(name, x, y, f'玻璃 {g.mean():.2f}')
FAC = [('f_brick', 'Facade018A', 6, 6, .42, 1, (1, 1, 1)), ('f_office', 'Facade019A', 6, 6, .47, .6, (1, .98, .95)), ('f_fins', 'Facade021A', 16, 12, .46, .8, (1, 1, 1)), ('f_flats', 'Facade022A', 12, 12, .40, .9, (1, 1, 1)), ('f_curtain', 'Facade006', 14, 8, .62, .8, (1, 1, 1))]

def do_atlas(s):
    """2×2 圖集：掃描模型的顏色與法線"""
    name, items, n = s
    for kind, suf, q in (('diff', '', 80), ('nor_gl', '_n', 84)):
        o = np.zeros((n * 2, n * 2, 3), np.float32)
        for i, (m, lum, sat) in enumerate(items):
            a = load(glob.glob(f'{SRC}/{m}/textures/*_{kind}_2k.jpg')[0][len(SRC) + 1:-4], n); o[i // 2 * n:(i // 2 + 1) * n, i % 2 * n:(i % 2 + 1) * n] = grade(a, lum, sat) if not suf and lum else a
        save(name + suf, o, q)
def do_misc(_):
    # 機體漆面磨損：R 露出的金屬、G 刮痕粗糙度、B 高度
    p = 'PaintedMetal004/2K-JPG_'; save('wear', np.dstack([load(p + 'Metalness', 1024, 'L'), load(p + 'Roughness', 1024, 'L'), load(p + 'Displacement', 1024, 'L')]), 82); save('wear_n', load(p + 'NormalGL', 1024), 84)
    save('bark', load('island_tree_01/textures/island_tree_01_diff_1k', 512), 80)
    # 葉叢：RGB 先向外擴散，避免縮小時出現黑邊
    a = np.fromfile(f'{ROOT}/.cache/leaf.rgba', np.uint8).reshape(2, 2, 1024, 1024, 4).transpose(0, 2, 1, 3, 4).reshape(2048, 2048, 4).astype(np.float32) / 255; c, al = a[..., :3] * a[..., 3:], a[..., 3:]
    c, al = (v.reshape(1024, 2, 1024, 2, -1).mean((1, 3)) for v in (c, al)); full = np.where(al > .01, c / np.maximum(al, .01), 0); fill, w = c.copy(), al.copy()
    for r in (2, 6, 20, 80): b = np.asarray(u8(np.dstack([c, al])).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255; k = 1 - np.clip(w, 0, 1); fill += b[..., :3] * k; w += b[..., 3:] * k
    base = np.where(w > 1e-3, fill / np.maximum(w, 1e-3), full[al[..., 0] > .5].mean(0)); rgb = np.where(al > .5, full, base); save('leaf', np.dstack([np.clip(rgb * np.array([.92, .98, .9]), 0, 1), np.clip(al * 1.15, 0, 1)]), 84)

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
def do_sky(s):
    """HDR 給光照（太陽轉到正中、限制亮度，太陽由方向光負責），8K 照片給可見天空"""
    name, src, ground = s; a = read_hdr(f'{SRC}/{src}/hdr.hdr'); h, w = a.shape[:2]; l = a @ LUM; l[h // 2:] = 0; y, x = np.unravel_index(l.argmax(), l.shape); print(name, f'太陽仰角 {90 - y / h * 180:.0f}°')
    a = np.minimum(np.roll(a, w // 2 - x, 1), 30).reshape(h // 4, 4, w // 4, 4, 3).mean((1, 3)); H = h // 8; a *= .55 / (a[:H] @ LUM).mean(); a[H:] = np.array(ground, np.float32) * .5  # 下半球換成該戰場地面的反光
    e = np.ceil(np.log2(np.maximum(a.max(-1), 1e-9))); q = np.clip(a / np.exp2(e)[..., None] * 256, 0, 255).astype(np.uint8); Image.fromarray(np.vstack([q, np.repeat((e + 128).astype(np.uint8)[..., None], 3, 2)])).save(f'{SKY}/{name}-hdr.png')
    j = Image.open(f'{SRC}/{src}/tm.jpg').convert('RGB'); W, Hh = j.size; j = np.asarray(j.crop((0, 0, W, Hh // 2)).resize((4096, 1024), Image.LANCZOS)); Image.fromarray(np.roll(j, 2048 - int(x / w * 4096), 1)).save(f'{SKY}/{name}.webp', quality=84, method=5)
SKIES = [('city', 'kloofendal_48d_partly_cloudy_puresky', (.55, .54, .52)), ('desert', 'kloofendal_43d_clear_puresky', (.85, .62, .42)), ('snow', 'autumn_field_puresky', (.9, .95, 1.05))]

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); os.makedirs(SKY, exist_ok=True)
    rocks = [('namaqualand_boulder_03', .42, .75), ('namaqualand_boulder_04', .42, .75), ('namaqualand_boulder_06', .42, .75), ('namaqualand_boulder_05', .42, .75)]; props = [('covered_car', .2, 1.1), ('street_lamp_01', 0, 1), ('concrete_road_barrier_02', .5, .6), ('quiver_tree_02', .36, .9)]
    with ProcessPoolExecutor(4) as p:
        for r in [p.submit(f, a) for f, l in ((do_surface, SURF), (do_facade, FAC), (do_atlas, [('scan', rocks, 1024), ('props', props, 1024)]), (do_sky, SKIES), (do_misc, [0])) for a in l]: r.result()
