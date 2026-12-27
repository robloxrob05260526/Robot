"""產生貼圖與音訊的 .import 設定。用法：imports.py [dev|release]；release 用 Basis Universal（手機與桌面通用的 GPU 壓縮）"""
import glob, os, sys
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); rel = "release" in sys.argv
SMALL = {"o": 1024, "n": 2048, "a": 2048}; ENEMY = ("grunt", "elite", "raider", "sniper", "heavy", "missiler", "sentinel")
for f in glob.glob(f"{R}/assets/mech/*.webp") + glob.glob(f"{R}/assets/prop/*.webp") + glob.glob(f"{R}/assets/tex/*.webp") + glob.glob(f"{R}/assets/sky/*.webp"):
    b = os.path.basename(f)[:-5]; lim = 0; gpu = rel and "/ui/" not in f
    if "/mech/" in f: lim = 1024 if b.startswith(ENEMY) or b.endswith("_o") else 0
    elif "/prop/" in f and b.endswith(("_o",)): lim = 512
    if "/sky/" in f: gpu = False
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
compress/rdo_quality_loss=3.0
mipmaps/generate={'false' if '/sky/' in f else 'true'}
process/size_limit={lim if rel else 1024 if '/sky/' not in f else 0}
detect_3d/compress_to=0
''')
