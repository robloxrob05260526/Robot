import * as THREE from 'three';
import type data from '../assets/scans.json';

/** 掃描模型（由 tools/make_models.mjs 減面、量化）。岩石為半徑 1、高 1 的單位尺寸，其餘為公尺 */
type Data = typeof data; export type ScanName = Exclude<keyof Data, 'leaves'>;
let src: Data | null = null; const geo = new Map<ScanName, THREE.BufferGeometry>();
export const loadScans = async () => { src ??= (await import('../assets/scans.json')).default; };
const bytes = (s: string) => { const b = atob(s), o = new Uint8Array(b.length); for (let i = 0; i < b.length; i++) o[i] = b.charCodeAt(i); return o.buffer; };

/** 樹冠葉叢：[x, y, z, 半徑] */
export const leafClusters = () => src!.leaves;
/** 取得共用幾何；戰場釋放後 three 會在下次使用時重新上傳 */
export function scan(name: ScanName) {
  const hit = geo.get(name); if (hit) return hit; if (!src) throw new Error('掃描模型尚未載入');
  const d = src[name], q = new Uint16Array(bytes(d.p)), n = new Int8Array(bytes(d.n)), u = new Uint16Array(bytes(d.u)), p = new Float32Array(q.length), uv = new Float32Array(u.length);
  for (let i = 0; i < q.length; i++) p[i] = d.lo[i % 3]! + (q[i]! / 65535) * d.sz[i % 3]!; for (let i = 0; i < u.length; i++) uv[i] = i % 2 ? 1 - u[i]! / 65535 : u[i]! / 65535;
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(p, 3)); g.setAttribute('normal', new THREE.BufferAttribute(n, 3, true)); g.setAttribute('uv', new THREE.BufferAttribute(uv, 2)); g.setIndex(new THREE.BufferAttribute(new Uint16Array(bytes(d.i)), 1)); geo.set(name, g); return g;
}
