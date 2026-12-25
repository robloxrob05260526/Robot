"""下載製作貼圖與模型用的 CC0 原始素材到 .cache/assets（約 560 MB，不進版本庫）。用法：npm run assets
來源：Poly Haven（polyhaven.com）與 ambientCG（ambientcg.com）"""
import io, json, os, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.environ.get('ASSETS', f'{ROOT}/.cache/assets')
SKIES = ['kloofendal_48d_partly_cloudy_puresky', 'kloofendal_43d_clear_puresky', 'autumn_field_puresky']
TEXTURES = ['asphalt_02', 'concrete_pavement', 'concrete_wall_008', 'aerial_sand', 'rock_face_03', 'snow_02', 'hangar_concrete_floor', 'green_metal_rust']
MODELS = {'namaqualand_boulder_03': '2k', 'namaqualand_boulder_04': '2k', 'namaqualand_boulder_06': '2k', 'namaqualand_boulder_05': '2k', 'covered_car': '2k', 'street_lamp_01': '2k', 'concrete_road_barrier_02': '2k', 'quiver_tree_02': '2k', 'island_tree_01': '1k'}
AMBIENT = ['Facade018A', 'Facade019A', 'Facade021A', 'Facade022A', 'Facade006', 'Grass004', 'PaintedMetal004', 'CorrugatedSteel005']

def get(u):
    for k in range(3):
        try: return urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': 'asset-fetch/1.0'}), timeout=180).read()
        except OSError:
            if k == 2: raise
def put(p, u):
    p = os.path.normpath(f'{OUT}/{p}'); assert p.startswith(os.path.normpath(OUT) + os.sep), p
    if not os.path.exists(p): b = get(u); os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'wb').write(b)
def files(a): return json.loads(get(f'https://api.polyhaven.com/files/{a}'))
def sky(a): f = files(a); put(f'{a}/hdr.hdr', f['hdri']['2k']['hdr']['url']); put(f'{a}/tm.jpg', f['tonemapped']['url'])
def texture(a): f = files(a); put(f'{a}/diff.jpg', f['Diffuse']['2k']['jpg']['url']); put(f'{a}/nor.jpg', f['nor_gl']['2k']['jpg']['url'])
def model(a):
    g = files(a)['gltf'][MODELS[a]]['gltf']; put(f'{a}/m.gltf', g['url'])
    for k, v in g['include'].items(): put(f'{a}/{k}', v['url'])
def ambient(a):
    if os.path.exists(f'{OUT}/{a}/2K-JPG_Color.jpg'): return
    z = zipfile.ZipFile(io.BytesIO(get(f'https://ambientcg.com/get?file={a}_2K-JPG.zip'))); os.makedirs(f'{OUT}/{a}', exist_ok=True)
    for n in z.namelist():
        if n.endswith('.jpg'): open(f'{OUT}/{a}/' + os.path.basename(n).split('_', 1)[1], 'wb').write(z.read(n))
with ThreadPoolExecutor(6) as p:
    for r in [p.submit(f, a) for f, l in ((sky, SKIES), (texture, TEXTURES), (model, MODELS), (ambient, AMBIENT)) for a in l]: r.result()
print('完成', OUT)
