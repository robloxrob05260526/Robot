import * as THREE from 'three';
import { damp, dampAngle } from '../core/math';
import { PART, type Paint } from '../data/parts';
import { Kit } from '../mech/kit';
import { MechModel, restPose, type MechSpec, type Pose } from '../mech/model';
import * as P from '../mech/parts';
import { mechMaterial, mechUniforms } from './materials';
import { pbr, preload, preloadSky, tex } from './tex';
import { defaultGrade } from './post';
import { QUALITY, type Stage } from './stage';

export type View = 'title' | 'hub' | 'full' | 'head' | 'core' | 'arms' | 'legs' | 'booster' | 'generator' | 'right' | 'left' | 'shoulder' | 'result';
/** 每個檢視的鏡頭：機體朝向角、距離、注視高度、視角 */
const VIEW: Record<View, { yaw: number; d: number; y: number; cy: number; fov: number }> = {
  title: { yaw: 0.42, d: 13, y: 7.4, cy: -4.6, fov: 44 }, hub: { yaw: 0.5, d: 20, y: 5.4, cy: -1.4, fov: 36 }, full: { yaw: 0.32, d: 21, y: 5.2, cy: 0.6, fov: 36 }, result: { yaw: 0.6, d: 17, y: 6, cy: -3.4, fov: 40 },
  head: { yaw: 0.45, d: 8.6, y: 8.5, cy: 0.2, fov: 32 }, core: { yaw: 0.28, d: 11, y: 7, cy: 0.2, fov: 34 }, arms: { yaw: -0.95, d: 13, y: 6.6, cy: 0.4, fov: 34 }, legs: { yaw: 0.4, d: 14, y: 3.2, cy: 1.2, fov: 34 }, booster: { yaw: 2.65, d: 13, y: 7, cy: 1.4, fov: 34 }, generator: { yaw: 2.5, d: 11, y: 6.6, cy: 1, fov: 34 }, right: { yaw: -0.85, d: 14, y: 5, cy: 0.8, fov: 36 }, left: { yaw: 0.95, d: 14, y: 5, cy: 0.8, fov: 36 }, shoulder: { yaw: 0.7, d: 12, y: 8.4, cy: 2, fov: 34 },
};
const GREY: Paint = { pri: 0x8a9096, sec: 0x4a5057, acc: 0xd63a24, glow: 0xffe9c8 };

/** 機庫：展示目前機體，UI 會指定要讓出的畫面範圍 */
export class Hangar {
  scene = new THREE.Scene(); mech: MechModel | null = null; private key = ''; private pose: Pose = restPose(); private view: View = 'title'; private yaw = 0.42; private c = { ...VIEW.title }; private spin = 0; private drag = 0; private t = 0; private off = { x: 0, y: 0 }; private offT = { x: 0, y: 0 }; private flash = 0; private dust: THREE.Points; private gant: THREE.Object3D[] = []; private idle = 0;
  static async create(stage: Stage) { await Promise.all([preload(['hangar', 'wear', 'corrugated']), preloadSky('city')]); const h = new Hangar(stage); h.scene.environment = await stage.env('warehouse'); return h; }
  private constructor(private stage: Stage) {
    const s = this.scene; s.background = new THREE.Color(0x4a5157); s.fog = new THREE.Fog(0xaebccb, 50, 330); s.environmentIntensity = 1.5;
    const mat = mechMaterial(mechUniforms(), 0.22), add = (k: Kit, sh = true) => { const m = new THREE.Mesh(k.build(), mat); m.castShadow = sh; m.receiveShadow = true; s.add(m); return m; };
    const k = new Kit(GREY, undefined, false);
    // 旋轉台
    k.cyl(7.4, 7.2, 0.5, 0, -0.26, 0, 'frame', [0, 0, 0], 40); k.cyl(6.5, 6.5, 0.12, 0, 0.0, 0, 'black', [0, 0, 0], 40); k.cyl(6.2, 6.2, 0.06, 0, 0.05, 0, 'sec', [0, 0, 0], 40);
    for (let i = 0; i < 24; i++) { const a = (i / 24) * Math.PI * 2; k.box(0.9, 0.05, 0.16, Math.sin(a) * 6.85, 0.02, Math.cos(a) * 6.85, i % 2 ? 'glow' : 'acc', { r: [0, a, 0], c: 0.01 }); }
    // 後牆與敞開的艙門：門外是白天的停機坪
    for (let x = -4; x <= 4; x++) { if (Math.abs(x) < 2) { k.box(9.6, 8, 1.4, x * 10, 25, -31, 'pri', { c: 0.25 }); continue; } k.box(9.6, 30, 1.4, x * 10, 13, -31, Math.abs(x) === 4 ? 'sec' : 'pri', { c: 0.25 }); k.box(0.5, 30, 0.6, x * 10 + 5, 13, -30.1, 'frame'); k.box(7, 2.2, 0.5, x * 10, 3.2, -30.2, 'frame', { c: 0.15 }); k.box(7, 1.6, 0.5, x * 10, 25, -30.2, 'sec', { c: 0.15 }); }
    k.box(32, 1.6, 2, 0, 20.6, -30.4, 'frame', { c: 0.2 }); k.box(30, 0.5, 0.3, 0, 19.7, -29.3, 'acc'); for (const x of [-1, 1]) { k.box(1.6, 21, 2.2, x * 15.6, 10, -30.4, 'frame', { c: 0.2 }); k.box(0.4, 17, 0.3, x * 15, 8.5, -29.2, 'acc'); k.box(3.4, 20, 0.8, x * 13.6, 9.6, -32, 'sec', { c: 0.15 }); for (let y = 0; y < 6; y++) k.box(3, 0.3, 0.3, x * 13.6, 1.6 + y * 3.2, -31.5, 'frame'); }
    // 天花板桁架與燈具
    for (let z = -2; z <= 2; z++) { const Z = z * 11 - 6; k.box(84, 1, 1, 0, 26, Z, 'frame'); k.box(84, 0.5, 0.5, 0, 28.6, Z, 'frame'); for (let x = -7; x <= 7; x++) { k.rod([x * 5.6, 26, Z], [x * 5.6 + 2.8, 28.6, Z], 0.12, 'frame'); k.rod([x * 5.6 + 2.8, 28.6, Z], [x * 5.6 + 5.6, 26, Z], 0.12, 'frame'); } for (const x of [-15, 0, 15]) { k.box(7, 0.5, 1.4, x, 25, Z, 'black'); k.box(6.4, 0.16, 0.9, x, 24.7, Z, 'glow'); } }
    // 兩側棧橋、貨櫃、管線
    for (const x of [-1, 1]) { k.box(6, 0.5, 58, x * 21, 11, -4, 'frame', { c: 0.1 }); k.box(0.2, 0.2, 58, x * 18.1, 12.6, -4, 'steel'); k.box(0.3, 0.4, 58, x * 18, 11, -4, 'acc'); for (let z = 0; z < 8; z++) { k.box(0.14, 1.6, 0.14, x * 18.1, 11.9, z * 7.4 - 30, 'steel'); if (z % 2) k.box(0.9, 11, 0.9, x * 23.4, 5.5, z * 7.4 - 30, 'sec', { c: 0.15 }); } for (let i = 0; i < 3; i++) k.cyl(0.4, 0.4, 58, x * (25 + i * 0.1), 15 + i * 1.3, -4, i ? 'sec' : 'acc', [Math.PI / 2, 0, 0], 10);
      for (const [a, b, w, h, d, m] of [[14, -20, 5, 4, 5, 'sec'], [15, -14, 3.4, 2.8, 4, 'pri'], [13.6, -20, 3.6, 2.4, 3.6, 'acc'], [16, 2, 3, 3, 5, 'pri'], [16.500, 9, 4, 2.2, 3, 'sec']] as [number, number, number, number, number, 'pri' | 'sec' | 'acc'][]) { const top = m === 'acc'; k.box(w, h, d, x * a, h / 2 + (top ? 4 : 0) - 0.5, b, m, { c: 0.12 }); k.box(w * 0.7, 0.2, d + 0.1, x * a, h * 0.6 + (top ? 4 : 0) - 0.5, b, 'frame'); } }
    add(k);
    // 維修臂：會緩慢擺動
    for (const x of [-1, 1]) { const g = new Kit(GREY, undefined, false); g.box(1.6, 14, 1.6, 0, 6.5, 0, 'sec', { c: 0.2 }); g.box(1.8, 1.2, 1.8, 0, 13, 0, 'acc', { c: 0.2 }); g.box(3.6, 0.8, 0.9, -x * 2.4, 11, 0, 'pri', { c: 0.12 }); g.box(0.9, 0.9, 2.2, -x * 4.2, 11, 0.6, 'frame', { c: 0.1 }); g.rod([0, 7, 0.8], [-x * 3, 10.7, 0.4], 0.16); g.box(0.2, 0.2, 0.5, -x * 4.2, 11, 1.9, 'glow'); g.box(2.4, 0.5, 0.7, -x * 1.8, 5, 0, 'pri', { c: 0.1 }); const m = add(g); m.position.set(x * 9.6, -0.5, -5); this.gant.push(m); }
const fl = new THREE.Mesh(new THREE.PlaneGeometry(160, 160), pbr('hangar', 10, { flat: true, color: 0xb4b7b8, rough: 0.7, ns: 0.8 })); fl.rotation.x = -Math.PI / 2; fl.position.y = -0.5; fl.receiveShadow = true; s.add(fl);
    { const sky = new THREE.Mesh(new THREE.CylinderGeometry(190, 190, 94, 48, 1, true, Math.PI * 0.72, Math.PI * 0.56), new THREE.MeshBasicMaterial({ map: tex('sky_city').clone(), side: THREE.BackSide, fog: false, color: new THREE.Color(1.15, 1.2, 1.25) })); const m = (sky.material as THREE.MeshBasicMaterial).map!; m.repeat.set(0.3, 0.5); m.offset.set(0.52, 0.1); sky.position.y = 46; s.add(sky);
      const out = new THREE.Mesh(new THREE.PlaneGeometry(420, 170), new THREE.MeshBasicMaterial({ color: new THREE.Color(0.62, 0.61, 0.58), fog: false })); out.rotation.x = -Math.PI / 2; out.position.set(0, -0.44, -117.5); s.add(out);
      const bay = new Kit({ pri: 0xe9ebea, sec: 0xaeb6ba, acc: 0xd63a24, glow: 0xffffff }, undefined, false); for (const [x, z, w, h2, d] of [[-34, -120, 30, 12, 20], [30, -138, 46, 16, 22], [2, -165, 40, 9, 20], [-8, -150, 7, 34, 7]] as const) { bay.box(w, h2, d, x, h2 / 2 - 0.5, z, 'pri', { c: 0.4 }); bay.box(w + 0.6, 0.8, d + 0.6, x, h2 - 0.6, z, 'acc'); bay.box(w * 0.8, h2 * 0.35, 0.3, x, h2 * 0.35, z + d / 2 + 0.1, 'sec'); } add(bay, false); }
    { const w = new THREE.BoxGeometry(1, 34, 96), m = pbr('corrugated', 6, { color: 0x8d969c, rough: 0.7, metal: 0.2 }); for (const x of [-1, 1]) { const o = new THREE.Mesh(w, m); o.position.set(x * 45, 15, 16); o.receiveShadow = true; s.add(o); } }
    s.add(this.decal()); const key = new THREE.DirectionalLight(0xfff2e2, 3.4); key.position.set(11, 24, 17); key.castShadow = true; key.shadow.mapSize.set(QUALITY[stage.quality].shadow, QUALITY[stage.quality].shadow); Object.assign(key.shadow.camera, { left: -16, right: 16, top: 16, bottom: -12, near: 4, far: 70 }); key.shadow.bias = -0.0005; key.shadow.normalBias = 0.05; s.add(key); const rim = new THREE.DirectionalLight(0xf4f8ff, 3); rim.position.set(-14, 12, -16); s.add(rim); const low = new THREE.PointLight(0xfff0dc, 60, 26, 1.8); low.position.set(-6, 1.5, 7); s.add(low); s.add(new THREE.HemisphereLight(0xe4edf6, 0x8a8680, 1.15));
    const n = 160, pos = new Float32Array(n * 3); for (let i = 0; i < n; i++) { pos[i * 3] = (Math.random() - 0.5) * 40; pos[i * 3 + 1] = Math.random() * 20; pos[i * 3 + 2] = (Math.random() - 0.5) * 34; } const dg = new THREE.BufferGeometry(); dg.setAttribute('position', new THREE.BufferAttribute(pos, 3)); this.dust = new THREE.Points(dg, new THREE.PointsMaterial({ color: 0xffe8cc, size: 0.05, transparent: true, opacity: 0.55, depthWrite: false })); s.add(this.dust);
  }
  /** 地面與艙門的噴漆標示 */
  private decal() {
    const c = document.createElement('canvas'); c.width = 1024; c.height = 1024; const g = c.getContext('2d')!; g.translate(512, 512); g.strokeStyle = 'rgba(232,58,34,.85)'; g.lineWidth = 9; g.beginPath(); g.arc(0, 0, 372, 0, 7); g.stroke(); g.strokeStyle = 'rgba(236,238,238,.6)'; g.lineWidth = 3; g.beginPath(); g.arc(0, 0, 398, 0, 7); g.stroke(); g.fillStyle = 'rgba(236,238,238,.72)'; for (let i = 0; i < 72; i++) { g.save(); g.rotate((i / 72) * Math.PI * 2); g.fillRect(-1.5, -430, 3, i % 6 ? 12 : 28); g.restore(); } g.font = '700 74px "Barlow Condensed",sans-serif'; g.textAlign = 'center'; for (let i = 0; i < 4; i++) { g.save(); g.rotate((i * Math.PI) / 2); g.fillText(['BAY 00', 'CAUTION', 'PROTOCOL', 'STAND CLEAR'][i]!, 0, 490, 420); g.restore(); }
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; const m = new THREE.Mesh(new THREE.PlaneGeometry(24, 24), new THREE.MeshStandardMaterial({ map: t, transparent: true, depthWrite: false, roughness: 0.6, polygonOffset: true, polygonOffsetFactor: -2 })); m.rotation.x = -Math.PI / 2; m.position.y = -0.485; m.receiveShadow = true; return m;
  }
  enter() { const g = this.stage.grade; Object.assign(g, defaultGrade()); g.exposure = 0.76; g.contrast = 1.08; g.bloom = 0.14; g.vignette = 0.36; g.sat = 0.84; }
  set(spec: MechSpec, flash = false) { const k = JSON.stringify(spec); if (k === this.key) return; this.key = k; const old = this.mech; this.mech = new MechModel(spec); this.scene.add(this.mech.root); old?.dispose(); for (let i = 0; i < 40; i++) this.mech.update(1 / 60, restPose()); if (flash) this.flash = 1; }
  look(v: View) { if (v !== this.view) { this.view = v; this.spin = 0; } this.idle = 0; }
  /** 讓機體位於 UI 之外的可視區中心；x、y 為畫面比例 */
  frame(x: number, y: number) { this.offT = { x, y }; }
  rotate(dx: number) { this.drag += dx * 0.009; this.idle = 0; }
  update(dt: number) {
    this.t += dt; this.idle += dt; const V = VIEW[this.view], cam = this.stage.cam, C = this.c, L = 5; this.spin += this.drag; this.drag *= Math.exp(-7 * dt); if (this.view === 'title') this.spin = Math.sin(this.t * 0.13) * 0.3; else if (this.idle > 6 && (this.view === 'full' || this.view === 'hub')) this.spin += dt * 0.12;
    this.yaw = dampAngle(this.yaw, V.yaw + this.spin, L, dt); cam.near = 0.3; const port = cam.aspect < 0.9 ? (this.view === 'title' ? 1.1 : this.view === 'hub' ? 1.3 : this.view === 'full' ? 2 : 1.6) : cam.aspect > 1.9 ? 0.98 : 1.04; C.d = damp(C.d, V.d * port, L, dt); C.y = damp(C.y, V.y, L, dt); C.cy = damp(C.cy, V.cy, L, dt); C.fov = damp(C.fov, V.fov, L, dt); this.off.x = damp(this.off.x, this.offT.x, 6, dt); this.off.y = damp(this.off.y, this.offT.y, 6, dt);
    cam.up.set(0, 1, 0); cam.position.set(Math.sin(this.yaw) * C.d, Math.max(0.5, C.y + C.cy + Math.sin(this.t * 0.4) * 0.12), Math.cos(this.yaw) * C.d); cam.lookAt(0, C.y, 0); cam.fov = C.fov; const W = innerWidth, H = innerHeight; cam.setViewOffset(W, H, -this.off.x * W, -this.off.y * H, W, H); cam.updateProjectionMatrix();
    const m = this.mech; if (m) { const p = this.pose; p.aimR = damp(p.aimR, this.view === 'right' || this.view === 'result' ? 0.7 : 0, 4, dt); p.aimL = damp(p.aimL, this.view === 'left' ? 0.6 : 0, 4, dt); this.flash = Math.max(0, this.flash - dt * 2.4); m.uni.uFlash.value = this.flash; m.uni.uGlow.value = 0.85 + Math.sin(this.t * 1.7) * 0.15 + this.flash * 2; m.update(dt, p); }
    this.gant.forEach((g, i) => (g.rotation.y = Math.sin(this.t * 0.22 + i * 2) * 0.12)); this.dust.rotation.y = this.t * 0.01; this.dust.position.y = Math.sin(this.t * 0.1) * 0.8;
  }
  leave() { this.stage.cam.clearViewOffset(); }
}

/** 以實際 3D 模型產生零件縮圖，逐幀少量製作並快取 */
export class Thumbs {
  private rt: THREE.WebGLRenderTarget; private scene = new THREE.Scene(); private cam = new THREE.PerspectiveCamera(24, 1, 0.1, 100); private mat = mechMaterial(mechUniforms()); private done = new Map<string, string>(); private wait = new Map<string, HTMLImageElement[]>(); private S = 320;
  constructor(private r: THREE.WebGLRenderer, env: THREE.Texture | null) { this.rt = new THREE.WebGLRenderTarget(this.S, this.S); this.rt.texture.colorSpace = THREE.SRGBColorSpace; (this.rt as unknown as { isXRRenderTarget: boolean }).isXRRenderTarget = true; this.scene.environment = env; this.scene.environmentIntensity = 0.55; const d = new THREE.DirectionalLight(0xffffff, 2.1); d.position.set(3, 5, 6); const b = new THREE.DirectionalLight(0xffa07a, 1.8); b.position.set(-5, 2, -4); this.scene.add(d, b, new THREE.HemisphereLight(0xffffff, 0x444444, 0.35)); }
  img(id: string) { const e = new Image(); e.alt = ''; e.draggable = false; e.className = 'thumb'; const u = this.done.get(id); if (u) e.src = u; else { const l = this.wait.get(id); if (l) l.push(e); else this.wait.set(id, [e]); } return e; }
  /** 立即取得圖片網址；戰鬥按鈕在進場前使用 */
  url(id: string) { let u = this.done.get(id); if (!u) this.done.set(id, (u = this.make(id))); return u; }
  tick() { let n = 0; for (const [id, l] of this.wait) { if (n++ > 1) break; this.wait.delete(id); if (!l.some((e) => e.isConnected)) continue; const u = this.make(id); this.done.set(id, u); for (const e of l) e.src = u; } }
  private make(id: string) {
    const d = PART[id]!, s = d.series, k = new Kit({ pri: 0xd8dde2, sec: 0x39465c, acc: 0xd8342b, glow: 0x6fe6ff }); let yaw = 0.6, pit = 0.25;
    if (d.slot === 'head') P.head(k, s); else if (d.slot === 'core') { P.core(k, s); } else if (d.slot === 'arms') { P.shoulder(k, s); k.at(-0.28, 0, 0, () => { P.upperArm(k, s); k.at(0, -1.5, 0, () => P.forearm(k, s)); }); yaw = -0.6; } else if (d.slot === 'legs') { P.thigh(k, s); k.at(0, -2.15, 0, () => { P.shin(k, s); k.at(0, -2.35, 0, () => P.foot(k, s)); }); } else if (d.slot === 'booster') { P.booster(k, s); yaw = 2.5; }
    else if (d.slot === 'generator') { const c = { vanguard: 1, azure: 0.8, bastion: 1.25, yaksha: 1, seraph: 1.05 }[s], n = s === 'bastion' ? 2 : 1; for (let i = 0; i < n; i++) k.at(n > 1 ? (i ? 0.8 : -0.8) : 0, 0, 0, () => { k.cyl(0.75 * c, 0.75 * c, 0.4, 0, 1, 0, s === 'seraph' ? 'gold' : 'sec', [0, 0, 0], 12); k.cyl(0.55 * c, 0.55 * c, 1.5, 0, 0, 0, 'glow', [0, 0, 0], 12); k.cyl(0.75 * c, 0.75 * c, 0.4, 0, -1, 0, 'sec', [0, 0, 0], 12); for (let j = 0; j < (s === 'azure' ? 3 : 5); j++) { const a = (j / (s === 'azure' ? 3 : 5)) * 6.283; k.box(0.24, 1.9, 0.24, Math.cos(a) * 0.68 * c, 0, Math.sin(a) * 0.68 * c, j % 2 ? 'pri' : s === 'yaksha' ? 'acc' : 'frame', { r: [0, -a, 0] }); } k.cyl(0.3, 0.3, 2.6, 0, 0, 0, 'steel', [0, 0, 0], 8); }); }
    else { const m = d.weapon!.model; if (d.slot === 'shoulder') { P.weapon(k, m); if (m === 'funnel') k.at(1.6, 0.4, 0.8, () => P.funnelBit(k)); } else { k.at(0, 0, 0, () => P.weapon(k, m)); yaw = 1.15; pit = 0.16; if (m === 'blade' || m === 'greatsword') k.at(0, 0, m === 'blade' ? 2.6 : 3.2, () => k.box(0.08, 0.32, 4, 0, 0, 0, 'glow', { c: 0.03 })); } }
    const g = k.build(), me = new THREE.Mesh(g, this.mat), o = this.scene, c = g.boundingSphere!.center, R = g.boundingSphere!.radius; o.add(me); this.mat.metalness = 1; const D = R / Math.sin((12 * Math.PI) / 180) * 0.92; this.cam.position.set(c.x + Math.sin(yaw) * Math.cos(pit) * D, c.y + Math.sin(pit) * D, c.z + Math.cos(yaw) * Math.cos(pit) * D); this.cam.lookAt(c); this.cam.updateProjectionMatrix();
    const r = this.r, S = this.S, ac = r.autoClear, cc = r.getClearColor(new THREE.Color()), ca = r.getClearAlpha(); r.autoClear = true; r.setClearColor(0, 0); r.setRenderTarget(this.rt); r.clear(); r.render(o, this.cam); const px = new Uint8Array(S * S * 4); r.readRenderTargetPixels(this.rt, 0, 0, S, S, px); r.setRenderTarget(null); r.autoClear = ac; r.setClearColor(cc, ca); o.remove(me); g.dispose();
    const cv = document.createElement('canvas'); cv.width = cv.height = S; const x = cv.getContext('2d')!, im = x.createImageData(S, S); for (let y = 0; y < S; y++) im.data.set(px.subarray((S - 1 - y) * S * 4, (S - y) * S * 4), y * S * 4); x.putImageData(im, 0, 0); return cv.toDataURL('image/webp', 0.9);
  }
}
