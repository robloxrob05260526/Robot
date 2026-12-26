import * as THREE from 'three';
import { clamp, damp, dampAngle, rand, sgnRand, turnTo, wrapPi } from '../core/math';
import { audio } from '../core/audio';
import type { DmgType, Weapon } from '../data/parts';
import type { EnemyDef } from '../data/enemies';
import { Kit } from '../mech/kit';
import { MechModel, restPose, type MechSpec, type Pose } from '../mech/model';
import { funnelBit } from '../mech/parts';
import { mechMaterial, mechUniforms, type MechUniforms } from '../render/materials';
import type { Mods } from './loadout';
import type { Battle } from './battle';
import { F } from './fx';

const V = THREE.Vector3, UP = new V(0, 1, 0);
export type Def = Record<DmgType, number>;

export abstract class Unit {
  pos = new V(); vel = new V(); yaw = 0; hp = 1; maxHp = 1; r = 2; h = 8; name = ''; en = ''; boss = false; ace = false; alive = true; gone = false; deadT = 0;
  def: Def = { kin: 0, eng: 0, exp: 0 }; stag = 0; stagMax = 200; stagT = 0; stagHold = 0; iT = 0; dmg = 1; score = 0; target: Unit | null = null; solid = false; lastHit = -9; root: THREE.Object3D = new THREE.Group();
  phase = 0; phases = 1; objective = false; spawnT = 0;
  constructor(public team: 0 | 1) {}
  center(o = new V()) { return o.set(this.pos.x, this.pos.y + this.h * 0.56, this.pos.z); }
  abstract uni: MechUniforms;
  abstract update(dt: number, B: Battle): void;
  /** 傷害進入前的攔截（格擋、閃避），回傳倍率 */
  guard(_amt: number, _from: Unit | null, _B: Battle): number { return 1; }
  onStagger(_B: Battle) {}
  baseTick(dt: number) { this.iT = Math.max(0, this.iT - dt); if (this.stagT > 0) { this.stagT -= dt; if (this.stagT <= 0) this.stag = 0; } else { this.stagHold -= dt; if (this.stagHold <= 0) this.stag = Math.max(0, this.stag - this.stagMax * 0.22 * dt); } this.uni.uBurn.value = damp(this.uni.uBurn.value, clamp(0.9 - this.hp / this.maxHp, 0, 0.75), 3, dt); }
  die(B: Battle) { this.alive = false; const c = this.center(); B.fx.explode(c, this.boss ? 2.6 : 1.3 * Math.max(1, this.h / 9)); B.fx.wreck(c, this.boss ? 40 : 11, this.boss ? 1.8 : 0.9); audio.play(this.boss ? 'bigboom' : 'boom', { at: this.pos }); B.shake(this.boss ? 1 : 0.35, this.pos); }
  dispose() { this.root.removeFromParent(); }
}

export interface MechStats { ap: number; def: Def; stability: number; walk: number; boost: number; dash: number; dashEn: number; lift: number; enCap: number; enRegen: number; aim: number; mods: Mods }
export const plainMods = (): Mods => ({ dmg: 1, rate: 1, reload: 1, crit: 0.03, critDmg: 1.5, melee: 1, impact: 1, od: 1, eng: 1, taken: 1, heal: 0, odTime: 8, speed: 1, dashCost: 1 });
export interface Arm { w: Weapon; ammo: number; cd: number; rel: number; chg: number; spin: number }
const arm = (w: Weapon | null): Arm | null => (w ? { w, ammo: w.mag, cd: 0, rel: 0, chg: 0, spin: 0 } : null);
export interface Ctl { x: number; z: number; boost: boolean; dash: boolean; jump: boolean; right: boolean; left: boolean; shoulder: boolean; face: number; pitch: number }
const _a = new V(), _b = new V(), _c = new V();

export class Mech extends Unit {
  model: MechModel; uni: MechUniforms; pose: Pose = restPose(); ctl: Ctl = { x: 0, z: 0, boost: false, dash: false, jump: false, right: false, left: false, shoulder: false, face: 0, pitch: 0 };
  right: Arm | null; left: Arm | null; shoulder: Arm | null; en = ''; energy: number; enWait = 0; dry = false; grounded = true; dashT = 0; dashCd = 0; private dd = new V(); jumpT = 0;
  melee: { stage: number; t: number; hit: boolean; lunge: number; queued: boolean } | null = null; meleeWait = 0; guardOn = false; guardT = 0; aimPoint = new V(); aimR = 0; aimL = 0;
  od = 0; odT = 0; ult = 0; bits: { m: THREE.Mesh; p: THREE.Vector3; cd: number; i: number }[] = []; bitT = 0; private bitMat: THREE.Material | null = null; fly = false; isPlayer = false; def0: EnemyDef | null = null; hover = 0; private ghostT = 0; /** 技能動作：鎖住操作的秒數、強制揮擊姿勢、力場減傷 */ hold = 0; over: Pose['melee'] = null; ward = 0;

  constructor(team: 0 | 1, public spec: MechSpec, public st: MechStats, w: { right: Weapon | null; left: Weapon | null; shoulder: Weapon | null }, public scale = 1) {
    super(team); this.model = new MechModel(spec, scale); this.root = this.model.root; this.uni = this.model.uni; this.maxHp = this.hp = st.ap; this.def = st.def; this.stagMax = st.stability; this.energy = st.enCap; this.right = arm(w.right); this.left = arm(w.left); this.shoulder = arm(w.shoulder); this.r = 1.9 * scale; this.h = 9.2 * scale; this.uni.uDissolve.value = 1;
    this.model.onStep = (s) => { const x = this.pos.x + Math.cos(this.yaw) * s * scale, z = this.pos.z - Math.sin(this.yaw) * s * scale; this.B?.fx.dust(x, this.pos.y, z, 2 * scale, this.B.arena.look.dust, 0.7 * scale, 4); audio.play('step', { at: this.pos, v: this.isPlayer ? 0.75 : scale, rate: scale > 1.5 ? 0.55 : 1 }); if (scale > 1.6) this.B?.shake(0.22, this.pos); };
  }
  B: Battle | null = null;
  use(n: number) { if (this.odT > 0) return true; if (this.energy <= 0 || this.dry) return false; this.energy -= n; this.enWait = 0.45; if (this.energy <= 0) { this.energy = 0; this.dry = true; if (this.isPlayer) audio.play('denied'); } return true; }
  forward(o = new V()) { return o.set(Math.sin(this.yaw), 0, Math.cos(this.yaw)); }
  get spMul() { return this.st.mods.speed * (this.odT > 0 ? 1.22 : 1); }
  get dmgMul() { return this.dmg * this.st.mods.dmg * (this.odT > 0 ? 1.35 : 1); }

  override guard(amt: number, from: Unit | null, B: Battle) {
    if (this.guardOn && this.left) { if (this.guardT < 0.28) { B.perfectGuard(this, from); return 0; } audio.play('shield', { at: this.pos }); this.use(amt * 0.0035); return 0.2; }
    return 1;
  }
  override onStagger(B: Battle) { this.melee = null; this.guardOn = false; if (this.right) this.right.chg = 0; if (this.shoulder) this.shoulder.chg = 0; this.model.land(4); if (this.isPlayer) { B.flashGlitch(0.8); audio.play('powerdown'); } }

  update(dt: number, B: Battle) {
    this.B = B; this.baseTick(dt); this.spawnT += dt; const c = this.ctl, s = this.st, p = this.pos, v = this.vel, u = this.uni;
    u.uDissolve.value = this.alive ? Math.max(0, 1 - this.spawnT * 1.3) : Math.min(1.05, Math.max(0, this.deadT - 0.5) * 0.7);
    if (!this.alive) { this.deadT += dt; v.multiplyScalar(Math.exp(-3 * dt)); v.y -= 30 * dt; p.addScaledVector(v, dt); p.y = Math.max(B.arena.floor(p.x, p.z, p.y), p.y); this.pose.stagger = 1; this.pose.boost = 0; if (Math.random() < dt * 9) B.fx.explode(this.center(_a).add(_b.set(rand(-1, 1), rand(-1, 1), rand(-1, 1)).multiplyScalar(2 * this.scale)), 0.45 * this.scale); this.sync(dt); if (this.deadT > 2) this.gone = true; return; }
    const stun = this.stagT > 0, down = stun || this.ult > 0 || this.hold > 0; this.hold -= dt;
    // 能量
    this.enWait -= dt; if (this.odT > 0) { this.odT -= dt; this.energy = s.enCap; this.dry = false; if (this.odT <= 0) { this.od = 0; audio.play('powerdown', { at: p }); } } else if (this.enWait <= 0) { this.energy = Math.min(s.enCap, this.energy + s.enRegen * (this.grounded ? 1 : 0.4) * dt); if (this.energy > s.enCap * 0.35) this.dry = false; }
    // 水平移動
    const len = Math.hypot(c.x, c.z), dx = len > 0.05 ? c.x / len : 0, dz = len > 0.05 ? c.z / len : 0; const want = down ? 0 : Math.min(1, len) * (c.boost || !this.grounded ? s.boost : s.walk) * this.spMul * (this.guardOn ? 0.55 : 1) * (this.right?.chg ? 0.55 : 1);
    this.dashCd -= dt; if (c.dash && !down && this.dashCd <= 0 && !this.dry && this.use(s.dashEn * s.mods.dashCost)) {
      if (len > 0.05) this.dd.set(dx, 0, dz); else this.forward(this.dd).multiplyScalar(-1); this.dashT = 0.24; this.dashCd = 0.38; this.iT = Math.max(this.iT, 0.24); this.melee = null; audio.play('dash', { at: p, v: this.isPlayer ? 1 : 0.7 });
      this.center(_a); for (let i = 0; i < 5; i++) B.fx.smoke(_a.x + rand(-1, 1), _a.y + rand(-1, 2), _a.z + rand(-1, 1), rand(4, 7) * this.scale, rand(0.4, 0.9), 0xc4c2be, 0.2, -this.dd.x * rand(10, 34), rand(-1, 2), -this.dd.z * rand(10, 34)); if (this.grounded) B.fx.dust(p.x, p.y, p.z, 8, B.arena.look.dust, 1.6, 13); if (this.isPlayer) B.dashKick();
    }
    c.dash = false;
    if (this.dashT > 0) { this.dashT -= dt; const k = s.dash * this.spMul * (0.55 + 0.45 * clamp(this.dashT / 0.24, 0, 1)); v.x = this.dd.x * k; v.z = this.dd.z * k; }
    else if (!this.melee) { const a = this.grounded ? (c.boost ? 4.6 : 8) : 2.8, k = 1 - Math.exp(-a * dt); v.x += (dx * want - v.x) * k; v.z += (dz * want - v.z) * k; }
    // 垂直移動
    this.jumpT -= dt; if (c.jump && !down && !this.melee) { if (this.grounded && this.jumpT <= 0) { v.y = 15 + s.lift * 0.35; this.jumpT = 0.3; this.grounded = false; B.fx.dust(p.x, p.y, p.z, 9, B.arena.look.dust, 1.7, 14); audio.play('dash', { at: p, v: 0.6, rate: 0.8 }); } else if (!this.dry && this.use(17 * dt)) v.y = damp(v.y, s.lift, 4, dt); }
    if (this.fly && !stun) { const f = B.arena.floor(p.x, p.z, p.y) + this.hover; v.y = damp(v.y, clamp((f - p.y) * 2, -24, 24), 3, dt); } else v.y -= (this.melee ? 6 : c.jump && !this.dry && !down ? 6 : v.y < 0 && c.boost && !this.dry ? 26 : 44) * dt; v.y = Math.max(v.y, -62);
    if (this.melee) this.doMelee(dt, B);
    p.addScaledVector(v, dt); if (p.y > 95) { p.y = 95; v.y = Math.min(0, v.y); } B.arena.push(p, this.r); const fl = B.arena.floor(p.x, p.z, p.y - v.y * dt);
    if (p.y <= fl) { if (!this.grounded && v.y < -24) { B.fx.dust(p.x, fl, p.z, 10, B.arena.look.dust, 1.8 * this.scale, 15); audio.play('step', { at: p, v: 1.3, rate: 0.75 }); if (this.isPlayer) B.shake(0.18); } p.y = fl; v.y = 0; this.grounded = true; } else if (p.y > fl + 0.35) this.grounded = false;
    // 轉向
    if (!stun) this.yaw = this.melee ? this.yaw : turnTo(this.yaw, dampAngle(this.yaw, c.face, this.isPlayer ? 18 : 8, dt), (this.isPlayer ? 12 : 4.4 / Math.max(1, this.scale * 0.8)) * dt);
    // 武器
    for (const a of [this.right, this.left, this.shoulder]) if (a) this.tickArm(a, dt); this.meleeWait -= dt;
    this.aimR = Math.max(0, this.aimR - dt); this.aimL = Math.max(0, this.aimL - dt); if (!down) { if (this.right && c.right) this.fire(this.right, 'right', dt, B); else if (this.right) { this.right.chg = 0; this.right.spin = Math.max(0, this.right.spin - dt * 2); } if (this.left) this.useLeft(this.left, dt, B); if (this.shoulder && (c.shoulder || this.shoulder.chg > 0)) this.fire(this.shoulder, 'shoulder', dt, B); }
    this.tickBits(dt, B); if (this.ult > 0) { this.ult -= dt; B.ultTick(this, dt); }
    // 姿態
    const cs = Math.cos(this.yaw), sn = Math.sin(this.yaw), P = this.pose; P.fwd = v.x * sn + v.z * cs; P.side = v.x * cs - v.z * sn; P.vy = v.y; P.grounded = this.grounded; const sp = Math.hypot(v.x, v.z); P.boost = this.dashT > 0 ? 1 : c.boost && sp > s.walk * 1.05 ? 0.75 : this.fly ? 0.5 : 0; P.pitch = c.pitch; P.aimR = this.aimR > 0 || c.right || this.ult > 0 ? 1 : 0; P.aimL = this.aimL > 0 ? 1 : 0; P.stagger = stun ? 1 : 0; P.guard = this.guardOn ? 1 : 0; P.melee = this.melee ? { stage: this.melee.stage, t: this.melee.t, last: this.melee.stage === (this.left?.w.combo ?? 1) - 1 } : this.over;
    if (sp > 28 && this.grounded && Math.random() < dt * 22) B.fx.dust(p.x - v.x * 0.05, p.y, p.z - v.z * 0.05, 1, B.arena.look.dust, 1.1 * this.scale, 3);
    u.uGlow.value = this.odT > 0 ? 2 + Math.sin(this.spawnT * 18) * 0.5 : 1; u.uRim.value.setHex(this.odT > 0 ? 0xff3018 : stun ? 0xffc040 : 0).multiplyScalar(this.odT > 0 ? 3 : stun ? 1.6 + Math.sin(this.spawnT * 30) : 0);
    if (this.odT > 0 || this.dashT > 0) { this.ghostT -= dt; if (this.ghostT <= 0) { this.ghostT = 0.035; this.center(_a); if (this.odT > 0) B.fx.smoke(_a.x, _a.y + 1, _a.z, 5 * this.scale, 0.6, 0x4a4642, 0.22); B.fx.smoke(_a.x - v.x * 0.03, _a.y, _a.z - v.z * 0.03, 4.4 * this.scale, 0.45, 0xc4c2be, 0.12); } }
    this.sync(dt);
  }
  private sync(dt: number) { this.root.position.copy(this.pos); this.root.rotation.y = this.yaw; this.model.update(dt, this.pose); }

  private tickArm(a: Arm, dt: number) { a.cd -= dt; if (a.rel > 0) { a.rel -= dt * this.st.mods.reload; if (a.rel <= 0) { a.ammo = a.w.mag; if (this.isPlayer && a.w.kind !== 'melee') audio.play('latch', { v: 0.7 }); } } }
  reload(a: Arm) { if (a.rel <= 0 && a.ammo < a.w.mag) { a.rel = a.w.reload; if (this.isPlayer && a.w.kind !== 'melee') audio.play('reload', { v: 0.6 }); } }
  private useLeft(a: Arm, dt: number, B: Battle) {
    const k = a.w.kind, c = this.ctl; if (k === 'shield') { const on = c.left && !this.dry; if (on && !this.guardOn) { this.guardT = 0; audio.play('shield', { at: this.pos }); } this.guardOn = on; if (on) { this.guardT += dt; this.use(a.w.en * dt); B.fx.p({ x: this.pos.x + Math.sin(this.yaw) * 3, y: this.pos.y + 5, z: this.pos.z + Math.cos(this.yaw) * 3, s0: 10, s1: 10, life: 0.05, color: 0x9cbcdc, hdr: 0.3, a: 0.3 }); } return; }
    if (k !== 'melee') { if (c.left) this.fire(a, 'left', dt, B); else a.chg = 0; return; }
    if (c.left) { if (this.melee) { if (this.melee.t > 0.3) this.melee.queued = true; } else if (a.ammo > 0 && a.rel <= 0 && this.meleeWait <= 0) this.startMelee(0, a, B); }
  }
  startMelee(stage: number, a: Arm, B: Battle) {
    a.ammo--; if (a.ammo <= 0) a.rel = a.w.reload; const t = this.isPlayer ? B.meleeTarget() : this.target; if (t?.alive) { t.center(_b); const d = Math.atan2(_b.x - this.pos.x, _b.z - this.pos.z); this.yaw = d; }
    this.melee = { stage, t: 0, hit: false, lunge: t?.alive ? 0.42 : 0.16, queued: false };
  }
  private doMelee(dt: number, B: Battle) {
    const m = this.melee!, a = this.left!, w = a.w, v = this.vel, t = this.isPlayer ? B.meleeTarget() : this.target; let dist = 99;
    if (t?.alive) { t.center(_b); this.center(_c); const dx = _b.x - _c.x, dz = _b.z - _c.z, d = Math.hypot(dx, dz) - t.r - this.r; dist = d; if (!m.hit) this.yaw = dampAngle(this.yaw, Math.atan2(dx, dz), 16, dt); }
    const reach = w.range * 0.55 * this.scale; m.lunge -= dt; const chase = m.lunge > 0 && dist > reach * 0.55 && dist < 46;
    this.forward(_a); if (chase) { const sp = 84 * (this.isPlayer ? 1 : 0.85) * this.spMul; v.x = _a.x * sp; v.z = _a.z * sp; v.y = t ? clamp((_b.y - _c.y) * 5, -40, 40) : 0; m.t = Math.min(m.t, 0.2); } else { v.x *= Math.exp(-9 * dt); v.z *= Math.exp(-9 * dt); v.y *= Math.exp(-8 * dt); }
    m.t += dt * w.rate * this.st.mods.rate * (this.odT > 0 ? 1.25 : 1); const last = m.stage === (w.combo ?? 1) - 1;
    if (!m.hit && m.t > 0.36) {
      m.hit = true; const over = m.stage % 4 === 2 || (last && m.stage % 4 !== 1); this.center(_c); _c.addScaledVector(_a, 2.2 * this.scale); const col = w.color; audio.play(w.sfx, { at: this.pos }); audio.play('slash3', { at: this.pos, v: 0.4 });
      if (w.combo === 1) { B.fx.beam(_c, _c.clone().addScaledVector(_a, w.range * this.scale), col, 0.9, 0.2); B.fx.muzzle(_c, _a, col, 2.4); } else B.fx.slash(_c, this.yaw, over ? 1.45 : m.stage % 2 ? 0.32 : Math.PI - 0.32, w.range * 0.82 * this.scale, col);
      const dmg = w.dmg * this.dmgMul * this.st.mods.melee * (last && w.combo !== 1 ? 1.5 : 1) * (w.type === 'eng' ? this.st.mods.eng : 1); let n = 0;
      for (const e of B.foes(this.team)) { e.center(_b); const dx = _b.x - this.pos.x, dz = _b.z - this.pos.z, d = Math.hypot(dx, dz) - e.r, dy = Math.abs(_b.y - _c.y) - e.h * 0.5; if (d > w.range * this.scale || dy > 7 * this.scale) continue; if (Math.abs(wrapPi(Math.atan2(dx, dz) - this.yaw)) > 1.25 && d > 2) continue; n++; const k = w.combo === 1 && e.stagT > 0 ? 2 : 1; _b.y = clamp(_c.y, e.pos.y + 1, e.pos.y + e.h); B.damage(e, dmg * k, w.impact * this.st.mods.impact, w.type, this, _b.clone(), { melee: true, big: true }); e.vel.addScaledVector(_a, e.boss ? 2 : 16); }
      for (const q of [...B.arena.props]) if (Math.hypot(q.x - _c.x, q.z - _c.z) < w.range * this.scale) B.hitProp(q, 999);
      if (n) { audio.play('metalhit', { at: this.pos, v: 0.8 }); if (this.isPlayer) { B.hitstop(w.combo === 1 ? 0.13 : last ? 0.1 : 0.06); B.shake(w.combo === 1 ? 0.7 : 0.35); B.addOd(5); B.stat('melee', n); } }
      if (w.model === 'greatsword' || (w.model === 'katana' && last)) B.slashWave(this, _c.clone(), _a.clone(), dmg * 0.5, w);
      if (this.isPlayer) B.radial(0.8);
    }
    if (m.t >= 1) { const next = m.stage + 1; if (m.queued && next < (w.combo ?? 1) && a.ammo > 0) this.startMelee(next, a, B); else { this.melee = null; this.meleeWait = 0.22; } }
  }

  muzzle(slot: 'right' | 'left' | 'shoulder', i = 0, o = new V()) { const m = this.model; return (slot === 'right' ? m.muzzleR : slot === 'left' ? m.muzzleL : i % 2 ? m.podL : m.podR).getWorldPosition(o); }
  fire(a: Arm, slot: 'right' | 'left' | 'shoulder', dt: number, B: Battle) {
    const w = a.w; if (slot === 'right') this.aimR = 0.6; if (slot === 'left') this.aimL = 0.6; if (a.rel > 0) return; if (a.ammo <= 0) { this.reload(a); return; } if (a.cd > 0) return;
    if (w.charge) { if (a.chg <= 0) { if (!this.use(w.en)) return; audio.play('charge', { at: this.pos }); } a.chg += dt; this.muzzle(slot, 0, _a); const k = clamp(a.chg / w.charge, 0, 1); B.fx.p({ x: _a.x, y: _a.y, z: _a.z, s0: 0.8 + k * 1.8, s1: 0.3, life: 0.06, color: 0xbcd4ff, hdr: 2 + k * 3, f: F.Star }); if (Math.random() < 0.6) { const q = _b.set(rand(-1, 1), rand(-1, 1), rand(-1, 1)).normalize().multiplyScalar(4); B.fx.p({ x: _a.x + q.x, y: _a.y + q.y, z: _a.z + q.z, vx: -q.x * 5, vy: -q.y * 5, vz: -q.z * 5, s0: 0.7, s1: 0.2, life: 0.2, color: 0xbcd4ff, hdr: 4, f: F.Spark, stretch: 0.6 }); } if (!this.isPlayer && w.kind === 'rail') B.laserSight(_a, this.aimPoint, k); if (a.chg < w.charge) return; a.chg = 0; }
    else if (w.en && !this.use(w.en)) return;
    if (w.model === 'gatling') { a.spin = Math.min(1, a.spin + dt * 2.4); if (a.spin < 0.45) return; }
    a.ammo--; a.cd = 1 / (w.rate * this.st.mods.rate); if (a.ammo <= 0) { if (w.kind === 'missile' || w.kind === 'funnel' || slot === 'shoulder') a.rel = w.reload; else this.reload(a); }
    const mul = this.dmgMul * (w.type === 'eng' ? this.st.mods.eng : 1); if (slot !== 'shoulder') this.model.kick(slot === 'right', w.recoil); if (this.isPlayer) B.recoil(w.recoil); audio.play(w.sfx, { at: this.pos, v: this.isPlayer ? 1 : 0.85 });
    const spread = (w.spread / Math.max(0.5, this.st.aim)) * (this.isPlayer ? (this.grounded ? 1 : 1.25) : 1);
    if (w.kind === 'missile') { B.missiles(this, w, mul); return; }
    if (w.kind === 'funnel') { this.launchBits(w, B); return; }
    for (let i = 0; i < w.count; i++) {
      this.muzzle(slot, i, _a); const d = _b.subVectors(this.aimPoint, _a); if (d.dot(_c.set(Math.sin(this.yaw), 0, Math.cos(this.yaw))) < 0.5) d.copy(_c); d.normalize(); if (spread) d.set(d.x + rand(-1, 1) * spread, d.y + rand(-1, 1) * spread, d.z + rand(-1, 1) * spread).normalize(); if (i < 2) B.fx.muzzle(_a, d, w.color, (w.kind === 'cannon' ? 2 : w.kind === 'rail' ? 2.6 : w.kind === 'shotgun' ? 1.8 : 0.9) * Math.min(1.8, this.scale));
      if (w.kind === 'rail') B.hitscan(this, _a.clone(), d.clone(), w, mul); else B.shoot({ kind: w.splash ? 'orb' : 'bullet', pos: _a.clone(), vel: d.clone().multiplyScalar(w.speed), life: w.range / w.speed, dmg: w.dmg * mul, impact: w.impact * this.st.mods.impact, type: w.type, owner: this, team: this.team, splash: w.splash, color: w.color, w: w.kind === 'beam' ? 0.55 : w.splash ? 1.1 : 0.24, len: w.kind === 'beam' ? 11 : w.splash ? 2 : 5, homing: 0, target: null });
    }
    if (w.recoil > 1 && !this.boss) { this.vel.x -= Math.sin(this.yaw) * w.recoil * 7; this.vel.z -= Math.cos(this.yaw) * w.recoil * 7; }
  }
  launchBits(w: Weapon, B: Battle) {
    this.bitT = 8; if (this.bits.length) return; const k = new Kit(this.spec.paint); funnelBit(k); const g = k.build(); this.bitMat ??= mechMaterial(this.uni); for (let i = 0; i < w.count; i++) { const m = new THREE.Mesh(g, this.bitMat); B.scene.add(m); this.bits.push({ m, p: this.center().add(new V(0, 4, 0)), cd: rand(0.5, 1), i }); }
    this.bitW = w; audio.play('powerup', { at: this.pos, v: 0.6 });
  }
  private bitW: Weapon | null = null;
  private tickBits(dt: number, B: Battle) {
    if (!this.bits.length) return; this.bitT -= dt; if (this.bitT <= 0 || !this.alive) { this.clearBits(); return; } const t = this.isPlayer ? B.lockTarget : this.target, w = this.bitW!;
    for (const b of this.bits) { const an = this.spawnT * 1.3 + (b.i / this.bits.length) * 6.283, c = t?.alive ? t.center(_a) : this.center(_a), R = t?.alive ? 15 + t.r * 1.6 : 6; _b.set(c.x + Math.cos(an) * R, c.y + 4 + Math.sin(an * 2.3 + b.i) * 4, c.z + Math.sin(an) * R); b.p.lerp(_b, 1 - Math.exp(-3.6 * dt)); b.m.position.copy(b.p); b.m.lookAt(c); b.cd -= dt; if (t?.alive && b.cd <= 0 && b.p.distanceTo(c) < 46) { b.cd = rand(0.75, 1.25) * (this.bits.length / w.rate) * 0.45; B.fx.beam(b.p, c, w.color, 0.22, 0.14); B.damage(t, w.dmg * this.dmgMul * this.st.mods.eng, w.impact, 'eng', this, c.clone()); audio.play('funnel', { at: b.p }); } }
  }
  clearBits() { for (const b of this.bits) { b.m.removeFromParent(); } this.bits[0]?.m.geometry.dispose(); this.bits = []; }
  override dispose() { this.clearBits(); this.bitMat?.dispose(); this.model.dispose(); }
}

// ── 非人型單位 ──────────────────────────────────
abstract class Machine extends Unit {
  uni = mechUniforms(); mat = mechMaterial(this.uni); t = rand(10); cd = rand(1, 2.5); protected geos: THREE.BufferGeometry[] = [];
  constructor(team: 0 | 1, public d: EnemyDef, hp: number, dmg: number) { super(team); this.maxHp = this.hp = hp; this.dmg = dmg; this.def = { kin: d.def[0], eng: d.def[1], exp: d.def[2] }; this.stagMax = d.stag; this.name = d.name; this.en = d.en; this.score = d.score; }
  protected part(parent: THREE.Object3D, fn: (k: Kit) => void, pal = { pri: 0x5c6152, sec: 0x2c2f2c, acc: 0xc7762a, glow: 0xff5a2a }) { const k = new Kit(pal); fn(k); const g = k.build(); this.geos.push(g); const m = new THREE.Mesh(g, this.mat); m.castShadow = m.receiveShadow = true; parent.add(m); return m; }
  protected death(dt: number) { this.deadT += dt; this.uni.uDissolve.value = Math.min(1.05, this.deadT * 1.4); this.uni.uBurn.value = 1; if (this.deadT > 0.9) this.gone = true; }
  protected common(dt: number) { this.baseTick(dt); this.t += dt; this.spawnT += dt; if (this.alive) this.uni.uDissolve.value = Math.max(0, 1 - this.spawnT * 1.4); this.uni.uFlash.value = damp(this.uni.uFlash.value, 0, 14, dt); }
  protected shot(B: Battle, from: THREE.Vector3, to: THREE.Vector3, dmg: number, sp: number, o: { splash?: number; color?: number; spread?: number; w?: number; sfx?: string } = {}) { const d = _b.subVectors(to, from).normalize(), s = o.spread ?? 0.02; d.set(d.x + rand(-s, s), d.y + rand(-s, s), d.z + rand(-s, s)).normalize(); const c = o.color ?? 0xff8a4a; B.fx.muzzle(from, d, c, o.splash ? 1.6 : 0.7); audio.play(o.sfx ?? 'rifle2', { at: from }); B.shoot({ kind: o.splash ? 'orb' : 'bullet', pos: from.clone(), vel: d.clone().multiplyScalar(sp), life: 260 / sp, dmg: dmg * this.dmg, impact: dmg * 0.09, type: o.splash ? 'exp' : 'kin', owner: this, team: this.team, splash: o.splash ?? 0, color: c, w: o.w ?? (o.splash ? 1 : 0.26), len: o.splash ? 2 : 4.4, homing: 0, target: null }); }
  override dispose() { super.dispose(); this.geos.forEach((g) => g.dispose()); this.mat.dispose(); }
}
const lead = (t: Unit, from: THREE.Vector3, sp: number, k: number, o = new V()) => { t.center(o); const d = o.distanceTo(from) / sp; return o.addScaledVector(t.vel, d * k); };

export class Drone extends Machine {
  private side = sgnRand(); private burst = 0; private bcd = 0; private hy = rand(9, 17);
  constructor(team: 0 | 1, d: EnemyDef, hp: number, dmg: number) { super(team, d, hp, dmg); this.r = 1.7; this.h = 2.4; this.part(this.root, (k) => { k.box(1.3, 0.8, 2.4, 0, 0, 0, 'pri', { c: 0.2, tx: 0.6, tz: 0.7 }); k.box(0.7, 0.4, 0.5, 0, -0.2, 1.2, 'black', { c: 0.08 }); k.cyl(0.2, 0.2, 0.2, 0, -0.2, 1.5, 'steel', [Math.PI / 2, 0, 0], 10, 'eye'); k.cyl(0.09, 0.09, 1.3, 0, -0.55, 1, 'steel', [Math.PI / 2, 0, 0], 8); k.mir(() => { k.poly([[0, 0.3], [1.7, 0.7], [2.1, 0.1], [1.4, -0.5], [0, -0.5]], 0.14, 0.4, 0.1, -0.1, 'sec', [-Math.PI / 2 + 0.1, 0, 0], 0.04); k.cyl(0.75, 0.75, 0.3, 2.1, 0.2, 0, 'frame', [0, 0, 0], 14, 'black'); k.cyl(0.5, 0.5, 0.34, 2.1, 0.12, 0, 'glow', [0, 0, 0], 12); k.box(0.1, 0.7, 0.8, 0.6, 0.6, -0.9, 'acc', { c: 0.03, tz: 0.4 }); }); }); }
  override center(o = new V()) { return o.copy(this.pos).setY(this.pos.y + 0.6); }
  update(dt: number, B: Battle) {
    this.common(dt); const p = this.pos, v = this.vel, t = this.target; if (!this.alive) { v.y -= 30 * dt; this.root.rotation.z += dt * 7; p.addScaledVector(v, dt); this.root.position.copy(p); this.death(dt); return; }
    if (t) { const dx = t.pos.x - p.x, dz = t.pos.z - p.z, d = Math.hypot(dx, dz) || 1, f = clamp((d - 34) / 14, -1, 1), sp = this.d.speed * (this.stagT > 0 ? 0 : 1); if (Math.random() < dt * 0.4) this.side *= -1; v.x = damp(v.x, ((dx / d) * f - (dz / d) * this.side * 0.8) * sp, 2.4, dt); v.z = damp(v.z, ((dz / d) * f + (dx / d) * this.side * 0.8) * sp, 2.4, dt); const fl = Math.max(B.arena.floor(p.x, p.z, p.y + 8), 0); v.y = damp(v.y, (fl + this.hy + Math.sin(this.t * 1.4) * 2 - p.y) * 1.6, 3, dt); this.yaw = dampAngle(this.yaw, Math.atan2(dx, dz), 6, dt);
      this.cd -= dt; this.bcd -= dt; if (this.cd <= 0 && this.stagT <= 0 && d < 90 && B.token(this)) { this.burst = 4; this.cd = rand(2, 3.6); } if (this.burst > 0 && this.bcd <= 0) { this.burst--; this.bcd = 0.13; _a.set(p.x + Math.sin(this.yaw) * 1.8, p.y - 0.5, p.z + Math.cos(this.yaw) * 1.8); this.shot(B, _a.clone(), lead(t, _a, 120, 0.5, _c), 62, 120, { spread: 0.03, sfx: 'laser1' }); } }
    p.addScaledVector(v, dt); B.arena.push(p, 2.4); p.y = Math.max(3, p.y); this.root.position.copy(p); this.root.rotation.set(clamp(v.length() * 0.008, 0, 0.3), this.yaw, Math.sin(this.t * 2) * 0.1);
  }
}

export class Tank extends Machine {
  private tur = new THREE.Group(); private gun = new THREE.Group(); private ty = 0; private side = sgnRand(); private flip = 0;
  constructor(team: 0 | 1, d: EnemyDef, hp: number, dmg: number, private fixed = false) {
    super(team, d, hp, dmg); this.r = fixed ? 2.6 : 3.3; this.h = fixed ? 7.5 : 4.6; this.solid = fixed;
    if (fixed) this.part(this.root, (k) => { k.cyl(2.8, 2.2, 1.6, 0, 0.8, 0, 'sec', [0, 0, 0], 8); k.cyl(1.4, 1.2, 3.4, 0, 3, 0, 'frame', [0, 0, 0], 10); for (let i = 0; i < 4; i++) k.at(0, 0, 0, () => k.box(0.7, 2.6, 1.6, 0, 1.4, 1.9, 'pri', { c: 0.12, tz: 0.4, oz: -0.5 }), [0, (i * Math.PI) / 2, 0]); });
    else this.part(this.root, (k) => { k.box(4, 1.1, 6, 0, 1.6, 0, 'pri', { c: 0.3, tx: 0.8, tz: 0.8 }); k.mir(() => { k.box(1.2, 1.1, 6.4, 2.2, 1.0, 0, 'sec', { c: 0.25 }); k.box(1, 0.14, 5.4, 2.2, 0.42, 0, 'glow', { c: 0.03 }); k.nozzle(0.42, 0.8, 1.1, 1.6, -3.2, [Math.PI / 2, 0, 0]); k.box(0.8, 0.5, 0.2, 1.2, 1.7, 2.7, 'acc', { c: 0.05 }); }); });
    this.root.add(this.tur); this.tur.position.y = fixed ? 5.4 : 2.7; this.tur.add(this.gun); this.part(this.tur, (k) => { k.box(2.6, 1.2, 3, 0, 0.2, -0.3, 'pri', { c: 0.3, tx: 0.75, tz: 0.75 }); k.box(0.9, 0.3, 0.3, 0.5, 0.75, 0.9, 'black', { c: 0.05 }); k.box(0.7, 0.14, 0.1, 0.5, 0.75, 1.08, 'eye', { c: 0.02 }); k.mir(() => k.box(0.5, 0.8, 1.7, 1.45, 0.2, -0.4, 'sec', { c: 0.12 })); k.box(0.7, 0.2, 1, -0.5, 0.86, -0.6, 'acc', { c: 0.05 }); });
    this.part(this.gun, (k) => { if (fixed) k.mir(() => { k.cyl(0.18, 0.18, 3.6, 0.45, 0.1, 2.4, 'steel', [Math.PI / 2, 0, 0], 10, 'black'); k.cyl(0.28, 0.28, 0.7, 0.45, 0.1, 1.3, 'frame', [Math.PI / 2, 0, 0], 10); }); else { k.cyl(0.26, 0.3, 4.4, 0, 0.1, 3, 'steel', [Math.PI / 2, 0, 0], 12, 'black'); k.cyl(0.42, 0.42, 0.8, 0, 0.1, 5, 'frame', [Math.PI / 2, 0, 0], 10, 'black'); } });
  }
  update(dt: number, B: Battle) {
    this.common(dt); const p = this.pos, v = this.vel, t = this.target; if (!this.alive) { this.death(dt); return; } if (!t) return; this.tur.getWorldPosition(_a); const sp = this.fixed ? 170 : 125; lead(t, _a, sp, 0.65, _c); const dx = _c.x - _a.x, dz = _c.z - _a.z, d = Math.hypot(dx, dz) || 1, stun = this.stagT > 0;
    if (!this.fixed) { this.flip -= dt; if (this.flip <= 0) { this.flip = rand(2, 5); this.side *= -1; } const f = clamp((d - 58) / 20, -1, 1), s = this.d.speed * (stun ? 0 : 1); v.x = damp(v.x, ((dx / d) * f - (dz / d) * this.side * 0.7) * s, 1.8, dt); v.z = damp(v.z, ((dz / d) * f + (dx / d) * this.side * 0.7) * s, 1.8, dt); p.x += v.x * dt; p.z += v.z * dt; if (B.arena.push(p, this.r)) this.side *= -1; if (v.lengthSq() > 4) this.yaw = dampAngle(this.yaw, Math.atan2(v.x, v.z), 2, dt); this.root.position.set(p.x, p.y + Math.sin(this.t * 2.2) * 0.16, p.z); if (Math.random() < dt * 6) B.fx.dust(p.x, 0, p.z, 1, B.arena.look.dust, 1.6, 6); } else this.root.position.copy(p);
    this.root.rotation.y = this.yaw; if (!stun) this.ty = turnTo(this.ty, Math.atan2(dx, dz), 1.6 * dt); this.tur.rotation.y = this.ty - this.yaw; this.gun.rotation.x = damp(this.gun.rotation.x, clamp(-Math.atan2(_c.y - _a.y, d), -0.9, 0.15), 5, dt); this.gun.position.z = damp(this.gun.position.z, 0, 5, dt);
    this.cd -= dt; if (this.cd <= 0 && !stun && d < 170 && Math.abs(wrapPi(Math.atan2(dx, dz) - this.ty)) < 0.08 && B.token(this) && B.arena.sees(_a, t.center(_b))) { this.gun.position.z = -0.9; const m = _a.clone().add(_b.set(Math.sin(this.ty), 0, Math.cos(this.ty)).multiplyScalar(this.fixed ? 4 : 5.4)); if (this.fixed) { this.cd = this.burstN++ % 5 === 4 ? 2.4 : 0.16; this.shot(B, m, _c.clone(), 74, sp, { spread: 0.02 }); } else { this.cd = rand(2.6, 4); this.shot(B, m, _c.clone(), 620, sp, { splash: 7, sfx: 'cannon' }); } }
  }
  private burstN = 0;
}

export class Reactor extends Machine {
  private ring = new THREE.Group();
  constructor(team: 0 | 1, d: EnemyDef, hp: number) {
    super(team, d, hp, 0); this.r = 3.4; this.h = 13; this.solid = true; this.objective = true; const pal = team ? { pri: 0x5c6152, sec: 0x2c2f2c, acc: 0xc7762a, glow: 0xff5a2a } : { pri: 0xc8ccd2, sec: 0x2c4a78, acc: 0xe8b030, glow: 0x40d8ff };
    this.part(this.root, (k) => { k.cyl(3.8, 3.2, 1.6, 0, 0.8, 0, 'sec', [0, 0, 0], 8); k.cyl(1.5, 1.5, 8, 0, 5.8, 0, 'glow', [0, 0, 0], 12); for (let i = 0; i < 4; i++) k.at(0, 0, 0, () => { k.box(0.9, 11, 1.1, 0, 6, 2.5, 'pri', { c: 0.2, tz: 0.7, oz: -0.5 }); k.box(0.4, 1.6, 0.2, 0, 5, 3.1, 'acc', { c: 0.05 }); }, [0, (i * Math.PI) / 2, 0]); k.cyl(2.8, 1.8, 1.6, 0, 11.8, 0, 'sec', [0, 0, 0], 8); k.cyl(0.3, 0.1, 2.4, 0, 13.6, 0, 'steel', [0, 0, 0], 8); }, pal);
    this.root.add(this.ring); this.ring.position.y = 6; this.part(this.ring, (k) => { for (let i = 0; i < 12; i++) k.at(0, 0, 0, () => k.box(1.3, 0.5, 0.3, 0, 0, 3.9, i % 3 ? 'steel' : 'eye', { c: 0.05 }), [0, (i / 12) * 6.283, 0]); }, pal);
  }
  update(dt: number, B: Battle) { this.common(dt); this.root.position.copy(this.pos); this.ring.rotation.y += dt * 1.2; this.ring.position.y = 6 + Math.sin(this.t) * 1.6; this.uni.uGlow.value = 0.8 + Math.sin(this.t * 4) * 0.25; if (!this.alive) this.death(dt); else if (this.hp < this.maxHp * 0.4 && Math.random() < dt * 4) B.fx.sparks(this.center(_a).add(_b.set(rand(-2, 2), rand(-4, 4), rand(-2, 2))), 6, 0xffc060); }
  override die(B: Battle) { super.die(B); B.fx.explode(this.center(), 3, 0x60c8ff); if (this.team) B.blast(this.center(), 22, 900, 120, 'exp', null, 1); }
}

/** 六足要塞：每足以 IK 踏步 */
export class Spider extends Machine {
  private body = new THREE.Group(); private tur = new THREE.Group(); private ty = 0; private legs: { a: THREE.Group; b: THREE.Group; foot: THREE.Vector3; from: THREE.Vector3; to: THREE.Vector3; t: number; ang: number }[] = []; private side = 1; private gcd = 0; private burst = 0; muz = new THREE.Object3D(); private crouch = 0;
  constructor(team: 0 | 1, d: EnemyDef, hp: number, dmg: number) {
    super(team, d, hp, dmg); this.r = 7; this.h = 15; this.boss = true; const pal = { pri: 0x4a2f38, sec: 0x24232a, acc: 0xd9a441, glow: 0xff3a4a };
    this.root.add(this.body); this.part(this.body, (k) => { k.box(8, 3.2, 10, 0, 0, 0, 'pri', { c: 0.9, tx: 0.7, tz: 0.7 }); k.box(9, 1.2, 8, 0, -1.4, 0, 'sec', { c: 0.4 }); k.box(5, 3, 7, 0, 0.6, -7, 'pri', { c: 1, tx: 0.6, tz: 0.6, oz: 1.4 }); for (let i = 0; i < 4; i++) k.box(3.2, 0.3, 0.6, 0, 2.2 - i * 0.2, -5.6 - i * 1.3, 'hot', { c: 0.08 }); k.box(3, 1.6, 2, 0, 0, 5.4, 'sec', { c: 0.4 }); for (const x of [-1, -0.35, 0.35, 1]) k.cyl(0.3, 0.3, 0.3, x, 0.2 + Math.abs(x) * 0.4, 6.45, 'steel', [Math.PI / 2, 0, 0], 10, 'eye'); k.mir(() => { k.poly([[0, 0], [2, 0.6], [3.4, 3.6], [1.2, 2]], 0.5, 2.6, 1, -2, 'acc', [0, 0.3, 0], 0.1); k.box(1.4, 1.6, 4, 3.6, 1.6, 0, 'sec', { c: 0.3 }); for (let i = 0; i < 6; i++) k.cyl(0.32, 0.32, 0.2, 3.3 + (i % 2) * 0.7, 2.45, -1.2 + Math.floor(i / 2) * 1.1, 'steel', [0, 0, 0], 8, 'hot'); }); }, pal);
    this.body.add(this.tur); this.tur.position.set(0, 2.6, 0.6); this.part(this.tur, (k) => { k.cyl(2.2, 1.8, 1, 0, -0.4, 0, 'frame', [0, 0, 0], 14); k.box(3.4, 1.8, 4.4, 0, 0.8, 0, 'pri', { c: 0.5, tx: 0.7, tz: 0.7 }); k.box(1.2, 1.2, 8, 0, 0.8, 5, 'sec', { c: 0.25, tz: 0.95 }); k.mir(() => k.box(0.3, 0.5, 6.6, 0.72, 0.8, 5.2, 'glow', { c: 0.05 })); k.cyl(0.8, 0.8, 1, 0, 0.8, 9.2, 'steel', [Math.PI / 2, 0, 0], 12, 'glow'); k.mir(() => { k.cyl(0.2, 0.2, 3, 1.6, 0.6, 3, 'steel', [Math.PI / 2, 0, 0], 8, 'black'); k.box(0.7, 0.7, 1.4, 1.6, 0.6, 1.4, 'acc', { c: 0.1 }); }); }, pal); this.muz.position.set(0, 0.8, 10); this.tur.add(this.muz);
    for (let i = 0; i < 6; i++) { const s = i % 2 ? 1 : -1, ang = s * (Math.PI / 2 + (Math.floor(i / 2) - 1) * -0.85), a = new THREE.Group(), b = new THREE.Group(); a.add(b); b.position.y = -8; this.root.add(a); this.part(a, (k) => { k.cyl(1, 1, 1.8, 0, 0, 0, 'frame', [0, 0, Math.PI / 2], 12, 'steel'); k.box(1.5, 7.4, 1.8, 0, -4, 0, 'pri', { c: 0.35, tx: 1.2, tz: 1.3 }); k.box(0.7, 5, 0.4, 0, -4, 1, 'acc', { c: 0.1 }); }, pal); this.part(b, (k) => { k.cyl(1, 1, 1.9, 0, 0, 0, 'steel', [0, 0, Math.PI / 2], 12, 'frame'); k.box(1.3, 9, 1.5, 0, -5, 0, 'sec', { c: 0.3, tx: 1.3, tz: 1.4 }); k.cyl(0.7, 0.05, 3, 0, -10.6, 0, 'steel', [Math.PI, 0, 0], 8); k.box(1.5, 1.8, 0.4, 0, -2.6, 0.9, 'pri', { c: 0.1 }); k.box(0.2, 4, 0.2, 0, -5.6, 0.86, 'glow', { c: 0.04 }); }, pal); this.legs.push({ a, b, foot: new V(), from: new V(), to: new V(), t: 1, ang }); }
  }
  override center(o = new V()) { return o.set(this.pos.x, this.pos.y + 9.4 - this.crouch * 4, this.pos.z); }
  private rest(l: (typeof this.legs)[number], o: THREE.Vector3) { const a = l.ang + this.yaw; return o.set(this.pos.x + Math.sin(a) * 12.5, 0, this.pos.z + Math.cos(a) * 12.5); }
  update(dt: number, B: Battle) {
    this.common(dt); const p = this.pos, v = this.vel, t = this.target; if (this.spawnT <= dt * 1.5) for (const l of this.legs) this.rest(l, l.foot); if (!this.alive) { this.crouch = damp(this.crouch, 1.4, 3, dt); if (Math.random() < dt * 10) B.fx.explode(this.center(_a).add(_b.set(rand(-6, 6), rand(-2, 4), rand(-6, 6))), 1); this.deadT += dt; this.uni.uDissolve.value = clamp((this.deadT - 1.4) * 0.8, 0, 1.05); if (this.deadT > 2.8) this.gone = true; } const stun = this.stagT > 0 || !this.alive, busy = B.bossBusy > 0;
    if (t && this.alive) { const dx = t.pos.x - p.x, dz = t.pos.z - p.z, d = Math.hypot(dx, dz) || 1; const f = clamp((d - 48) / 16, -1, 1), s = this.d.speed * (stun || busy ? 0 : 1) * (this.phase ? 1.35 : 1); if (Math.random() < dt * 0.2) this.side *= -1; v.x = damp(v.x, ((dx / d) * f - (dz / d) * this.side * 0.6) * s, 2, dt); v.z = damp(v.z, ((dz / d) * f + (dx / d) * this.side * 0.6) * s, 2, dt); if (!stun) { this.yaw = turnTo(this.yaw, Math.atan2(dx, dz), 0.7 * dt); this.ty = turnTo(this.ty, Math.atan2(dx, dz), 1.5 * dt); }
      this.gcd -= dt; if (!stun && !busy) { if (this.gcd <= 0) { this.burst = (this.burst + 1) % 14; this.gcd = this.burst ? 0.1 : 1.7; this.center(_a); const q = this.burst % 2 ? 1 : -1; _a.set(_a.x + Math.sin(this.ty) * 5 + Math.cos(this.ty) * q * 1.6, _a.y + 3, _a.z + Math.cos(this.ty) * 5 - Math.sin(this.ty) * q * 1.6); this.shot(B, _a.clone(), lead(t, _a, 150, 0.55, _c), 68, 150, { spread: 0.03, color: 0xff5a5a }); } } }
    p.x += v.x * dt; p.z += v.z * dt; const L = Math.hypot(p.x, p.z), R = B.arena.R - 16; if (L > R) { p.x *= R / L; p.z *= R / L; } B.arena.push(p, 6); this.crouch = damp(this.crouch, stun ? 1 : 0, 6, dt); const by = 9 - this.crouch * 4.4 + Math.sin(this.t * 1.6) * 0.25;
    this.root.position.copy(p); this.root.rotation.y = this.yaw; this.body.position.y = by; this.body.rotation.set(Math.sin(this.t * 1.3) * 0.02 + this.crouch * 0.12, 0, this.crouch * 0.1); this.tur.rotation.y = this.ty - this.yaw;
    const moving = this.legs.filter((l) => l.t < 1).length; this.legs.forEach((l, i) => {
      this.rest(l, _a).addScaledVector(v, 0.22); if (l.t < 1) { l.t = Math.min(1, l.t + dt * 4.2); l.foot.lerpVectors(l.from, l.to, l.t); l.foot.y = Math.sin(l.t * Math.PI) * 3.6; if (l.t >= 1) { B.fx.dust(l.foot.x, 0, l.foot.z, 5, B.arena.look.dust, 1.4, 9); audio.play('step', { at: l.foot, v: 1.6, rate: 0.6 }); B.shake(0.16, l.foot); } } else if (_a.distanceTo(l.foot) > 4.6 && moving < 3 && !(this.legs[(i + 2) % 6]!.t < 1)) { l.from.copy(l.foot); l.to.copy(_a).setY(0); l.t = 0; }
      const hx = Math.sin(l.ang) * 4.6, hz = Math.cos(l.ang) * 4.6; l.a.position.set(hx, by - 0.6, hz); _b.copy(l.foot).sub(p).applyAxisAngle(UP, -this.yaw).sub(l.a.position); const q = Math.atan2(_b.x, _b.z), hd = Math.hypot(_b.x, _b.z), A = 8, C = 12, D = clamp(Math.hypot(hd, _b.y), 5, A + C - 0.1), ba = Math.atan2(hd, -_b.y), al = Math.acos(clamp((A * A + D * D - C * C) / (2 * A * D), -1, 1)), be = Math.PI - Math.acos(clamp((A * A + C * C - D * D) / (2 * A * C), -1, 1)); l.a.rotation.set(-(ba + al), q, 0, 'YXZ'); l.b.rotation.x = be;
    });
  }
}
export function mechFromDef(d: EnemyDef, hp: number, dmg: number, team: 0 | 1): Mech {
  const b = d.speed, m = new Mech(team, d.spec!, { ap: hp, def: { kin: d.def[0], eng: d.def[1], exp: d.def[2] }, stability: d.stag, walk: b * 0.5, boost: b, dash: b * 2, dashEn: 26, lift: 20, enCap: 120, enRegen: 30, aim: 1, mods: { ...plainMods(), melee: 0.6 } }, { right: d.right ?? null, left: d.left ?? null, shoulder: d.shoulder ?? null }, d.scale ?? 1);
  m.name = d.name; m.en = d.en; m.boss = !!d.boss; m.ace = !!d.ace; m.score = d.score; m.dmg = dmg; m.def0 = d; m.phases = d.phases ?? 1; m.fly = !!d.fly; m.hover = d.fly ? 9 : 0; return m;
}
