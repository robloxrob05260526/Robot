import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import n0 from '@pmndrs/assets/normals/0024.webp.js';
import n1 from '@pmndrs/assets/normals/0007.webp.js';
import n2 from '@pmndrs/assets/normals/0002.webp.js';
import n3 from '@pmndrs/assets/normals/0008.webp.js';
import n4 from '@pmndrs/assets/normals/0005.webp.js';
import { clamp, seeded, type Rng } from '../core/math';
import { facade, groundTexture, neonSign } from '../render/textures';
import type { EnvName, Stage } from '../render/stage';
import { QUALITY } from '../render/stage';

export type Theme = 'city' | 'desert' | 'snow' | 'orbit';
export interface Box { x0: number; x1: number; z0: number; z1: number; h: number }
export interface Cyl { x: number; z: number; r: number; h: number }

interface Look {
  name: string; env: EnvName; envI: number; top: number; hor: number; low: number; sun: number; sunI: number; dir: [number, number, number];
  fog: number; fogD: number; hemi: [number, number, number]; stars: number; aurora: number; clouds: number; planet: number;
  grade: { lift: [number, number, number]; gain: [number, number, number]; sat: number; contrast: number; exposure: number; bloom: number };
  dust: number; music: string;
}
export const LOOK: Record<Theme, Look> = {
  city: { name: '霓虹廢都・新淵', env: 'night', envI: 2.3, top: 0x0a1026, hor: 0x3c4f7c, low: 0x10141f, sun: 0x9cc0ff, sunI: 2.3, dir: [0.5, 0.75, 0.35], fog: 0x1b2740, fogD: 0.0046, hemi: [0x6f93dc, 0x4a3048, 2.1], stars: 0.25, aurora: 0, clouds: 0.75, planet: 0,
    grade: { lift: [0.006, 0.01, 0.022], gain: [0.97, 1, 1.08], sat: 1.12, contrast: 1.05, exposure: 1.22, bloom: 0.72 }, dust: 0x8fa3b8, music: 'battle1' },
  desert: { name: '赤砂遺跡・焚風谷', env: 'sunset', envI: 0.75, top: 0x2f5f9a, hor: 0xf0b27a, low: 0xb5713f, sun: 0xffd2a0, sunI: 4.4, dir: [-0.72, 0.42, 0.45], fog: 0xd99a68, fogD: 0.0032, hemi: [0x9fc0ea, 0x9a5a34, 0.9], stars: 0, aurora: 0, clouds: 0.4, planet: 0,
    grade: { lift: [0.014, 0.005, 0.0], gain: [1.05, 0.99, 0.92], sat: 1.06, contrast: 1.08, exposure: 0.92, bloom: 0.42 }, dust: 0xd9a070, music: 'battle2' },
  snow: { name: '極凍基地・白夜原', env: 'dawn', envI: 0.7, top: 0x0c1c3c, hor: 0x6f9cc0, low: 0x7f9fb8, sun: 0xd8e8ff, sunI: 2.5, dir: [0.6, 0.5, -0.55], fog: 0x6f93b2, fogD: 0.0042, hemi: [0x86b4e8, 0x8aa0b8, 0.85], stars: 0.6, aurora: 1, clouds: 0.15, planet: 0,
    grade: { lift: [0.0, 0.008, 0.02], gain: [0.96, 1.01, 1.06], sat: 1.04, contrast: 1.08, exposure: 0.94, bloom: 0.5 }, dust: 0xe8f2ff, music: 'battle2' },
  orbit: { name: '軌道要塞・天穹環', env: 'studio', envI: 0.55, top: 0x02030a, hor: 0x05070f, low: 0x010103, sun: 0xfff4e0, sunI: 3.0, dir: [0.55, 0.6, 0.6], fog: 0x05070f, fogD: 0.0009, hemi: [0x5a86d8, 0x20242e, 0.75], stars: 1, aurora: 0, clouds: 0, planet: 1,
    grade: { lift: [0.002, 0.004, 0.012], gain: [1.0, 1.0, 1.05], sat: 1.08, contrast: 1.1, exposure: 1.02, bloom: 0.6 }, dust: 0x9fb0c8, music: 'orbit' },
};

const img = (uri: string, rep: number) => {
  const t = new THREE.Texture(); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(rep, rep); t.anisotropy = 4;
  const i = new Image(); i.onload = () => { t.image = i; t.needsUpdate = true; }; i.src = uri; return t;
};
const paint = (g: THREE.BufferGeometry, c: THREE.Color) => { const n = g.attributes.position!.count, a = new Float32Array(n * 3); for (let i = 0; i < n; i++) { a[i * 3] = c.r; a[i * 3 + 1] = c.g; a[i * 3 + 2] = c.b; } g.setAttribute('color', new THREE.BufferAttribute(a, 3)); return g; };
const boxG = (w: number, h: number, d: number, x: number, y: number, z: number, ry = 0) => { const g = new THREE.BoxGeometry(w, h, d); if (ry) g.rotateY(ry); g.translate(x, y, z); return g; };

export const SKY_FS = `varying vec3 d; uniform vec3 top, hor, low, sunC, sd; uniform float stars, aurora, clouds, planet, time;
  float h(vec3 p){ p = fract(p*.3183+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
  float h2(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
  float n2(vec2 x){ vec2 i=floor(x),f=fract(x); f=f*f*(3.-2.*f); return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y); }
  float fbm(vec2 p){ float a=.5,s=0.; for(int i=0;i<4;i++){ s+=a*n2(p); p=p*2.03+7.; a*=.5; } return s; }
  void main(){ vec3 r = normalize(d); float y = r.y;
    vec3 c = y > 0. ? mix(hor, top, pow(clamp(y,0.,1.), .48)) : mix(hor, low, pow(clamp(-y,0.,1.), .35));
    float s = max(dot(r, sd), 0.);
    if (stars > 0.) { vec3 q = r*220.; vec3 i = floor(q); float k = h(i); float st = smoothstep(.9965,1.,k)*smoothstep(.6,.1,length(fract(q)-.5)); c += st*stars*(1.4+2.*h(i+3.))*mix(vec3(.7,.8,1.),vec3(1.,.9,.75),h(i+9.))*(planet>.5?1.:smoothstep(.02,.4,y));
      if (planet > .5) { float neb = fbm(r.xy*2.4+r.z*1.7); c += vec3(.10,.05,.20)*pow(neb,3.)*2.2 + vec3(.02,.08,.14)*pow(fbm(r.zx*2.+4.),3.)*2.; } }
    if (clouds > 0. && y > 0.) { vec2 p = r.xz/(y+.12)*.9 + time*.006; float f = smoothstep(.42,.82,fbm(p)); c = mix(c, mix(hor*1.15, sunC*.8, pow(s,3.)*.6), f*clouds*smoothstep(0.,.22,y)*.75); }
    if (aurora > 0. && y > 0.) { vec2 p = r.xz/(y+.25); float w = fbm(p*1.1+vec2(time*.02,0.)); float b = pow(1.-abs(sin(p.x*1.6+w*5.+time*.05)),6.); float ray = .6+.4*n2(vec2(p.x*26.+w*20., time*.4)); c += (vec3(.08,.95,.5)*b + vec3(.45,.15,.9)*b*smoothstep(.2,.8,y))*ray*smoothstep(.04,.3,y)*smoothstep(1.,.45,y)*.85*aurora; }
    c += sunC*(pow(s, 900.)*9. + pow(s, 60.)*.5 + pow(s,8.)*.16);
    gl_FragColor = vec4(c, 1.); }`;

/** 戰場：地形、碰撞、天空、光照與環境粒子 */
export class Arena {
  group = new THREE.Group(); boxes: Box[] = []; cyls: Cyl[] = []; R = 165; look: Look;
  sun: THREE.DirectionalLight; private sky: THREE.Mesh; private wMat: THREE.ShaderMaterial | null = null;
  private barrier: THREE.Mesh; props: { x: number; z: number; hp: number; r: number; h: number; i: number }[] = []; private propMesh: THREE.InstancedMesh | null = null;
  private r: Rng; private spin: THREE.Object3D[] = []; private disposables: { dispose(): void }[] = [];

  constructor(public theme: Theme, stage: Stage, scene: THREE.Scene, env: THREE.Texture, seed = 11) {
    const L = (this.look = LOOK[theme]); this.r = seeded(seed * 97 + theme.length * 13);
    scene.add(this.group); scene.environment = env; scene.environmentIntensity = L.envI; scene.fog = new THREE.FogExp2(L.fog, L.fogD); scene.background = null;
    const g = stage.grade; g.lift.setRGB(...L.grade.lift); g.gain.setRGB(...L.grade.gain); g.sat = L.grade.sat; g.contrast = L.grade.contrast; g.exposure = L.grade.exposure; g.bloom = L.grade.bloom; g.vignette = 0.34;
    const q = QUALITY[stage.quality], dir = new THREE.Vector3(...L.dir).normalize();
    this.sun = new THREE.DirectionalLight(L.sun, L.sunI); this.sun.castShadow = true; this.sun.shadow.mapSize.set(q.shadow, q.shadow);
    Object.assign(this.sun.shadow.camera, { left: -62, right: 62, top: 62, bottom: -62, near: 1, far: 260 }); this.sun.shadow.bias = -0.0007; this.sun.shadow.normalBias = 0.09;
    this.group.add(this.sun, this.sun.target, new THREE.HemisphereLight(...L.hemi)); this.sun.userData.dir = dir;
    const c = (h: number) => ({ value: new THREE.Color(h) });
    this.sky = new THREE.Mesh(new THREE.SphereGeometry(1800, 40, 24), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false, vertexShader: 'varying vec3 d; void main(){ d = position; gl_Position = projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: SKY_FS,
      uniforms: { top: c(L.top), hor: c(L.hor), low: c(L.low), sunC: c(L.sun), sd: { value: dir }, stars: { value: L.stars }, aurora: { value: L.aurora }, clouds: { value: L.clouds }, planet: { value: L.planet }, time: { value: 0 } } }));
    this.sky.renderOrder = -10; this.sky.frustumCulled = false; this.group.add(this.sky);
    this[theme](q.props); this.makeProps(theme === 'city' ? 14 : 18); this.makeWeather(q.fx);
    // 作戰區域邊界能量牆：接近時才顯現
    const bg = new THREE.CylinderGeometry(this.R + 3, this.R + 3, 70, 96, 1, true);
    this.barrier = new THREE.Mesh(bg, new THREE.ShaderMaterial({ side: THREE.BackSide, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { p: { value: new THREE.Vector3() }, t: { value: 0 } },
      vertexShader: 'varying vec3 w; varying vec2 u; void main(){ u=uv; vec4 q=modelMatrix*vec4(position,1.); w=q.xyz; gl_Position=projectionMatrix*viewMatrix*q; }',
      fragmentShader: 'varying vec3 w; varying vec2 u; uniform vec3 p; uniform float t; void main(){ float d=distance(w,p); float a=smoothstep(46.,8.,d); vec2 g=vec2(u.x*340.,w.y*.34); g.x+=mod(floor(g.y),2.)*.5; vec2 f=abs(fract(g)-.5); float l=smoothstep(.4,.49,max(f.x,f.y)); float sc=.5+.5*sin(w.y*.6-t*4.); gl_FragColor=vec4(vec3(1.,.32,.12)*(l+.07+sc*.06)*a, a); }' }));
    this.barrier.position.y = 34; this.group.add(this.barrier);
    this.group.traverse((o) => { if (o instanceof THREE.Mesh && o.userData.sh) { o.castShadow = true; o.receiveShadow = true; } });
  }
  private add(g: THREE.BufferGeometry, m: THREE.Material, shadow = true) { const o = new THREE.Mesh(g, m); o.userData.sh = shadow; this.group.add(o); return o; }
  private ground(kind: Theme, normal: string, nrep: number, ns: number, metal = 0, size = 1500) {
    const t = groundTexture(kind); t.map.repeat.set(size / 90, size / 90); t.rough.repeat.set(size / 90, size / 90);
    const m = new THREE.MeshStandardMaterial({ map: t.map, roughnessMap: t.rough, normalMap: img(normal, size / nrep), normalScale: new THREE.Vector2(ns, ns), roughness: 1, metalness: metal });
    const g = new THREE.PlaneGeometry(size, size); g.rotateX(-Math.PI / 2); const o = new THREE.Mesh<THREE.BufferGeometry, THREE.MeshStandardMaterial>(g, m); o.receiveShadow = true; this.group.add(o); this.disposables.push(t.map, t.rough); return o;
  }
  private solid(x: number, z: number, w: number, d: number, h: number) { this.boxes.push({ x0: x - w / 2, x1: x + w / 2, z0: z - d / 2, z1: z + d / 2, h }); }
  private free(x: number, z: number, r: number) {
    return !this.boxes.some((b) => x > b.x0 - r && x < b.x1 + r && z > b.z0 - r && z < b.z1 + r) && !this.cyls.some((c) => Math.hypot(x - c.x, z - c.z) < c.r + r);
  }

  // ── 霓虹廢都 ─────────────────────────────────
  private city(pq: number) {
    const r = this.r; this.ground('city', n0, 38, 0.2, 0.05); const pools: [number, number, THREE.Color, number][] = [];
    const fac = [0, 1, 2, 3].map((i) => facade(i + 3, { lit: [0.34, 0.24, 0.42, 0.2][i]!, warm: [0.7, 0.3, 0.5, 0.15][i]!, base: ['#566173', '#465062', '#625f6e', '#465060'][i]!, line: ['#59626f', '#4a5563', '#6b6870', '#3f4854'][i]! }));
    const mats = fac.map((f) => new THREE.MeshStandardMaterial({ map: f.map, emissiveMap: f.emissive, emissive: 0xffffff, emissiveIntensity: 1.5, roughness: 0.42, metalness: 0.35 }));
    fac.forEach((f) => this.disposables.push(f.map, f.emissive));
    const batches: THREE.BufferGeometry[][] = [[], [], [], []], trim: THREE.BufferGeometry[] = [], lights: THREE.BufferGeometry[] = [];
    const tower = (x: number, z: number, w: number, d: number, h: number, solid: boolean) => {
      const k = r.int(0, 3), g = new THREE.BoxGeometry(w, h, d), uv = g.attributes.uv!, n = g.attributes.normal!;
      const ox = r(), oy = Math.floor(r() * 16) / 16;
      for (let i = 0; i < uv.count; i++) { const side = Math.abs(n.getX(i)) > 0.5 ? d : w; if (Math.abs(n.getY(i)) > 0.5) uv.setXY(i, 0.01, 0.01); else uv.setXY(i, uv.getX(i) * Math.round(side / 8) * 0.25 + ox, uv.getY(i) * Math.max(1, Math.round(h / 4)) / 16 + oy); }
      g.translate(x, h / 2, z); batches[k]!.push(g);
      if (solid) {
        this.solid(x, z, w, d, h); trim.push(boxG(w + 0.8, 1, d + 0.8, x, h + 0.3, z), boxG(w + 1, 3.4, d + 1, x, 1.7, z));
        for (let i = 0; i < 3; i++) trim.push(boxG(r.range(2, 5), r.range(1.4, 4), r.range(2, 5), x + r.range(-w, w) * 0.28, h + 1.6, z + r.range(-d, d) * 0.28));
        const nx = r() < 0.5; const c = new THREE.Color(r.pick([0x2ae8ff, 0xff3a7a, 0xffb03a, 0x7a5cff])); for (const q of [-1, 1]) pools.push([x + (nx ? 0 : q * (w / 2 + 4)), z + (nx ? q * (d / 2 + 4) : 0), c.clone(), r.range(12, 20)]); lights.push(paint(boxG(nx ? w + 1.1 : 0.2, 0.25, nx ? 0.2 : d + 1.1, x + (nx ? 0 : (w / 2 + 0.5) * r.pick([-1, 1])), 3.6, z + (nx ? (d / 2 + 0.5) * r.pick([-1, 1]) : 0)), c.multiplyScalar(3)));
        if (r() < 0.75) {
          const v = r() < 0.6, tx = r.pick(v ? ['新淵電子', '機甲維修', '夜市', '龍門客棧', '重工', '麻辣鍋', '診所'] : ['淵都酒場', '全日營業', '鋼鐵拉麵', '霓虹街', '義體改造']), col = r.pick(['#38f0ff', '#ff3d86', '#ffc23d', '#8dff5a', '#b18cff']);
          const t = neonSign(tx, col, v), kk = [...tx].length, s = r.range(2.6, 4), sw = v ? s : s * kk, sh = v ? s * kk : s; this.disposables.push(t);
          if (sh < h - 6) { const m = new THREE.Mesh(new THREE.PlaneGeometry(sw, sh), new THREE.MeshBasicMaterial({ map: t, color: new THREE.Color(2.4, 2.4, 2.4), side: THREE.DoubleSide })); const f = r.int(0, 3), y = 5 + sh / 2 + r() * Math.max(0, h - sh - 8) * 0.4;
            if (v) { m.position.set(x + (f < 2 ? (f ? 1 : -1) * (w / 2 + s / 2 + 0.6) : r.range(-w, w) * 0.4), y, z + (f >= 2 ? (f === 2 ? 1 : -1) * (d / 2 + s / 2 + 0.6) : r.range(-d, d) * 0.4)); if (f >= 2) m.rotation.y = Math.PI / 2; }
            else { m.position.set(x + (f < 2 ? (f ? 1 : -1) * (w / 2 + 0.4) : 0), y, z + (f >= 2 ? (f === 2 ? 1 : -1) * (d / 2 + 0.4) : 0)); m.rotation.y = f < 2 ? (f ? 1 : -1) * Math.PI / 2 : f === 2 ? 0 : Math.PI; }
            this.group.add(m); }
        }
      }
      if (h > 50) { trim.push(boxG(0.5, h * 0.18, 0.5, x, h * 1.09, z)); lights.push(paint(boxG(0.8, 0.8, 0.8, x, h * 1.18, z), new THREE.Color(5, 0.2, 0.15))); }
    };
    const S = 48; // 街廓
    for (let i = -4; i <= 4; i++) for (let j = -4; j <= 4; j++) {
      const cx = i * S, cz = j * S, D = Math.hypot(cx, cz); if (D < 40 || D > this.R + 20) continue;
      if (r() < 0.2) continue;
      if (r() < 0.45) { const w = r.range(18, 26); tower(cx, cz, w, r.range(18, 26), r.range(18, 72), true); }
      else { const w = r.range(10, 14); tower(cx - 8.5, cz + r.range(-6, 6), w, r.range(14, 26), r.range(10, 38), true); tower(cx + 8.5, cz + r.range(-6, 6), w, r.range(14, 24), r.range(12, 46), true); }
    }
    for (let i = 0; i < 190 * pq; i++) { const t = r() * 6.283, d = r.range(this.R + 34, 620); tower(Math.cos(t) * d, Math.sin(t) * d, r.range(20, 46), r.range(20, 46), r.range(40, 120) + (d > 300 ? r() * 190 : 0), false); }
    batches.forEach((b, i) => b.length && this.add(mergeGeometries(b), mats[i]!));
    // 路面標線、路燈
    const mark: THREE.BufferGeometry[] = [];
    for (let i = -4; i < 4; i++) for (let k = -17; k <= 17; k++) { const c = (i + 0.5) * S; for (const v of [0, 1]) { const g = new THREE.PlaneGeometry(v ? 5 : 0.45, v ? 0.45 : 5); g.rotateX(-Math.PI / 2); g.translate(v ? k * 11 : c, 0.03, v ? c : k * 11); mark.push(g); } }
    this.add(mergeGeometries(mark), new THREE.MeshStandardMaterial({ color: 0xa8a48c, roughness: 0.7, transparent: true, opacity: 0.55, depthWrite: false }), false);
    for (let i = -3; i <= 3; i++) for (let j = -3; j <= 3; j++) { const x = (i + 0.5) * S + 9, z = j * S * 0.98 + 14; if (Math.hypot(x, z) > this.R || !this.free(x, z, 2)) continue; trim.push(boxG(0.35, 9, 0.35, x, 4.5, z), boxG(3.2, 0.3, 0.4, x - 1.4, 9, z)); lights.push(paint(boxG(1.8, 0.16, 0.5, x - 2, 8.8, z), new THREE.Color(5, 3.6, 2))); pools.push([x - 2, z, new THREE.Color(1, 0.62, 0.3), 14]); }
    // 廢棄車輛
    for (let i = 0; i < 46; i++) { const x = (r.int(-4, 3) + 0.5) * S + r.range(-6, 6), z = r.range(-150, 150), a = r.range(-0.3, 0.3); if (!this.free(x, z, 3) || Math.hypot(x, z) > this.R) continue; trim.push(boxG(2, 1, 4.4, x, 0.75, z, a), boxG(1.7, 0.7, 2.2, x, 1.5, z, a)); if (r() < 0.4) lights.push(paint(boxG(1.8, 0.16, 0.1, x + Math.sin(a) * 2.2, 0.9, z + Math.cos(a) * 2.25, a), new THREE.Color(4, 0.3, 0.2))); }
    // 濕地上的燈光暈染
    const pg = pools.map(([x, z, c, s]) => { const g = new THREE.PlaneGeometry(s * 2, s * 2); g.rotateX(-Math.PI / 2); g.translate(x, 0.05, z); return paint(g, c); });
    this.add(mergeGeometries(pg), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, vertexShader: 'attribute vec3 color; varying vec3 c; varying vec2 u; varying vec3 w; void main(){ c=color; u=uv; w=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'varying vec3 c, w; varying vec2 u; void main(){ float d=length(u-.5)*2.; float k=pow(max(1.-d,0.),2.); float n=.65+.35*sin(w.x*1.7+sin(w.z*1.3)*2.)*sin(w.z*1.1+sin(w.x*.7)); gl_FragColor=vec4(c*k*n*.5,1.); }' }), false);
    // 高架道路
    for (const z of [-S * 1.5 - 4]) { trim.push(boxG(620, 1.6, 13, 0, 16, z), boxG(620, 1.4, 0.6, 0, 17.4, z - 6.4), boxG(620, 1.4, 0.6, 0, 17.4, z + 6.4)); for (let x = -144; x <= 144; x += 48) { trim.push(boxG(3, 16, 3, x + 24, 8, z)); this.solid(x + 24, z, 3, 3, 15); } lights.push(paint(boxG(620, 0.14, 0.14, 0, 15.6, z + 6.6), new THREE.Color(0.4, 2.6, 3.6))); }
    this.add(mergeGeometries(trim), new THREE.MeshStandardMaterial({ color: 0x353c47, roughness: 0.6, metalness: 0.45 }));
    this.add(mergeGeometries(lights), new THREE.MeshBasicMaterial({ vertexColors: true }), false);
  }

  private rock(x: number, z: number, rad: number, h: number, r: Rng, sharp = 0) {
    const g = new THREE.CylinderGeometry(rad * (sharp ? 0.08 : 0.62), rad * 1.06, h, 12, 7, false).toNonIndexed(), p = g.attributes.position!, o = r() * 99;
    for (let i = 0; i < p.count; i++) {
      const X = p.getX(i), Y = p.getY(i), Z = p.getZ(i), a = Math.atan2(Z, X), yy = Math.round((Y / h + 0.5) * 7);
      const k = 1 + 0.2 * Math.sin(a * 3 + o) + 0.13 * Math.sin(a * 5 + yy * 1.9 + o) + (sharp ? 0 : 0.13 * Math.sin(yy * 2.4 + o));
      p.setXYZ(i, X * k + (sharp ? (Y / h + 0.5) * rad * 0.35 * Math.sin(o) : 0), Y + Math.sin(a * 4 + o) * h * 0.02, Z * k);
    }
    g.translate(x, h / 2 - 0.5, z); g.computeVertexNormals(); const uv = g.attributes.uv!; for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) * rad * 0.28, uv.getY(i) * h * 0.06); return g;
  }
  private hills(color: number, h0: number, h1: number, r0: number, r1: number, normal: string, peak = 1.6) {
    const g = new THREE.RingGeometry(r0, r1, 110, 16), p = g.attributes.position!; g.rotateX(-Math.PI / 2); const s = this.r() * 50;
    for (let i = 0; i < p.count; i++) { const x = p.getX(i), z = p.getZ(i), d = Math.hypot(x, z), t = clamp((d - r0) / (r1 - r0), 0, 1), a = Math.atan2(z, x);
      const n = Math.abs(Math.sin(a * 7 + s) * 0.5 + Math.sin(a * 13 + d * 0.013 + s) * 0.32 + Math.sin(a * 29 + d * 0.03) * 0.18); p.setY(i, -2 + Math.pow(Math.sin(Math.min(1, t * 1.25) * Math.PI * 0.6), 2) * (h0 + (h1 - h0) * Math.pow(n, peak))); }
    g.computeVertexNormals(); this.add(g, new THREE.MeshStandardMaterial({ color, roughness: 0.95, normalMap: img(normal, 26), normalScale: new THREE.Vector2(1.2, 1.2) }), false);
  }
  // ── 赤砂遺跡 ─────────────────────────────────
  private desert(pq: number) {
    const r = this.r; this.ground('desert', n1, 34, 0.5); this.hills(0x9c5a34, 10, 120, this.R + 40, 900, n4);
    const rocks: THREE.BufferGeometry[] = [], steel: THREE.BufferGeometry[] = [], lit: THREE.BufferGeometry[] = [];
    for (let i = 0; i < 26; i++) { const t = r() * 6.283, d = r.range(46, this.R - 6), x = Math.cos(t) * d, z = Math.sin(t) * d, rad = r.range(5, 13), h = r.range(9, 42); if (!this.free(x, z, rad + 9)) continue; rocks.push(this.rock(x, z, rad, h, r)); this.cyls.push({ x, z, r: rad * 0.98, h: h - 0.5 }); }
    for (let i = 0; i < 70 * pq; i++) { const t = r() * 6.283, d = r.range(20, this.R + 60); rocks.push(this.rock(Math.cos(t) * d, Math.sin(t) * d, r.range(0.6, 2.4), r.range(0.8, 2.2), r)); }
    this.add(mergeGeometries(rocks), new THREE.MeshStandardMaterial({ color: 0xa5643c, roughness: 0.92, normalMap: img(n4, 1), normalScale: new THREE.Vector2(1.5, 1.5) }));
    // 廢棄煉油廠
    for (let i = 0; i < 9; i++) { const t = r() * 6.283, d = r.range(55, 145), x = Math.cos(t) * d, z = Math.sin(t) * d; if (!this.free(x, z, 14)) continue;
      if (r() < 0.55) { const R = r.range(5, 8), h = r.range(9, 15), g = new THREE.CylinderGeometry(R, R, h, 22); g.translate(x, h / 2, z); steel.push(g); const g2 = new THREE.CylinderGeometry(R * 0.2, R * 1.03, 2, 22); g2.translate(x, h + 1, z); steel.push(g2); for (let k = 1; k < 4; k++) { const q = new THREE.TorusGeometry(R + 0.12, 0.2, 5, 26); q.rotateX(Math.PI / 2); q.translate(x, (h * k) / 4, z); steel.push(q); } this.cyls.push({ x, z, r: R, h: h + 1.4 }); }
      else { const h = r.range(30, 48); for (const a of [-2.6, 2.6]) for (const b of [-2.6, 2.6]) steel.push(boxG(0.7, h, 0.7, x + a, h / 2, z + b)); for (let y = 4; y < h; y += 5) steel.push(boxG(6, 0.4, 0.4, x, y, z - 2.6), boxG(6, 0.4, 0.4, x, y, z + 2.6), boxG(0.4, 0.4, 6, x - 2.6, y, z), boxG(0.4, 0.4, 6, x + 2.6, y, z)); const g = new THREE.CylinderGeometry(1.6, 1.8, h + 6, 12); g.translate(x, h / 2 + 3, z); steel.push(g); lit.push(paint(boxG(1.4, 0.6, 1.4, x, h + 6.4, z), new THREE.Color(6, 1.4, 0.3))); this.solid(x, z, 6, 6, h); } }
    // 墜落的軌道環殘骸：巨大肋骨
    const ribs: THREE.BufferGeometry[] = [];
    for (let i = 0; i < 9; i++) { const g = new THREE.TorusGeometry(74, 3.4, 6, 40, Math.PI * (0.62 + r() * 0.3)); g.rotateZ(r.range(0.1, 0.5)); g.rotateY(0.5); g.translate(-190 + i * 44, -14, -300 + i * 22); ribs.push(g); }
    for (let k = 0; k < 4; k++) { const g = new THREE.CylinderGeometry(2.6, 2.6, 380, 6); g.rotateZ(Math.PI / 2); g.rotateY(-0.46); g.translate(-14, 30 + k * 10, -212 - 40 + k * 5); ribs.push(g); }
    this.add(mergeGeometries(ribs), new THREE.MeshStandardMaterial({ color: 0x4b4340, roughness: 0.75, metalness: 0.6 }), false);
    this.add(mergeGeometries(steel), new THREE.MeshStandardMaterial({ color: 0x8a6f5a, roughness: 0.6, metalness: 0.65, normalMap: img(n0, 1), normalScale: new THREE.Vector2(0.5, 0.5) })); if (lit.length) this.add(mergeGeometries(lit), new THREE.MeshBasicMaterial({ vertexColors: true }), false);
  }
  // ── 極凍基地 ─────────────────────────────────
  private snow(pq: number) {
    const r = this.r; this.ground('snow', n2, 40, 0.42); this.hills(0xb6cbe0, 20, 210, this.R + 50, 1000, n4, 1.3);
    const ice: THREE.BufferGeometry[] = [], steel: THREE.BufferGeometry[] = [], lit: THREE.BufferGeometry[] = [], cap: THREE.BufferGeometry[] = [];
    for (let i = 0; i < 9; i++) { const t = (i / 9) * 6.283 + r() * 0.4, d = r.range(62, 140), x = Math.cos(t) * d, z = Math.sin(t) * d, w = r.range(16, 30), dd = r.range(14, 24), h = r.range(8, 20); if (!this.free(x, z, 16)) continue;
      steel.push(boxG(w, h, dd, x, h / 2, z), boxG(w + 1.2, 1.2, dd + 1.2, x, h * 0.72, z), boxG(w * 0.4, h * 0.5, dd + 0.8, x, h * 0.25, z)); for (const s of [-1, 1]) steel.push(boxG(1.4, h + 2, 1.4, x + (s * w) / 2, h / 2 + 1, z + dd / 2), boxG(1.4, h + 2, 1.4, x + (s * w) / 2, h / 2 + 1, z - dd / 2));
      cap.push(boxG(w + 1.4, 0.8, dd + 1.4, x, h + 0.35, z)); this.solid(x, z, w, dd, h + 0.7); for (const s of [-1, 1]) lit.push(paint(boxG(w * 0.75, 0.35, 0.2, x, h * 0.86, z + s * (dd / 2 + 0.55)), new THREE.Color(1, 3, 4.4)), paint(boxG(w * 0.3, 0.2, 0.2, x, h * 0.52, z + s * (dd / 2 + 0.55)), new THREE.Color(4.6, 1.8, 0.4)));
      if (r() < 0.5) { const g = new THREE.SphereGeometry(5, 18, 9, 0, 6.3, 0, 1.4); g.rotateX(2.2); g.translate(x, h + 7, z); steel.push(g, boxG(0.9, 7, 0.9, x, h + 3.5, z)); } }
    for (let i = 0; i < 44; i++) { const t = r() * 6.283, d = r.range(40, this.R + 14), x = Math.cos(t) * d, z = Math.sin(t) * d, rad = r.range(2.2, 6.5), h = r.range(10, 34); if (!this.free(x, z, rad + 6)) continue; ice.push(this.rock(x, z, rad, h, r, 1)); for (let k = 0; k < 3; k++) ice.push(this.rock(x + r.range(-1, 1) * rad, z + r.range(-1, 1) * rad, rad * 0.5, h * r.range(0.3, 0.6), r, 1)); this.cyls.push({ x, z, r: rad * 0.85, h: h * 0.75 }); }
    for (let i = 0; i < 90 * pq; i++) { const t = r() * 6.283, d = r.range(this.R, 420), x = Math.cos(t) * d, z = Math.sin(t) * d; ice.push(this.rock(x, z, r.range(4, 12), r.range(14, 62), r, 1)); }
    this.add(mergeGeometries(ice), new THREE.MeshStandardMaterial({ color: 0x8fd0f2, roughness: 0.16, metalness: 0.1, emissive: 0x0c3a5c, emissiveIntensity: 0.55, normalMap: img(n4, 1), normalScale: new THREE.Vector2(0.5, 0.5), flatShading: true }));
    this.add(mergeGeometries(steel), new THREE.MeshStandardMaterial({ color: 0x5b6b7c, roughness: 0.5, metalness: 0.6 })); this.add(mergeGeometries(cap), new THREE.MeshStandardMaterial({ color: 0xe4eef8, roughness: 0.9 })); this.add(mergeGeometries(lit), new THREE.MeshBasicMaterial({ vertexColors: true }), false);
  }
  // ── 軌道要塞 ─────────────────────────────────
  private orbit(pq: number) {
    const r = this.r; const f = this.ground('orbit', n3, 9, 0.3, 0.3, 1500); f.geometry.dispose(); const g0 = new THREE.CircleGeometry(this.R + 26, 72); g0.rotateX(-Math.PI / 2); const uv = g0.attributes.uv!; for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) * 0.255, uv.getY(i) * 0.255); f.geometry = g0;
    const steel: THREE.BufferGeometry[] = [], lit: THREE.BufferGeometry[] = [], C = (a: number, b: number, c: number) => new THREE.Color(a, b, c);
    const rim = new THREE.CylinderGeometry(this.R + 26, this.R + 4, 34, 72, 1, true); rim.translate(0, -17, 0); steel.push(rim); for (let i = 0; i < 72; i++) { const a = (i / 72) * 6.283; if (i % 2) lit.push(paint(boxG(5, 0.4, 0.5, Math.cos(a) * (this.R + 25), 0.2, Math.sin(a) * (this.R + 25), -a + Math.PI / 2), C(0.5, 2.6, 4.4))); }
    for (const [x, z] of [[72, 0], [-72, 0], [0, 78], [0, -78], [108, 92], [-108, 92], [108, -92], [-108, -92]] as const) { const h = r.range(28, 56); steel.push(boxG(9, h, 9, x, h / 2, z), boxG(12, 4, 12, x, 2, z), boxG(11, 2, 11, x, h * 0.6, z), boxG(3, 18, 3, x, h + 9, z)); for (const s of [-1, 1]) { lit.push(paint(boxG(0.4, h * 0.8, 0.3, x + s * 2.6, h * 0.5, z + 4.6), C(0.5, 2.6, 4.6)), paint(boxG(0.4, h * 0.8, 0.3, x + s * 2.6, h * 0.5, z - 4.6), C(0.5, 2.6, 4.6)), paint(boxG(0.3, h * 0.8, 0.4, x + s * 4.6, h * 0.5, z), C(0.5, 2.6, 4.6))); } this.solid(x, z, 10, 10, h); }
    const col = [0x7c3b2c, 0x37536e, 0x7a7f86, 0x8a6f33], cont: THREE.BufferGeometry[] = [];
    for (let i = 0; i < 40; i++) { const t = r() * 6.283, d = r.range(34, this.R - 8), x = Math.cos(t) * d, z = Math.sin(t) * d, turn = r() < 0.5, w = turn ? 14 : 6, dd = turn ? 6 : 14, n = r.int(1, 3); if (!this.free(x, z, 11)) continue; for (let k = 0; k < n; k++) { const c = new THREE.Color(r.pick(col)); cont.push(paint(boxG(w, 5.6, dd, x, 2.9 + k * 5.8, z), c)); for (let q = -3; q <= 3; q++) cont.push(paint(boxG(turn ? 0.5 : w + 0.4, 5.2, turn ? dd + 0.4 : 0.5, x + (turn ? q * 2 : 0), 2.9 + k * 5.8, z + (turn ? 0 : q * 2)), c.clone().multiplyScalar(0.72))); } this.solid(x, z, w, dd, n * 5.8); }
    // 天穹環與船塢桁架
    const ring: THREE.BufferGeometry[] = []; for (let i = 0; i < 2; i++) { const g = new THREE.TorusGeometry(620 + i * 40, 9 - i * 3, 6, 160); g.rotateX(1.25); g.rotateZ(0.35); g.translate(0, 120, -260); ring.push(g); }
    for (let i = 0; i < 60 * pq; i++) { const t = r() * 6.283, d = r.range(this.R + 60, 420); ring.push(boxG(r.range(6, 30), r.range(4, 14), r.range(6, 40), Math.cos(t) * d, r.range(-70, 60), Math.sin(t) * d, r() * 3)); }
    this.add(mergeGeometries(ring), new THREE.MeshStandardMaterial({ color: 0x707a88, roughness: 0.5, metalness: 0.7 }), false);
    const earth = new THREE.Mesh(new THREE.SphereGeometry(900, 64, 40), new THREE.ShaderMaterial({ fog: false, uniforms: { sd: { value: this.sun.userData.dir }, time: { value: 0 } }, vertexShader: 'varying vec3 n, v, o; void main(){ o = normalize(position); n = normalize(mat3(modelMatrix)*normal); vec4 w = modelMatrix*vec4(position,1.); v = normalize(cameraPosition - w.xyz); gl_Position = projectionMatrix*viewMatrix*w; }',
      fragmentShader: `varying vec3 n, v, o; uniform vec3 sd; uniform float time; float h(vec3 p){ p=fract(p*.3183+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); } float ns(vec3 x){ vec3 i=floor(x),f=fract(x); f=f*f*(3.-2.*f); return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
        float fb(vec3 p){ float a=.5,s=0.; for(int i=0;i<6;i++){ s+=a*ns(p); p=p*2.1+3.; a*=.5; } return s; }
        void main(){ float l = max(dot(n,sd),0.); float land = smoothstep(.5,.56,fb(o*3.2+2.)); float cl = smoothstep(.48,.78,fb(o*5.+vec3(time*.004,0.,fb(o*8.)*.8)));
          vec3 c = mix(vec3(.012,.05,.14), mix(vec3(.05,.10,.04),vec3(.22,.17,.10),fb(o*9.)), land); c = mix(c, vec3(.85), cl*.85); vec3 r = c*(l*1.9+.012);
          r += vec3(1.,.62,.25)*land*(1.-cl)*smoothstep(.12,-.08,dot(n,sd))*pow(fb(o*46.),5.)*9.; float f = pow(1.-max(dot(n,v),0.),3.2); r += vec3(.2,.5,1.)*f*(l*1.7+.1); gl_FragColor = vec4(r,1.); }` }));
    earth.position.set(-260, -980, -900); this.group.add(earth); this.spin.push(earth);
    this.add(mergeGeometries(steel), new THREE.MeshStandardMaterial({ color: 0x6a7482, roughness: 0.42, metalness: 0.72 })); this.add(mergeGeometries(cont), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.6, metalness: 0.35 })); this.add(mergeGeometries(lit), new THREE.MeshBasicMaterial({ vertexColors: true }), false);
  }

  // ── 可引爆的燃料槽 ───────────────────────────
  private makeProps(n: number) {
    const g = mergeGeometries([paint(new THREE.CylinderGeometry(1.5, 1.5, 4, 14).translate(0, 2, 0), new THREE.Color(0xb8371f)), paint(new THREE.CylinderGeometry(1.56, 1.56, 0.5, 14).translate(0, 3, 0), new THREE.Color(0xe8c04a)), paint(new THREE.CylinderGeometry(0.5, 1.4, 0.5, 14).translate(0, 4.2, 0), new THREE.Color(0x555a60))]);
    const m = new THREE.InstancedMesh(g, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.45, metalness: 0.5 }), n * 2); m.castShadow = m.receiveShadow = true; let i = 0; const M = new THREE.Matrix4();
    for (let k = 0; k < 400 && i < n * 2 - 1; k++) { const t = this.r() * 6.283, d = this.r.range(28, this.R - 12), x = Math.cos(t) * d, z = Math.sin(t) * d; if (!this.free(x, z, 4)) continue; for (const o of [0, 3.4]) { this.props.push({ x: x + o, z, hp: 300, r: 1.7, h: 4.4, i }); m.setMatrixAt(i++, M.makeTranslation(x + o, 0, z)); } }
    m.count = i; this.propMesh = m; this.group.add(m);
  }
  breakProp(p: (typeof this.props)[number]) { this.propMesh!.setMatrixAt(p.i, new THREE.Matrix4().makeScale(0, 0, 0)); this.propMesh!.instanceMatrix.needsUpdate = true; this.props.splice(this.props.indexOf(p), 1); }

  private makeWeather(q: number) {
    if (this.theme === 'orbit') return;
    const N = Math.floor({ city: 2600, desert: 900, snow: 2400 }[this.theme] * q), a = new Float32Array(N * 3); for (let i = 0; i < a.length; i++) a[i] = Math.random();
    const rain = this.theme === 'city'; const pg = new THREE.PlaneGeometry(rain ? 0.035 : 0.16, rain ? 2.6 : 0.16), ig = new THREE.InstancedBufferGeometry(); ig.index = pg.index; ig.setAttribute('position', pg.attributes.position!); ig.setAttribute('uv', pg.attributes.uv!); ig.setAttribute('s', new THREE.InstancedBufferAttribute(a, 3)); ig.instanceCount = N;
    const v = { city: 'vec3(6.,-78.,3.)', desert: 'vec3(17.,-.6,7.)', snow: 'vec3(7.,-7.,3.)' }[this.theme];
    this.wMat = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: { t: { value: 0 }, c: { value: new THREE.Vector3() }, col: { value: new THREE.Color(rain ? 0x9fc4ee : this.theme === 'snow' ? 0xffffff : 0xffc890) } },
      vertexShader: `attribute vec3 s; uniform float t; uniform vec3 c; varying float a; varying vec2 u; void main(){ u=uv; vec3 B=vec3(90.,60.,90.); vec3 w = s*B + ${v}*t*(.8+.4*s.x)${this.theme === 'snow' ? ' + vec3(sin(t+s.x*40.),0.,cos(t*.8+s.z*40.))*1.2' : ''}; w = mod(w - c, B) - B*.5 + c; vec4 m = viewMatrix*vec4(w,1.); ${rain ? 'vec3 up=(viewMatrix*vec4(normalize(vec3(-6.,78.,-3.)),0.)).xyz; m.xyz += vec3(position.x,0.,0.) + up*position.y;' : 'm.xy += position.xy*(.6+s.y);'} float d=length(m.xyz); a = smoothstep(46.,20.,d)*smoothstep(1.,6.,d); gl_Position = projectionMatrix*m; }`,
      fragmentShader: `uniform vec3 col; varying float a; varying vec2 u; void main(){ float k = ${rain ? '.34*smoothstep(0.,.4,u.y)' : 'smoothstep(.5,.1,length(u-.5))*.8'}; gl_FragColor = vec4(col*${rain ? '1.3' : '1.'}, a*k); }` });
    const m = new THREE.Mesh(ig, this.wMat); m.frustumCulled = false; m.renderOrder = 5; this.group.add(m);
  }

  update(dt: number, t: number, focus: THREE.Vector3, cam: THREE.Vector3) {
    this.sky.position.copy(cam); (this.sky.material as THREE.ShaderMaterial).uniforms.time!.value = t; this.spin.forEach((o) => (o.rotation.y += dt * 0.004));
    if (this.wMat) { this.wMat.uniforms.t!.value = t; this.wMat.uniforms.c!.value.copy(cam); }
    const b = (this.barrier.material as THREE.ShaderMaterial).uniforms; b.t!.value = t; b.p!.value.copy(focus);
    // 陰影跟隨玩家並對齊 texel，避免閃爍
    const s = 124 / this.sun.shadow.mapSize.x, d = this.sun.userData.dir as THREE.Vector3; const fx = Math.round(focus.x / s) * s, fz = Math.round(focus.z / s) * s; this.sun.target.position.set(fx, 0, fz); this.sun.position.set(fx, 0, fz).addScaledVector(d, 130);
  }

  // ── 碰撞查詢 ─────────────────────────────────
  floor(x: number, z: number, y: number, r = 0.6) {
    let h = 0; for (const b of this.boxes) if (b.h > h && b.h <= y + 1.2 && x > b.x0 - r && x < b.x1 + r && z > b.z0 - r && z < b.z1 + r) h = b.h;
    for (const c of this.cyls) if (c.h > h && c.h <= y + 1.2 && Math.hypot(x - c.x, z - c.z) < c.r + r) h = c.h; return h;
  }
  /** 將圓柱體推出障礙物與邊界，回傳是否碰撞 */
  push(p: THREE.Vector3, r: number) {
    let hit = false;
    for (const b of this.boxes) { if (p.y > b.h - 0.8) continue; const cx = clamp(p.x, b.x0, b.x1), cz = clamp(p.z, b.z0, b.z1), dx = p.x - cx, dz = p.z - cz, d2 = dx * dx + dz * dz; if (d2 >= r * r) continue; hit = true;
      if (d2 > 1e-6) { const d = Math.sqrt(d2), k = (r - d) / d; p.x += dx * k; p.z += dz * k; } else { const e = [p.x - b.x0, b.x1 - p.x, p.z - b.z0, b.z1 - p.z], m = Math.min(...e), i = e.indexOf(m); if (i === 0) p.x = b.x0 - r; else if (i === 1) p.x = b.x1 + r; else if (i === 2) p.z = b.z0 - r; else p.z = b.z1 + r; } }
    for (const c of this.cyls) { if (p.y > c.h - 0.8) continue; const dx = p.x - c.x, dz = p.z - c.z, d = Math.hypot(dx, dz) || 0.01, m = c.r + r; if (d < m) { p.x = c.x + (dx / d) * m; p.z = c.z + (dz / d) * m; hit = true; } }
    const d = Math.hypot(p.x, p.z); if (d > this.R - r) { p.x *= (this.R - r) / d; p.z *= (this.R - r) / d; hit = true; } return hit;
  }
  /** 射線與障礙物、地面的最近距離；無命中回傳 max */
  ray(o: THREE.Vector3, d: THREE.Vector3, max: number, ground = true) {
    let best = max; if (ground && d.y < -1e-5) { const t = -o.y / d.y; if (t > 0 && t < best) best = t; }
    for (const b of this.boxes) { let a = 0, e = best; const ix = 1 / (d.x || 1e-9), iz = 1 / (d.z || 1e-9), iy = 1 / (d.y || 1e-9); let t0 = (b.x0 - o.x) * ix, t1 = (b.x1 - o.x) * ix; if (t0 > t1) [t0, t1] = [t1, t0]; a = Math.max(a, t0); e = Math.min(e, t1); if (a > e) continue; t0 = (b.z0 - o.z) * iz; t1 = (b.z1 - o.z) * iz; if (t0 > t1) [t0, t1] = [t1, t0]; a = Math.max(a, t0); e = Math.min(e, t1); if (a > e) continue; t0 = -o.y * iy; t1 = (b.h - o.y) * iy; if (t0 > t1) [t0, t1] = [t1, t0]; a = Math.max(a, t0); e = Math.min(e, t1); if (a <= e && a < best) best = a; }
    const A = d.x * d.x + d.z * d.z; if (A > 1e-8) for (const c of this.cyls) { const x = o.x - c.x, z = o.z - c.z, B = x * d.x + z * d.z, C = x * x + z * z - c.r * c.r, D = B * B - A * C; if (D < 0) continue; const t = C < 0 ? 0 : (-B - Math.sqrt(D)) / A; if (t >= 0 && t < best && o.y + d.y * t < c.h) best = t; }
    return best;
  }
  sees(a: THREE.Vector3, b: THREE.Vector3) { const d = _d.subVectors(b, a), L = d.length(); return this.ray(a, d.divideScalar(L || 1), L, false) >= L - 0.5; }
  spot(from: number, to: number, clear = 7, near?: THREE.Vector3): THREE.Vector3 {
    for (let i = 0; i < 80; i++) { const t = Math.random() * 6.283, d = from + Math.random() * (to - from), x = (near?.x ?? 0) + Math.cos(t) * d, z = (near?.z ?? 0) + Math.sin(t) * d; if (Math.hypot(x, z) < this.R - 14 && this.free(x, z, clear)) return new THREE.Vector3(x, 0, z); } return new THREE.Vector3(0, 0, 30);
  }
  dispose() {
    this.group.traverse((o) => { if (o instanceof THREE.Mesh) { o.geometry.dispose(); for (const m of Array.isArray(o.material) ? o.material : [o.material]) { for (const k of ['map', 'normalMap', 'emissiveMap', 'roughnessMap'] as const) (m as THREE.MeshStandardMaterial)[k]?.dispose(); m.dispose(); } } });
    this.disposables.forEach((d) => d.dispose()); this.sun.shadow.map?.dispose(); this.group.removeFromParent();
  }
}
const _d = new THREE.Vector3();
