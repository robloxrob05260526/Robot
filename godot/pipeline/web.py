"""把 Godot 匯出的網頁版整理成可發布的分段檔案。用法：web.py <匯出資料夾> <輸出資料夾> <boot.jpg>"""
import gzip, json, os, shutil, sys
S, D, B = sys.argv[1:4]; H = os.path.dirname(os.path.abspath(__file__)); CUT = 24 << 20
shutil.rmtree(D, ignore_errors=True); os.makedirs(D)
def split(data, name):
    parts = []
    for i in range(0, len(data), CUT): p = f"{name}.{i // CUT}.bin"; open(f"{D}/{p}", "wb").write(data[i:i + CUT]); parts.append(p)
    return {"size": len(data), "parts": parts}
w = open(f"{S}/index.wasm", "rb").read(); F = {"wasm": {**split(gzip.compress(w, 9), "engine"), "raw": len(w), "gz": True}, "base": split(open(f"{S}/index.pck", "rb").read(), "base"), "more": split(open(f"{S}/more.pck", "rb").read(), "more")}
for f in ("index.js", "index.audio.worklet.js", "index.audio.position.worklet.js"): shutil.copy(f"{S}/{f}", D)
shutil.copy(B, f"{D}/boot.jpg"); open(f"{D}/index.html", "w").write(open(f"{H}/../web/index.html").read().replace("/*FILES*/{}", json.dumps(F)))
for f in sorted(os.listdir(D)): print(f, os.path.getsize(f"{D}/{f}"))
