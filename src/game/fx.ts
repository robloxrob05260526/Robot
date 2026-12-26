import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { rand } from '../core/math';
import { tex } from '../render/tex';

const V = THREE.Vector3;
/** 粒子種類；對應 tools/make_fx.py 產生的圖集格 */
export const enum F { Glow, Smoke, Spark, Star, Fire, Muzzle, Jet, Dirt }
const CELL = [[60, 1], [36, 16], [61, 1], [63, 1], [0, 1], [52, 4], [56, 4], [62, 1]] as const;
interface Spawn { x: number; y: number; z: number; vx?: number; vy?: number; vz?: number; s0: number; s1?: number; life: number; color: number | THREE.Color; a?: number; hdr?: number; f?: F; add?: boolean; drag?: number; g?: number; stretch?: number; spin?: number; rot?: number }

const STRIDE = 22; // x y z vx vy vz life max s0 s1 r g b a frame add drag g stretch rot spin -
const _c = new THREE.Color();
/** 武器的識別色換成真實的發光色：火藥為橙黃、能量兵器為淡藍白，避免霓虹色 */
const tones = new Map<number, number>();
export const tone = (hex: number) => { let t = tones.get(hex); if (t === undefined) { const h = { h: 0, s: 0, l: 0 }; _c.setHex(hex).getHSL(h); t = h.s < 0.12 ? 0xffe6c8 : h.h < 0.17 || h.h > 0.92 ? 0xff9a4a : 0xa8ccff; tones.set(hex, t); } return t; };

/** 粒子、曳光彈、光束、衝擊波、斬擊、焦痕、碎片——全部以 instancing 繪製 */
export class Fx {
  private N: number; private d: Float32Array; private n = 0; private geo = new THREE.InstancedBufferGeometry(); private key = new Float32Array(0); private ord: number[] = [];
  private aPos: THREE.InstancedBufferAttribute; private aCol: THREE.InstancedBufferAttribute; private aVel: THREE.InstancedBufferAttribute; private aMisc: THREE.InstancedBufferAttribute;
  group = new THREE.Group();
  private beams: { m: THREE.Mesh; t: number; life: number; w: number }[] = []; private rings: { m: THREE.Mesh; t: number; life: number; r: number; flat: boolean }[] = []; private arcs: { m: THREE.Mesh; t: number; life: number }[] = [];
  private lights: { l: THREE.PointLight; t: number; life: number; i: number }[] = []; private li = 0;
  bullets: THREE.InstancedMesh; missiles: THREE.InstancedMesh; bn = 0; mn = 0;
  private debris: THREE.InstancedMesh; private deb: { p: THREE.Vector3; v: THREE.Vector3; r: THREE.Euler; w: THREE.Vector3; s: number; t: number }[] = []; private decals: THREE.InstancedMesh; private di = 0; private dAge: THREE.InstancedBufferAttribute;
  private tele: { m: THREE.Mesh; t: number; life: number }[] = [];
  private beamGeo = new THREE.CylinderGeometry(1, 1, 1, 14, 1, true).rotateX(Math.PI / 2).translate(0, 0, 0.5); private M = new THREE.Matrix4(); private Q = new THREE.Quaternion();
  time = 0;

  constructor(private scene: THREE.Scene, private q: number, lights: number, dust: number, sun: { color: number; amb: number } = { color: 0xfff2e0, amb: 0xb8c8dc }) {
    this.N = Math.floor(2600 * Math.max(0.6, q)); this.d = new Float32Array(this.N * STRIDE);
    const pg = new THREE.PlaneGeometry(1, 1), I = (k: number) => { const a = new THREE.InstancedBufferAttribute(new Float32Array(this.N * k), k); a.setUsage(THREE.DynamicDrawUsage); return a; };
    this.geo.index = pg.index; this.geo.setAttribute('position', pg.attributes.position!); this.geo.setAttribute('uv', pg.attributes.uv!);
    this.geo.setAttribute('iPos', (this.aPos = I(4))); this.geo.setAttribute('iCol', (this.aCol = I(4))); this.geo.setAttribute('iVel', (this.aVel = I(4))); this.geo.setAttribute('iMisc', (this.aMisc = I(4)));
    void dust; const m = new THREE.Mesh(this.geo, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, uniforms: { map: { value: tex('fx') }, amb: { value: new THREE.Color(sun.amb) }, sun: { value: new THREE.Color(sun.color) } },
      // iMisc：圖集格（小於 35 為爆炸逐格，小數部分用於兩格混合）、加亮、旋轉、左右翻轉
      vertexShader: `attribute vec4 iPos, iCol, iVel, iMisc; varying vec4 u; varying vec4 c; varying vec4 k;
        vec2 cell(float i, vec2 q){ return (q + vec2(mod(i, 8.), 7. - floor(i/8.))) / 8.; }
        void main(){ vec4 m = viewMatrix * vec4(iPos.xyz, 1.); vec2 p = position.xy; float fl = iMisc.x < 51.5 ? 1. : 0.; vec3 up = vec3(0.);
          if (iVel.w > 0.) { vec3 v = (viewMatrix * vec4(iVel.xyz, 0.)).xyz; float L = length(v.xy), T = max(length(v), .001); vec2 a = L > .001 ? v.xy / L : vec2(1.,0.); float st = iMisc.x > 55.5 && iMisc.x < 59.5 ? mix(.4, 1., L/T) : 1. + iVel.w * min(L, 90.) * .03; m.xy += a*p.x*iPos.w*st + vec2(-a.y,a.x)*p.y*iPos.w; }
          else { float s = sin(iMisc.z), o = cos(iMisc.z); m.xy += mat2(o,s,-s,o)*p*iPos.w; }
          vec2 q = uv*.984 + .008; if (iMisc.w > .5) q.x = 1. - q.x; float f0 = iMisc.x < 35. ? floor(iMisc.x) : iMisc.x; u = vec4(cell(f0, q), cell(min(f0 + 1., 35.), q));
          float wy = iPos.y + (transpose(mat3(viewMatrix)) * (m.xyz - (viewMatrix*vec4(iPos.xyz,1.)).xyz)).y;
          k = vec4(iMisc.x < 35. ? fract(iMisc.x) : -1., iMisc.y, mix(1., smoothstep(-.02, .16, wy/iPos.w + (iPos.y > iPos.w ? 1. : 0.)), fl) * mix(1., smoothstep(4., 16., -m.z), fl), iMisc.x > 60.5 && iMisc.x < 61.5 ? 1. : 0.);
          c = iCol; gl_Position = projectionMatrix * m; }`,
      fragmentShader: `uniform sampler2D map; uniform vec3 amb, sun; varying vec4 u; varying vec4 c; varying vec4 k;
        vec3 fire(float h){ return mix(mix(vec3(.55,.035,.004), vec3(1.,.27,.035), smoothstep(.05,.5,h)), vec3(1.,.72,.36), smoothstep(.5,1.,h)) * smoothstep(.04,.4,h) * h * (1.3 + h*h*3.6); }
        void main(){ vec3 t = texture2D(map, u.xy).rgb; if (k.x >= 0.) t = mix(t, texture2D(map, u.zw).rgb, k.x);
          if (k.y > .5) { float h = t.g; vec3 col = mix(c.rgb, vec3(dot(c.rgb, vec3(.4))) , h*h*.7) * h; if (k.w > .5) col *= vec3(1., mix(.35,1.,c.a), mix(.1,1.,c.a*c.a)); gl_FragColor = vec4(col * c.a * k.z, 0.); return; }
          float a = t.b * c.a * k.z; vec3 lit = amb*(.35 + .45*t.r) + sun*pow(t.r, 1.5)*1.15; gl_FragColor = vec4(c.rgb*lit*a + (k.x >= 0. ? fire(t.g)*k.z*min(1., c.a*1.2) : vec3(0.)), a); }` }));
    m.frustumCulled = false; m.renderOrder = 8; this.group.add(m);
    // 曳光彈與飛彈
    const bg = new THREE.CylinderGeometry(0.5, 0.18, 1, 6).rotateX(Math.PI / 2); this.bullets = new THREE.InstancedMesh(bg, new THREE.MeshBasicMaterial({ color: 0xffffff }), 420); this.bullets.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(420 * 3), 3);
    const mg = mergeGeometries([new THREE.CylinderGeometry(0.13, 0.13, 1.3, 8), new THREE.CylinderGeometry(0.02, 0.13, 0.34, 8).translate(0, 0.82, 0), new THREE.BoxGeometry(0.62, 0.3, 0.03).translate(0, -0.52, 0), new THREE.BoxGeometry(0.03, 0.3, 0.62).translate(0, -0.52, 0)]).rotateX(Math.PI / 2); this.missiles = new THREE.InstancedMesh(mg, new THREE.MeshStandardMaterial({ color: 0x6c706a, roughness: 0.6, metalness: 0.3 }), 90);
    const dg = new THREE.TetrahedronGeometry(0.7, 1); this.debris = new THREE.InstancedMesh(dg, new THREE.MeshStandardMaterial({ color: 0x4a4f57, roughness: 0.6, metalness: 0.6 }), 70); this.debris.castShadow = true;
    for (const o of [this.bullets, this.missiles, this.debris]) { o.frustumCulled = false; o.count = 0; o.instanceMatrix.setUsage(THREE.DynamicDrawUsage); this.group.add(o); }
    const qg = new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2); this.dAge = new THREE.InstancedBufferAttribute(new Float32Array(48).fill(-99), 1); qg.setAttribute('age', this.dAge);
    this.decals = new THREE.InstancedMesh(qg, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, uniforms: { t: { value: 0 } }, vertexShader: 'attribute float age; varying vec2 u; varying float a; uniform float t; void main(){ u=uv-.5; a=t-age; gl_Position=projectionMatrix*modelViewMatrix*instanceMatrix*vec4(position,1.); }', fragmentShader: 'varying vec2 u; varying float a; void main(){ float d=length(u)*2.; float an=atan(u.y,u.x); float e=d*(1.+.16*sin(an*7.)+.1*sin(an*13.+2.)); float k=smoothstep(1.,.25,e)*smoothstep(26.,18.,a); vec3 h=vec3(1.6,.3,.04)*smoothstep(.4,.05,e)*exp(-a*2.2); gl_FragColor=vec4(vec3(.018,.016,.014)+h,k*.72); }' }), 48);
    this.decals.frustumCulled = false; this.decals.count = 48; for (let i = 0; i < 48; i++) this.decals.setMatrixAt(i, this.M.makeScale(0, 0, 0)); this.group.add(this.decals);
    for (let i = 0; i < lights; i++) { const l = new THREE.PointLight(0xffaa66, 0, 60, 1.6); this.group.add(l); this.lights.push({ l, t: 1, life: 1, i: 0 }); }
    scene.add(this.group);
  }

  p(o: Spawn) {
    let i = this.n; if (i >= this.N) i = Math.floor(Math.random() * this.N); else this.n++;
    const f = o.f ?? F.Glow, C = CELL[f]!, fl = f === F.Smoke || f === F.Fire || f === F.Dirt; const d = this.d, k = i * STRIDE, c = typeof o.color === 'number' ? _c.setHex(o.color) : _c.copy(o.color), h = o.hdr ?? 1;
    d.set([o.x, o.y, o.z, o.vx ?? 0, o.vy ?? 0, o.vz ?? 0, 0, o.life, o.s0, o.s1 ?? o.s0, c.r * h, c.g * h, c.b * h, o.a ?? 1, f === F.Fire ? 0 : C[0] + Math.floor(Math.random() * C[1]), fl ? 0 : o.add === false ? 0 : 1, o.drag ?? 0, o.g ?? 0, o.stretch ?? 0, o.rot ?? (fl ? rand(-0.35, 0.35) : Math.random() * 6.28), (o.spin ?? 0) * (fl ? 0.25 : 1), Math.random() < 0.5 ? 1 : 0], k);
  }
  light(x: number, y: number, z: number, color: number, i: number, life: number, dist = 60) {
    if (!this.lights.length) return; const L = this.lights[this.li++ % this.lights.length]!; L.l.color.setHex(color); L.l.position.set(x, y, z); L.l.distance = dist; L.t = 0; L.life = life; L.i = i;
  }
  /** 金屬火花：細長、受重力、由白轉橙熄滅 */
  sparks(p: THREE.Vector3, n: number, color: number, sp = 24, dir?: THREE.Vector3, size = 0.34) {
    n = Math.ceil(n * this.q); const c = tone(color); for (let i = 0; i < n; i++) { const v = _v.set(rand(-1, 1), rand(-0.6, 1), rand(-1, 1)).normalize().multiplyScalar(sp * rand(0.25, 1.1)); if (dir) v.addScaledVector(dir, sp * 0.6); this.p({ x: p.x, y: p.y, z: p.z, vx: v.x, vy: v.y, vz: v.z, s0: size * rand(1.8, 3), s1: size, life: rand(0.18, 0.7), color: c, hdr: 7, f: F.Spark, stretch: 0.9, g: 34, drag: 1.4 }); }
  }
  smoke(x: number, y: number, z: number, s: number, life: number, color: number, a: number, vx = 0, vy = 1.5, vz = 0) { this.p({ x, y, z, vx, vy, vz, s0: s * 0.45, s1: s, life, color, a, f: F.Smoke, drag: 1.6, g: -0.5, spin: rand(-0.8, 0.8) }); }
  muzzle(p: THREE.Vector3, d: THREE.Vector3, color: number, s = 1) {
    const c = tone(color), l = 3.1 * s; this.p({ x: p.x + d.x * l * 0.42, y: p.y + d.y * l * 0.42, z: p.z + d.z * l * 0.42, vx: d.x, vy: d.y, vz: d.z, s0: l, s1: l * 0.8, life: 0.055, color: c, hdr: 4.5, f: F.Jet, stretch: 1 });
    this.p({ x: p.x + d.x * 0.4 * s, y: p.y + d.y * 0.4 * s, z: p.z + d.z * 0.4 * s, s0: 1.7 * s, s1: 2.1 * s, life: 0.05, color: c, hdr: 4, f: F.Muzzle }); this.p({ x: p.x, y: p.y, z: p.z, s0: 3.2 * s, s1: 2 * s, life: 0.06, color: c, hdr: 0.8 });
    if (Math.random() < 0.5 * s) this.smoke(p.x + d.x * s, p.y + d.y * s, p.z + d.z * s, 2.6 * s, rand(0.5, 1), 0x9c9a96, 0.2, d.x * 7, 1.2, d.z * 7);
    this.light(p.x, p.y, p.z, c, 130 * s, 0.06, 30);
  }
  hit(p: THREE.Vector3, color: number, s = 1) {
    this.p({ x: p.x, y: p.y, z: p.z, s0: 1.5 * s, s1: 1.9 * s, life: 0.07, color: tone(color), hdr: 6, f: F.Muzzle }); this.sparks(p, 7 * s, color, 22 * Math.sqrt(s), undefined, 0.3); if (Math.random() < 0.5 * s) this.smoke(p.x, p.y, p.z, 2 * s, 0.6, 0x5a5650, 0.32);
  }
  /** 爆炸：閃光 → 翻滾火球（逐格）→ 濃煙、碎土與餘燼 */
  explode(p: THREE.Vector3, s = 1, color = 0xff8a3c) {
    const q = this.q, near = p.y < 3 * s + 1; this.light(p.x, p.y + 1, p.z, 0xffa04c, 800 * s, 0.4, 36 + 24 * s); this.p({ x: p.x, y: p.y, z: p.z, s0: 9 * s, s1: 11 * s, life: 0.08, color: tone(color), hdr: 5, f: F.Star });
    this.p({ x: p.x, y: p.y + 0.8 * s, z: p.z, vy: 1.5, s0: 9 * s, s1: 14 * s, life: 1.15 + 0.25 * s, color: 0x6a645c, a: 1, f: F.Fire, drag: 1 });
    for (let i = 0; i < 4 * q; i++) { const v = _v.set(rand(-1, 1), rand(-0.1, 1), rand(-1, 1)).normalize(); this.p({ x: p.x + v.x * 2.2 * s, y: p.y + v.y * 2 * s, z: p.z + v.z * 2.2 * s, vx: v.x * 7 * s, vy: v.y * 6 * s, vz: v.z * 7 * s, s0: rand(4, 6) * s, s1: rand(7, 10) * s, life: rand(0.7, 1.25), color: 0x5e5850, a: 1, f: F.Fire, drag: 2.6, spin: rand(-1, 1) }); }
    for (let i = 0; i < 6 * q; i++) { const v = _v.set(rand(-1, 1), rand(0, 1), rand(-1, 1)).multiplyScalar(3 * s); this.smoke(p.x + v.x, p.y + v.y + s, p.z + v.z, rand(8, 13) * s, rand(1.6, 3.2), i % 2 ? 0x5a554f : 0x746d64, 0.5, v.x * 1.6, rand(2, 5), v.z * 1.6); }
    this.sparks(p, 14 * s, 0xffb060, 40 * Math.sqrt(s), undefined, 0.5); if (!near) return;
    this.scorch(p.x, p.z, 4.6 * s); this.ring(_v.set(p.x, 0.3, p.z), 12 * s, 0.55, 0xb8ac9a, true); this.dust(p.x, 0.4, p.z, 7, 0x8c8378, 1.5 * s, 16);
    for (let i = 0; i < 3; i++) this.p({ x: p.x + rand(-1, 1) * s, y: 2.6 * s, z: p.z + rand(-1, 1) * s, vy: 6 * s, s0: 4 * s, s1: rand(6, 8) * s, life: rand(0.6, 0.9), color: 0x6e6354, a: 0.6, f: F.Dirt, g: 16, drag: 0.6 });
  }
  dust(x: number, y: number, z: number, n: number, color: number, s = 1, sp = 7) { for (let i = 0; i < n * this.q; i++) { const t = rand(6.28), v = rand(0.4, 1) * sp; this.p({ x: x + Math.cos(t) * s, y: y + 0.7 * s, z: z + Math.sin(t) * s, vx: Math.cos(t) * v, vy: rand(0.3, 1.8), vz: Math.sin(t) * v, s0: 1.8 * s, s1: 5.6 * s, life: rand(0.7, 1.7), color, a: 0.34, f: F.Smoke, drag: 2.4, spin: rand(-1, 1) }); } }
  wreck(p: THREE.Vector3, n: number, s = 1) { for (let i = 0; i < n * this.q; i++) { if (this.deb.length >= 70) this.deb.shift(); this.deb.push({ p: p.clone().add(new V(rand(-1, 1), rand(-1, 2), rand(-1, 1)).multiplyScalar(s)), v: new V(rand(-1, 1), rand(0.4, 1.3), rand(-1, 1)).multiplyScalar(rand(8, 22)), r: new THREE.Euler(rand(6), rand(6), rand(6)), w: new V(rand(-9, 9), rand(-9, 9), rand(-9, 9)), s: rand(0.4, 1.4) * s, t: 0 }); } }
  scorch(x: number, z: number, r: number) { const i = this.di++ % 48; this.decals.setMatrixAt(i, this.M.compose(_v.set(x, 0.06 + (i % 9) * 0.006, z), this.Q.setFromAxisAngle(_y, rand(6)), _w.set(r, 1, r))); this.decals.instanceMatrix.needsUpdate = true; this.dAge.setX(i, this.time); this.dAge.needsUpdate = true; }
  private pool<T extends { m: THREE.Mesh; t: number; life: number }>(list: T[], make: () => T): T { let o = list.find((x) => x.t >= x.life); if (!o) { o = make(); this.group.add(o.m); list.push(o); } o.t = 0; o.m.visible = true; return o; }
  /** 貫穿光束 */
  beam(a: THREE.Vector3, b: THREE.Vector3, color: number, w: number, life: number) {
    const o = this.pool(this.beams, () => ({ m: new THREE.Mesh(this.beamGeo, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, uniforms: { c: { value: new THREE.Color() }, k: { value: 1 }, t: { value: 0 } }, vertexShader: 'varying vec3 n,v; varying float z; void main(){ vec4 m=modelViewMatrix*vec4(position,1.); vec3 ax=normalize((modelViewMatrix*vec4(0.,0.,1.,0.)).xyz); v=-m.xyz; v-=ax*dot(v,ax); n=normalMatrix*normal; z=position.z; gl_Position=projectionMatrix*m; }', fragmentShader: 'uniform vec3 c; uniform float k,t; varying vec3 n,v; varying float z; void main(){ float e=abs(dot(normalize(n),normalize(v))); float f=.8+.2*sin(z*90.-t*60.); float core=pow(e,9.); gl_FragColor=vec4((c*.55*pow(e,2.5)*f + mix(c,vec3(1.),.4)*4.5*core)*k*k,1.); }' })), t: 0, life: 1, w: 1 }));
    o.life = life; o.w = w; o.m.position.copy(a); o.m.lookAt(b); o.m.scale.set(w, w, a.distanceTo(b)); const u = (o.m.material as THREE.ShaderMaterial).uniforms; u.c!.value.setHex(tone(color)); u.k!.value = 1; const n = Math.min(26, a.distanceTo(b) / 5) * this.q * (life > 0.15 ? 1 : 0.12); for (let i = 0; i < n; i++) { const t = Math.random(); this.smoke(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t, 2.4 * w + 0.8, rand(0.5, 1.1), 0xc8ccd0, 0.13, 0, 0.6); } o.m.frustumCulled = false; return o;
  }
  /** 衝擊波：地面為塵浪，空中為淡薄的壓縮空氣；a 為濃度 */
  ring(p: THREE.Vector3, r: number, life: number, color: number, flat: boolean, a = flat ? 0.4 : 0.16) {
    const o = this.pool(this.rings, () => ({ m: new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { c: { value: new THREE.Color() }, k: { value: 0 }, a: { value: 1 } }, vertexShader: 'varying vec2 u; void main(){ u=uv*2.-1.; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform vec3 c; uniform float k,a; varying vec2 u; float h(vec2 p){ return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5); } float n(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+1.),f.x),f.y); } void main(){ float d=length(u); vec2 q=u/max(d,.01); float m=n(q*7.+d*5.)*.6+n(q*19.-d*9.)*.4; float w=mix(.5,.12,k); float e=smoothstep(1.,1.-w*.25,d+m*.05)*smoothstep(1.-w*2.,1.-w*.3,d); gl_FragColor=vec4(c,e*(.35+m)*a*(1.-k*k)); }' })), t: 0, life: 1, r: 1, flat: false }));
    o.life = life; o.r = r; o.flat = flat; o.m.position.copy(p); if (flat) { o.m.quaternion.setFromAxisAngle(_x, -Math.PI / 2); } const u = (o.m.material as THREE.ShaderMaterial).uniforms; u.a!.value = a; u.c!.value.setHex(color).lerp(_c.setHex(0xd8d4cc), 0.75); o.m.scale.setScalar(0.01);
  }
  /** 斬擊弧光 */
  slash(p: THREE.Vector3, yaw: number, tilt: number, r: number, color: number, life = 0.26) {
    const o = this.pool(this.arcs, () => ({ m: new THREE.Mesh(new THREE.RingGeometry(0.42, 1, 40, 4, 0, Math.PI * 1.15), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { c: { value: new THREE.Color() }, k: { value: 0 } }, vertexShader: 'varying vec2 q; void main(){ q=position.xy; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform vec3 c; uniform float k; varying vec2 q; void main(){ float d=length(q), a=atan(q.y,q.x); if(a<-.6) a+=6.2832; float s=a/3.61; float head=smoothstep(k*1.9-.75,k*1.9,s)*step(s,k*1.9); float rr=smoothstep(.42,.97,d)*smoothstep(1.,.985,d); float e=pow(smoothstep(.72,.985,d),3.); float f=head*rr*(1.-k*k); gl_FragColor=vec4((c*.42*rr+mix(c,vec3(1.),.5)*4.5*pow(e,2.))*f,1.); }' })), t: 0, life: 1 }));
    o.life = life; o.m.position.copy(p); o.m.rotation.set(-Math.PI / 2, 0, 0); o.m.quaternion.setFromEuler(new THREE.Euler(0, yaw + Math.PI, 0)).multiply(_q2.setFromEuler(new THREE.Euler(0, 0, tilt))).multiply(_q3.setFromEuler(new THREE.Euler(-Math.PI / 2, 0, 0))); o.m.scale.setScalar(r); (o.m.material as THREE.ShaderMaterial).uniforms.c!.value.setHex(tone(color));
  }
  /** 地面攻擊預警圈 */
  telegraph(x: number, z: number, r: number, life: number, color = 0xff3a28) {
    const o = this.pool(this.tele, () => ({ m: new THREE.Mesh(new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -4, uniforms: { c: { value: new THREE.Color() }, k: { value: 0 } }, vertexShader: 'varying vec2 u; void main(){ u=uv*2.-1.; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform vec3 c; uniform float k; varying vec2 u; void main(){ float d=length(u), a=atan(u.y,u.x); float o=smoothstep(1.,.985,d)*smoothstep(.93,.95,d); float f=step(d,k)*.22*(.6+.4*d); float t=smoothstep(.86,.84,d)*smoothstep(.78,.8,d)*step(.5,fract(a*3.8197+k*.8)); gl_FragColor=vec4(c*(o*.95+f*.7+t*.35)*step(d,1.),1.); }' })), t: 0, life: 1 }));
    o.life = life; o.m.position.set(x, 0.14, z); o.m.scale.set(r, 1, r); (o.m.material as THREE.ShaderMaterial).uniforms.c!.value.setHex(color);
  }
  bullet(p: THREE.Vector3, v: THREE.Vector3, color: number, w: number, len: number) {
    if (this.bn >= 420) return; const L = v.length() || 1; this.Q.setFromUnitVectors(_z, _v.copy(v).divideScalar(L)); this.bullets.setMatrixAt(this.bn, this.M.compose(p, this.Q, _w.set(w * 0.5, w * 0.5, len * 1.7))); this.bullets.setColorAt(this.bn++, _c.setHex(tone(color)).multiplyScalar(7));
  }
  missile(p: THREE.Vector3, v: THREE.Vector3, s = 1) { if (this.mn >= 90) return; this.Q.setFromUnitVectors(_z, _v.copy(v).normalize()); this.missiles.setMatrixAt(this.mn++, this.M.compose(p, this.Q, _w.setScalar(s))); }
  begin() { this.bn = this.mn = 0; }

  update(dt: number, cam: THREE.Camera) {
    this.time += dt; const d = this.d, P = this.aPos.array as Float32Array, C = this.aCol.array as Float32Array, W = this.aVel.array as Float32Array, X = this.aMisc.array as Float32Array;
    for (let i = 0; i < this.n; i++) {
      const k = i * STRIDE; d[k + 6]! += dt; if (d[k + 6]! >= d[k + 7]!) { this.n--; if (i < this.n) d.copyWithin(k, this.n * STRIDE, (this.n + 1) * STRIDE); i--; continue; }
      const dr = Math.max(0, 1 - d[k + 16]! * dt); d[k + 3]! *= dr; d[k + 4] = d[k + 4]! * dr - d[k + 17]! * dt; d[k + 5]! *= dr; d[k]! += d[k + 3]! * dt; d[k + 1]! += d[k + 4]! * dt; d[k + 2]! += d[k + 5]! * dt; if (d[k + 1]! < 0.1 && d[k + 17]! > 0) { d[k + 1] = 0.1; d[k + 4]! *= -0.4; } d[k + 19]! += d[k + 20]! * dt;
    }
    // 煙與火必須由遠到近混合，否則前後層次會錯亂
    if (this.key.length < this.N) this.key = new Float32Array(this.N); const e0 = cam.matrixWorld.elements, key = this.key, ord = this.ord; ord.length = this.n;
    for (let i = 0; i < this.n; i++) { const k = i * STRIDE; ord[i] = i; key[i] = (d[k]! - e0[12]!) * e0[8]! + (d[k + 1]! - e0[13]!) * e0[9]! + (d[k + 2]! - e0[14]!) * e0[10]!; } ord.sort((a, b) => key[a]! - key[b]!);
    for (let n = 0; n < this.n; n++) {
      const k = ord[n]! * STRIDE, j = n * 4, t = d[k + 6]! / d[k + 7]!, e = 1 - (1 - t) * (1 - t), f = d[k + 14]!, fire = f < 36, puff = f >= 36 && f < 52, a = d[k + 13]! * (fire ? Math.min(1, (1 - t) * 4) : puff ? Math.min(1, t * 7) * (1 - t) ** 1.4 : f === 62 ? Math.min(1, (1 - t) * 2) : (1 - t) ** 0.8);
      P[j] = d[k]!; P[j + 1] = d[k + 1]!; P[j + 2] = d[k + 2]!; P[j + 3] = d[k + 8]! + (d[k + 9]! - d[k + 8]!) * e; C[j] = d[k + 10]!; C[j + 1] = d[k + 11]!; C[j + 2] = d[k + 12]!; C[j + 3] = a; W[j] = d[k + 3]!; W[j + 1] = d[k + 4]!; W[j + 2] = d[k + 5]!; W[j + 3] = d[k + 18]!; X[j] = fire ? Math.min(34.99, (0.06 + t ** 0.8 * 0.94) * 35) : f; X[j + 1] = d[k + 15]!; X[j + 2] = d[k + 19]!; X[j + 3] = d[k + 21]!;
    }
    this.geo.instanceCount = this.n; for (const a of [this.aPos, this.aCol, this.aVel, this.aMisc]) { a.clearUpdateRanges(); a.addUpdateRange(0, this.n * a.itemSize); a.needsUpdate = true; }
    this.bullets.count = this.bn; this.bullets.instanceMatrix.needsUpdate = true; this.bullets.instanceColor!.needsUpdate = true; this.missiles.count = this.mn; this.missiles.instanceMatrix.needsUpdate = true;
    for (const b of this.beams) { if (b.t >= b.life) { b.m.visible = false; continue; } b.t += dt; const k = Math.max(0, 1 - b.t / b.life), u = (b.m.material as THREE.ShaderMaterial).uniforms; u.k!.value = Math.min(1, k * 1.6); u.t!.value = this.time; b.m.scale.x = b.m.scale.y = b.w * (0.35 + 0.65 * k); }
    for (const r of this.rings) { if (r.t >= r.life) { r.m.visible = false; continue; } r.t += dt; const k = Math.min(1, r.t / r.life); (r.m.material as THREE.ShaderMaterial).uniforms.k!.value = k; r.m.scale.setScalar(r.r * (1 - (1 - k) ** 3) + 0.01); if (!r.flat) r.m.quaternion.copy(cam.quaternion); }
    for (const l of [this.arcs, this.tele]) for (const o of l) { if (o.t >= o.life) { o.m.visible = false; continue; } o.t += dt; (o.m.material as THREE.ShaderMaterial).uniforms.k!.value = Math.min(1, o.t / o.life); }
    for (const L of this.lights) { L.t += dt; L.l.intensity = L.t < L.life ? L.i * (1 - L.t / L.life) : 0; }
    (this.decals.material as THREE.ShaderMaterial).uniforms.t!.value = this.time;
    for (let i = this.deb.length - 1; i >= 0; i--) { const o = this.deb[i]!; o.t += dt; if (o.t > 5) { this.deb.splice(i, 1); continue; } o.v.y -= 30 * dt; o.p.addScaledVector(o.v, dt); if (o.p.y < 0.3) { o.p.y = 0.3; o.v.y *= -0.35; o.v.x *= 0.7; o.v.z *= 0.7; o.w.multiplyScalar(0.6); } else if (o.t < 1.2 && Math.random() < dt * 14) this.p({ x: o.p.x, y: o.p.y, z: o.p.z, s0: 0.9, s1: 2.6, life: 0.9, color: 0x3a3632, a: 0.45, f: F.Smoke, add: false }); o.r.x += o.w.x * dt; o.r.y += o.w.y * dt; }
    this.debris.count = this.deb.length; this.deb.forEach((o, i) => this.debris.setMatrixAt(i, this.M.compose(o.p, this.Q.setFromEuler(o.r), _w.setScalar(o.s * (o.t > 4 ? 5 - o.t : 1))))); this.debris.instanceMatrix.needsUpdate = true;
  }
  dispose() { this.scene.remove(this.group); this.group.traverse((o) => { if (o instanceof THREE.Mesh) { o.geometry.dispose(); (o.material as THREE.Material).dispose(); } }); }
}
const _v = new V(), _w = new V(), _x = new V(1, 0, 0), _y = new V(0, 1, 0), _z = new V(0, 0, 1), _q2 = new THREE.Quaternion(), _q3 = new THREE.Quaternion();
