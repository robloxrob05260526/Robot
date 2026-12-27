"""由素材資料庫產生 CREDITS（data/credits.txt 與 repo 的 CREDITS.md）。用法：python3 -I pipeline/credits.py <mechs.json> <props.json>"""
import json, re, os, sys, unicodedata
H = os.path.dirname(os.path.abspath(__file__)); M = {}
for f in sys.argv[1:]:
    for d in json.load(open(f)): M[d["uid"]] = d
def rows(fn):
    r = {}
    for h in re.findall(r'"([0-9a-f]{6})"', open(f"{H}/{fn}.py").read()):
        c = [d for u, d in M.items() if u.startswith(h)]; assert len(c) == 1 and c[0]["lic"] in ("by", "cc0"), h; r[h] = c[0]
    return sorted(r.values(), key=lambda d: d["name"].lower())
CC0 = open(f"{H}/credits_cc0.txt").read().strip()
txt, md = [], ["# 素材來源與授權", "", "以下素材皆允許商業使用。3D 模型採 CC BY 4.0（https://creativecommons.org/licenses/by/4.0/），原作者如下；本專案把模型拆件、減面、重新烘焙貼圖並調整塗裝。", ""]
for t, fn in (("機體模型", "specs"), ("武器、建築與場景模型", "props")):
    R = rows(fn); txt.append(f"【{t}】Sketchfab，CC BY 4.0，已修改"); md += [f"## {t}（Sketchfab，CC BY 4.0，已修改）", "", "| 模型 | 作者 | 來源 |", "| --- | --- | --- |"]
    for d in R:
        n = re.sub(r"\s+", " ", d["name"]).replace("|", "/"); u = unicodedata.normalize("NFKC", d["user"]).replace("|", "/").strip("\U0001f334 ")
        txt.append(f"{n}／{u}\n{d['url']}"); md.append(f"| {n} | {u} | {d['url']} |")
    txt.append(""); md.append("")
txt.append("CC BY 4.0 授權條款：https://creativecommons.org/licenses/by/4.0/\n\n【其他素材】\n" + CC0); md += ["## 其他素材", ""] + ["- " + l for l in CC0.splitlines()] + [""]
open(f"{H}/../data/credits.txt", "w").write("\n".join(txt) + "\n"); open(f"{H}/../CREDITS.md", "w").write("\n".join(md)); print(len(txt))
