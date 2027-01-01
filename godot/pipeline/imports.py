"""產生貼圖與音訊的 .import 設定。用法：imports.py [dev|release] [檔名開頭...]；release 用 Basis Universal（UASTC，載入後轉成手機 GPU 的 ASTC 4×4）"""
import glob, os, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); rel = "release" in sys.argv; only = tuple(sys.argv[2:])
HERO = ("titan", "walker", "kaino", "samurai", "alien", "shogun", "titanx")  # 玩家機體與首領：底色 4K
SMALL = ("log", "tree", "jersey", "lamp", "car", "stones", "shrub", "sorrel", "moon")  # 專案檔案單檔上限 500 MB，遠景小物用 1K
NATURE = ("rock", "cliff", "butte", "face", "boulders")
BIG = ("bunker", "ruins", "spider", "b_")
for f in sum((glob.glob(f"{R}/assets/{d}/*.webp") for d in ("mech", "prop", "tex", "sky", "ui")), []):
    b = os.path.basename(f)[:-5]; lim = 0; gpu = "/ui/" not in f and b != "fx_arc"
    if only and not b.startswith(only): continue
    if "/mech/" in f: lim = 4096 if b[:-2] in HERO and b.endswith("_a") else 1024 if b.endswith("_o") else 2048
    elif "/prop/" in f: lim = (4096 if b.endswith("_a") else 2048) if b.startswith(BIG) else 1024 if b.endswith("_o") or b.startswith(SMALL) or (b.endswith("_n") and b.startswith(NATURE)) else 2048
    n = b.endswith("_n") or b == "det"; sky = "/sky/" in f
    old = open(f + ".import").read() if os.path.exists(f + ".import") else ""; uid = next((l + "\n" for l in old.split("\n") if l.startswith("uid=")), "")
    open(f + ".import", "w").write(f'''[remap]

importer="texture"
type="CompressedTexture2D"
{uid}
[deps]

source_file="{f[len(R):].lstrip('/').join(('res://', ''))}"

[params]

compress/mode={(4 if gpu else 1) if rel else 0}
compress/lossy_quality=0.9
compress/uastc_level={1 if sky else 0}
compress/rdo_quality_loss={1.0 if sky else 3.0 if n else 5.0}
mipmaps/generate={'false' if sky or '/ui/' in f else 'true'}
process/size_limit={lim if rel else 0}
{'process/fix_alpha_border=false' + chr(10) if "/tex/" in f else ''}detect_3d/compress_to=0
''')
