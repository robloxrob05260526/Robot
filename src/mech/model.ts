import * as THREE from 'three';
import type { Paint, Series } from '../data/parts';
import { clamp, damp, lerp, smooth } from '../core/math';
import { mechMaterial, mechUniforms, type MechUniforms } from '../render/materials';
import { Kit } from './kit';
import * as P from './parts';

export interface MechSpec {
  head: Series; core: Series; arms: Series; legs: Series; booster: Series;
  right: string; left: string; shoulder: string; paint: Paint; eye?: number; bladeColor?: number;
}
export interface Pose {
  fwd: number; side: number;           // 本地水平速度（公尺／秒）
  vy: number; grounded: boolean; boost: number; pitch: number;
  aimR: number; aimL: number; stagger: number; guard: number;
  melee: { stage: number; t: number; last: boolean } | null;
}
export const restPose = (): Pose => ({ fwd: 0, side: 0, vy: 0, grounded: true, boost: 0, pitch: 0, aimR: 0, aimL: 0, stagger: 0, guard: 0, melee: null });

const HIP = 4.95, THIGH = 2.15, SHIN = 2.35, ANKLE = 0.5, HX = 0.92;
const DOWN = new THREE.Vector3(0, -1, 0), XAX = new THREE.Vector3(1, 0, 0);
const JET_GEO = (() => {
  const g = new THREE.CylinderGeometry(0.3, 0.02, 2.4, 12, 6, true); g.translate(0, -1.25, 0); return g;
})();
/** 推進焰：根部藍白、尾端轉為透明橙色並帶擾動與激波亮節 */
export const jetMaterial = () => new THREE.ShaderMaterial({
  transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  uniforms: { p: { value: 0 }, t: { value: 0 } },
  vertexShader: `uniform float p, t; varying float v, id; varying vec3 vn, vv;
    void main(){ v = uv.y; id = float(gl_InstanceID); vec3 q = position; float f = .9 + .1*sin(t*83. + id*2.3) ; q.y *= (.1 + p*1.15) * f; float w = (1.-v); q.x += sin(t*47. + w*9. + id)*.05*w*p; q.z += cos(t*53. + w*8. + id)*.05*w*p; q.xz *= .7 + p*.2;
      vec4 m = modelViewMatrix * instanceMatrix * vec4(q,1.); vv = -m.xyz; vn = normalMatrix * mat3(instanceMatrix) * normal; gl_Position = projectionMatrix * m; }`,
  fragmentShader: `uniform float p, t; varying float v, id; varying vec3 vn, vv;
    void main(){ float e = abs(dot(normalize(vn), normalize(vv))), w = 1. - v; float a = pow(v, 1.4) * pow(e, 2.2) * smoothstep(.04, .2, p);
      float knot = .75 + .5*pow(.5+.5*cos(w*34.), 4.)*smoothstep(.75,.0,w); vec3 c = mix(vec3(.9,.34,.1), vec3(.62,.78,1.), smoothstep(.45, .85, v)); c = mix(c, vec3(1.,.95,.88)*1.8, pow(v, 7.)*e);
      gl_FragColor = vec4(c*a*knot*(.5+p*1.5), 1.); }`,
});

interface Leg { thigh: THREE.Group; shin: THREE.Group; foot: THREE.Group; pos: THREE.Vector3; down: boolean; side: number }
interface Arm { root: THREE.Group; pad: THREE.Group; upper: THREE.Group; fore: THREE.Group; hand: THREE.Group; kick: number; side: number }

/** 程序化骨架機體：腿部 IK 步行、噴射姿態、瞄準、後座力、近戰連段 */
export class MechModel {
  root = new THREE.Group();
  hips = new THREE.Group(); torso = new THREE.Group(); headG = new THREE.Group();
  legs: Leg[] = []; arms: Arm[] = [];
  uni: MechUniforms = mechUniforms();
  mat: THREE.MeshStandardMaterial;
  muzzleR = new THREE.Object3D(); muzzleL = new THREE.Object3D(); podR = new THREE.Object3D(); podL = new THREE.Object3D();
  jets: THREE.InstancedMesh; jetMat: THREE.ShaderMaterial; blade: THREE.Mesh | null = null;
  onStep: ((side: number) => void) | null = null;
  private phase = Math.random(); private bob = 0; private bobV = 0; private lean = { x: 0, z: 0 }; private twist = 0; private hipY = 0;
  private air = 0; private bst = 0; private wasGround = true; private t = Math.random() * 10; private aim = [0, 0]; private geos: THREE.BufferGeometry[] = [];
  private mel = 0; private pitch = 0; private stag = 0; private guard = 0;
  reverse: boolean; bladeOn = 0;

  constructor(public spec: MechSpec, public scale = 1) {
    const u = this.uni; this.mat = mechMaterial(u);
    const mesh = (parent: THREE.Object3D, fn: (k: Kit) => void) => {
      const k = new Kit(spec.paint, spec.eye); fn(k); if (k.empty) return null;
      const g = k.build(); this.geos.push(g);
      const m = new THREE.Mesh(g, this.mat); m.castShadow = true; m.receiveShadow = true; parent.add(m); return m;
    };
    this.reverse = spec.legs === 'yaksha';
    this.root.add(this.hips); this.hips.position.y = HIP; this.hips.add(this.torso); this.torso.position.y = 0.02;
    mesh(this.hips, (k) => P.pelvis(k, spec.legs));
    let jets: P.Jet[] = [];
    let pod: [number, number, number] = [0, 0, 0];
    const padY = spec.core === 'bastion' ? 2.62 : 2.42;
    mesh(this.torso, (k) => {
      P.core(k, spec.core); k.at(0, 1.6, -0.75, () => { jets = P.booster(k, spec.booster); });
      if (spec.shoulder) for (const s of [-1, 1]) k.at(s * 1.12, padY, -0.75, () => { pod = P.weapon(k, spec.shoulder).muzzle; }, [0, 0, 0], [s, 1, 1]);
    });
    this.podR.position.set(-1.12 + -pod[0], padY + pod[1], -0.75 + pod[2]); this.podL.position.set(1.12 + pod[0], padY + pod[1], -0.75 + pod[2]);
    this.torso.add(this.podR, this.podL);
    this.headG.position.set(0, spec.core === 'bastion' ? 2.5 : 2.62, 0.08); this.torso.add(this.headG); mesh(this.headG, (k) => P.head(k, spec.head));
    const mirror = (s: number, k: Kit, fn: () => void) => k.at(0, 0, 0, fn, [0, 0, 0], [-s, 1, 1]); // 右側 s=-1 為原始造型
    for (const s of [-1, 1]) {
      const root = new THREE.Group(), pad = new THREE.Group(), upper = new THREE.Group(), fore = new THREE.Group(), hand = new THREE.Group();
      root.position.set(s * (spec.core === 'bastion' ? 1.95 : 1.62), 1.95, 0); upper.rotation.order = 'YXZ';
      upper.position.x = s * 0.28; root.add(pad, upper); upper.add(fore); fore.position.y = -1.5; fore.add(hand); hand.position.set(0, -1.75, 0.08); hand.rotation.x = Math.PI / 2;
      mesh(pad, (k) => mirror(s, k, () => P.shoulder(k, spec.arms))); mesh(upper, (k) => mirror(s, k, () => P.upperArm(k, spec.arms))); mesh(fore, (k) => mirror(s, k, () => P.forearm(k, spec.arms)));
      const model = s < 0 ? spec.right : spec.left, mz = s < 0 ? this.muzzleR : this.muzzleL;
      if (model) mesh(hand, (k) => mirror(s, k, () => { const m = P.weapon(k, model).muzzle; mz.position.set(m[0] * -s, m[1], m[2]); }));
      hand.add(mz); this.torso.add(root); this.arms.push({ root, pad, upper, fore, hand, kick: 0, side: s });
      const thigh = new THREE.Group(), shin = new THREE.Group(), foot = new THREE.Group();
      thigh.position.set(s * HX, -0.1, 0); shin.position.y = -THIGH; foot.position.y = -SHIN; thigh.add(shin); shin.add(foot); this.hips.add(thigh);
      mesh(thigh, (k) => mirror(s, k, () => P.thigh(k, spec.legs))); mesh(shin, (k) => mirror(s, k, () => P.shin(k, spec.legs))); mesh(foot, (k) => mirror(s, k, () => P.foot(k, spec.legs)));
      this.legs.push({ thigh, shin, foot, pos: new THREE.Vector3(s * HX, ANKLE, 0), down: true, side: s });
    }
    if (spec.left === 'blade' || spec.left === 'greatsword' || spec.left === 'katana') {
      const len = spec.left === 'blade' ? 6.2 : 6.6, g = new THREE.CylinderGeometry(0.02, spec.left === 'blade' ? 0.2 : 0.3, len, 8); g.rotateX(Math.PI / 2); g.scale(0.4, 1, 1); g.translate(0, spec.left === 'katana' ? 0.2 : 0, len / 2 + (spec.left === 'blade' ? 1.1 : 0.8));
      const c = new THREE.Color(0xa8ccff).lerp(new THREE.Color(spec.bladeColor ?? 0xa8ccff), 0.15);
      this.blade = new THREE.Mesh(g, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { c: { value: c }, k: { value: 0 } },
        vertexShader: 'varying vec3 n, v; void main(){ vec4 m = modelViewMatrix*vec4(position,1.); vec3 ax=normalize((modelViewMatrix*vec4(0.,0.,1.,0.)).xyz); v=-m.xyz; v-=ax*dot(v,ax); n=normalMatrix*normal; gl_Position=projectionMatrix*m; }',
        fragmentShader: 'uniform vec3 c; uniform float k; varying vec3 n, v; void main(){ float e = abs(dot(normalize(n),normalize(v))); gl_FragColor = vec4((c*.7*e + vec3(3.4,3.5,3.7)*pow(e,8.))*k, k); }' }));
      this.geos.push(g); this.arms[1]!.hand.add(this.blade); this.blade.visible = false;
    }
    this.jetMat = jetMaterial(); this.jets = new THREE.InstancedMesh(JET_GEO, this.jetMat, jets.length); this.jets.frustumCulled = false;
    jets.forEach((j, i) => this.jets.setMatrixAt(i, new THREE.Matrix4().compose(new THREE.Vector3(j.p[0], j.p[1] + 1.6, j.p[2] - 0.75), new THREE.Quaternion().setFromEuler(new THREE.Euler(...j.r)), new THREE.Vector3(j.s, j.s, j.s))));
    this.torso.add(this.jets); this.root.scale.setScalar(scale);
  }
  kick(right: boolean, v: number) { const a = this.arms[right ? 0 : 1]!; a.kick = Math.min(1.6, a.kick + v); }
  /** 落地壓縮 */
  land(v: number) { this.bobV -= v; }

  update(dt: number, p: Pose) {
    this.t += dt;
    const inv = 1 / this.scale, fwd = p.fwd * inv, side = p.side * inv, sp = Math.hypot(fwd, side);
    this.air = damp(this.air, p.grounded ? 0 : 1, 9, dt); this.bst = damp(this.bst, p.boost, 8, dt); this.stag = damp(this.stag, p.stagger, 10, dt); this.guard = damp(this.guard, p.guard, 14, dt);
    this.pitch = damp(this.pitch, p.pitch, 16, dt);
    if (p.grounded && !this.wasGround) this.land(3.5); this.wasGround = p.grounded;
    this.bobV += (-this.bob * 170 - this.bobV * 17) * dt; this.bob = clamp(this.bob + this.bobV * dt, -0.9, 0.3);
    const walk = clamp(sp / 5, 0, 1) * (1 - this.bst) * (1 - this.air);
    const stride = clamp(0.9 + sp * 0.1, 0.9, 2.3);
    const prev = this.phase; this.phase = (this.phase + (dt * sp * walk) / (stride * 2)) % 1;
    const dx = sp > 0.1 ? side / sp : 0, dz = sp > 0.1 ? fwd / sp : 0;
    const breathe = Math.sin(this.t * 1.7) * 0.035;
    // 髖部
    const bobW = Math.abs(Math.sin(this.phase * Math.PI * 2)) * 0.2 * walk;
    const low = lerp(0.12, 0.62, this.bst) + this.stag * 0.7 + (p.melee ? 0.3 : 0);
    this.hipY = damp(this.hipY, -low * (1 - this.air * 0.6), 12, dt);
    this.hips.position.y = HIP + this.hipY + this.bob + bobW + breathe;
    const leanK = lerp(0.012, 0.0125, this.bst);
    this.lean.x = damp(this.lean.x, clamp(fwd * leanK, -0.42, 0.55) + this.stag * 0.34, 7, dt); this.lean.z = damp(this.lean.z, clamp(-side * leanK, -0.45, 0.45), 7, dt);
    // 髖部朝移動方向扭轉，倒退時反向，避免側移滑步
    let tw = sp > 1.5 ? Math.atan2(dx, Math.abs(dz) + 0.35) * (dz < -0.2 ? -0.6 : 0.6) : 0;
    tw = clamp(tw, -0.75, 0.75); this.twist = damp(this.twist, tw, 8, dt);
    this.hips.rotation.set(this.lean.x, this.twist, this.lean.z, 'YXZ');

    // 腿部
    const hq = this.hips.quaternion, hi = hq.clone().invert();
    this.legs.forEach((L, i) => {
      const ph = (this.phase + (i ? 0.5 : 0)) % 1, pph = (prev + (i ? 0.5 : 0)) % 1;
      const swing = ph > 0.5, s = swing ? smooth(0.5, 1, ph) * 2 - 1 : 1 - ph * 4; // 著地向後、擺盪向前
      const lift = swing ? Math.sin((ph - 0.5) * 2 * Math.PI) : 0;
      const wide = lerp(1.05, 1.28, this.bst);
      let x = L.side * HX * wide + dx * s * stride * walk, z = dz * s * stride * walk + (1 - walk) * L.side * -0.38, y = ANKLE + lift * 0.95 * walk;
      let roll = swing ? -lift * 0.5 * walk : 0;
      if (this.bst > 0.01) { // 滑行：前後開立、膝蓋壓低
        const lead = L.side * (side > 0 ? -1 : 1);
        x = lerp(x, L.side * HX * 1.25 + dx * lead * 0.5, this.bst); z = lerp(z, lead * 1.15 - fwd * 0.012, this.bst); y = lerp(y, ANKLE + 0.12, this.bst);
        roll = lerp(roll, lead < 0 ? 0.35 : -0.05, this.bst);
      }
      if (this.air > 0.01) { // 空中：雙腳後收
        const up = clamp(p.vy * inv * 0.03, -0.6, 0.6), f = L.side > 0 ? 1 : 0;
        const ay = this.hips.position.y - 4.15 + f * 0.75 + up * 0.25, az = -0.7 - fwd * 0.022 + f * 0.9 - up * 0.3;
        x = lerp(x, L.side * HX * 1.12 - side * 0.015, this.air); y = lerp(y, ay, this.air); z = lerp(z, az, this.air); roll = lerp(roll, 0.62 - f * 0.2, this.air);
      }
      if (p.melee) { z = lerp(z, L.side * 1.3, 0.75); y = lerp(y, this.air > 0.5 ? y : ANKLE, 0.75); }
      const T = L.pos; T.x = damp(T.x, x, 26, dt); T.y = damp(T.y, y, 26, dt); T.z = damp(T.z, z, 26, dt);
      if (walk > 0.35 && pph > 0.5 && ph < 0.5) this.onStep?.(L.side);
      // 雙骨 IK（在髖部座標系）
      const v = _v.copy(T).sub(this.hips.position).applyQuaternion(hi).sub(L.thigh.position);
      const d = clamp(v.length(), 0.9, THIGH + SHIN - 0.02), sg = this.reverse ? -1 : 1;
      const a = Math.acos(clamp((THIGH * THIGH + d * d - SHIN * SHIN) / (2 * THIGH * d), -1, 1)), b = Math.PI - Math.acos(clamp((THIGH * THIGH + SHIN * SHIN - d * d) / (2 * THIGH * SHIN), -1, 1));
      L.thigh.quaternion.setFromUnitVectors(DOWN, v.normalize()).multiply(_q.setFromAxisAngle(XAX, -a * sg));
      L.shin.rotation.x = b * sg;
      L.foot.quaternion.copy(hq).multiply(L.thigh.quaternion).multiply(L.shin.quaternion).invert().multiply(_q.setFromEuler(_e.set(roll, this.twist * 0.8 + L.side * 0.12, 0)));
    });

    // 上身
    this.mel = damp(this.mel, p.melee ? 1 : 0, p.melee ? 22 : 8, dt);
    let tY = -this.twist, tX = -this.lean.x * 0.55 - this.pitch * 0.25, sw = 0, over = 0;
    if (p.melee) {
      const e = smooth(0.12, 0.62, p.melee.t), st = p.melee.stage % 4;
      if (st === 2 || (p.melee.last && st !== 1)) over = 1;
      sw = over ? lerp(-1, 1, e) : (st === 1 ? -1 : 1) * lerp(-1, 1, e);
      tY += over ? 0.25 * -sw : sw * -0.95; tX += over ? sw * 0.38 : 0.1;
    }
    this.torso.rotation.y = damp(this.torso.rotation.y, tY, 22, dt); this.torso.rotation.x = damp(this.torso.rotation.x, tX + this.stag * 0.25, 18, dt); this.torso.rotation.z = damp(this.torso.rotation.z, -this.lean.z * 0.6 + Math.sin(this.phase * Math.PI * 2) * 0.035 * walk, 12, dt);
    this.headG.rotation.set(-this.pitch * 0.5 + this.stag * 0.3 - this.lean.x * 0.3, -tY * 0.2 - this.twist * 0.0, 0);
    this.arms.forEach((A, i) => {
      A.kick = damp(A.kick, 0, 11, dt);
      this.aim[i] = damp(this.aim[i]!, i ? p.aimL : p.aimR, 13, dt);
      const g = this.aim[i]!, swg = Math.sin(this.phase * Math.PI * 2) * 0.42 * walk * A.side;
      // 待命姿勢 ↔ 瞄準姿勢（上臂＋前臂合計 -90° 使槍口水平）
      const trail = clamp(sp * 0.008, 0, 0.6) * Math.max(this.bst, this.air);
      let sx = lerp(0.1 + swg + trail, -0.92 - this.pitch * 0.75, g), ex = lerp(-0.5 - trail * 0.6 - walk * 0.15, -0.66, g), sy = 0, sz = lerp(0.16 + breathe * 0.5 + this.bst * 0.12, 0.05, g) * A.side;
      sx += this.lean.x * 0.4 * g - tX * g - (this.lean.x * g);
      sx -= A.kick * 0.22; ex -= A.kick * 0.3;
      if (i === 1 && this.guard > 0.01) { sx = lerp(sx, -1.05, this.guard); ex = lerp(ex, -0.6, this.guard); sy = lerp(sy, -0.7, this.guard); }
      if (i === 1 && this.mel > 0.01) {
        const mx = over ? lerp(-3.0, -0.7, sw * 0.5 + 0.5) : -1.45, my = over ? -0.1 : sw * -1.15, me = over ? lerp(-0.9, -0.1, sw * 0.5 + 0.5) : -0.12;
        sx = lerp(sx, mx, this.mel); sy = lerp(sy, my, this.mel); ex = lerp(ex, me, this.mel); sz = lerp(sz, 0, this.mel);
      } else if (i === 0 && this.mel > 0.01) { sx = lerp(sx, 0.7, this.mel); sz = lerp(sz, -0.5, this.mel); }
      if (this.stag > 0.01) { sx = lerp(sx, 0.25, this.stag); ex = lerp(ex, -0.35, this.stag); sz = lerp(sz, 0.4 * A.side, this.stag); }
      A.upper.rotation.set(sx, sy, sz); A.fore.rotation.x = ex; A.root.position.z = -A.kick * 0.16;
      A.pad.rotation.set(sx * 0.32, sy * 0.35, sz * 0.7);
    });
    this.bladeOn = damp(this.bladeOn, p.melee ? 1 : 0, p.melee ? 30 : 7, dt);
    if (this.blade) { this.blade.visible = this.bladeOn > 0.03; const u = (this.blade.material as THREE.ShaderMaterial).uniforms; u.k!.value = this.bladeOn * (this.spec.left === 'blade' ? 1 : 0.5); this.blade.scale.set(1, 1, Math.max(0.05, this.bladeOn)); }
    const ju = this.jetMat.uniforms; ju.t!.value = this.t; const jp = Math.max(p.boost, p.grounded ? 0.06 : clamp(p.vy * 0.05 + 0.25, 0.12, 0.9)); ju.p!.value = damp(ju.p!.value, jp, 14, dt);
    this.uni.uFlash.value = damp(this.uni.uFlash.value, 0, 14, dt);
  }
  dispose() { this.geos.forEach((g) => g.dispose()); this.mat.dispose(); this.jetMat.dispose(); this.jets.dispose(); if (this.blade) (this.blade.material as THREE.Material).dispose(); this.root.removeFromParent(); }
}
const _v = new THREE.Vector3(), _q = new THREE.Quaternion(), _e = new THREE.Euler();
export const MECH_HEIGHT = 9.4;
