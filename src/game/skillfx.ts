import * as THREE from 'three';
import { clamp, rand } from '../core/math';
import type { SkillId } from '../data/skills';
import { Kit } from '../mech/kit';
import { funnelBit } from '../mech/parts';
import { mechMaterial, mechUniforms } from '../render/materials';
import type { Post } from '../render/post';
import { F, type Fx } from './fx';

const V = THREE.Vector3, _a = new V(), _b = new V(), _c = new V(), _q = new THREE.Quaternion(), UP = new V(0, 1, 0);
const NOISE = 'float h(vec2 p){ return fract(sin(dot(p,vec2(12.9,78.2)))*43758.5453); } float n2(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+1.),f.x),f.y); }';
const MAX = 1400;
type RGB = [number, number, number];
export const HOT: RGB = [1, 0.62, 0.3], COLD: RGB = [0.66, 0.8, 1], WHITE: RGB = [1, 0.94, 0.86];

interface Trail { p: number[]; t: number; life: number; w: number; c: RGB; hdr: number; jit: number; a: THREE.Vector3 | null; b: THREE.Vector3 | null; next: number; amp: number; fork: number; subs: number[][] }
interface Wave { p: THREE.Vector3; t: number; life: number; r: number; amp: number }
export interface Pillar { p: THREE.Vector3; r: number; k: number }
interface Timed { m: THREE.Mesh; t: number; life: number; s: number }
export type Bits = { m: THREE.Mesh[]; free(): void };

/** 技能專用特效：閃電與光帶（單一 instanced 繪製）、軌道光柱、壓力穹面、龜裂地面、黑洞、殘影，以及後製的空氣折射與壓暗 */
export class SkillFx {
  group = new THREE.Group(); private seg: THREE.InstancedBufferGeometry; private A: THREE.InstancedBufferAttribute; private B: THREE.InstancedBufferAttribute; private C: THREE.InstancedBufferAttribute; private n = 0;
  private trails: Trail[] = []; private waves: Wave[] = []; private domes: Timed[] = []; private cracks: Timed[] = []; private ghosts: { g: THREE.Group; m: THREE.ShaderMaterial; t: number; life: number }[] = [];
  pillars: Pillar[] = []; private pm: THREE.Mesh[] = []; hole: { p: THREE.Vector3; r: number } | null = null; private bh: { ball: THREE.Mesh; disc: THREE.Mesh; ring: THREE.Mesh } | null = null; shield: { p: THREE.Vector3; r: number; k: number } | null = null; private sh: THREE.Mesh | null = null; private hits: THREE.Vector4[] = [0, 1, 2, 3].map(() => new THREE.Vector4(0, 1, 0, 9)); private hi = 0;
  private dimV = 0; private dimT = 0; private dimL = 0; private pulse = 0; private t = 0; private geos: THREE.BufferGeometry[] = []; private mats: THREE.Material[] = []; private warm = true;
  private uni = mechUniforms(); private mat = mechMaterial(this.uni, 0.8); private swordUni = mechUniforms(); private swordMat = mechMaterial(this.swordUni, 0.5); private proto: Partial<Record<'jet' | 'sword' | 'bit' | 'bomb', THREE.BufferGeometry>> = {};

  constructor(scene: THREE.Scene, private fx: Fx, private post: Post, ids: SkillId[]) {
    const I = () => { const a = new THREE.InstancedBufferAttribute(new Float32Array(MAX * 4), 4); a.setUsage(THREE.DynamicDrawUsage); return a; }, g = (this.seg = new THREE.InstancedBufferGeometry());
    g.setAttribute('position', new THREE.Float32BufferAttribute([0, -1, 0, 1, -1, 0, 1, 1, 0, 0, 1, 0], 3)); g.setIndex([0, 1, 2, 0, 2, 3]); g.setAttribute('iA', (this.A = I())); g.setAttribute('iB', (this.B = I())); g.setAttribute('iC', (this.C = I())); this.geos.push(g);
    const m = this.mesh(g, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, vertexShader: 'attribute vec4 iA,iB,iC; varying float y; varying vec4 c; void main(){ y=position.y; c=iC; float w=mix(iA.w,iB.w,position.x); vec4 a=viewMatrix*vec4(iA.xyz,1.), b=viewMatrix*vec4(iB.xyz,1.); vec3 d=b.xyz-a.xyz; float L=max(length(d),.001); d/=L; vec4 p=mix(a,b,position.x); p.xyz+=d*(position.x-.5)*min(w,L)*.5; vec3 s=normalize(cross(d,p.xyz)+vec3(0.,1e-5,0.)); p.xyz+=s*position.y*max(w,-p.z*.0011); gl_Position=projectionMatrix*p; }', fragmentShader: 'varying float y; varying vec4 c; void main(){ float e=1.-abs(y); gl_FragColor=vec4(c.rgb*c.a*(e*e*.22+pow(e,3.)*.5)+mix(c.rgb,vec3(1.),.6)*c.a*smoothstep(.62,.95,e)*1.6,1.); }' })); m.renderOrder = 9;
    // 進場時先建立並畫過一次，避免第一次施放時因編譯著色器而卡頓
    const has = (...x: SkillId[]) => x.some((i) => ids.includes(i));
    if (has('orbital')) { this.pillarMesh(); this.pillarMesh(); }
    if (has('vortex')) this.makeHole(); if (has('shield')) this.makeShield();
    if (has('nuke', 'quake', 'emp', 'orbital', 'vortex', 'blades', 'air')) { this.dome(new V(0, -99, 0), 0.01, 0.01); this.crack(0, -99, 0, 0.01, 0.01); }
    if (has('air')) this.jet(); if (has('blades')) this.sword(); if (has('repair')) this.bit(); if (has('nuke', 'air')) this.bomb();
    scene.add(this.group);
  }
  private mesh(g: THREE.BufferGeometry, m: THREE.Material) { const o = new THREE.Mesh(g, m); o.frustumCulled = false; this.group.add(o); this.mats.push(m); return o; }

  // ── 光帶與閃電 ──
  line(ax: number, ay: number, az: number, bx: number, by: number, bz: number, wa: number, wb: number, c: RGB, k: number) { if (this.n >= MAX) return; const i = this.n++; this.A.setXYZW(i, ax, ay, az, wa); this.B.setXYZW(i, bx, by, bz, wb); this.C.setXYZW(i, c[0], c[1], c[2], k); }
  /** 殘留的直線光痕 */
  cut(a: THREE.Vector3, b: THREE.Vector3, w: number, life: number, c: RGB = WHITE, hdr = 5) { this.trails.push({ p: [a.x, a.y, a.z, b.x, b.y, b.z], t: 0, life, w, c, hdr, jit: 0, a: null, b: null, next: 0, amp: 0, fork: 0, subs: [] }); }
  path(p: number[], w: number, life: number, c: RGB = WHITE, hdr = 3) { const o: Trail = { p, t: 0, life, w, c, hdr, jit: 0, a: null, b: null, next: 0, amp: 0, fork: 0, subs: [] }; this.trails.push(o); return o; }
  /** 閃電：以中點位移產生折線，存在期間持續跳動並分岔 */
  bolt(a: THREE.Vector3, b: THREE.Vector3, w = 0.5, life = 0.22, o: { amp?: number; fork?: number; c?: RGB; hdr?: number } = {}) { if (this.trails.length > 90) return; this.trails.push({ p: [], t: 0, life, w, c: o.c ?? COLD, hdr: o.hdr ?? 9, jit: 0.045, a: a.clone(), b: b.clone(), next: 0, amp: o.amp ?? 0.13, fork: o.fork ?? 3, subs: [] }); }
  private zig(a: THREE.Vector3, b: THREE.Vector3, amp: number, lv: number) { let p = [a.x, a.y, a.z, b.x, b.y, b.z], s = a.distanceTo(b) * amp; for (let l = 0; l < lv; l++) { const q: number[] = []; for (let i = 0; i < p.length - 3; i += 3) q.push(p[i]!, p[i + 1]!, p[i + 2]!, (p[i]! + p[i + 3]!) / 2 + rand(-s, s), (p[i + 1]! + p[i + 4]!) / 2 + rand(-s, s) * 0.6, (p[i + 2]! + p[i + 5]!) / 2 + rand(-s, s)); q.push(...p.slice(-3)); p = q; s *= 0.52; } return p; }
  /** 落雷：由雲端劈向地面，附地面爬電 */
  strike(p: THREE.Vector3, w = 1.1) { _a.set(p.x + rand(-26, 26), 150, p.z + rand(-26, 26)); this.bolt(_a, p, w, 0.34, { amp: 0.11, fork: 6, hdr: 14 }); this.bolt(_a, p, w * 0.45, 0.24, { amp: 0.16, fork: 2 }); for (let i = 0; i < 5; i++) { const t = rand(6.28), r = rand(5, 13); this.bolt(p, _b.set(p.x + Math.cos(t) * r, 0.4, p.z + Math.sin(t) * r), 0.22, rand(0.2, 0.45), { amp: 0.2, fork: 1, hdr: 6 }); } this.pulse = 1; this.fx.light(p.x, p.y + 4, p.z, 0xcfdcff, 2600, 0.2, 90); this.fx.p({ x: p.x, y: p.y + 1, z: p.z, s0: 22, s1: 26, life: 0.12, color: 0xd4e2ff, hdr: 5, f: F.Star }); this.fx.sparks(p, 12, 0x9adfff, 46, undefined, 0.45); }

  // ── 大型體積特效 ──
  wave(p: THREE.Vector3, r: number, life: number, amp = 0.03) { this.waves.push({ p: p.clone(), t: 0, life, r, amp }); if (this.waves.length > 2) this.waves.shift(); }
  dim(v: number, s: number) { if (v >= this.dimV || this.dimT <= 0) this.dimV = v; this.dimT = Math.max(this.dimT, s); }
  dome(p: THREE.Vector3, r: number, life: number) {
    let o = this.domes.find((x) => x.t >= x.life); if (!o) { const g = this.domes[0]?.m.geometry ?? new THREE.SphereGeometry(1, 40, 24), m = this.mesh(g, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { k: { value: 0 }, t: { value: 0 } }, vertexShader: 'varying vec3 n,v,o; void main(){ o=position; vec4 m=modelViewMatrix*vec4(position,1.); v=-m.xyz; n=normalMatrix*normal; gl_Position=projectionMatrix*m; }', fragmentShader: `uniform float k,t; varying vec3 n,v,o; ${NOISE} void main(){ float e=abs(dot(normalize(n),normalize(v))); float f=pow(1.-e,3.2); float w=n2(o.xz*9.+o.y*7.)*.5+n2(o.xy*21.)*.5; float a=(f*(.55+.7*w)+.05*w)*(1.-k)*(1.-k); gl_FragColor=vec4(mix(vec3(.92,.9,.86),vec3(1.7,1.15,.7),(1.-k)*(1.-k)*f),a*.85); }` })); this.geos.push(g); m.renderOrder = 7; o = { m, t: 0, life: 1, s: 1 }; this.domes.push(o); }
    o.t = 0; o.life = life; o.s = r; o.m.visible = true; o.m.position.copy(p); o.m.scale.setScalar(0.01);
  }
  /** 地面龜裂：裂縫先熾熱再冷卻 */
  crack(x: number, y: number, z: number, r: number, life = 9) {
    let o = this.cracks.length >= 6 ? this.cracks.reduce((a, b) => (a.t / a.life > b.t / b.life ? a : b)) : undefined; if (!o) { const g = this.cracks[0]?.m.geometry ?? new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2), m = this.mesh(g, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3, uniforms: { k: { value: 0 }, a: { value: 0 }, s: { value: 0 } }, vertexShader: 'varying vec2 u; void main(){ u=uv*2.-1.; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: `uniform float k,a,s; varying vec2 u; ${NOISE}
      vec2 r2(vec2 p){ return vec2(h(p+s),h(p.yx+3.7+s)); }
      float vor(vec2 x){ vec2 n=floor(x),f=fract(x),mg,mr; float md=8.; for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){ vec2 g=vec2(i,j),r=g+r2(n+g)-f; float d=dot(r,r); if(d<md){md=d;mr=r;mg=g;} } md=8.; for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){ vec2 g=mg+vec2(i,j),r=g+r2(n+g)-f; if(dot(mr-r,mr-r)>1e-5) md=min(md,dot(.5*(mr+r),normalize(r-mr))); } return md; }
      void main(){ float d=length(u); vec2 q=u*(1.+n2(u*6.+s)*.12); float grow=smoothstep(0.,.05,a); float m=smoothstep(1.*grow,.25*grow,d+n2(u*5.+s)*.25); float e=min(vor(q*3.2),vor(q*7.5+4.)*1.6+.02); float w=mix(.012,.075,m); float l=smoothstep(w,w*.25,e)*m; float hot=exp(-a*.75)*smoothstep(.95,.1,d); vec3 c=vec3(.02,.018,.016)+vec3(5.,1.15,.18)*l*hot; float soot=smoothstep(.75,.1,d+n2(u*4.)*.2)*.5; float A=max(l,soot)*smoothstep(1.,.75,k); gl_FragColor=vec4(c,A); }` })); this.geos.push(g); o = { m, t: 0, life: 1, s: 1 }; this.cracks.push(o); }
    o.t = 0; o.life = life; o.s = r; o.m.visible = true; o.m.position.set(x, y + 0.09, z); o.m.scale.set(r, 1, r); (o.m.material as THREE.ShaderMaterial).uniforms.s!.value = Math.random() * 40;
  }
  private pillarMesh() {
    const g = this.pm[0]?.geometry ?? new THREE.CylinderGeometry(1, 1, 1, 40, 1, true).translate(0, 0.5, 0), halo = this.pm.length % 2 === 1, m = this.mesh(g, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { k: { value: 0 }, t: { value: 0 } }, vertexShader: 'varying vec3 n,v,o; void main(){ o=position; vec4 m=modelViewMatrix*vec4(position,1.); vec3 ax=normalize((modelViewMatrix*vec4(0.,1.,0.,0.)).xyz); v=-m.xyz; v-=ax*dot(v,ax); n=normalMatrix*normal; gl_Position=projectionMatrix*m; }', fragmentShader: `uniform float k,t; varying vec3 n,v,o; ${NOISE} void main(){ float e=abs(dot(normalize(n),normalize(v))); vec2 q=vec2(e*5.,o.y*22.+t*13.); float s=n2(q)*.6+n2(q*vec2(2.7,3.1)+t*5.)*.4; ${halo ? 'vec3 c=vec3(1.,.5,.2)*pow(e,2.4)*(.25+.7*s)*.8;' : 'vec3 c=vec3(1.,.66,.36)*pow(e,1.1)*(.4+1.5*s)*1.5+vec3(1.,.95,.88)*pow(e,3.5)*5.*(.85+.3*s);'} gl_FragColor=vec4(c*k*smoothstep(1.,.86,o.y),1.); }` })); this.geos.push(g); m.renderOrder = 9; this.pm.push(m); return m;
  }
  private makeHole() {
    const bg = new THREE.SphereGeometry(1, 32, 20), pg = new THREE.PlaneGeometry(2, 2), ball = this.mesh(bg, new THREE.MeshBasicMaterial({ color: 0x000000, fog: false })), sm = (f: string) => new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { t: { value: 0 }, k: { value: 0 } }, vertexShader: 'varying vec2 u; void main(){ u=uv*2.-1.; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: `uniform float t,k; varying vec2 u; ${NOISE} void main(){ float d=length(u); ${f} }` });
    const disc = this.mesh(pg, sm('float a=2.6/(d+.12)-t*4.5; vec2 q=mat2(cos(a),-sin(a),sin(a),cos(a))*u; float s=n2(q*5.)*.55+n2(q*13.+t)*.45; float m=smoothstep(.2,.3,d)*smoothstep(1.,.35,d); vec3 c=mix(vec3(1.,.36,.1),vec3(1.,.9,.78),smoothstep(.62,.26,d)); gl_FragColor=vec4(c*m*pow(s,1.7)*7.*k*(1.+.8*u.x),1.);')), ring = this.mesh(pg, sm('float r=exp(-pow((d-.5)/.028,2.))*5.+exp(-pow((d-.52)/.12,2.))*.7; gl_FragColor=vec4(vec3(1.,.82,.62)*r*k,1.);'));
    this.geos.push(bg, pg); disc.rotation.set(-1.25, 0.25, 0); ball.renderOrder = 6; disc.renderOrder = 9; ring.renderOrder = 9; this.bh = { ball, disc, ring };
  }
  private makeShield() {
    const g = new THREE.IcosahedronGeometry(1, 5); this.geos.push(g); this.sh = this.mesh(g, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { k: { value: 0 }, t: { value: 0 }, hit: { value: this.hits } }, vertexShader: 'varying vec3 n,v,o; void main(){ o=normalize(position); vec4 m=modelViewMatrix*vec4(position,1.); v=-m.xyz; n=normalMatrix*o; gl_Position=projectionMatrix*m; }', fragmentShader: `uniform float k,t; uniform vec4 hit[4]; varying vec3 n,v,o;
      float hex(vec2 p){ p=abs(p); return max(dot(p,vec2(.5,.8660254)),p.x); }
      float cells(vec2 p){ vec2 r=vec2(1.,1.7320508),h=r*.5,a=mod(p,r)-h,b=mod(p-h,r)-h; vec2 g=dot(a,a)<dot(b,b)?a:b; return smoothstep(.40,.49,hex(g)); }
      void main(){ vec3 w=abs(o); w=pow(w,vec3(6.)); w/=w.x+w.y+w.z; float c=cells(o.yz*7.)*w.x+cells(o.xz*7.)*w.y+cells(o.xy*7.)*w.z; float e=abs(dot(normalize(n),normalize(v))),f=pow(1.-e,2.6),r=0.; for(int i=0;i<4;i++){ float a=hit[i].w,d=acos(clamp(dot(o,hit[i].xyz),-1.,1.)); r+=exp(-pow((d-a*2.6)/.16,2.))*exp(-a*3.2)+exp(-d*d*16.)*exp(-a*7.)*1.6; } float sw=smoothstep(.12,.0,abs(fract(o.y*.5-t*.35)-.5)); float a=f*.42+c*(.05+f*.28+sw*.10+r*.9)+r*.28; gl_FragColor=vec4(mix(vec3(.62,.76,.92),vec3(1.6,1.45,1.25),clamp(r,0.,1.)),clamp(a,0.,.85)*k); }` })); this.sh.renderOrder = 8;
  }
  /** 力場受擊漣漪 */
  ripple(from: THREE.Vector3) { if (!this.shield) return; _a.subVectors(from, this.shield.p).normalize(); this.hits[this.hi++ % 4]!.set(_a.x, _a.y, _a.z, 0); }

  /** 機體殘影 */
  ghost(root: THREE.Object3D, life = 0.45) {
    if (this.ghosts.length >= 7) return; const g = new THREE.Group(), m = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { k: { value: 1 } }, vertexShader: 'varying vec3 n,v; void main(){ vec4 m=modelViewMatrix*vec4(position,1.); v=-m.xyz; n=normalMatrix*normal; gl_Position=projectionMatrix*m; }', fragmentShader: 'uniform float k; varying vec3 n,v; void main(){ float f=pow(1.-abs(dot(normalize(n),normalize(v))),1.6); gl_FragColor=vec4(vec3(.7,.82,1.)*(f*1.5+.1)*k*k,1.); }' });
    root.updateMatrixWorld(); root.traverse((o) => { if (o instanceof THREE.Mesh && !(o instanceof THREE.InstancedMesh) && o.visible && o.geometry.attributes.aMR) { const c = new THREE.Mesh(o.geometry, m); c.matrixAutoUpdate = false; c.matrix.copy(o.matrixWorld); g.add(c); } }); this.group.add(g); this.ghosts.push({ g, m, t: 0, life });
  }

  // ── 實體模型 ──
  private model(k: 'jet' | 'sword' | 'bit' | 'bomb', make: (k: Kit) => void) { let g = this.proto[k]; if (!g) { const q = new Kit({ pri: 0x767c80, sec: 0x4c5256, acc: 0xb84a28, glow: 0xffa060 }, undefined, k === 'jet'); make(q); g = this.proto[k] = q.build(); this.geos.push(g); } const m = new THREE.Mesh(g, k === 'sword' ? this.swordMat : this.mat); m.castShadow = true; m.visible = this.warm; m.frustumCulled = false; if (this.warm) m.position.y = -99; this.group.add(m); return m; }
  jet() {
    return this.model('jet', (k) => {
      k.box(1.7, 1.5, 9, 0, 0, 0, 'pri', { c: 0.4 }); k.at(0, 0, 4.5, () => k.box(1.6, 5.4, 1.4, 0, 2.7, 0, 'pri', { c: 0.35, tx: 0.12, tz: 0.12 }), [Math.PI / 2, 0, 0]); k.box(0.9, 0.8, 2.6, 0, 0.9, 3.1, 'black', { c: 0.3, tx: 0.6, tz: 0.55 });
      k.mir(() => { k.poly([[0.6, 3], [1.4, 2.6], [6.6, -2.4], [6.6, -3.6], [0.6, -3.4]], 0.22, 0, 0, 0, 'pri', [Math.PI / 2, 0, 0], 0.06); k.poly([[0.5, -3.6], [2.9, -5.6], [2.9, -6.4], [0.5, -5.8]], 0.18, 0, 0, 0, 'sec', [Math.PI / 2, 0, 0], 0.05); k.box(1.1, 1.1, 5.4, 1.2, -0.25, -0.6, 'sec', { c: 0.25 }); k.box(0.16, 2.6, 2, 1.15, 1.7, -4.2, 'sec', { c: 0.05, tz: 0.5, oz: -0.7, ox: 0.5 }); k.nozzle(0.62, 1.3, 0.72, 0, -5, [Math.PI / 2, 0, 0]); for (const x of [2.6, 4]) { k.cyl(0.2, 0.2, 2.6, x, -0.45, -1.4, 'steel', [Math.PI / 2, 0, 0], 8, 'acc'); } });
    });
  }
  /** 巨劍：劍尖位於原點，朝下 */
  sword() {
    return this.model('sword', (k) => {
      k.poly([[0, 0], [0.95, 2.6], [0.8, 12.6], [-0.8, 12.6], [-0.95, 2.6]], 0.5, 0, 0, 0, 'steel', [0, 0, 0], 0.2); k.poly([[0, 2.4], [0.2, 3.2], [0.2, 12], [-0.2, 12], [-0.2, 3.2]], 0.62, 0, 0, 0, 'black', [0, 0, 0], 0.03); k.box(0.09, 8, 0.7, 0, 7.6, 0, 'glow', { c: 0.02 });
      k.box(4.6, 0.8, 1, 0, 12.9, 0, 'pri', { c: 0.2 }); k.mir(() => k.box(0.9, 1.7, 1.1, 2.3, 12.7, 0, 'acc', { c: 0.2, tx: 0.6 })); k.box(1.5, 1.2, 1.3, 0, 13.4, 0, 'sec', { c: 0.25 }); k.cyl(0.32, 0.28, 3.6, 0, 15.6, 0, 'frame', [0, 0, 0], 10); k.cyl(0.55, 0.3, 0.9, 0, 17.6, 0, 'steel', [0, 0, 0], 10);
    });
  }
  bit() { return this.model('bit', (k) => { funnelBit(k); k.rod([0, -0.1, 0.5], [0, -0.3, 1.5], 0.06); }); }
  bomb() { return this.model('bomb', (k) => { k.cyl(0.45, 0.45, 2.6, 0, 0, 0, 'pri', [Math.PI / 2, 0, 0], 12, 'steel'); k.cyl(0.45, 0.06, 1.1, 0, 0, 1.85, 'acc', [Math.PI / 2, 0, 0], 12); k.cyl(0.22, 0.45, 0.9, 0, 0, -1.7, 'sec', [Math.PI / 2, 0, 0], 12); k.box(1.9, 0.08, 0.8, 0, 0, -1.8, 'sec', { c: 0.02 }); k.box(0.08, 1.9, 0.8, 0, 0, -1.8, 'sec', { c: 0.02 }); }); }
  /** 巨劍共用的外觀：dis 為顯現溶解，heat 為引爆前的過熱 */
  swordLook(dis: number, heat: number) { this.swordUni.uDissolve.value = dis; this.swordUni.uBurn.value = heat; this.swordUni.uGlow.value = 5 + heat * 9; this.swordUni.uRim.value.setRGB(0.55, 0.62, 0.75); }

  update(dt: number, cam: THREE.PerspectiveCamera, real: number) {
    this.t += dt; const fin = this.post.final.uniforms;
    if (this.warm) { this.warm = false; for (const o of this.group.children) if (o instanceof THREE.Mesh && (o.material === this.mat || o.material === this.swordMat)) o.visible = false; }
    // 光帶
    for (let i = this.trails.length - 1; i >= 0; i--) {
      const o = this.trails[i]!; o.t += dt; if (o.t >= o.life) { this.trails.splice(i, 1); continue; } const k = 1 - o.t / o.life;
      if (o.a && o.b) { o.next -= dt; if (o.next <= 0) { o.next = o.jit * rand(0.7, 1.5); o.p = this.zig(o.a, o.b, o.amp, o.a.distanceTo(o.b) > 30 ? 5 : 4); o.subs = []; for (let f = 0; f < o.fork; f++) { const j = Math.floor(rand(0.1, 0.85) * (o.p.length / 3 - 1)) * 3, L = o.a.distanceTo(o.b) * rand(0.12, 0.3); _a.set(o.p[j]!, o.p[j + 1]!, o.p[j + 2]!); _b.subVectors(o.b, o.a).normalize().multiplyScalar(L).add(_c.set(rand(-L, L), rand(-L, L) * 0.5, rand(-L, L)).multiplyScalar(0.7)).add(_a); o.subs.push(this.zig(_a, _b, 0.18, 3)); } } }
      const fl = o.jit ? k * rand(0.65, 1.15) : k * k, draw = (p: number[], w: number, h: number, taper: boolean) => { const n = p.length / 3 - 1; for (let j = 0; j < n; j++) { const q = j * 3, a = taper ? 1 - j / n : 1, b = taper ? 1 - (j + 1) / n : 1; this.line(p[q]!, p[q + 1]!, p[q + 2]!, p[q + 3]!, p[q + 4]!, p[q + 5]!, w * a, w * b, o.c, h * fl); } };
      draw(o.p, o.w * (o.jit ? 1 : 0.25 + 0.75 * k), o.hdr, false); for (const s of o.subs) draw(s, o.w * 0.5, o.hdr * 0.55, true);
    }
    this.seg.instanceCount = this.n; for (const a of [this.A, this.B, this.C]) { a.clearUpdateRanges(); a.addUpdateRange(0, this.n * 4); a.needsUpdate = true; } this.n = 0;
    for (const o of this.domes) { o.t += dt; const k = Math.min(1, o.t / o.life); o.m.visible = k < 1; o.m.scale.setScalar(o.s * (1 - (1 - k) ** 2.6) + 0.01); const u = (o.m.material as THREE.ShaderMaterial).uniforms; u.k!.value = k; }
    for (const o of this.cracks) { o.t += dt; const u = (o.m.material as THREE.ShaderMaterial).uniforms; o.m.visible = o.t < o.life; u.k!.value = Math.min(1, o.t / o.life); u.a!.value = o.t; }
    while (this.pm.length < this.pillars.length * 2) this.pillarMesh(); this.pm.forEach((m, i) => { const p = this.pillars[i >> 1]; m.visible = !!p && p.k > 0.01; if (!p) return; m.position.copy(p.p); const r = p.r * (i % 2 ? 2.6 : 1) * (0.94 + 0.06 * Math.sin(this.t * 47)); m.scale.set(r, 320, r); const u = (m.material as THREE.ShaderMaterial).uniforms; u.k!.value = p.k; u.t!.value = this.t; });
    if (this.bh) { const h = this.hole, b = this.bh; for (const m of [b.ball, b.disc, b.ring]) { m.visible = !!h; if (h) m.position.copy(h.p); } if (h) { b.ball.scale.setScalar(h.r); b.disc.scale.setScalar(h.r * 4.6); b.ring.scale.setScalar(h.r * 2.12); b.ring.quaternion.copy(cam.quaternion); for (const m of [b.disc, b.ring]) { const u = (m.material as THREE.ShaderMaterial).uniforms; u.t!.value = this.t; u.k!.value = 1; } } }
    if (this.sh) { const s = this.shield; this.sh.visible = !!s; if (s) { this.sh.position.copy(s.p); this.sh.scale.setScalar(s.r); const u = (this.sh.material as THREE.ShaderMaterial).uniforms; u.k!.value = s.k; u.t!.value = this.t; } for (const h of this.hits) h.w = Math.min(9, h.w + dt); }
    for (let i = this.ghosts.length - 1; i >= 0; i--) { const o = this.ghosts[i]!; o.t += dt; o.m.uniforms.k!.value = Math.max(0, 1 - o.t / o.life); if (o.t >= o.life) { o.g.removeFromParent(); o.m.dispose(); this.ghosts.splice(i, 1); } }
    // 後製：世界壓暗、震波與重力透鏡的光線折射
    this.dimT -= real; this.dimL += ((this.dimT > 0 ? this.dimV : 0) - this.dimL) * (1 - Math.exp(-7 * real)); this.pulse *= Math.exp(-11 * real); fin.dim!.value = this.dimL * (1 - this.pulse * 0.75); fin.asp!.value = cam.aspect; const f = 0.5 / Math.tan((cam.fov * Math.PI) / 360);
    const put = (u: THREE.Vector4, p: THREE.Vector3, r: number, amp: number) => { const d = p.distanceTo(cam.position); _a.copy(p).project(cam); if (_a.z > 1) u.set(0, 0, 0, 0); else u.set(_a.x * 0.5 + 0.5, _a.y * 0.5 + 0.5, (r / Math.max(d, 1)) * f, amp); };
    const W = fin.wv!.value as THREE.Vector4[]; for (let i = 0; i < 2; i++) { const o = this.waves[i]; if (!o) { W[i]!.set(0, 0, 0, 0); continue; } o.t += dt; const k = clamp(o.t / o.life, 0, 1); put(W[i]!, o.p, o.r * (1 - (1 - k) ** 2), o.amp * (1 - k) ** 1.5 * Math.min(1, k * 5)); } this.waves = this.waves.filter((o) => o.t < o.life);
    if (this.hole) put(fin.lens!.value as THREE.Vector4, this.hole.p, this.hole.r, 1); else (fin.lens!.value as THREE.Vector4).set(0, 0, 0, 0);
  }
  dispose() { const u = this.post.final.uniforms; u.dim!.value = 0; (u.lens!.value as THREE.Vector4).set(0, 0, 0, 0); for (const w of u.wv!.value as THREE.Vector4[]) w.set(0, 0, 0, 0); this.group.removeFromParent(); for (const g of new Set(this.geos)) g.dispose(); for (const m of this.mats) m.dispose(); for (const o of this.ghosts) o.m.dispose(); this.mat.dispose(); this.swordMat.dispose(); }
}
/** 由方向向量求朝向（模型正面為 +Z） */
export const face = (m: THREE.Object3D, d: THREE.Vector3) => m.quaternion.copy(_q.setFromUnitVectors(_c.set(0, 0, 1), _b.copy(d).normalize())); void UP;
