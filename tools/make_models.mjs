/** 把 Poly Haven 掃描模型減面、量化，寫成 src/assets/scans.json。用法：npm run models（先跑 npm run assets） */
import { MeshoptSimplifier as S } from 'meshoptimizer';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
await S.ready;
const ROOT = new URL('..', import.meta.url).pathname, SRC = process.env.ASSETS ?? `${ROOT}.cache/assets`;
const TYPE = { 5121: Uint8Array, 5123: Uint16Array, 5125: Uint32Array, 5126: Float32Array }, NUM = { SCALAR: 1, VEC2: 2, VEC3: 3 };

/** 讀出 glTF 指定材質的三角形，合併為單一網格 */
export function read(name, keep = () => true) {
  const j = JSON.parse(readFileSync(`${SRC}/${name}/m.gltf`, 'utf8')), bin = readFileSync(`${SRC}/${name}/${j.buffers[0].uri}`), P = [], N = [], U = [], I = [];
  const acc = (i) => { const a = j.accessors[i], v = j.bufferViews[a.bufferView], T = TYPE[a.componentType], n = NUM[a.type], o = (v.byteOffset ?? 0) + (a.byteOffset ?? 0), st = v.byteStride ?? n * T.BYTES_PER_ELEMENT, out = new T(a.count * n); if (st === n * T.BYTES_PER_ELEMENT) new Uint8Array(out.buffer).set(bin.subarray(o, o + out.byteLength)); else for (let k = 0; k < a.count; k++) new Uint8Array(out.buffer, k * n * T.BYTES_PER_ELEMENT, n * T.BYTES_PER_ELEMENT).set(bin.subarray(o + k * st, o + k * st + n * T.BYTES_PER_ELEMENT)); return out; };
  for (const nd of j.nodes) { if (nd.mesh === undefined) continue; const t = nd.translation ?? [0, 0, 0], q = nd.rotation ?? [0, 0, 0, 1], s = nd.scale ?? [1, 1, 1];
    const rot = (v) => { const [x, y, z, w] = q, c = [y * v[2] - z * v[1], z * v[0] - x * v[2], x * v[1] - y * v[0]], d = [y * c[2] - z * c[1], z * c[0] - x * c[2], x * c[1] - y * c[0]]; return v.map((a, i) => a + 2 * (w * c[i] + d[i])); };
    for (const p of j.meshes[nd.mesh].primitives) { if (!keep(j.materials[p.material].name)) continue; const b = P.length / 3, pos = acc(p.attributes.POSITION), nor = acc(p.attributes.NORMAL), uv = acc(p.attributes.TEXCOORD_0);
      for (let i = 0; i < pos.length; i += 3) { P.push(...rot([pos[i] * s[0], pos[i + 1] * s[1], pos[i + 2] * s[2]]).map((v, k) => v + t[k])); N.push(...rot([nor[i], nor[i + 1], nor[i + 2]])); } for (const v of uv) U.push(v); for (const v of acc(p.indices)) I.push(v + b); } }
  return { P: Float32Array.from(P), N: Float32Array.from(N), U: Float32Array.from(U), I: Uint32Array.from(I) };
}
/** 減面到約 tris 個三角形，並移除未使用的頂點 */
function lite(m, tris) {
  const at = new Float32Array((m.P.length / 3) * 5); for (let i = 0; i < m.P.length / 3; i++) { at.set(m.N.subarray(i * 3, i * 3 + 3), i * 5); at.set(m.U.subarray(i * 2, i * 2 + 2), i * 5 + 3); }
  // 依序放寬限制：保留貼圖接縫 → 允許跨接縫合併 → 不保證拓撲
  const ok = (I) => I.length > tris * 1.5 && I.length < tris * 4.5, run = (f) => S.simplifyWithAttributes(m.I, m.P, 3, at, 5, [0.3, 0.3, 0.3, 0.4, 0.4], null, tris * 3, 1, f)[0]; let how = '保留接縫', I = run(['Prune']);
  if (!ok(I)) { how = '保留接縫、不清碎片'; I = run([]); } if (!ok(I)) { how = '跨接縫'; I = run(['Permissive']); } if (!ok(I)) { how = '粗略'; [I] = S.simplifySloppy(m.I, m.P, 3, null, tris * 3, 1); } console.log(how);
  const map = new Map(), P = [], N = [], U = [], J = []; for (const i of I) { let k = map.get(i); if (k === undefined) { k = map.size; map.set(i, k); P.push(...m.P.subarray(i * 3, i * 3 + 3)); N.push(...m.N.subarray(i * 3, i * 3 + 3)); U.push(...m.U.subarray(i * 2, i * 2 + 2)); } J.push(k); }
  return { P, N, U, I: J };
}
/** 岩石正規化為半徑 1、高 1；其他物件保留公尺單位 */
function unit(m) { const b = [0, 1, 2].map((k) => { let a = 1e9, c = -1e9; for (let i = k; i < m.P.length; i += 3) { a = Math.min(a, m.P[i]); c = Math.max(c, m.P[i]); } return [a, c]; }), cx = (b[0][0] + b[0][1]) / 2, cz = (b[2][0] + b[2][1]) / 2, h = b[1][1] - b[1][0], rx = (b[0][1] - b[0][0]) / 2, rz = (b[2][1] - b[2][0]) / 2;
  for (let i = 0; i < m.P.length; i += 3) { m.P[i] = (m.P[i] - cx) / rx; m.P[i + 1] = (m.P[i + 1] - b[1][0]) / h; m.P[i + 2] = (m.P[i + 2] - cz) / rz; const n = [m.N[i] * rx, m.N[i + 1] * h, m.N[i + 2] * rz], l = Math.hypot(...n) || 1; for (let k = 0; k < 3; k++) m.N[i + k] = n[k] / l; } return m; }
const b64 = (a) => Buffer.from(a.buffer, a.byteOffset, a.byteLength).toString('base64');
/** cell：在 2×2 圖集中的格子 [欄, 列] */
function pack(m, cell) {
  let lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; m.P.forEach((v, i) => { lo[i % 3] = Math.min(lo[i % 3], v); hi[i % 3] = Math.max(hi[i % 3], v); }); const sz = hi.map((v, i) => v - lo[i]), r = (v) => Math.round(v * 1e4) / 1e4, fr = (v) => Math.min(0.998, Math.max(0.002, v - Math.floor(v - 1e-6)));
  return { lo: lo.map(r), sz: sz.map(r), p: b64(Uint16Array.from(m.P, (v, i) => Math.round(((v - lo[i % 3]) / sz[i % 3]) * 65535))), n: b64(Int8Array.from(m.N, (v) => Math.round(Math.max(-1, Math.min(1, v)) * 127))), u: b64(Uint16Array.from(m.U, (v, i) => Math.round((cell ? (fr(v) + cell[i % 2]) / 2 : fr(v)) * 65535))), i: b64(Uint16Array.from(m.I)) };
}
if (process.argv[1].endsWith('make_models.mjs')) {
  const out = {}, put = (k, m, c) => { out[k] = pack(m, c); console.log(k, m.I.length / 3, '三角形', m.P.length / 3, '頂點'); };
  ['namaqualand_boulder_03', 'namaqualand_boulder_04', 'namaqualand_boulder_06', 'namaqualand_boulder_05'].forEach((n, i) => { const m = unit(read(n)), c = [i % 2, i >> 1]; put(`rock${i}`, lite(m, 1300), c); put(`rock${i}s`, lite(m, 260), c); });
  put('car', lite(read('covered_car'), 800), [0, 0]); put('lamp', lite(read('street_lamp_01'), 420), [1, 0]); put('barrier', lite(read('concrete_road_barrier_02'), 240), [0, 1]); put('quiver', lite(read('quiver_tree_02'), 1300), [1, 1]);
  const tree = JSON.parse(readFileSync(`${ROOT}.cache/tree.json`, 'utf8')); put('trunk', lite(read('island_tree_01', (m) => m === 'island_tree_01'), 220)); out.leaves = tree;
  mkdirSync(`${ROOT}src/assets`, { recursive: true }); writeFileSync(`${ROOT}src/assets/scans.json`, JSON.stringify(out)); console.log(Math.round(JSON.stringify(out).length / 1024), 'KB');
}
