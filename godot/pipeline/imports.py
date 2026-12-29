"""產生貼圖與音訊的 .import 設定。用法：imports.py [dev|release]；release 用 Basis Universal（手機與桌面通用的 GPU 壓縮）"""
import glob, os, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); rel = "release" in sys.argv
HERO = ("titan", "walker", "kaino", "samurai", "alien", "shogun", "titanx")
for f in glob.glob(f"{R}/assets/mech/*.webp") + glob.glob(f"{R}/assets/prop/*.webp") + glob.glob(f"{R}/assets/tex/*.webp") + glob.glob(f"{R}/assets/sky/*.webp") + glob.glob(f"{R}/assets/ui/*.webp"):
    b = os.path.basename(f)[:-5]; lim = 0; gpu = rel and "/ui/" not in f
    if "/mech/" in f: lim = 2048 if b[:-2] in HERO and b.endswith("_a") else 1024
    elif "/prop/" in f: lim = 512 if b.endswith("_o") else 1024
    elif "/tex/" in f: lim = 2048 if b.startswith("fx_") else 1024
    if "/sky/" in f or "/ui/" in f: gpu = False
    n = b.endswith("_n")
    open(f + ".import", "w").write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="{f[len(R):].lstrip('/').join(('res://', ''))}"

[params]

compress/mode={4 if gpu else 1 if rel else 0}
compress/lossy_quality=0.86
compress/uastc_level=0
compress/rdo_quality_loss=6.0
mipmaps/generate={'false' if '/sky/' in f or '/ui/' in f else 'true'}
process/size_limit={lim if rel or b.startswith("fx_") else 0 if '/sky/' in f or '/ui/' in f else 1024}
{'process/fix_alpha_border=false' + chr(10) if b.startswith('fx_') else ''}detect_3d/compress_to=0
''')
