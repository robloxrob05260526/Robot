import * as THREE from 'three';
import { rand } from '../core/math';
import { fxAtlas } from '../render/textures';

const V = THREE.Vector3;
export const enum F { Glow = 0, Smoke = 1, Spark = 2, Star = 3 }
interface Spawn { x: number; y: number; z: number; vx?: number; vy?: number; vz?: number; s0: number; s1?: number; life: number; color: number | THREE.Color; a?: number; hdr?: number; f?: F; add?: boolean; drag?: number; g?: number; stretch?: number; spin?: number; rot?: number }

const STRIDE = 22; // x y z vx vy vz life max s0 s1 r g b a frame add drag g stretch rot spin -
const _c = new THREE.Color();

/** 粒子、曳光彈、光束、衝擊波、斬擊、焦痕、碎片——全部以 instancing 繪製 */
export class Fx {
  private N: number; private d: Float32Array; private n = 0; private geo = new THREE.InstancedBufferGeometry();
  private aPos: THREE.InstancedBufferAttribute; private aCol: THREE.InstancedBufferAttribute; private aVel: THREE.InstancedBufferAttribute; private aMisc: THREE.InstancedBufferAttribute;
  group = new THREE.Group();
  private beams: { m: THREE.Mesh; t: number; life: number; w: number }[] = []; private rings: { m: THREE.Mesh; t: number; life: number; r: number; flat: boolean }[] = []; private arcs: { m: THREE.Mesh; t: number; life: number }[] = [];
  private lights: { l: THREE.PointLight; t: number; life: number; i: number }[] = []; private li = 0;
  bullets: THREE.InstancedMesh; missiles: THREE.InstancedMesh; bn = 0; mn = 0;
  private debris: THREE.InstancedMesh; private deb: { p: THREE.Vector3; v: THREE.Vector3; r: THREE.Euler; w: THREE.Vector3; s: number; t: number }[] = []; private decals: THREE.InstancedMesh; private di = 0; private dAge: THREE.InstancedBufferAttribute;
  private tele: { m: THREE.Mesh; t: number; life: number }[] = [];
  private beamGeo = new THREE.CylinderGeometry(1, 1, 1, 14, 1, true).rotateX(Math.PI / 2).translate(0, 0, 0.5); private M = new THREE.Matrix4(); private Q = new THREE.Quaternion();
  time = 0;

  constructor(private scene: THREE.Scene, private q: number, lights: number, dust: number) {
    this.N = Math.floor(2600 * Math.max(0.6, q)); this.d = new Float32Array(this.N * STRIDE);
    const pg = new THREE.PlaneGeometry(1, 1), I = (k: number) => { const a = new THREE.InstancedBufferAttribute(new Float32Array(this.N * k), k); a.setUsage(THREE.DynamicDrawUsage); return a; };
    this.geo.index = pg.index; this.geo.setAttribute('position', pg.attributes.position!); this.geo.setAttribute('uv', pg.attributes.uv!);
    this.geo.setAttribute('iPos', (this.aPos = I(4))); this.geo.setAttribute('iCol', (this.aCol = I(4))); this.geo.setAttribute('iVel', (this.aVel = I(4))); this.geo.setAttribute('iMisc', (this.aMisc = I(3)));
    const m = new THREE.Mesh(this.geo, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, uniforms: { map: { value: fxAtlas() }, amb: { value: new THREE.Color(dust).multiplyScalar(0.7) } },
      vertexShader: `attribute vec4 iPos, iCol, iVel; attribute vec3 iMisc; varying vec2 u; varying vec4 c; varying float ad, sm; varying vec2 q;
        void main(){ vec4 m = viewMatrix * vec4(iPos.xyz, 1.); vec2 p = position.xy; q = p;
          if (iVel.w > 0.) { vec3 v = (viewMatrix * vec4(iVel.xyz, 0.)).xyz; float L = length(v.xy); vec2 a = L > .001 ? v.xy / L : vec2(1.,0.); float k = iPos.w * (1. + iVel.w * min(L, 90.) * .03); m.xy += a*p.x*k + vec2(-a.y,a.x)*p.y*iPos.w; }
          else { float s = sin(iMisc.z), o = cos(iMisc.z); m.xy += mat2(o,s,-s,o)*p*iPos.w; }
          float f = iMisc.x; u = (uv*.984+.008)*.5 + vec2(mod(f,2.), 1.-floor(f/2.))*.5; c = iCol; ad = iMisc.y; sm = step(.5,f)*step(f,1.5); gl_Position = projectionMatrix * m; }`,
      fragmentShader: `uniform sampler2D map; uniform vec3 amb; varying vec2 u, q; varying vec4 c; varying float ad, sm; void main(){ float t = texture2D(map,u).a; float a = t*c.a; vec3 col = c.rgb * mix(1., .55 + q.y*.9, sm*(1.-ad)); gl_FragColor = vec4(col*a, a*(1.-ad)); }` }));
    m.frustumCulled = false; m.renderOrder = 8; this.group.add(m);
    // 曳光彈與飛彈
    const bg = new THREE.OctahedronGeometry(0.5, 0); this.bullets = new THREE.InstancedMesh(bg, new THREE.MeshBasicMaterial({ color: 0xffffff }), 420); this.bullets.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(420 * 3), 3);
    const mg = new THREE.CylinderGeometry(0.05, 0.2, 1.5, 8).rotateX(Math.PI / 2); this.missiles = new THREE.InstancedMesh(mg, new THREE.MeshStandardMaterial({ color: 0xd0d4d8, roughness: 0.4, metalness: 0.5 }), 90);
    const dg = new THREE.TetrahedronGeometry(0.7, 1); this.debris = new THREE.InstancedMesh(dg, new THREE.MeshStandardMaterial({ color: 0x4a4f57, roughness: 0.6, metalness: 0.6 }), 70); this.debris.castShadow = true;
    for (const o of [this.bullets, this.missiles, this.debris]) { o.frustumCulled = false; o.count = 0; o.instanceMatrix.setUsage(THREE.DynamicDrawUsage); this.group.add(o); }
    const qg = new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2); this.dAge = new THREE.InstancedBufferAttribute(new Float32Array(48).fill(-99), 1); qg.setAttribute('age', this.dAge);
    this.decals = new THREE.InstancedMesh(qg, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, uniforms: { t: { value: 0 } }, vertexShader: 'attribute float age; varying vec2 u; varying float a; uniform float t; void main(){ u=uv-.5; a=t-age; gl_Position=projectionMatrix*modelViewMatrix*instanceMatrix*vec4(position,1.); }', fragmentShader: 'varying vec2 u; varying float a; void main(){ float d=length(u)*2.; float an=atan(u.y,u.x); float e=d*(1.+.16*sin(an*7.)+.1*sin(an*13.+2.)); float k=smoothstep(1.,.25,e)*smoothstep(26.,18.,a); vec3 h=vec3(3.2,.7,.12)*smoothstep(.55,.1,e)*exp(-a*1.5); gl_FragColor=vec4(vec3(.015)+h,k*.8); }' }), 48);
    this.decals.frustumCulled = false; this.decals.count = 48; for (let i = 0; i < 48; i++) this.decals.setMatrixAt(i, this.M.makeScale(0, 0, 0)); this.group.add(this.decals);
    for (let i = 0; i < lights; i++) { const l = new THREE.PointLight(0xffaa66, 0, 60, 1.6); this.group.add(l); this.lights.push({ l, t: 1, life: 1, i: 0 }); }
    scene.add(this.group);
  }

  p(o: Spawn) {
    let i = this.n; if (i >= this.N) i = Math.floor(Math.random() * this.N); else this.n++;
    const d = this.d, k = i * STRIDE, c = typeof o.color === 'number' ? _c.setHex(o.color) : _c.copy(o.color), h = o.hdr ?? 1;
    d.set([o.x, o.y, o.z, o.vx ?? 0, o.vy ?? 0, o.vz ?? 0, 0, o.life, o.s0, o.s1 ?? o.s0, c.r * h, c.g * h, c.b * h, o.a ?? 1, o.f ?? F.Glow, o.add === false ? 0 : 1, o.drag ?? 0, o.g ?? 0, o.stretch ?? 0, o.rot ?? Math.random() * 6.28, o.spin ?? 0, 0], k);
  }
  light(x: number, y: number, z: number, color: number, i: number, life: number, dist = 60) {
    if (!this.lights.length) return; const L = this.lights[this.li++ % this.lights.length]!; L.l.color.setHex(color); L.l.position.set(x, y, z); L.l.distance = dist; L.t = 0; L.life = life; L.i = i;
  }
  sparks(p: THREE.Vector3, n: number, color: number, sp = 24, dir?: THREE.Vector3, size = 0.34) {
    n = Math.ceil(n * this.q); for (let i = 0; i < n; i++) { const v = _v.set(rand(-1, 1), rand(-0.6, 1), rand(-1, 1)).normalize().multiplyScalar(sp * rand(0.3, 1)); if (dir) v.addScaledVector(dir, sp * 0.6); this.p({ x: p.x, y: p.y, z: p.z, vx: v.x, vy: v.y, vz: v.z, s0: size, s1: 0.04, life: rand(0.2, 0.65), color, hdr: 5, f: F.Spark, stretch: 1, g: 34, drag: 1.6 }); }
  }
  muzzle(p: THREE.Vector3, d: THREE.Vector3, color: number, s = 1) {
    this.p({ x: p.x, y: p.y, z: p.z, s0: 2.6 * s, s1: 1.2 * s, life: 0.07, color, hdr: 5, f: F.Star }); this.p({ x: p.x + d.x * s, y: p.y + d.y * s, z: p.z + d.z * s, vx: d.x * 26, vy: d.y * 26, vz: d.z * 26, s0: 1.3 * s, s1: 0.4, life: 0.09, color, hdr: 6, f: F.Spark, stretch: 1.6 });
    if (Math.random() < 0.6) this.p({ x: p.x, y: p.y, z: p.z, vx: d.x * 6 + rand(-1, 1), vy: rand(0.5, 2), vz: d.z * 6 + rand(-1, 1), s0: 0.8 * s, s1: 2.4 * s, life: 0.5, color: 0x8a8f98, a: 0.16, f: F.Smoke, add: false, drag: 3 });
    this.light(p.x, p.y, p.z, color, 160 * s, 0.07, 34);
  }
  hit(p: THREE.Vector3, color: number, s = 1) { this.p({ x: p.x, y: p.y, z: p.z, s0: 2.2 * s, s1: 0.8 * s, life: 0.1, color, hdr: 5, f: F.Star }); this.sparks(p, 6 * s, color, 20 * Math.sqrt(s)); }
  explode(p: THREE.Vector3, s = 1, color = 0xff8a3c) {
    const q = this.q; this.light(p.x, p.y + 1, p.z, color, 900 * s, 0.42, 40 + 26 * s); this.p({ x: p.x, y: p.y, z: p.z, s0: 9 * s, s1: 15 * s, life: 0.13, color: 0xfff0d8, hdr: 5 }); this.p({ x: p.x, y: p.y, z: p.z, s0: 13 * s, s1: 5 * s, life: 0.3, color, hdr: 3.4, f: F.Star });
    for (let i = 0; i < 15 * q; i++) { const v = _v.set(rand(-1, 1), rand(-0.3, 1), rand(-1, 1)).normalize().multiplyScalar(rand(4, 15) * Math.sqrt(s)); this.p({ x: p.x, y: p.y, z: p.z, vx: v.x, vy: v.y, vz: v.z, s0: rand(2, 3.4) * s, s1: rand(4, 6.4) * s, life: rand(0.25, 0.6), color: Math.random() < 0.5 ? color : 0xffc070, hdr: 2.1, a: 0.85, f: F.Smoke, drag: 3.4, spin: rand(-2, 2) }); }
    for (let i = 0; i < 12 * q; i++) { const v = _v.set(rand(-1, 1), rand(0, 1), rand(-1, 1)).normalize().multiplyScalar(rand(3, 11) * Math.sqrt(s)); this.p({ x: p.x, y: p.y, z: p.z, vx: v.x, vy: v.y + 2, vz: v.z, s0: rand(2, 3) * s, s1: rand(6, 10) * s, life: rand(0.9, 2.1), color: 0x2a2826, a: 0.5, f: F.Smoke, add: false, drag: 2.2, g: -1.5, spin: rand(-0.8, 0.8) }); }
    this.sparks(p, 20 * s, 0xffb060, 42 * Math.sqrt(s), undefined, 0.45); this.ring(p, 9 * s, 0.38, color, false); if (p.y < 3 * s + 1) { this.scorch(p.x, p.z, 4.6 * s); this.ring(_v.set(p.x, 0.3, p.z), 13 * s, 0.5, 0xffd8a8, true); }
  }
  dust(x: number, y: number, z: number, n: number, color: number, s = 1, sp = 7) { for (let i = 0; i < n * this.q; i++) { const t = rand(6.28), v = rand(0.4, 1) * sp; this.p({ x: x + Math.cos(t) * s, y: y + 0.4, z: z + Math.sin(t) * s, vx: Math.cos(t) * v, vy: rand(0.4, 2.4), vz: Math.sin(t) * v, s0: 1.4 * s, s1: 4.4 * s, life: rand(0.5, 1.2), color, a: 0.24, f: F.Smoke, add: false, drag: 2.6, spin: rand(-1, 1) }); } }
  wreck(p: THREE.Vector3, n: number, s = 1) { for (let i = 0; i < n * this.q; i++) { if (this.deb.length >= 70) this.deb.shift(); this.deb.push({ p: p.clone().add(new V(rand(-1, 1), rand(-1, 2), rand(-1, 1)).multiplyScalar(s)), v: new V(rand(-1, 1), rand(0.4, 1.3), rand(-1, 1)).multiplyScalar(rand(8, 22)), r: new THREE.Euler(rand(6), rand(6), rand(6)), w: new V(rand(-9, 9), rand(-9, 9), rand(-9, 9)), s: rand(0.4, 1.4) * s, t: 0 }); } }
  scorch(x: number, z: number, r: number) { const i = this.di++ % 48; this.decals.setMatrixAt(i, this.M.compose(_v.set(x, 0.06 + (i % 9) * 0.006, z), this.Q.setFromAxisAngle(_y, rand(6)), _w.set(r, 1, r))); this.decals.instanceMatrix.needsUpdate = true; this.dAge.setX(i, this.time); this.dAge.needsUpdate = true; }
  private pool<T extends { m: THREE.Mesh; t: number; life: number }>(list: T[], make: () => T): T { let o = list.find((x) => x.t >= x.life); if (!o) { o = make(); this.group.add(o.m); list.push(o); } o.t = 0; o.m.visible = true; return o; }
  /** 貫穿光束 */
  beam(a: THREE.Vector3, b: THREE.Vector3, color: number, w: number, life: number) {
    const o = this.pool(this.beams, () => ({ m: new THREE.Mesh(this.beamGeo, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, uniforms: { c: { value: new THREE.Color() }, k: { value: 1 }, t: { value: 0 } }, vertexShader: 'varying vec3 n,v; varying float z; void main(){ vec4 m=modelViewMatrix*vec4(position,1.); v=-m.xyz; n=normalMatrix*normal; z=position.z; gl_Position=projectionMatrix*m; }', fragmentShader: 'uniform vec3 c; uniform float k,t; varying vec3 n,v; varying float z; void main(){ float e=abs(dot(normalize(n),normalize(v))); float f=.8+.2*sin(z*90.-t*60.); gl_FragColor=vec4((c*2.6*pow(e,1.5)*f + vec3(5.)*pow(e,6.))*k,1.); }' })), t: 0, life: 1, w: 1 }));
    o.life = life; o.w = w; o.m.position.copy(a); o.m.lookAt(b); o.m.scale.set(w, w, a.distanceTo(b)); const u = (o.m.material as THREE.ShaderMaterial).uniforms; u.c!.value.setHex(color); u.k!.value = 1; o.m.frustumCulled = false; return o;
  }
  ring(p: THREE.Vector3, r: number, life: number, color: number, flat: boolean) {
    const o = this.pool(this.rings, () => ({ m: new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { c: { value: new THREE.Color() }, k: { value: 0 } }, vertexShader: 'varying vec2 u; void main(){ u=uv*2.-1.; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform vec3 c; uniform float k; varying vec2 u; void main(){ float d=length(u); float w=mix(.35,.05,k); float a=smoothstep(1.,1.-w*.35,d)*smoothstep(1.-w*2.2,1.-w*.35,d); gl_FragColor=vec4(c*2.6*a*(1.-k),1.); }' })), t: 0, life: 1, r: 1, flat: false }));
    o.life = life; o.r = r; o.flat = flat; o.m.position.copy(p); if (flat) { o.m.quaternion.setFromAxisAngle(_x, -Math.PI / 2); } (o.m.material as THREE.ShaderMaterial).uniforms.c!.value.setHex(color); o.m.scale.setScalar(0.01);
  }
  /** 斬擊弧光 */
  slash(p: THREE.Vector3, yaw: number, tilt: number, r: number, color: number, life = 0.26) {
    const o = this.pool(this.arcs, () => ({ m: new THREE.Mesh(new THREE.RingGeometry(0.42, 1, 40, 4, 0, Math.PI * 1.15), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { c: { value: new THREE.Color() }, k: { value: 0 } }, vertexShader: 'varying vec2 q; void main(){ q=position.xy; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform vec3 c; uniform float k; varying vec2 q; void main(){ float d=length(q), a=atan(q.y,q.x); if(a<-.6) a+=6.2832; float s=a/3.61; float head=smoothstep(k*1.9-.75,k*1.9,s)*step(s,k*1.9); float rr=smoothstep(.42,.97,d)*smoothstep(1.,.985,d); float e=pow(smoothstep(.72,.985,d),3.); float f=head*rr*(1.-k*k); gl_FragColor=vec4((c*3.2+vec3(5.)*e)*f,1.); }' })), t: 0, life: 1 }));
    o.life = life; o.m.position.copy(p); o.m.rotation.set(-Math.PI / 2, 0, 0); o.m.quaternion.setFromEuler(new THREE.Euler(0, yaw + Math.PI, 0)).multiply(_q2.setFromEuler(new THREE.Euler(0, 0, tilt))).multiply(_q3.setFromEuler(new THREE.Euler(-Math.PI / 2, 0, 0))); o.m.scale.setScalar(r); (o.m.material as THREE.ShaderMaterial).uniforms.c!.value.setHex(color);
  }
  /** 地面攻擊預警圈 */
  telegraph(x: number, z: number, r: number, life: number, color = 0xff3a28) {
    const o = this.pool(this.tele, () => ({ m: new THREE.Mesh(new THREE.PlaneGeometry(2, 2).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -4, uniforms: { c: { value: new THREE.Color() }, k: { value: 0 } }, vertexShader: 'varying vec2 u; void main(){ u=uv*2.-1.; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: 'uniform vec3 c; uniform float k; varying vec2 u; void main(){ float d=length(u), a=atan(u.y,u.x); float o=smoothstep(1.,.985,d)*smoothstep(.93,.95,d); float f=step(d,k)*.22*(.6+.4*d); float t=smoothstep(.86,.84,d)*smoothstep(.78,.8,d)*step(.5,fract(a*3.8197+k*.8)); gl_FragColor=vec4(c*(o*1.8+f+t*.9)*step(d,1.),1.); }' })), t: 0, life: 1 }));
    o.life = life; o.m.position.set(x, 0.14, z); o.m.scale.set(r, 1, r); (o.m.material as THREE.ShaderMaterial).uniforms.c!.value.setHex(color);
  }
  bullet(p: THREE.Vector3, v: THREE.Vector3, color: number, w: number, len: number) {
    if (this.bn >= 420) return; const L = v.length() || 1; this.Q.setFromUnitVectors(_z, _v.copy(v).divideScalar(L)); this.bullets.setMatrixAt(this.bn, this.M.compose(p, this.Q, _w.set(w, w, len))); this.bullets.setColorAt(this.bn++, _c.setHex(color).multiplyScalar(6).addScalar(0.8));
  }
  missile(p: THREE.Vector3, v: THREE.Vector3, s = 1) { if (this.mn >= 90) return; this.Q.setFromUnitVectors(_z, _v.copy(v).normalize()); this.missiles.setMatrixAt(this.mn++, this.M.compose(p, this.Q, _w.setScalar(s))); }
  begin() { this.bn = this.mn = 0; }

  update(dt: number, cam: THREE.Camera) {
    this.time += dt; const d = this.d, P = this.aPos.array as Float32Array, C = this.aCol.array as Float32Array, W = this.aVel.array as Float32Array, X = this.aMisc.array as Float32Array;
    for (let i = 0; i < this.n; i++) {
      let k = i * STRIDE; d[k + 6]! += dt; if (d[k + 6]! >= d[k + 7]!) { this.n--; if (i < this.n) d.copyWithin(k, this.n * STRIDE, (this.n + 1) * STRIDE); i--; continue; }
      const dr = Math.max(0, 1 - d[k + 16]! * dt); d[k + 3]! *= dr; d[k + 4] = d[k + 4]! * dr - d[k + 17]! * dt; d[k + 5]! *= dr; d[k]! += d[k + 3]! * dt; d[k + 1]! += d[k + 4]! * dt; d[k + 2]! += d[k + 5]! * dt; if (d[k + 1]! < 0.1 && d[k + 17]! > 0) { d[k + 1] = 0.1; d[k + 4]! *= -0.4; } d[k + 19]! += d[k + 20]! * dt;
      const t = d[k + 6]! / d[k + 7]!, e = 1 - (1 - t) * (1 - t), a = d[k + 13]! * (t < 0.1 && d[k + 15] === 0 ? t * 10 : 1) * (1 - t) ** (d[k + 14] === F.Smoke ? 1.3 : 0.8), j = i * 4;
      P[j] = d[k]!; P[j + 1] = d[k + 1]!; P[j + 2] = d[k + 2]!; P[j + 3] = d[k + 8]! + (d[k + 9]! - d[k + 8]!) * e; C[j] = d[k + 10]!; C[j + 1] = d[k + 11]!; C[j + 2] = d[k + 12]!; C[j + 3] = a; W[j] = d[k + 3]!; W[j + 1] = d[k + 4]!; W[j + 2] = d[k + 5]!; W[j + 3] = d[k + 18]!; X[i * 3] = d[k + 14]!; X[i * 3 + 1] = d[k + 15]!; X[i * 3 + 2] = d[k + 19]!;
    }
    this.geo.instanceCount = this.n; for (const a of [this.aPos, this.aCol, this.aVel, this.aMisc]) { a.clearUpdateRanges(); a.addUpdateRange(0, this.n * a.itemSize); a.needsUpdate = true; }
    this.bullets.count = this.bn; this.bullets.instanceMatrix.needsUpdate = true; this.bullets.instanceColor!.needsUpdate = true; this.missiles.count = this.mn; this.missiles.instanceMatrix.needsUpdate = true;
    for (const b of this.beams) { if (b.t >= b.life) { b.m.visible = false; continue; } b.t += dt; const k = Math.max(0, 1 - b.t / b.life), u = (b.m.material as THREE.ShaderMaterial).uniforms; u.k!.value = Math.min(1, k * 1.6); u.t!.value = this.time; b.m.scale.x = b.m.scale.y = b.w * (0.35 + 0.65 * k); }
    for (const r of this.rings) { if (r.t >= r.life) { r.m.visible = false; continue; } r.t += dt; const k = Math.min(1, r.t / r.life); (r.m.material as THREE.ShaderMaterial).uniforms.k!.value = k; r.m.scale.setScalar(r.r * (1 - (1 - k) ** 3) + 0.01); if (!r.flat) r.m.quaternion.copy(cam.quaternion); }
    for (const l of [this.arcs, this.tele]) for (const o of l) { if (o.t >= o.life) { o.m.visible = false; continue; } o.t += dt; (o.m.material as THREE.ShaderMaterial).uniforms.k!.value = Math.min(1, o.t / o.life); }
    for (const L of this.lights) { L.t += dt; L.l.intensity = L.t < L.life ? L.i * (1 - L.t / L.life) : 0; }
    (this.decals.material as THREE.ShaderMaterial).uniforms.t!.value = this.time;
    for (let i = this.deb.length - 1; i >= 0; i--) { const o = this.deb[i]!; o.t += dt; if (o.t > 5) { this.deb.splice(i, 1); continue; } o.v.y -= 30 * dt; o.p.addScaledVector(o.v, dt); if (o.p.y < 0.3) { o.p.y = 0.3; o.v.y *= -0.35; o.v.x *= 0.7; o.v.z *= 0.7; o.w.multiplyScalar(0.6); } else if (o.t < 1.2 && Math.random() < dt * 14) this.p({ x: o.p.x, y: o.p.y, z: o.p.z, s0: 0.7, s1: 1.8, life: 0.6, color: 0x302c2a, a: 0.35, f: F.Smoke, add: false }); o.r.x += o.w.x * dt; o.r.y += o.w.y * dt; }
    this.debris.count = this.deb.length; this.deb.forEach((o, i) => this.debris.setMatrixAt(i, this.M.compose(o.p, this.Q.setFromEuler(o.r), _w.setScalar(o.s * (o.t > 4 ? 5 - o.t : 1))))); this.debris.instanceMatrix.needsUpdate = true;
  }
  dispose() { this.scene.remove(this.group); this.group.traverse((o) => { if (o instanceof THREE.Mesh) { o.geometry.dispose(); (o.material as THREE.Material).dispose(); } }); }
}
const _v = new V(), _w = new V(), _x = new V(1, 0, 0), _y = new V(0, 1, 0), _z = new V(0, 0, 1), _q2 = new THREE.Quaternion(), _q3 = new THREE.Quaternion();
