import * as THREE from 'three';
import type { Paint } from '../data/parts';

export type Mat = 'pri' | 'sec' | 'acc' | 'frame' | 'steel' | 'black' | 'gold' | 'glow' | 'hot' | 'eye';
type V3 = [number, number, number];
/** 金屬度、粗糙度、自發光 */
const MR: Record<Mat, V3> = {
  pri: [0.04, 0.8, 0], sec: [0.06, 0.76, 0], acc: [0.04, 0.78, 0], frame: [0.75, 0.62, 0], steel: [0.95, 0.46, 0], black: [0.2, 0.85, 0],
  gold: [0.9, 0.52, 0], glow: [0.4, 0.16, 0.22], hot: [0.8, 0.7, 0], eye: [0, 0.3, 2.6],
};
const FIXED: Partial<Record<Mat, number>> = { frame: 0x3a3b3c, steel: 0x86857f, black: 0x161617, gold: 0x6a655c, hot: 0x2a1d16 };
/** 把設定色轉成軍規消光塗料：降低彩度、壓縮明度，白色變成淺灰而不是塑膠白 */
export const military = (hex: number, sat = 0.5) => { const c = new THREE.Color(hex), h = { h: 0, s: 0, l: 0 }; c.getHSL(h, THREE.SRGBColorSpace); return c.setHSL(h.h, h.s * sat * (h.h > 0.5 && h.h < 0.9 ? 0.55 : 1), 0.2 + h.l * 0.47, THREE.SRGBColorSpace).lerp(new THREE.Color(0.17, 0.165, 0.145), 0.12); };
const rnd = (n: number) => { const x = Math.sin(n * 127.1) * 43758.5453; return x - Math.floor(x); };

export interface BoxOpt { c?: number; r?: V3; tx?: number; tz?: number; ox?: number; oz?: number }

/** 硬表面建模工具：倒角方塊、多邊形擠出、圓柱、噴口。所有面皆為平面法線、方塊投影 UV。 */
export class Kit {
  private pos: number[] = []; private nor: number[] = []; private uv: number[] = []; private col: number[] = []; private mr: number[] = [];
  private stack: THREE.Matrix4[] = [new THREE.Matrix4()];
  private pal: Record<Mat, THREE.Color>;
  private seed = 1; private tint = 1;
  /** detail：在大面積裝甲上自動加鋪外掛裝甲片、螺栓與格柵 */
  constructor(paint: Paint, eye?: number, private detail = true) {
    const f = (h: number) => new THREE.Color(h);
    this.pal = { pri: military(paint.pri), sec: military(paint.sec), acc: military(paint.acc, 0.62), glow: military(paint.glow, 0.35), eye: f(0xffb878).lerp(f(eye ?? paint.glow), 0.25), frame: f(FIXED.frame!), steel: f(FIXED.steel!), black: f(FIXED.black!), gold: f(FIXED.gold!), hot: f(FIXED.hot!) };
  }
  private get m() { return this.stack[this.stack.length - 1]!; }
  /** 在位移／旋轉／縮放後的座標系中繪製 */
  at(x: number, y: number, z: number, fn: () => void, r: V3 = [0, 0, 0], s: V3 = [1, 1, 1]) {
    const m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(...r)), new THREE.Vector3(...s));
    this.stack.push(this.m.clone().multiply(m)); fn(); this.stack.pop();
    return this;
  }
  /** 左右對稱 */
  mir(fn: () => void) { fn(); return this.at(0, 0, 0, fn, [0, 0, 0], [-1, 1, 1]); }

  private face(pts: THREE.Vector3[], center: THREE.Vector3 | null, mat: Mat, edge = 0) {
    const m = this.m, p = pts.map((v) => v.clone().applyMatrix4(m));
    const n = new THREE.Vector3().subVectors(p[1]!, p[0]!).cross(new THREE.Vector3().subVectors(p[2]!, p[0]!)).normalize();
    if (!isFinite(n.x) || n.lengthSq() < 0.5) return;
    let flip = false;
    if (center) {
      const c = center.clone().applyMatrix4(m), mid = p.reduce((a, v) => a.add(v), new THREE.Vector3()).divideScalar(p.length);
      flip = n.dot(mid.sub(c)) < 0;
    } else flip = m.determinant() < 0;
    if (flip) { p.reverse(); n.negate(); }
    const mr = MR[mat], col = this.pal[mat].clone().multiplyScalar(mr[2] ? 1 : this.tint);
    const rough = mr[1], metal = mr[0], em = mr[2] || (edge ? -1 : 0); // 負值標記稜邊，著色器在該處露出磨損底材
    const ax = Math.abs(n.x), ay = Math.abs(n.y), az = Math.abs(n.z), K = 0.16, o = (this.seed * 0.37) % 1;
    for (let i = 1; i < p.length - 1; i++) for (const v of [p[0]!, p[i]!, p[i + 1]!]) {
      this.pos.push(v.x, v.y, v.z); this.nor.push(n.x, n.y, n.z); this.col.push(col.r, col.g, col.b); this.mr.push(metal, rough, em);
      if (ax > ay && ax > az) this.uv.push(v.z * K + o, v.y * K + o); else if (ay > az) this.uv.push(v.x * K + o, v.z * K + o); else this.uv.push(v.x * K + o, v.y * K + o);
    }
  }
  /** 倒角方塊；tx/tz：頂面縮放，ox/oz：頂面偏移（做出斜面） */
  box(w: number, h: number, d: number, x: number, y: number, z: number, mat: Mat, o: BoxOpt = {}) {
    this.seed++;
    const c = Math.min(o.c ?? 0.06, w / 2.2, h / 2.2, d / 2.2), W = w / 2, H = h / 2, D = d / 2;
    const { tx = 1, tz = 1, ox = 0, oz = 0 } = o;
    const V = (px: number, py: number, pz: number) => { const t = (py + H) / h; return new THREE.Vector3(px * (1 + (tx - 1) * t) + ox * t, py, pz * (1 + (tz - 1) * t) + oz * t); };
    const X = (a: number, b: number, e: number) => V(a * W, b * (H - c), e * (D - c)), Y = (a: number, b: number, e: number) => V(a * (W - c), b * H, e * (D - c)), Z = (a: number, b: number, e: number) => V(a * (W - c), b * (H - c), e * D);
    const C = V(0, 0, 0), S = [-1, 1];
    return this.at(x, y, z, () => {
      for (const s of S) {
        this.face([X(s, -1, -1), X(s, 1, -1), X(s, 1, 1), X(s, -1, 1)], C, mat); this.face([Y(-1, s, -1), Y(1, s, -1), Y(1, s, 1), Y(-1, s, 1)], C, mat); this.face([Z(-1, -1, s), Z(1, -1, s), Z(1, 1, s), Z(-1, 1, s)], C, mat);
        for (const t of S) {
          this.face([X(s, t, -1), X(s, t, 1), Y(s, t, 1), Y(s, t, -1)], C, mat, 1); this.face([X(s, -1, t), X(s, 1, t), Z(s, 1, t), Z(s, -1, t)], C, mat, 1); this.face([Y(-1, s, t), Y(1, s, t), Z(1, s, t), Z(-1, s, t)], C, mat, 1);
          for (const u of S) this.face([X(s, t, u), Y(s, t, u), Z(s, t, u)], C, mat, 1);
        }
      }
      if (this.detail && (mat === 'pri' || mat === 'sec')) {
        const q: [THREE.Vector3[], number, number][] = [[[Z(-1, -1, 1), Z(1, -1, 1), Z(1, 1, 1), Z(-1, 1, 1)], w, h], [[Z(1, -1, -1), Z(-1, -1, -1), Z(-1, 1, -1), Z(1, 1, -1)], w, h], [[X(-1, -1, -1), X(-1, -1, 1), X(-1, 1, 1), X(-1, 1, -1)], d, h], [[X(1, -1, 1), X(1, -1, -1), X(1, 1, -1), X(1, 1, 1)], d, h], [[Y(-1, 1, 1), Y(1, 1, 1), Y(1, 1, -1), Y(-1, 1, -1)], w, d]];
        q.forEach(([f, a, b], i) => { if (Math.min(a, b) > 0.42 && a * b > 0.32) this.clad(f, a, b, C, mat, this.seed * 7 + i); });
      }
    }, o.r);
  }
  /** 在四角面上加鋪裝甲片：依種子選擇單片、上下分片或附格柵的版型 */
  private clad(f: THREE.Vector3[], w: number, h: number, C: THREE.Vector3, mat: Mat, s: number) {
    const r = rnd(s), at = (u: number, v: number) => f[0]!.clone().lerp(f[1]!, u).lerp(f[3]!.clone().lerp(f[2]!, u), v), n = new THREE.Vector3().subVectors(f[1]!, f[0]!).cross(new THREE.Vector3().subVectors(f[3]!, f[0]!)).normalize(); if (!isFinite(n.x)) return;
    const slab = (u0: number, v0: number, u1: number, v1: number, t: number, m: Mat, cut = 0) => {
      const k = cut / w, j = cut / h, P: [number, number][] = [[u0 + k, v0], [u1, v0], [u1, v1 - j], [u1 - k, v1], [u0, v1], [u0, v0 + j]], b = 0.02, cu = (u0 + u1) / 2, cv = (v0 + v1) / 2, lo = P.map(([u, v]) => at(u, v)), hi = P.map(([u, v]) => at(u + Math.sign(cu - u) * (b / w), v + Math.sign(cv - v) * (b / h)).addScaledVector(n, t));
      this.face(hi, C, m); for (let i = 0; i < 6; i++) { const q = (i + 1) % 6; this.face([lo[i]!, lo[q]!, hi[q]!, hi[i]!], C, m, 1); }
    };
    const bolt = (u: number, v: number, t: number) => { const o = at(u, v).addScaledVector(n, t), x = new THREE.Vector3().subVectors(f[1]!, f[0]!).normalize(), y = new THREE.Vector3().crossVectors(n, x), c = [0, 1, 2, 3, 4].map((i) => o.clone().addScaledVector(x, Math.cos(i * 1.2566) * 0.026).addScaledVector(y, Math.sin(i * 1.2566) * 0.026)), d = c.map((p) => p.clone().addScaledVector(n, 0.02)); this.face(d, C, 'steel'); for (let i = 0; i < 5; i++) this.face([c[i]!, c[(i + 1) % 5]!, d[(i + 1) % 5]!, d[i]!], C, 'steel'); };
    const mu = 0.07 / w, mv = 0.07 / h, t = 0.035 + rnd(s + 3) * 0.03, keep = this.tint, bu = 0.13 / w, bv = 0.13 / h; if (r < 0.2) return;
    this.tint = 0.86 + rnd(s + 1) * 0.24;
    if (r < 0.55) { slab(mu, mv, 1 - mu, 1 - mv, t, mat, 0.12); if (w * h > 0.55) for (const u of [bu * 1.7, 1 - bu * 1.7]) for (const v of [bv * 1.7, 1 - bv * 1.7]) bolt(u, v, t); }
    else if (r < 0.8) { const v = 0.4 + rnd(s + 2) * 0.25; slab(mu, mv, 1 - mu, v - mv / 2, t, mat, 0.08); this.tint = 0.86 + rnd(s + 5) * 0.24; slab(mu, v + mv / 2, 1 - mu, 1 - mv, t * 0.7, mat, 0.06); bolt(bu, bv, t); bolt(1 - bu, bv, t); }
    else { const u = 0.36; slab(mu, mv, 1 - u, 1 - mv, t, mat, 0.08); this.tint = 1; for (let i = 0; i < 5; i++) { const v = 0.14 + i * 0.155; slab(1 - u + mu, v, 1 - mu, v + 0.075, 0.045, 'black'); } bolt(bu, 1 - bv, t); }
    this.tint = keep;
  }
  /** 多邊形板件：XY 輪廓沿 Z 擠出，邊緣倒角 */
  poly(pts: [number, number][], d: number, x: number, y: number, z: number, mat: Mat, r: V3 = [0, 0, 0], bevel = 0.05) {
    this.seed++;
    const area = pts.reduce((a, p, i) => { const q = pts[(i + 1) % pts.length]!; return a + p[0] * q[1] - q[0] * p[1]; }, 0);
    const P = (area < 0 ? [...pts].reverse() : pts).map((p) => new THREE.Vector2(...p)), n = P.length;
    // 逐頂點內縮
    const I = P.map((p, i) => {
      const a = P[(i + n - 1) % n]!, b = P[(i + 1) % n]!;
      const e1 = p.clone().sub(a).normalize(), e2 = b.clone().sub(p).normalize();
      const nn = new THREE.Vector2(-e1.y - e2.y, e1.x + e2.x); const L = nn.length();
      return L < 1e-3 ? p.clone() : p.clone().add(nn.multiplyScalar(Math.min(bevel * 2, (bevel * 2) / L) / Math.max(L, 0.7)));
    });
    const tri = THREE.ShapeUtils.triangulateShape(I, []), h = d / 2, b = Math.min(bevel, h * 0.8);
    const v = (p: THREE.Vector2, zz: number) => new THREE.Vector3(p.x, p.y, zz);
    return this.at(x, y, z, () => {
      for (const t of tri) {
        const [a, b2, c] = t as [number, number, number];
        this.face([v(I[a]!, h), v(I[b2]!, h), v(I[c]!, h)], null, mat); this.face([v(I[c]!, -h), v(I[b2]!, -h), v(I[a]!, -h)], null, mat);
      }
      for (let i = 0; i < n; i++) {
        const p = P[i]!, q = P[(i + 1) % n]!, pi = I[i]!, qi = I[(i + 1) % n]!;
        this.face([v(p, -h + b), v(q, -h + b), v(q, h - b), v(p, h - b)], null, mat);
        this.face([v(p, h - b), v(q, h - b), v(qi, h), v(pi, h)], null, mat, 1); this.face([v(pi, -h), v(qi, -h), v(q, -h + b), v(p, -h + b)], null, mat, 1);
      }
    }, r);
  }
  /** 圓柱／圓台，軸向 Y */
  cyl(r0: number, r1: number, h: number, x: number, y: number, z: number, mat: Mat, r: V3 = [0, 0, 0], seg = 10, cap: Mat = mat) {
    this.seed++;
    return this.at(x, y, z, () => {
      const C = new THREE.Vector3(), a: THREE.Vector3[] = [], b: THREE.Vector3[] = [];
      for (let i = 0; i < seg; i++) { const t = (i / seg) * Math.PI * 2; a.push(new THREE.Vector3(Math.cos(t) * r0, -h / 2, Math.sin(t) * r0)); b.push(new THREE.Vector3(Math.cos(t) * r1, h / 2, Math.sin(t) * r1)); }
      for (let i = 0; i < seg; i++) { const j = (i + 1) % seg; this.face([a[i]!, a[j]!, b[j]!, b[i]!], C, mat); }
      if (r0 > 0.01) this.face(a, C, cap); if (r1 > 0.01) this.face(b, C, cap);
    }, r);
  }
  /** 推進噴口：開口朝 -Y，內部發光 */
  nozzle(r: number, h: number, x: number, y: number, z: number, rot: V3 = [0, 0, 0], shell: Mat = 'steel') {
    return this.at(x, y, z, () => {
      this.cyl(r * 0.62, r * 0.55, h * 0.4, 0, h * 0.5, 0, 'frame', [0, 0, 0], 10);
      this.cyl(r, r * 0.6, h * 0.7, 0, 0, 0, shell, [0, 0, 0], 12, 'black');
      this.cyl(r * 0.8, r * 0.8, 0.03, 0, -h * 0.35 - 0.01, 0, 'hot', [0, 0, 0], 12);
      this.cyl(r * 0.55, r * 0.55, 0.03, 0, -h * 0.35 - 0.03, 0, 'glow', [0, 0, 0], 12);
      this.cyl(r * 1.06, r * 1.06, h * 0.1, 0, -h * 0.25, 0, 'frame', [0, 0, 0], 12);
    }, rot);
  }
  /** 液壓桿 */
  rod(a: V3, b: V3, r: number, mat: Mat = 'steel') {
    const A = new THREE.Vector3(...a), B = new THREE.Vector3(...b), d = B.clone().sub(A), L = d.length(), mid = A.clone().add(B).multiplyScalar(0.5);
    const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize()), e = new THREE.Euler().setFromQuaternion(q);
    return this.at(mid.x, mid.y, mid.z, () => { this.cyl(r, r, L, 0, 0, 0, mat, [0, 0, 0], 7); this.cyl(r * 1.6, r * 1.6, L * 0.5, 0, -L * 0.24, 0, 'frame', [0, 0, 0], 8); }, [e.x, e.y, e.z]);
  }
  get empty() { return this.pos.length === 0; }
  build() {
    const g = new THREE.BufferGeometry(), f = (a: number[], n: number) => new THREE.Float32BufferAttribute(a, n);
    g.setAttribute('position', f(this.pos, 3)); g.setAttribute('normal', f(this.nor, 3)); g.setAttribute('uv', f(this.uv, 2)); g.setAttribute('color', f(this.col, 3)); g.setAttribute('aMR', f(this.mr, 3));
    g.computeBoundingSphere();
    return g;
  }
}
