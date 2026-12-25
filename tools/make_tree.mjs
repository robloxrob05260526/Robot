/** 把掃描樹（island_tree_01，約 160 萬三角形）的枝葉烘成 2×2 葉叢貼圖，並以分群取得樹冠的葉叢位置。由 npm run models 呼叫 */
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { read } from './make_models.mjs';
const ROOT = new URL('..', import.meta.url).pathname, SRC = process.env.ASSETS ?? `${ROOT}.cache/assets`, T = 1024, S = 1024, R = 0.62;
const img = (n) => execFileSync('python3', ['-Ic', `import sys;from PIL import Image;sys.stdout.buffer.write(Image.open(sys.argv[1]).convert('RGB').resize((${T},${T})).tobytes())`, `${SRC}/island_tree_01/textures/island_tree_01_${n}_diff_1k.jpg`], { maxBuffer: 1 << 26 });
const parts = ['leaves', 'branches'].map((n) => ({ leaf: n === 'leaves', tex: img(n), m: read('island_tree_01', (x) => x === `island_tree_01_${n}`) }));
let seed = 5; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
// 樹冠分群（k-means）
const L = parts[0].m, C = []; for (let i = 0; i < L.I.length; i += 3) if (rnd() < 0.04) C.push([0, 1, 2].map((k) => (L.P[L.I[i] * 3 + k] + L.P[L.I[i + 1] * 3 + k] + L.P[L.I[i + 2] * 3 + k]) / 3));
const K = 46, c = Array.from({ length: K }, () => [...C[(rnd() * C.length) | 0]]); let own = [];
const near = (p) => { let b = 0, d = 1e9; for (let k = 0; k < K; k++) { const e = (p[0] - c[k][0]) ** 2 + (p[1] - c[k][1]) ** 2 + (p[2] - c[k][2]) ** 2; if (e < d) { d = e; b = k; } } return [b, d]; };
for (let it = 0; it < 14; it++) { const s = c.map(() => [0, 0, 0, 0, 0]); for (const p of C) { const [b, d] = near(p), q = s[b]; q[0] += p[0]; q[1] += p[1]; q[2] += p[2]; q[3]++; q[4] += d; } s.forEach((q, k) => { if (q[3]) c[k] = [q[0] / q[3], q[1] / q[3], q[2] / q[3]]; }); own = s; }
writeFileSync(`${ROOT}.cache/tree.json`, JSON.stringify(c.map((p, k) => [...p, Math.sqrt(own[k][4] / Math.max(1, own[k][3]))].map((v) => Math.round(v * 1000) / 1000))));
// 烘葉叢：取最密的四群，正交投影、深度測試、依深度加暗
const out = new Uint8Array(S * S * 4 * 4), top = own.map((q, k) => [q[3], k]).sort((a, b) => b[0] - a[0]);
for (let v = 0; v < 4; v++) {
  const o = c[top[v * 3][1]], a = v * 1.4, ca = Math.cos(a), sa = Math.sin(a), Z = new Float32Array(S * S).fill(-9);
  for (const { leaf, tex, m } of parts) for (let i = 0; i < m.I.length; i += 3) {
    const t = [0, 1, 2].map((k) => { const j = m.I[i + k], x = m.P[j * 3] - o[0], y = m.P[j * 3 + 1] - o[1], z = m.P[j * 3 + 2] - o[2]; return [x * ca + z * sa, y, z * ca - x * sa, m.U[j * 2], m.U[j * 2 + 1]]; });
    const mx = (t[0][0] + t[1][0] + t[2][0]) / 3, my = (t[0][1] + t[1][1] + t[2][1]) / 3, mz = (t[0][2] + t[1][2] + t[2][2]) / 3; if (Math.hypot(mx, my, mz) > R * (0.86 + 0.06 * Math.sin(Math.atan2(my, mx) * 3 + v) + 0.06 * Math.sin(Math.atan2(my, mx) * 7 + v * 2)) || Math.abs(mz) > 0.42) continue;
    const q = t.map((p) => [(p[0] / R * 0.5 + 0.5) * S, (0.5 - p[1] / R * 0.5) * S]), A = (q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[2][0] - q[0][0]) * (q[1][1] - q[0][1]); if (Math.abs(A) < 1e-6) continue;
    const x0 = Math.max(0, Math.floor(Math.min(q[0][0], q[1][0], q[2][0]))), x1 = Math.min(S - 1, Math.ceil(Math.max(q[0][0], q[1][0], q[2][0]))), y0 = Math.max(0, Math.floor(Math.min(q[0][1], q[1][1], q[2][1]))), y1 = Math.min(S - 1, Math.ceil(Math.max(q[0][1], q[1][1], q[2][1])));
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) { const w1 = ((x - q[0][0]) * (q[2][1] - q[0][1]) - (q[2][0] - q[0][0]) * (y - q[0][1])) / A, w2 = ((q[1][0] - q[0][0]) * (y - q[0][1]) - (x - q[0][0]) * (q[1][1] - q[0][1])) / A, w0 = 1 - w1 - w2; if (w0 < -0.01 || w1 < -0.01 || w2 < -0.01) continue;
      const z = w0 * t[0][2] + w1 * t[1][2] + w2 * t[2][2], k = y * S + x; if (z <= Z[k]) continue; const f = (n) => { const u = w0 * t[0][n] + w1 * t[1][n] + w2 * t[2][n]; return Math.min(T - 1, ((u - Math.floor(u)) * T) | 0); }, s = (f(4) * T + f(3)) * 3; if (leaf && tex[s] + tex[s + 1] + tex[s + 2] < 60) continue;
      Z[k] = z; const g = 0.55 + 0.6 * Math.min(1, Math.max(0, (z + 0.3) / 0.6)), d = (v * S * S + k) * 4; for (let n = 0; n < 3; n++) out[d + n] = Math.min(255, tex[s + n] * g); out[d + 3] = 255; }
  }
}
writeFileSync(`${ROOT}.cache/leaf.rgba`, out); console.log('葉叢', c.length);
