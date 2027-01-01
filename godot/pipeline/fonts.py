"""依遊戲文字裁切字型：tc900 只留用到的字，tc500 另含 Big5 常用字（玩家可自行輸入配裝名稱）。用法：fonts.py <輸出專案資料夾>"""
import glob, os, sys
from fontTools import subset
from fontTools.ttLib import TTFont
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."); D = sys.argv[1]
src = "".join(open(f, encoding="utf8").read() for g in ("*.gd", "ui/*.gd", "engine/*.gd", "data/*") for f in glob.glob(f"{R}/{g}") if not f.endswith(".import"))
need = {ord(c) for c in src if ord(c) > 31} | set(range(0x20, 0x7F)); big5 = set()
for a in range(0xA1, 0xC7):
    for b in list(range(0x40, 0x7F)) + list(range(0xA1, 0xFF)):
        try: big5.add(ord(bytes([a, b]).decode("big5")))
        except (UnicodeDecodeError, TypeError): pass
for n, cps in (("tc500", need | big5), ("tc900", need)):
    f = TTFont(f"{R}/assets/font/{n}.ttf"); miss = need - set(f.getBestCmap()); o = subset.Options(); o.layout_features = ["kern"]; o.hinting = False; o.drop_tables += ["vhea", "vmtx", "BASE"]
    s = subset.Subsetter(o); s.populate(unicodes=cps); s.subset(f); f.save(f"{D}/assets/font/{n}.ttf"); print(n, len(cps), os.path.getsize(f"{D}/assets/font/{n}.ttf") // 1024, "KB 缺字：", "".join(map(chr, sorted(miss))))
