"""依遊戲實際用到的字，從 fontsource 的分片字型裁切並合併成單一 woff2。用法：npm run fonts"""
import glob, os, re, tempfile
from fontTools import subset, merge
from fontTools.ttLib import TTFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
src = ''.join(open(f, encoding='utf8').read() for f in glob.glob(f'{ROOT}/src/**/*.ts', recursive=True) + [f'{ROOT}/index.html'])
need = {ord(c) for c in src if ord(c) > 0x7e} | set(range(0x20, 0x7f))
os.makedirs(f'{ROOT}/public/fonts', exist_ok=True)

def cut(path, cps, out, flavor=None):
    f = TTFont(path); f.flavor = None; o = subset.Options(); o.layout_features = ['kern']; o.drop_tables += ['vhea', 'vmtx', 'GSUB', 'GPOS', 'BASE']; o.flavor = flavor; o.hinting = False
    s = subset.Subsetter(o); s.populate(unicodes=cps); s.subset(f); f.flavor = flavor; f.save(out)

for w in (500, 900):
    left, parts, tmp = set(need), [], tempfile.mkdtemp()
    for p in sorted(glob.glob(f'{ROOT}/node_modules/@fontsource/noto-sans-tc/files/noto-sans-tc-*-{w}-normal.woff2')):
        have = left & set(TTFont(p).getBestCmap())
        if have: t = f'{tmp}/{len(parts)}.ttf'; cut(p, have, t); parts.append(t); left -= have
    m = merge.Merger().merge(parts); out = f'{ROOT}/public/fonts/tc-{w}.woff2'; m.flavor = 'woff2'; m.save(out)
    print(w, len(need), 'glyphs', os.path.getsize(out) // 1024, 'KB', 'missing:', ''.join(map(chr, sorted(left))))
cut(f'{ROOT}/node_modules/@fontsource/chakra-petch/files/chakra-petch-latin-700-normal.woff2', set(range(0x20, 0x7f)), f'{ROOT}/public/fonts/chakra-700.woff2', 'woff2')
cut(f'{ROOT}/node_modules/@fontsource/chakra-petch/files/chakra-petch-latin-500-normal.woff2', set(range(0x20, 0x7f)), f'{ROOT}/public/fonts/chakra-500.woff2', 'woff2')
