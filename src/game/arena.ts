import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { clamp, seeded, type Rng } from '../core/math';
import { facadeMat, leafMat, pbr, preload, preloadFx, preloadLeaf, preloadSky, scanMat, tex, type SkyName, type TexName } from '../render/tex';
import { leafClusters, loadScans, scan, type ScanName } from '../render/scans';
import type { Stage } from '../render/stage';
import { QUALITY } from '../render/stage';

export type Theme = 'city' | 'desert' | 'snow' | 'orbit';
export interface Box { x0: number; x1: number; z0: number; z1: number; h: number }
export interface Cyl { x: number; z: number; r: number; h: number }

interface Look {
  name: string; env: SkyName; envI: number; top: number; hor: number; low: number; sun: number; sunI: number; dir: [number, number, number];
  fog: number; fogD: number; hemi: [number, number, number]; stars: number; clouds: number; planet: number; pano: number;
  grade: { lift: [number, number, number]; gain: [number, number, number]; sat: number; contrast: number; exposure: number; bloom: number };
  dust: number; /** 煙塵的受光顏色：直射光與環境光 */ fxSun: number; fxAmb: number; music: string; tex: TexName[];
}
export const LOOK: Record<Theme, Look> = {
  city: { name: '晴空舊都・新淵', env: 'city', envI: 2.5, top: 0x2f6fb8, hor: 0xc4d8ea, low: 0x9aa6ae, sun: 0xfff0d8, sunI: 5.2, dir: [0.56, 0.83, 0.5], fog: 0xbcc4ca, fogD: 0.0034, hemi: [0xcfe0f4, 0xa09a90, 1.1], stars: 0, clouds: 0, planet: 0, pano: 1.5,
    grade: { lift: [0.004, 0.006, 0.01], gain: [1.02, 1, 0.98], sat: 0.8, contrast: 1.05, exposure: 0.76, bloom: 0.14 }, dust: 0xb5ada0, fxSun: 0xfff0d8, fxAmb: 0xa8b8cc, music: 'battle1', tex: ['asphalt', 'paving', 'grass', 'concrete', 'metal', 'props', 'f_office', 'f_flats', 'f_curtain', 'f_fins', 'f_brick'] },
  desert: { name: '赤砂遺跡・焚風谷', env: 'desert', envI: 2.2, top: 0x2f6fb8, hor: 0xe6d2b8, low: 0xc79a6a, sun: 0xffe9c8, sunI: 4.8, dir: [-0.62, 0.73, 0.48], fog: 0xd8c6ab, fogD: 0.0032, hemi: [0xcfe0f2, 0xcf9a6c, 1.2], stars: 0, clouds: 0, planet: 0, pano: 1.5,
    grade: { lift: [0.006, 0.003, 0], gain: [1.02, 1, 0.97], sat: 0.7, contrast: 1.05, exposure: 0.68, bloom: 0.16 }, dust: 0xd9b083, fxSun: 0xffe4c0, fxAmb: 0xc4b49c, music: 'battle2', tex: ['sand', 'rock', 'scan', 'props', 'metal'] },
  snow: { name: '極凍基地・晴雪原', env: 'snow', envI: 1.45, top: 0x3f7fc4, hor: 0xd8e8f6, low: 0xc6d6e4, sun: 0xfff2de, sunI: 4.6, dir: [0.6, 0.45, -0.55], fog: 0xcdd8e0, fogD: 0.0038, hemi: [0xb4d0f0, 0xdfe8f0, 0.55], stars: 0, clouds: 0, planet: 0, pano: 1.9,
    grade: { lift: [0, 0.004, 0.01], gain: [0.99, 1, 1.03], sat: 0.8, contrast: 1.05, exposure: 0.6, bloom: 0.14 }, dust: 0xe8f2ff, fxSun: 0xfff2de, fxAmb: 0xb4c8e0, music: 'battle2', tex: ['snow', 'rock', 'scan', 'metal', 'corrugated', 'concrete'] },
  orbit: { name: '軌道要塞・天穹環', env: 'snow', envI: 2.3, top: 0x3f86d8, hor: 0xc4e2fa, low: 0xbfdcf2, sun: 0xfff6e8, sunI: 4.2, dir: [0.5, 0.68, 0.55], fog: 0xa9bccb, fogD: 0.0009, hemi: [0xc4dcf6, 0xb4c8da, 1.1], stars: 0.12, clouds: 0, planet: 1, pano: 0,
    grade: { lift: [0.002, 0.004, 0.008], gain: [1, 1, 1.02], sat: 0.8, contrast: 1.05, exposure: 0.78, bloom: 0.16 }, dust: 0xb8c2cc, fxSun: 0xfff6e8, fxAmb: 0xb0c4dc, music: 'orbit', tex: ['metal', 'hangar'] },
};
/** 戰鬥開始前載入該戰場需要的材質 */
export const loadArena = (t: Theme) => Promise.all([preload(LOOK[t].tex), preloadSky(LOOK[t].env), loadScans(), preloadFx(), t === 'city' ? preloadLeaf() : null]);

const paint = (g: THREE.BufferGeometry, c: THREE.Color) => { const n = g.attributes.position!.count, a = new Float32Array(n * 3); for (let i = 0; i < n; i++) { a[i * 3] = c.r; a[i * 3 + 1] = c.g; a[i * 3 + 2] = c.b; } g.setAttribute('color', new THREE.BufferAttribute(a, 3)); return g; };
/** 實景外牆貼圖：欄數、樓層數、每欄寬度（公尺）；每層 4 公尺 */
const FACADE = [['f_office', 6, 6, 4], ['f_flats', 12, 12, 4], ['f_curtain', 14, 8, 16 / 7], ['f_fins', 16, 12, 3], ['f_brick', 6, 6, 4]] as const;
const boxG = (w: number, h: number, d: number, x: number, y: number, z: number, ry = 0) => { const g = new THREE.BoxGeometry(w, h, d); if (ry) g.rotateY(ry); g.translate(x, y, z); return g; };

export const SKY_FS = `varying vec3 d; uniform vec3 top, hor, low, sunC, sd; uniform float stars, clouds, planet, pano, az, time; uniform sampler2D sky;
  float h(vec3 p){ p = fract(p*.3183+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
  float h2(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
  float n2(vec2 x){ vec2 i=floor(x),f=fract(x); f=f*f*(3.-2.*f); return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y); }
  float fbm(vec2 p){ float a=.5,s=0.; for(int i=0;i<4;i++){ s+=a*n2(p); p=p*2.03+7.; a*=.5; } return s; }
  void main(){ vec3 r = normalize(d); float y = r.y;
    if (planet > .5) y = clamp(y+.12, -1., 1.);
    vec3 c = y > 0. ? mix(hor, top, pow(clamp(y,0.,1.), planet > .5 ? .6 : .48)) : mix(hor, low, pow(clamp(-y,0.,1.), .35));
    if (pano > 0.) { vec3 k = texture2D(sky, vec2(fract((atan(r.z,r.x)-az)/6.2831853+.5), asin(clamp(y,0.,1.))/1.5707963)).rgb; c = mix(hor, k*pano, smoothstep(-.005,.16,y)); c = mix(c, vec3(dot(c, vec3(.3,.5,.2))), .38); }
    float s = max(dot(r, sd), 0.);
    if (stars > 0.) { vec3 q = r*220.; vec3 i = floor(q); float k = h(i); float st = smoothstep(.9965,1.,k)*smoothstep(.6,.1,length(fract(q)-.5)); c += st*stars*(1.4+2.*h(i+3.))*mix(vec3(.7,.8,1.),vec3(1.,.9,.75),h(i+9.))*(planet>.5?1.:smoothstep(.02,.4,y));
      }
    if (clouds > 0. && y > 0.) { vec2 p = r.xz/(y+.12)*.9 + time*.006; float f = smoothstep(.42,.82,fbm(p)); float sh = smoothstep(.5,.95,fbm(p+sd.xz*.12)); c = mix(c, mix(vec3(1.05,1.06,1.08), vec3(.62,.69,.78), sh*.7), f*clouds*smoothstep(.02,.3,y)); }
    c += sunC*(pow(s, 1800.)*14. + pow(s, 90.)*.35 + pow(s,8.)*.08);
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
    const g = stage.grade; g.lift.setRGB(...L.grade.lift); g.gain.setRGB(...L.grade.gain); g.sat = L.grade.sat; g.contrast = L.grade.contrast; g.exposure = L.grade.exposure; g.bloom = L.grade.bloom; g.vignette = 0.2;
    const q = QUALITY[stage.quality], dir = new THREE.Vector3(...L.dir).normalize(), az = Math.atan2(dir.z, dir.x); scene.environmentRotation.set(0, -az, 0);
    this.sun = new THREE.DirectionalLight(L.sun, L.sunI); this.sun.castShadow = true; this.sun.shadow.mapSize.set(q.shadow, q.shadow);
    Object.assign(this.sun.shadow.camera, { left: -62, right: 62, top: 62, bottom: -62, near: 1, far: 260 }); this.sun.shadow.bias = -0.0007; this.sun.shadow.normalBias = 0.09;
    this.group.add(this.sun, this.sun.target, new THREE.HemisphereLight(...L.hemi)); this.sun.userData.dir = dir;
    const c = (h: number) => ({ value: new THREE.Color(h) });
    this.sky = new THREE.Mesh(new THREE.SphereGeometry(1800, 40, 24), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false, vertexShader: 'varying vec3 d; void main(){ d = position; gl_Position = projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: SKY_FS,
      uniforms: { top: c(L.top), hor: c(L.hor), low: c(L.low), sunC: c(L.sun), sd: { value: dir }, stars: { value: L.stars }, clouds: { value: L.clouds }, planet: { value: L.planet }, pano: { value: L.pano }, az: { value: az }, sky: { value: tex(`sky_${L.env}`) }, time: { value: 0 } } }));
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
  private ground(m: THREE.Material, size = 1500) { const g = new THREE.PlaneGeometry(size, size); g.rotateX(-Math.PI / 2); const o = new THREE.Mesh<THREE.BufferGeometry>(g, m); o.receiveShadow = true; this.group.add(o); return o; }
  private solid(x: number, z: number, w: number, d: number, h: number) { this.boxes.push({ x0: x - w / 2, x1: x + w / 2, z0: z - d / 2, z1: z + d / 2, h }); }
  private free(x: number, z: number, r: number) {
    return !this.boxes.some((b) => x > b.x0 - r && x < b.x1 + r && z > b.z0 - r && z < b.z1 + r) && !this.cyls.some((c) => Math.hypot(x - c.x, z - c.z) < c.r + r);
  }

  // ── 晴空舊都 ─────────────────────────────────
  private city(pq: number) {
    const r = this.r, S = 48, HB = 17.5; // 街廓間距、街廓半寬（其餘為 13 公尺寬的道路）
    this.ground(pbr('asphalt', 9, { flat: true, rough: 0.95, ns: 0.8 }));
    const batches: THREE.BufferGeometry[][] = FACADE.map(() => []);
    const conc: THREE.BufferGeometry[] = [], pave: THREE.BufferGeometry[] = [], lawn: THREE.BufferGeometry[] = [], steel: THREE.BufferGeometry[] = [], cars: THREE.BufferGeometry[] = [], glass: THREE.BufferGeometry[] = [], tree: [number, number, number][] = [];
    const G = (h: number) => new THREE.Color(h), grey = [0xffffff, 0xe6e2da, 0xcfd2d4].map(G), gear = [0xc9cdd0, 0x9aa1a6, 0xb9b3a6].map(G);
    const tower = (x: number, z: number, w: number, d: number, h: number, solid: boolean, k = r.int(0, 4)) => {
      h = Math.round(h / 4) * 4; w = Math.round(w / 4) * 4; d = Math.round(d / 4) * 4; const base = solid ? 5 : 0, g = new THREE.BoxGeometry(w, h - base, d), uv = g.attributes.uv!, n = g.attributes.normal!, [, cols, rows, bay] = FACADE[k]!, ox = r.int(0, cols - 1) / cols, oy = r.int(0, rows - 1) / rows;
      for (let i = 0; i < uv.count; i++) { const side = Math.abs(n.getX(i)) > 0.5 ? d : w; uv.setXY(i, (uv.getX(i) * Math.round(side / bay)) / cols + ox, (uv.getY(i) * Math.round((h - base) / 4)) / rows + oy); }
      g.translate(x, base + (h - base) / 2, z); batches[k]!.push(g); const c = r.pick(grey);
      conc.push(paint(boxG(w + 0.7, 1.3, d + 0.7, x, h + 0.35, z), c)); if (!solid) { if (r() < 0.5) conc.push(paint(boxG(w * 0.5, 5, d * 0.5, x, h + 3, z), c)); return; }
      this.solid(x, z, w, d, h);
      // 底層：混凝土柱廊與店面玻璃、雨遮
      conc.push(paint(boxG(w - 1.4, 5, d - 1.4, x, 2.5, z), G(0x8f8c86)), paint(boxG(w + 0.5, 0.9, d + 0.5, x, 4.9, z), c));
      const posts = (len: number, f: (t: number) => void) => { const m = Math.max(2, Math.round(len / 5)); for (let i = 0; i <= m; i++) f(-len / 2 + (len * i) / m); };
      posts(w - 0.8, (t) => { for (const s of [-1, 1]) conc.push(paint(boxG(0.8, 5, 0.8, x + t, 2.5, z + s * (d / 2 - 0.4)), c)); }); posts(d - 0.8, (t) => { for (const s of [-1, 1]) conc.push(paint(boxG(0.8, 5, 0.8, x + s * (w / 2 - 0.4), 2.5, z + t), c)); });
      for (const s of [-1, 1]) { glass.push(boxG(w - 2.6, 3.3, 0.1, x, 2.1, z + s * (d / 2 - 0.68)), boxG(0.1, 3.3, d - 2.6, x + s * (w / 2 - 0.68), 2.1, z)); }
      if (r() < 0.6) { const ac = G(r.pick([0x8e3b30, 0x3c5a72, 0x55684a, 0xc9bda4])); for (const s of [-1, 1]) if (r() < 0.7) steel.push(paint(boxG(w * 0.8, 0.16, 1.9, x, 3.9, z + s * (d / 2 + 0.9)), ac)); }
      // 屋頂：女兒牆、機房、空調、水塔、天線
      for (const s of [-1, 1]) conc.push(paint(boxG(w + 0.7, 1.1, 0.35, x, h + 1.5, z + s * (d / 2 + 0.17)), c), paint(boxG(0.35, 1.1, d + 0.7, x + s * (w / 2 + 0.17), h + 1.5, z), c));
      conc.push(paint(boxG(w * 0.34, 4, d * 0.34, x + r.range(-1, 1) * w * 0.15, h + 3, z + r.range(-1, 1) * d * 0.15), c));
      for (let i = 0; i < 4; i++) { const a = x + r.range(-0.36, 0.36) * w, b = z + r.range(-0.36, 0.36) * d; steel.push(paint(boxG(r.range(1.6, 3), r.range(1.2, 2), r.range(1.6, 3.4), a, h + 1.9, b), r.pick(gear))); }
      if (r() < 0.45) { const t = new THREE.CylinderGeometry(1.5, 1.5, 3, 14); t.translate(x + w * 0.3, h + 4, z - d * 0.3); steel.push(paint(t, G(0xd3d6d6))); for (const a of [-1, 1]) for (const b of [-1, 1]) steel.push(paint(boxG(0.2, 2, 0.2, x + w * 0.3 + a, h + 1.8, z - d * 0.3 + b), G(0x70767a))); }
      if (h > 40) steel.push(paint(boxG(0.3, 11, 0.3, x, h + 9, z), G(0xb8bcbe)), paint(boxG(2.4, 0.16, 0.16, x, h + 11, z), G(0xb8bcbe)), paint(boxG(1.6, 0.16, 0.16, x, h + 12.6, z), G(0xb8bcbe)));
    };
    const slab = (cx: number, cz: number, green: boolean) => { conc.push(paint(boxG(HB * 2 + 0.7, 0.26, HB * 2 + 0.7, cx, 0.1, cz), G(0xd8d5cc))); pave.push(boxG(HB * 2, 0.3, HB * 2, cx, 0.12, cz)); if (green) for (const a of [-1, 1]) for (const b of [-1, 1]) lawn.push(boxG(12, 0.3, 12, cx + a * 8.6, 0.2, cz + b * 8.6)); };
    const reach = Math.ceil((this.R + 60) / S);
    for (let i = -reach; i <= reach; i++) for (let j = -reach; j <= reach; j++) {
      const cx = i * S, cz = j * S, D = Math.hypot(cx, cz), inside = D <= this.R + 20; if (D > this.R + 70) continue;
      const park = D < 40 || (inside && r() < 0.2); slab(cx, cz, park);
      if (park) { for (const a of [-1, 1]) for (const b of [-1, 1]) for (let t = 0; t < (D < 40 ? 2 : 4); t++) tree.push([cx + a * r.range(D < 40 ? 11 : 4.5, 14), cz + b * r.range(D < 40 ? 11 : 4.5, 14), r.range(0.75, 1.15)]); continue; }
      if (!inside) { tower(cx, cz, r.range(22, 32), r.range(22, 32), r.range(24, 80), false); continue; }
      if (r() < 0.42) tower(cx, cz, r.range(20, 27), r.range(20, 27), r.range(20, 60), true, r.pick([0, 2, 3, 2]));
      else { tower(cx - 9, cz + r.range(-3, 3), 12, r.range(16, 26), r.range(12, 32), true, r.pick([1, 4, 1, 0])); tower(cx + 9, cz + r.range(-3, 3), 12, r.range(16, 26), r.range(12, 40), true, r.pick([1, 4, 3, 0])); }
      for (const a of [-1, 1]) for (const b of [-1, 0, 1]) if (r() < 0.55) tree.push(r() < 0.5 ? [cx + a * 16.4, cz + b * 12, r.range(0.6, 0.85)] : [cx + b * 12, cz + a * 16.4, r.range(0.6, 0.85)]);
    }
    for (let i = 0; i < 170 * pq; i++) { const t = r() * 6.283, d = r.range(this.R + 90, 640); tower(Math.cos(t) * d, Math.sin(t) * d, r.range(20, 44), r.range(20, 44), r.range(28, 90) + (d > 330 ? r() * r() * 170 : 0), false); }
    batches.forEach((b, i) => { if (b.length) this.add(mergeGeometries(b), facadeMat(FACADE[i]![0])); });
    // 路面標線、斑馬線
    const mark: THREE.BufferGeometry[] = [], line = (w: number, d: number, x: number, z: number) => { const g = new THREE.PlaneGeometry(w, d); g.rotateX(-Math.PI / 2); g.translate(x, 0.03, z); mark.push(g); };
    for (let i = -4; i < 4; i++) for (let j = -4; j <= 4; j++) { const c = (i + 0.5) * S, m = j * S; for (let k = -2; k <= 2; k++) { line(0.2, 3.2, c, m + k * 6.4); line(3.2, 0.2, m + k * 6.4, c); } for (const s of [-1, 1]) { line(0.16, 32, c + s * 5.6, m); line(32, 0.16, m, c + s * 5.6); for (let q = -5; q <= 5; q++) { line(0.5, 3, c + q, m + s * 18.6); line(3, 0.5, m + s * 18.6, c + q); } } }
    this.add(mergeGeometries(mark), new THREE.MeshStandardMaterial({ color: 0xe9e6dc, roughness: 0.8, transparent: true, opacity: 0.72, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 }), false);
    // 路燈與電線桿
    for (let i = -4; i <= 4; i++) for (let j = -4; j <= 4; j++) for (const s of [-1, 1]) { const x = i * S + s * 17, z = j * S + s * 6; if (Math.hypot(x, z) > this.R + 20 || !this.free(x, z, 0.8)) continue; const c = G(0x7d858a); steel.push(paint(boxG(0.26, 9, 0.26, x, 4.6, z), c), paint(boxG(2.6, 0.16, 0.2, x + s * 1.2, 9, z), c), paint(boxG(1, 0.14, 0.36, x + s * 2.4, 8.92, z), G(0xe4e6e4))); }
    // 停放與廢棄車輛
    const car = (x: number, z: number, a: number) => {
      const c = G(r.pick([0xe8e8e6, 0xb9bec2, 0x2c3136, 0x7c1f1a, 0x24456b, 0xd8d2c2, 0x55605a])), put = (g: THREE.BufferGeometry, col: THREE.Color, y: number, f = 0) => { g.translate(0, y, f); g.rotateY(a); g.translate(x, 0, z); return paint(g, col); };
      const body = new THREE.BoxGeometry(1.9, 0.62, 4.5, 1, 1, 4), p = body.attributes.position!; for (let i = 0; i < p.count; i++) { const e = Math.abs(p.getZ(i)) / 2.25; p.setX(i, p.getX(i) * (1 - 0.12 * e * e)); if (p.getY(i) > 0) p.setY(i, p.getY(i) - 0.12 * e * e); } body.computeVertexNormals(); cars.push(put(body, c, 0.72));
      const top = new THREE.BoxGeometry(1.7, 0.6, 2.5), q = top.attributes.position!; for (let i = 0; i < q.count; i++) if (q.getY(i) > 0) { q.setZ(i, q.getZ(i) * 0.62); q.setX(i, q.getX(i) * 0.84); } top.computeVertexNormals(); cars.push(put(top, G(0x1a2126), 1.3, -0.2), put(new THREE.BoxGeometry(1.42, 0.06, 1.5), c, 1.62, -0.2));
      for (const u of [-1, 1]) for (const v of [-1.4, 1.4]) { const w = new THREE.CylinderGeometry(0.36, 0.36, 0.24, 12); w.rotateZ(Math.PI / 2); w.translate(u * 0.84, 0, 0); cars.push(put(w, G(0x16181a), 0.36, v)); }
    };
    for (let i = 0; i < 90; i++) { const c = (r.int(-4, 3) + 0.5) * S, u = r.range(-150, 150), s = r.pick([-1, 1]), odd = r() < 0.2, side = odd ? r.range(-3, 3) : s * 4.5, v = r() < 0.5, x = v ? c + side : u, z = v ? u : c + side; if (Math.hypot(x, z) > this.R || (!odd && Math.abs(((u / S) % 1 + 1) % 1 - 0.5) < 0.2)) continue; car(x, z, (v ? 0 : Math.PI / 2) + (odd ? r.range(-1, 1) : r.range(-0.04, 0.04))); }
    this.add(mergeGeometries(cars), new THREE.MeshPhysicalMaterial({ vertexColors: true, roughness: 0.34, metalness: 0.15, clearcoat: 0.6, clearcoatRoughness: 0.15 }));
    // 掃描物件：蓋上防塵罩的車、混凝土護欄、街燈
    const spots = (n: number, f: () => [number, number, number]) => { const o: [number, number, number][] = []; for (let i = 0; i < n * 6 && o.length < n; i++) { const p = f(); if (Math.hypot(p[0], p[1]) < this.R - 4 && this.free(p[0], p[1], 1.6)) o.push(p); } return o; }, road = () => (r.int(-4, 3) + 0.5) * S;
    const inst = (k: ScanName, at: [number, number, number][], s: number, tint: number[]) => { for (const [x, z, a] of at) this.put(k, x, 0.02, z, a, s, s, s, r.pick(tint)); };
    inst('car', spots(26 * pq, () => { const v = r() < 0.5, c = road() + r.pick([-4.7, 4.7]), u = r.int(-3, 3) * S + r.range(-13, 13), a = r.range(-0.05, 0.05); return v ? [c, u, a] : [u, c, a + Math.PI / 2]; }), 1.1, [0xffffff, 0xe8dcc8, 0xc8d2dc]);
    for (const [x, z, a] of spots(12 * pq, () => { const v = r() < 0.5, c = road(), u = r.int(-3, 3) * S + r.range(-10, 10); return v ? [c, u, 0] : [u, c, Math.PI / 2]; })) for (let i = -1; i <= 1; i++) this.put('barrier', x + Math.cos(a) * i * 2.5, 0.02, z + Math.sin(a) * i * 2.5, a + r.range(-0.12, 0.12), 1.45, 1.45, 1.45, 0xffffff);
    inst('lamp', spots(44, () => { const a = r.pick([-1, 1]), b = r.pick([-1, 1]), i = r.int(-3, 3) * S, j = r.int(-3, 3) * S; return [i + a * 3.4, j + b * r.pick([4, 9, 15]), 0]; }).filter(([x, z]) => this.free(x, z, 3)), 1.35, [0xffffff]);
    this.flush(scanMat('props', { rough: 0.8, gain: 1.35 }));
    // 高架道路
    { const z = -S * 1.5, c = G(0xdedbd3); conc.push(paint(boxG(620, 1.5, 11, 0, 16, z), c), paint(boxG(620, 1.2, 0.4, 0, 17.3, z - 5.4), c), paint(boxG(620, 1.2, 0.4, 0, 17.3, z + 5.4), c)); for (let x = -168; x <= 168; x += 48) { conc.push(paint(boxG(2.6, 14, 2.6, x + 24, 7, z), c), paint(boxG(4, 1.6, 10, x + 24, 14.5, z), c)); this.solid(x + 24, z, 3, 3, 15); } }
    this.trees(tree, pq < 0.6 ? 1 : 2); if (lawn.length) this.add(mergeGeometries(lawn), pbr('grass', 5, { rough: 1, ns: 1.2 }));
    this.add(mergeGeometries(conc), pbr('concrete', 6, { vertexColors: true, rough: 0.95, ns: 1 })); this.add(mergeGeometries(pave), pbr('paving', 4, { flat: true, rough: 0.9 }));
    this.add(mergeGeometries(steel), pbr('metal', 5, { vertexColors: true, rough: 0.55, metal: 0.35, ns: 0.3 })); this.add(mergeGeometries(glass), new THREE.MeshStandardMaterial({ color: 0x6f8790, roughness: 0.12, metalness: 0.5 }), false);
  }
  /** 行道樹：掃描樹幹＋依實際樹冠分群擺放的葉叢（貼圖由完整掃描樹烘製） */
  private trees(at: [number, number, number][], planes: number) {
    if (!at.length) return; const r = this.r, crown: THREE.BufferGeometry[] = [], K = 1.95, v = new THREE.Vector3(), c = new THREE.Vector3(0, 2.9, 0);
    leafClusters().forEach(([x, y, z, q], i) => { for (let k = 0; k < planes; k++) {
      const s = 0.95 + q! * 1.35, g = new THREE.PlaneGeometry(s, s), uv = g.attributes.uv!, p = g.attributes.position!, n = g.attributes.normal!; for (let j = 0; j < 4; j++) uv.setXY(j, (uv.getX(j) + (i % 2)) / 2, (uv.getY(j) + ((i >> 1) % 2)) / 2);
      g.rotateZ(r() * 6.283); g.rotateX(r.range(-0.5, 0.5)); g.rotateY(i * 2.4 + k * 1.571); g.translate(x!, y!, z!); for (let j = 0; j < 4; j++) { v.fromBufferAttribute(p, j).sub(c); v.y += 0.6; v.normalize(); n.setXYZ(j, v.x, v.y, v.z); } g.scale(K, K, K); crown.push(g); } });
    const gA = mergeGeometries(crown), gB = scan('trunk').clone().scale(K, K, K), mA = leafMat(), mB = new THREE.MeshStandardMaterial({ map: tex('bark'), roughness: 1 }), M = new THREE.Matrix4(), Q = new THREE.Quaternion(), up = new THREE.Vector3(0, 1, 0), col = new THREE.Color();
    for (const l of this.cells(at, (e) => [e[0], e[1]], 96)) { const A = new THREE.InstancedMesh(gA, mA, l.length), B = new THREE.InstancedMesh(gB, mB, l.length);
      l.forEach(([x, z, s], i) => { M.compose(new THREE.Vector3(x, 0.2, z), Q.setFromAxisAngle(up, r() * 6.283), new THREE.Vector3(s, s * r.range(0.95, 1.2), s)); A.setMatrixAt(i, M); B.setMatrixAt(i, M); A.setColorAt(i, col.setHSL(0.2 + r() * 0.08, 0.14, r.range(0.72, 0.95))); }); for (const m of [A, B]) { m.userData.sh = true; m.computeBoundingSphere(); this.group.add(m); } }
  }

  // ── 掃描模型的實例化 ─────────────────────────
  private queue = new Map<ScanName, { m: THREE.Matrix4; c: THREE.Color }[]>();
  private put(k: ScanName, x: number, y: number, z: number, yaw: number, sx: number, sy: number, sz: number, c: number, tilt = 0) {
    const m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(tilt, yaw, 0, 'YXZ')), new THREE.Vector3(sx, sy, sz)), l = this.queue.get(k); if (l) l.push({ m, c: new THREE.Color(c) }); else this.queue.set(k, [{ m, c: new THREE.Color(c) }]);
  }
  /** 掃描岩石：rad 為半徑、h 為高度；small 使用低面數版本 */
  private boulder(x: number, z: number, rad: number, h: number, small = false) {
    const r = this.r, k = r.int(0, 3), s = rad * 1.08, deep = k === 3 ? 0.3 : 0.05, v = Math.round(r.range(205, 255)); this.put(`rock${k}${small ? 's' : ''}` as ScanName, x, -h * deep, z, r() * 6.283, s, h * (1 + deep), s, this.theme === 'desert' ? (Math.round(v * 0.8) << 16) | (Math.round(v * 0.93) << 8) | v : (v << 16) | (v << 8) | v, small ? r.range(-0.2, 0.2) : 0);
  }
  private cells<T>(all: T[], at: (e: T) => [number, number], cell: number) { const g = new Map<string, T[]>(); for (const e of all) { const [x, z] = at(e), k = `${Math.floor(x / cell)},${Math.floor(z / cell)}`, l = g.get(k); if (l) l.push(e); else g.set(k, [e]); } return g.values(); }
  private flush(m: THREE.Material, cell = 170) {
    // 依區塊分開繪製，視野與陰影範圍外的物件可以整批略過
    for (const [k, all] of this.queue) for (const l of this.cells(all, (e) => [e.m.elements[12]!, e.m.elements[14]!], cell)) { const o = new THREE.InstancedMesh(scan(k), m, l.length); l.forEach((e, i) => { o.setMatrixAt(i, e.m); o.setColorAt(i, e.c); }); o.userData.sh = true; o.computeBoundingSphere(); this.group.add(o); } this.queue.clear();
  }
  /** 遠山：脊狀碎形雜訊，靠近戰場處平緩起伏 */
  private hills(m: THREE.Material, h0: number, h1: number, r0: number, r1: number, peak = 1.6) {
    const g = new THREE.RingGeometry(r0, r1, 260, 44), p = g.attributes.position!; g.rotateX(-Math.PI / 2); const s = this.r() * 50;
    const hash = (x: number, z: number) => { const v = Math.sin(x * 127.1 + z * 311.7 + s) * 43758.5453; return v - Math.floor(v); }, vn = (x: number, z: number) => { const i = Math.floor(x), j = Math.floor(z), f = x - i, k = z - j, u = f * f * (3 - 2 * f), v = k * k * (3 - 2 * k); return (hash(i, j) * (1 - u) + hash(i + 1, j) * u) * (1 - v) + (hash(i, j + 1) * (1 - u) + hash(i + 1, j + 1) * u) * v; };
    for (let i = 0; i < p.count; i++) { const x = p.getX(i), z = p.getZ(i), d = Math.hypot(x, z), t = clamp((d - r0) / (r1 - r0), 0, 1); let n = 0, a = 0.55, w = 1, f = 0.0052; for (let k = 0; k < 5; k++) { const q = 1 - Math.abs(vn(x * f, z * f) * 2 - 1), e = q * q * w; n += e * a; w = clamp(e * 1.6, 0, 1); a *= 0.5; f *= 2.13; }
      p.setY(i, -2 + Math.pow(Math.sin(Math.min(1, t * 1.25) * Math.PI * 0.6), 1.7) * (h0 + (h1 - h0) * Math.pow(n, peak) * 1.35)); }
    g.computeVertexNormals(); this.add(g, m, false);
  }
  // ── 赤砂遺跡 ─────────────────────────────────
  private desert(pq: number) {
    const r = this.r, stone = { color: 0xe8c4a0, gain: 1.7, rough: 1, ns: 1.6 }; this.ground(pbr('sand', 11, { flat: true, rough: 1, ns: 1.1, color: 0xf0d4b4 })); this.hills(pbr('rock', 70, stone), 10, 130, this.R + 40, 900);
    const steel: THREE.BufferGeometry[] = [], P = (g: THREE.BufferGeometry, c: number) => steel.push(paint(g, new THREE.Color(c)));
    for (let i = 0; i < 26; i++) { const t = r() * 6.283, d = r.range(46, this.R - 6), x = Math.cos(t) * d, z = Math.sin(t) * d, rad = r.range(5.5, 13), h = Math.min(r.range(9, 42), rad * 3); if (!this.free(x, z, rad + 9)) continue; this.boulder(x, z, rad, h); for (let k = 0; k < 5; k++) { const a = r() * 6.283, q = rad * r.range(1, 1.35); this.boulder(x + Math.cos(a) * q, z + Math.sin(a) * q, r.range(1, 3), r.range(0.9, 3.2), true); } this.cyls.push({ x, z, r: rad * 0.9, h: h * 0.9 }); }
    for (let i = 0; i < 90 * pq; i++) { const t = r() * 6.283, d = r.range(20, this.R + 60); this.boulder(Math.cos(t) * d, Math.sin(t) * d, r.range(0.4, 2), r.range(0.5, 1.8), true); }
    this.flush(scanMat('scan', { color: 0xffc9a0, gain: 1.7, detail: 6 }));
    for (let i = 0; i < 26; i++) { const t = r() * 6.283, d = r.range(24, this.R + 40), x = Math.cos(t) * d, z = Math.sin(t) * d, s = r.range(3.6, 6.2); if (this.free(x, z, 3)) this.put('quiver', x, -0.05, z, r() * 6.283, s, s, s, 0xffffff); }
    this.flush(scanMat('props', { gain: 1.5 }));
    // 廢棄煉油廠：褪色烤漆與鏽蝕鋼材
    for (let i = 0; i < 9; i++) { const t = r() * 6.283, d = r.range(55, 145), x = Math.cos(t) * d, z = Math.sin(t) * d; if (!this.free(x, z, 14)) continue;
      if (r() < 0.55) { const R = r.range(5, 8), h = r.range(9, 15), c = r.pick([0xe6e0d4, 0xd2c4ac, 0xb8c0c0]), rust = 0x8a5a3c; P(new THREE.CylinderGeometry(R, R, h, 36).translate(x, h / 2, z), c); P(new THREE.CylinderGeometry(R * 0.2, R * 1.03, 2, 36).translate(x, h + 1, z), c); for (let k = 0; k < 5; k++) P(new THREE.TorusGeometry(R + 0.1, 0.16, 6, 40).rotateX(Math.PI / 2).translate(x, 0.2 + (h * k) / 4, z), k ? rust : 0x6b4a36); for (let k = 0; k < 14; k++) P(boxG(0.9, 0.1, 0.1, x, 0.6 + (k * h) / 14, z + R + 0.3), 0x6d6a66); for (const s of [-0.45, 0.45]) P(boxG(0.1, h, 0.1, x + s, h / 2, z + R + 0.3), 0x6d6a66); for (let k = 0; k < 16; k++) { const a = (k / 16) * 6.283; P(boxG(0.09, 1.1, 0.09, x + Math.cos(a) * R, h + 0.9, z + Math.sin(a) * R), 0xc9a640); } this.cyls.push({ x, z, r: R, h: h + 1.4 }); }
      else { const h = r.range(30, 48), c = 0x9a6a4c; for (const a of [-2.6, 2.6]) for (const b of [-2.6, 2.6]) P(boxG(0.7, h, 0.7, x + a, h / 2, z + b), c); for (let y = 4; y < h; y += 5) { P(boxG(6, 0.35, 0.35, x, y, z - 2.6), c); P(boxG(6, 0.35, 0.35, x, y, z + 2.6), c); P(boxG(0.35, 0.35, 6, x - 2.6, y, z), c); P(boxG(0.35, 0.35, 6, x + 2.6, y, z), c); if (y % 10 < 5) P(boxG(6.4, 0.12, 6.4, x, y + 0.3, z), 0x7a706a); } P(new THREE.CylinderGeometry(1.6, 1.8, h + 6, 18).translate(x, h / 2 + 3, z), 0xcfc8ba); P(new THREE.CylinderGeometry(1.7, 1.7, 2, 18).translate(x, h + 4, z), 0xb0402c); this.solid(x, z, 6, 6, h); } }
    this.add(mergeGeometries(steel), pbr('metal', 6, { vertexColors: true, rough: 0.8, metal: 0.25, ns: 0.4 }));
    // 墜落的軌道環殘骸：巨大肋骨
    const ribs: THREE.BufferGeometry[] = [];
    for (let i = 0; i < 9; i++) { const g = new THREE.TorusGeometry(74, 3.4, 6, 40, Math.PI * (0.62 + r() * 0.3)); g.rotateZ(r.range(0.1, 0.5)); g.rotateY(0.5); g.translate(-190 + i * 44, -14, -300 + i * 22); ribs.push(g); }
    for (let k = 0; k < 4; k++) { const g = new THREE.CylinderGeometry(2.6, 2.6, 380, 6); g.rotateZ(Math.PI / 2); g.rotateY(-0.46); g.translate(-14, 30 + k * 10, -212 - 40 + k * 5); ribs.push(g); }
    this.add(mergeGeometries(ribs), pbr('metal', 16, { color: 0xa88a74, rough: 0.8, metal: 0.4, ns: 0.6 }), false);
  }
  // ── 極凍基地 ─────────────────────────────────
  private snow(pq: number) {
    const r = this.r; this.ground(pbr('snow', 14, { flat: true, rough: 0.95, ns: 1.5 })); this.hills(pbr('rock', 80, { snow: 1, rough: 1, ns: 1.6, color: 0xc4cedc, gain: 1.35 }), 20, 210, this.R + 50, 1000, 1.3);
    const wall: THREE.BufferGeometry[] = [], steel: THREE.BufferGeometry[] = [], conc: THREE.BufferGeometry[] = [], cap: THREE.BufferGeometry[] = [], P = (g: THREE.BufferGeometry, c: number) => steel.push(paint(g, new THREE.Color(c)));
    for (let i = 0; i < 9; i++) { const t = (i / 9) * 6.283 + r() * 0.4, d = r.range(62, 140), x = Math.cos(t) * d, z = Math.sin(t) * d, w = r.range(16, 30), dd = r.range(14, 24), h = r.range(8, 20); if (!this.free(x, z, 16)) continue;
      const c = r.pick([0xe4e8e8, 0xb7c0c6, 0xc8543a, 0x6f8fa8]); wall.push(paint(boxG(w, h, dd, x, h / 2, z), new THREE.Color(c))); conc.push(boxG(w + 1.6, 1.6, dd + 1.6, x, 0.8, z)); P(boxG(w + 0.5, 0.5, dd + 0.5, x, h * 0.72, z), 0x6c7780); for (const s of [-1, 1]) { for (const u of [-1, 1]) P(boxG(1.2, h + 1.4, 1.2, x + (s * w) / 2, h / 2 + 0.7, z + (u * dd) / 2), 0x8d979d); for (let k = -3; k <= 3; k++) P(boxG(0.3, h - 1.8, 0.24, x + (k * w) / 8, h / 2 + 0.8, z + s * (dd / 2 + 0.1)), 0x9aa4aa); P(boxG(w * 0.3, Math.min(5.5, h * 0.6), 0.3, x, Math.min(5.5, h * 0.6) / 2 + 1, z + s * (dd / 2 + 0.2)), 0x4d585f); P(boxG(w * 0.5, 1.1, 0.2, x, h * 0.86, z + s * (dd / 2 + 0.12)), 0x26323a); }
      cap.push(boxG(w + 1.2, 0.8, dd + 1.2, x, h + 0.35, z)); this.solid(x, z, w, dd, h + 0.7); for (let k = 0; k < 3; k++) P(boxG(r.range(2, 4), r.range(1.4, 2.4), r.range(2, 4), x + r.range(-0.35, 0.35) * w, h + 1.6, z + r.range(-0.35, 0.35) * dd), 0x9aa4aa);
      if (r() < 0.5) { const g = new THREE.SphereGeometry(5, 24, 10, 0, 6.3, 0, 1.4); g.rotateX(2.2); g.translate(x, h + 7, z); P(g, 0xe4e8e8); P(boxG(0.9, 7, 0.9, x, h + 3.5, z), 0x8d979d); } }
    for (let i = 0; i < 44; i++) { const t = r() * 6.283, d = r.range(40, this.R + 14), x = Math.cos(t) * d, z = Math.sin(t) * d, rad = r.range(2.6, 7), h = r.range(9, 28); if (!this.free(x, z, rad + 6)) continue; const sp = r() < 0.4 ? 1 : 0; const H = Math.min(h * (sp ? 1 : 0.8), rad * 3); this.boulder(x, z, rad, H); for (let k = 0; k < 3; k++) this.boulder(x + r.range(-1, 1) * rad, z + r.range(-1, 1) * rad, rad * 0.6, H * r.range(0.25, 0.5), true); this.cyls.push({ x, z, r: rad * 0.88, h: H * 0.88 }); }
    for (let i = 0; i < 80 * pq; i++) { const t = r() * 6.283, d = r.range(this.R, 420), x = Math.cos(t) * d, z = Math.sin(t) * d; const q = r.range(8, 18); this.boulder(x, z, q, q * r.range(0.9, 2.6), true); }
    this.flush(scanMat('scan', { color: 0xb4c0d0, gain: 1.15, detail: 6, snow: 1, sat: 0.3 })); this.add(mergeGeometries(wall), pbr('corrugated', 4.5, { vertexColors: true, rough: 0.6, metal: 0.25, ns: 0.9, snow: 0.35 })); this.add(mergeGeometries(steel), pbr('metal', 6, { vertexColors: true, rough: 0.7, metal: 0.25, ns: 0.4, snow: 0.8 }));
    this.add(mergeGeometries(conc), pbr('concrete', 5, { snow: 0.9 })); this.add(mergeGeometries(cap), pbr('snow', 9, { rough: 0.95 }));
  }
  // ── 軌道要塞 ─────────────────────────────────
  private orbit(pq: number) {
    const r = this.r, f = this.ground(pbr('hangar', 12, { flat: true, color: 0xd2dae0, rough: 0.8, metal: 0.15, ns: 0.6 })); f.geometry.dispose(); f.geometry = new THREE.CircleGeometry(this.R + 26, 96).rotateX(-Math.PI / 2);
    const steel: THREE.BufferGeometry[] = [], P = (g: THREE.BufferGeometry, c: number) => steel.push(paint(g, new THREE.Color(c)));
    // 甲板：接縫、分區塗裝與跑道標線
    const mark: THREE.BufferGeometry[] = [], line = (w: number, d: number, x: number, z: number, c: number) => { if (Math.hypot(x, z) + Math.min(w, d) / 2 > this.R + 22) return; const g = new THREE.PlaneGeometry(w, d); g.rotateX(-Math.PI / 2); g.translate(x, 0.03, z); mark.push(paint(g, new THREE.Color(c))); };
    for (let i = -15; i <= 15; i++) { const L = 2 * Math.sqrt(Math.max(0, (this.R + 24) ** 2 - (i * 12) ** 2)); line(0.14, L, i * 12, 0, 0x2b3238); line(L, 0.14, 0, i * 12, 0x2b3238); if (!L) continue; }
    for (const s of [-1, 1]) { for (let k = -9; k <= 9; k++) { line(0.5, 7, s * 15, k * 15, 0xf2f2ee); line(7, 0.5, k * 15, s * 40, 0xe2a62c); } for (let k = 0; k < 8; k++) line(1.1, 12, -7 + k * 2, s * 118, 0xf2f2ee); }
    for (const [R, c] of [[24, 0xf2f2ee], [this.R + 2, 0xc23a26]] as const) { const g = new THREE.RingGeometry(R, R + 0.8, 120); g.rotateX(-Math.PI / 2); g.translate(0, 0.04, 0); mark.push(paint(g, new THREE.Color(c))); }
    this.add(mergeGeometries(mark), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.75, transparent: true, opacity: 0.8, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2 }), false);
    P(new THREE.CylinderGeometry(this.R + 26, this.R + 4, 34, 72, 1, true).translate(0, -17, 0), 0xb8c0c6); for (let i = 0; i < 72; i++) { const a = (i / 72) * 6.283; P(boxG(12, 1.4, 1, Math.cos(a) * (this.R + 25), 0.6, Math.sin(a) * (this.R + 25), -a + Math.PI / 2), i % 2 ? 0xe8eaea : 0xc23a26); }
    for (const [x, z] of [[72, 0], [-72, 0], [0, 78], [0, -78], [108, 92], [-108, 92], [108, -92], [-108, -92]] as const) { const h = r.range(28, 56); P(boxG(9, h, 9, x, h / 2, z), 0xe6e9ea); P(boxG(12, 4, 12, x, 2, z), 0x7d878e); P(boxG(11, 2, 11, x, h * 0.6, z), 0xc23a26); P(boxG(10.4, 1.2, 10.4, x, h - 0.4, z), 0x7d878e); P(boxG(1.2, 18, 1.2, x, h + 9, z), 0xc8cdd0); P(new THREE.SphereGeometry(2.6, 20, 12).translate(x + 2, h + 3, z), 0xf2f3f2); for (const s of [-1, 1]) { P(boxG(4.6, h * 0.72, 0.3, x, h * 0.42, z + s * 4.6), 0xa9b2b8); P(boxG(0.3, h * 0.72, 4.6, x + s * 4.6, h * 0.42, z), 0xa9b2b8); for (let y = 8; y < h; y += 7) { P(boxG(3.4, 0.9, 0.2, x, y, z + s * 4.8), 0x1f2a32); P(boxG(0.2, 0.9, 3.4, x + s * 4.8, y, z), 0x1f2a32); } } this.solid(x, z, 10, 10, h); }
    const col = [0xb5452f, 0x3f6f98, 0xd9dcdc, 0xc89a38, 0x6f7a80], cont: THREE.BufferGeometry[] = [];
    for (let i = 0; i < 40; i++) { const t = r() * 6.283, d = r.range(34, this.R - 8), x = Math.cos(t) * d, z = Math.sin(t) * d, turn = r() < 0.5, w = turn ? 14 : 6, dd = turn ? 6 : 14, n = r.int(1, 3); if (!this.free(x, z, 11)) continue; for (let k = 0; k < n; k++) { const c = new THREE.Color(r.pick(col)), y = 2.9 + k * 5.8; cont.push(paint(boxG(w - 0.3, 5.5, dd - 0.3, x, y, z), c)); for (let q = -13; q <= 13; q++) cont.push(paint(boxG(turn ? 0.26 : w, 5.1, turn ? dd : 0.26, x + (turn ? q * 0.5 : 0), y, z + (turn ? 0 : q * 0.5)), c)); const e = c.clone().multiplyScalar(0.6); for (const a of [-1, 1]) for (const b of [-1, 1]) cont.push(paint(boxG(0.5, 5.7, 0.5, x + a * (w / 2 - 0.2), y, z + b * (dd / 2 - 0.2)), e)); } this.solid(x, z, w, dd, n * 5.8); }
    // 天穹環與船塢桁架
    const ring: THREE.BufferGeometry[] = []; for (let i = 0; i < 2; i++) { const g = new THREE.TorusGeometry(620 + i * 40, 9 - i * 3, 6, 160); g.rotateX(1.25); g.rotateZ(0.35); g.translate(0, 120, -260); ring.push(g); }
    for (let i = 0; i < 60 * pq; i++) { const t = r() * 6.283, d = r.range(this.R + 60, 420); ring.push(boxG(r.range(6, 30), r.range(4, 14), r.range(6, 40), Math.cos(t) * d, r.range(-70, 20), Math.sin(t) * d, r() * 3)); }
    this.add(mergeGeometries(ring), pbr('metal', 18, { color: 0xe2e6ea, rough: 0.6, metal: 0.3, ns: 0.4 }), false);
    // 腳下的白晝地球：雲海與海洋
    const earth = new THREE.Mesh(new THREE.SphereGeometry(1700, 96, 64), new THREE.ShaderMaterial({ fog: false, uniforms: { sd: { value: this.sun.userData.dir }, time: { value: 0 }, hz: { value: new THREE.Color(this.look.hor) } }, vertexShader: 'varying vec3 n, v, o; void main(){ o = normalize(position); n = normalize(mat3(modelMatrix)*normal); vec4 w = modelMatrix*vec4(position,1.); v = normalize(cameraPosition - w.xyz); gl_Position = projectionMatrix*viewMatrix*w; }',
      fragmentShader: `varying vec3 n, v, o; uniform vec3 sd, hz; uniform float time; float h(vec3 p){ p=fract(p*.3183+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); } float ns(vec3 x){ vec3 i=floor(x),f=fract(x); f=f*f*(3.-2.*f); return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
        float fb(vec3 p){ float a=.5,s=0.; for(int i=0;i<6;i++){ s+=a*ns(p); p=p*2.1+3.; a*=.5; } return s; }
        void main(){ float l = max(dot(n,sd),0.); vec3 q = o*7.; float land = smoothstep(.5,.55,fb(q+2.)); vec3 w = q*2.+vec3(time*.004,0.,fb(q*2.)*1.3); float d = fb(w), cl = smoothstep(.44,.72,d), sh = clamp((d-fb(w+sd*.16))*3.+.8,.45,1.1);
          vec3 c = mix(vec3(.02,.10,.24), mix(vec3(.07,.13,.05),vec3(.34,.27,.17),fb(q*3.)), land); c = mix(c, vec3(.95)*sh, cl*.92)*(l*1.5+.12); float f = pow(1.-max(dot(n,v),0.),2.4); gl_FragColor = vec4(mix(c, hz*1.02, clamp(f*1.05,0.,1.)),1.); }` }));
    earth.position.set(0, -1790, 0); this.group.add(earth); this.spin.push(earth);
    this.add(mergeGeometries(steel), pbr('metal', 6, { vertexColors: true, rough: 0.6, metal: 0.25, ns: 0.4 })); this.add(mergeGeometries(cont), pbr('metal', 6, { vertexColors: true, rough: 0.7, metal: 0.15, ns: 0.8 }));
  }

  // ── 可引爆的燃料槽 ───────────────────────────
  private makeProps(n: number) {
    const g = mergeGeometries([paint(new THREE.CylinderGeometry(1.5, 1.5, 4, 14).translate(0, 2, 0), new THREE.Color(0x6a3024)), paint(new THREE.CylinderGeometry(1.56, 1.56, 0.5, 14).translate(0, 3, 0), new THREE.Color(0xa09478)), paint(new THREE.CylinderGeometry(0.5, 1.4, 0.5, 14).translate(0, 4.2, 0), new THREE.Color(0x555a60))]);
    const m = new THREE.InstancedMesh(g, pbr('metal', 3.5, { vertexColors: true, color: 0xffffff, rough: 0.8, metal: 0.15, ns: 1.2 }), n * 2); m.castShadow = m.receiveShadow = true; let i = 0; const M = new THREE.Matrix4();
    for (let k = 0; k < 400 && i < n * 2 - 1; k++) { const t = this.r() * 6.283, d = this.r.range(28, this.R - 12), x = Math.cos(t) * d, z = Math.sin(t) * d; if (!this.free(x, z, 4)) continue; for (const o of [0, 3.4]) { this.props.push({ x: x + o, z, hp: 300, r: 1.7, h: 4.4, i }); m.setMatrixAt(i++, M.makeTranslation(x + o, 0, z)); } }
    m.count = i; this.propMesh = m; this.group.add(m);
  }
  breakProp(p: (typeof this.props)[number]) { this.propMesh!.setMatrixAt(p.i, new THREE.Matrix4().makeScale(0, 0, 0)); this.propMesh!.instanceMatrix.needsUpdate = true; this.props.splice(this.props.indexOf(p), 1); }

  private makeWeather(q: number) {
    if (this.theme === 'orbit') return;
    const N = Math.floor({ city: 260, desert: 700, snow: 1300 }[this.theme] * q), a = new Float32Array(N * 3); for (let i = 0; i < a.length; i++) a[i] = Math.random();
    const z = this.theme === 'city' ? 0.09 : 0.15, pg = new THREE.PlaneGeometry(z, z), ig = new THREE.InstancedBufferGeometry(); ig.index = pg.index; ig.setAttribute('position', pg.attributes.position!); ig.setAttribute('uv', pg.attributes.uv!); ig.setAttribute('s', new THREE.InstancedBufferAttribute(a, 3)); ig.instanceCount = N;
    const v = { city: 'vec3(3.,-.3,1.6)', desert: 'vec3(17.,-.6,7.)', snow: 'vec3(5.,-4.,2.)' }[this.theme];
    this.wMat = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, uniforms: { t: { value: 0 }, c: { value: new THREE.Vector3() }, col: { value: new THREE.Color({ city: 0xfff4e0, desert: 0xe8c79c, snow: 0xffffff }[this.theme]) } },
      vertexShader: `attribute vec3 s; uniform float t; uniform vec3 c; varying float a; varying vec2 u; void main(){ u=uv; vec3 B=vec3(90.,60.,90.); vec3 w = s*B + ${v}*t*(.8+.4*s.x)${this.theme === 'snow' ? ' + vec3(sin(t+s.x*40.),0.,cos(t*.8+s.z*40.))*1.2' : ''}; w = mod(w - c, B) - B*.5 + c; vec4 m = viewMatrix*vec4(w,1.); m.xy += position.xy*(.6+s.y); float d=length(m.xyz); a = smoothstep(46.,20.,d)*smoothstep(1.,6.,d); gl_Position = projectionMatrix*m; }`,
      fragmentShader: `uniform vec3 col; varying float a; varying vec2 u; void main(){ gl_FragColor = vec4(col, a*smoothstep(.5,.1,length(u-.5))*.7); }` });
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
    this.group.traverse((o) => { if (o instanceof THREE.Mesh) { o.geometry.dispose(); for (const m of Array.isArray(o.material) ? o.material : [o.material]) { for (const k of ['map', 'normalMap'] as const) (m as THREE.MeshStandardMaterial)[k]?.dispose(); m.dispose(); } } });
    this.disposables.forEach((d) => d.dispose()); this.sun.shadow.map?.dispose(); this.group.removeFromParent();
  }
}
const _d = new THREE.Vector3();
