import * as THREE from 'three';
import { clamp, rand, sgnRand } from '../core/math';
import { audio } from '../core/audio';
import type { Ability } from '../data/enemies';
import type { Battle } from './battle';
import { Mech, Spider, type Unit } from './units';
import { F } from './fx';

const V = THREE.Vector3, _a = new V(), _b = new V(), _c = new V();
interface Mind { side: number; flip: number; fire: number; rest: number; think: number; jump: number; stuck: number; next: number; act: Act | null; last: Ability | null }
interface Act { t: number; dur: number; tick(dt: number, t: number): void }
const minds = new WeakMap<Unit, Mind>();
const mind = (u: Unit) => { let m = minds.get(u); if (!m) minds.set(u, (m = { side: sgnRand(), flip: rand(1, 3), fire: 0, rest: rand(0.6, 2), think: 0, jump: 0, stuck: 0, next: rand(4, 6), act: null, last: null })); return m; };

/** 人型機 AI：維持距離、側移、看見彈幕時瞬衝、點放射擊、突進斬 */
export function thinkMech(u: Mech, dt: number, B: Battle) {
  const br = u.def0!.brain!, m = mind(u), c = u.ctl, t = u.target; c.dash = c.jump = c.right = c.left = c.shoulder = false; c.boost = true; if (!t?.alive || u.stagT > 0 || B.state !== 'play') { c.x = c.z = 0; return; }
  const dx = t.pos.x - u.pos.x, dz = t.pos.z - u.pos.z, d = Math.hypot(dx, dz) || 1, nx = dx / d, nz = dz / d, busy = B.bossBusy > 0 && u.boss, hot = 1 + B.cfg.diff * 0.22 + u.phase * 0.2;
  m.flip -= dt; if (m.flip <= 0) { m.flip = rand(1.1, 3.2); if (Math.random() < 0.6) m.side *= -1; }
  const want = br.range * (t.solid ? 0.8 : 1) + u.r + t.r; let f = clamp((d - want) / 13, -1, 1); if (u.scale > 2 && f < 0) f = 0; let mx = nx * f - nz * m.side * 0.85, mz = nz * f + nx * m.side * 0.85;
  const L = Math.hypot(u.pos.x, u.pos.z); if (L > B.arena.R - 16) { mx -= (u.pos.x / L) * 1.4; mz -= (u.pos.z / L) * 1.4; if (Math.random() < dt * 2) m.side *= -1; }
  for (const o of B.units) if (o !== u && o.alive && o.team === u.team) { const ex = u.pos.x - o.pos.x, ez = u.pos.z - o.pos.z, e = Math.hypot(ex, ez); if (e < 14 && e > 0.1) { mx += (ex / e) * (1 - e / 14); mz += (ez / e) * (1 - e / 14); } }
  const ml = Math.hypot(mx, mz) || 1; mx /= ml; mz /= ml; if (busy) { mx *= 0.15; mz *= 0.15; } c.x = mx; c.z = mz;
  // 被擋住時沿牆繞行或跳越
  const want2 = u.st.boost * 0.35, v = Math.hypot(u.vel.x, u.vel.z); if (v < want2 && ml > 0.3 && !u.melee && !busy) { m.stuck += dt; if (m.stuck > 0.5) { m.stuck = 0; m.side *= -1; m.jump = u.scale < 2 ? 1 : 0; } } else m.stuck = Math.max(0, m.stuck - dt);
  // 預判射擊
  u.muzzle('right', 0, _a); const w = u.right?.w; const sp = w?.kind === 'rail' ? 1e5 : (w?.speed ?? 200); t.center(_b); const td = _b.distanceTo(_a) / sp, err = (1 - br.acc) * 5.5; _b.addScaledVector(t.vel, td * (0.4 + br.acc * 0.6)); if (u.right?.chg && w?.charge) { const k = u.right.chg / w.charge; u.aimPoint.lerp(_b, k > 0.78 ? 0 : 1 - Math.exp(-9 * dt)); } else { _b.x += Math.sin(u.spawnT * 1.9 + u.maxHp) * err; _b.y += Math.sin(u.spawnT * 2.7) * err * 0.4; _b.z += Math.cos(u.spawnT * 2.3) * err; u.aimPoint.lerp(_b, 1 - Math.exp(-10 * dt)); }
  c.face = Math.atan2(u.aimPoint.x - u.pos.x, u.aimPoint.z - u.pos.z); c.pitch = Math.atan2(u.aimPoint.y - _a.y, d);
  m.think -= dt; const sees = m.think <= 0 ? ((m.think = 0.25), ((u as unknown as { see: boolean }).see = B.arena.sees(u.center(_c), t.center(_a)))) : (u as unknown as { see: boolean }).see;
  if (busy) return; m.rest -= dt * hot; m.fire -= dt;
  if (m.fire > 0 || u.right?.chg) c.right = true; else if (m.rest <= 0 && sees && d < 190 && u.right && u.right.rel <= 0 && B.token(u)) { m.fire = br.burst * rand(0.7, 1.3); m.rest = br.rest * rand(0.7, 1.4) + m.fire; c.right = true; }
  if (u.left && u.left.w.kind !== 'melee' && u.left.w.kind !== 'shield' && m.fire > 0) c.left = true;
  if (u.shoulder && u.shoulder.rel <= 0 && sees && d > 18 && Math.random() < dt * 0.55 * hot && B.token(u)) c.shoulder = true;
  if (u.left?.w.kind === 'melee' && br.melee > 0) { if (u.melee) c.left = true; else if (d < 34 && u.left.rel <= 0 && Math.random() < dt * br.melee * 1.25 * hot && B.token(u)) { c.left = true; B.fx.p({ x: u.pos.x, y: u.pos.y + u.h * 0.8, z: u.pos.z, s0: 5, s1: 2, life: 0.32, color: 0xff6a48, hdr: 4, f: F.Star }); audio.play('alert', { at: u.pos, v: 0.7 }); } }
  // 閃避來襲彈
  if (br.dash > 0 && u.dashCd <= 0 && u.energy > u.st.dashEn * 1.4) { if (B.threat(u) && Math.random() < dt * br.dash * 9) { c.dash = true; const s = sgnRand(); c.x = -nz * s; c.z = nx * s; m.side = s; } else if (d > want * 1.7 && Math.random() < dt * br.dash) { c.dash = true; c.x = nx; c.z = nz; } }
  if (!u.fly) { if (m.jump > 0) { m.jump -= dt; c.jump = true; } else if (Math.random() < dt * br.jump * 0.5) m.jump = rand(0.35, 1.1); }
}

const DUR: Record<Ability, [number, number]> = { sweep: [3.9, 1.8], rain: [3, 2], stomp: [2.6, 1.6], barrage: [1.8, 2.4], charge: [1.8, 1.2], spiral: [4, 2], summon: [1, 4], funnels: [0.6, 5], lance: [2.9, 1.6] };
/** 首領特殊招式排程與階段轉換 */
export function thinkBoss(u: Unit, dt: number, B: Battle) {
  const m = mind(u), ab = u instanceof Spider ? u.d.abilities : u instanceof Mech ? u.def0?.abilities : undefined; if (!ab?.length || !u.alive) { B.bossBusy = 0; return; }
  if (u.phase < u.phases - 1 && u.hp < u.maxHp * (1 - (u.phase + 1) / u.phases)) { u.phase++; m.act = null; B.bossBusy = 0; m.next = 1.4; u.iT = 1.8; u.stag = 0; u.stagT = 0; u.dmg *= 1.12; B.phaseShift(u); return; }
  if (u.stagT > 0) { m.act = null; B.bossBusy = 0; m.next = Math.max(m.next, 1); return; }
  if (m.act) { m.act.t += dt; B.bossBusy = m.act.dur - m.act.t; m.act.tick(dt, m.act.t); if (m.act.t >= m.act.dur) { m.act = null; B.bossBusy = 0; } return; }
  m.next -= dt; if (m.next > 0 || !u.target?.alive) return; let pool = ab.filter((a) => a !== m.last); if (B.units.filter((x) => x.team === u.team && x.alive).length > 3) pool = pool.filter((a) => a !== 'summon'); if (!pool.length) pool = [...ab]; const a = pool[Math.floor(Math.random() * pool.length)]!; m.last = a; const [dur, gap] = DUR[a]; m.next = (gap + rand(0.8, 2)) / (1 + u.phase * 0.35 + B.cfg.diff * 0.15); m.act = { t: 0, dur, tick: make(a, u, B) }; B.bossBusy = dur;
}
function make(a: Ability, u: Unit, B: Battle): Act['tick'] {
  const t = u.target!, muz = (o: THREE.Vector3) => (u instanceof Spider ? u.muz.getWorldPosition(o) : u instanceof Mech ? (u.right ? u.muzzle('right', 0, o) : u.center(o)) : u.center(o)), k = u.phase; let n = 0, fired = false, acc = 0; const dir = new V();
  const warn = () => { u.center(_a); B.fx.p({ x: _a.x, y: _a.y + u.h * 0.3, z: _a.z, s0: u.h * 0.8, s1: 2, life: 0.45, color: 0xff6a48, hdr: 4, f: F.Star }); audio.play('alert', { at: u.pos }); }; if (a !== 'funnels') warn();
  switch (a) {
    case 'sweep': { const c = u instanceof Spider ? 0xff4a5a : 0xffa04a, w = u instanceof Spider || u.h > 16 ? 2.6 : 1.7; audio.play('charge', { at: u.pos, rate: 0.6 }); return (dt, tt) => { muz(_a); t.center(_b); if (tt < 1.3) { dir.subVectors(_b, _a).normalize(); const o = _c.copy(_a).addScaledVector(dir, B.arena.ray(_a, dir, 300)); B.laserSight(_a, o, tt / 1.3); B.fx.p({ x: _a.x, y: _a.y, z: _a.z, s0: 2 + tt * 5, s1: 0.5, life: 0.07, color: 0xffc090, hdr: 4, f: F.Star }); if (u instanceof Mech) u.aimR = 0.5; return; }
        if (!fired) { fired = true; audio.play('beam1', { at: u.pos, rate: 0.5 }); audio.play('bassboom', { at: u.pos }); B.shake(0.7, u.pos); dir.applyAxisAngle(_c.set(0, 1, 0), 0.5 * (n = Math.random() < 0.5 ? 1 : -1)); } _c.subVectors(_b, _a).normalize(); dir.lerp(_c, 1 - Math.exp(-(1.15 + k * 0.25) * dt)).normalize(); if (u instanceof Mech) { u.aimR = 0.5; u.aimPoint.copy(_a).addScaledVector(dir, 80); } const L = B.arena.ray(_a, dir, 320); const e = new V().copy(_a).addScaledVector(dir, L); B.fx.beam(_a, e, c, w, 0.09); B.fx.sparks(e, 3, c, 30); if (Math.random() < dt * 14 && e.y < 1) B.fx.scorch(e.x, e.z, 3); B.shake(0.12, u.pos); acc += dt; if (acc > 0.1) { acc = 0; B.beamHit(u, _a, e, w, 210 * u.dmg, 34, 'eng'); } }; }
    case 'stomp': { audio.play('charge', { at: u.pos, rate: 0.5 }); const waves: { r: number; hit: boolean }[] = []; const reps = 1 + k; return (dt, tt) => { if (tt < 0.9) { if (!n) { n = 1; B.fx.telegraph(u.pos.x, u.pos.z, 16 + u.r, 0.9); } return; } const q = Math.floor((tt - 0.9) / 0.5); if (q < reps && waves.length <= q) { waves.push({ r: u.r, hit: false }); audio.play('slam', { at: u.pos }); B.shake(1, u.pos); B.fx.ring(_a.set(u.pos.x, 0.5, u.pos.z), 85, 1.35, 0xb8a88c, true, 0.95); B.fx.dust(u.pos.x, 0, u.pos.z, 30, B.arena.look.dust, 5, 34); if (u instanceof Mech) u.model.land(6); }
        for (const w of waves) { w.r += 60 * dt; for (const f of B.foes(u.team)) { const d = Math.hypot(f.pos.x - u.pos.x, f.pos.z - u.pos.z); if (!w.hit && Math.abs(d - w.r) < 3.4 && f.pos.y < 2.4) { if (f === B.player) w.hit = true; B.damage(f, 760 * u.dmg, 160, 'exp', u, f.center(new V()), { big: true }); f.vel.y = 16; } } } }; }
    case 'rain': { const cnt = 7 + k * 3, pts: { x: number; z: number; t: number }[] = []; return (_dt, tt) => { while (n < cnt && tt > n * 0.16) { const r = n % 3 === 0 ? 3 : 24, x = t.pos.x + t.vel.x * (n % 3 === 0 ? 0.55 : 0) + rand(-r, r), z = t.pos.z + t.vel.z * (n % 3 === 0 ? 0.55 : 0) + rand(-r, r); pts.push({ x, z, t: tt + 1.15 }); B.fx.telegraph(x, z, 8.5, 1.15); n++; } for (let i = pts.length - 1; i >= 0; i--) { const p = pts[i]!; if (tt >= p.t) { pts.splice(i, 1); B.fx.beam(_a.set(p.x, 150, p.z), _b.set(p.x, 0, p.z), 0xff6a4a, 3, 0.35); B.fx.explode(_b.set(p.x, 1, p.z), 1.25, 0xff6a4a); audio.play('boom', { at: _b }); B.blast(new V(p.x, 1, p.z), 9, 640 * u.dmg, 90, 'eng', u, u.team); } } }; }
    case 'barrage': return (_dt, tt) => { const cnt = 14 + k * 6; while (n < cnt && tt > 0.5 + n * 0.055) { u.center(_a); _a.y += u.h * 0.35; const s = n % 2 ? 1 : -1; _b.set(Math.cos(u.yaw) * s * rand(0.4, 1), rand(1, 1.7), -Math.sin(u.yaw) * s * rand(0.4, 1)).normalize(); B.missile(u, _a.clone().addScaledVector(_b, 2), _b.clone().multiplyScalar(52), 230 * u.dmg, 22, t, { speed: 72, homing: 1.5 + k * 0.25, splash: 5.5, delay: 0.35 }); n++; if (n % 2) audio.play('missile', { at: u.pos }); } };
    case 'charge': return (_dt, tt) => { if (!(u instanceof Mech) || !u.left) return; if (tt < 0.55) { u.model.uni.uFlash.value = 0.6; return; } if (n < 2 + k && !u.melee) { n++; u.left.ammo = 9; u.left.rel = 0; u.startMelee(n % (u.left.w.combo ?? 1), u.left, B); if (u.melee) (u.melee as { lunge: number }).lunge = 0.85; audio.play('dash', { at: u.pos }); u.iT = 0; } };
    case 'spiral': return (dt, tt) => { if (tt < 0.7) return; acc += dt; const arms = 3 + k; while (acc > 0.11) { acc -= 0.11; n++; u.center(_a); for (let i = 0; i < arms; i++) { const an = n * 0.21 + (i / arms) * 6.283, y = t.center(_b).y - _a.y, d = Math.max(20, Math.hypot(t.pos.x - u.pos.x, t.pos.z - u.pos.z)); B.shoot({ kind: 'bullet', pos: _a.clone(), vel: new V(Math.sin(an), clamp(y / d, -0.7, 0.4), Math.cos(an)).multiplyScalar(48), life: 4, dmg: 190 * u.dmg, impact: 26, type: 'eng', owner: u, team: u.team, splash: 0, color: 0xd07aff, w: 1.5, len: 1.5, homing: 0, target: null }); } if (n % 4 === 0) audio.play('laser1', { at: u.pos }); } };
    case 'summon': return () => { if (!fired) { fired = true; B.spawn('drone', 2 + k); if (u.h > 16) B.spawn('grunt', 1); } };
    case 'funnels': return () => { if (!fired && u instanceof Mech) { fired = true; u.launchBits({ kind: 'funnel', type: 'eng', dmg: 85, impact: 9, rate: 2.2, mag: 1, reload: 1, speed: 1, range: 100, spread: 0, count: 6, splash: 0, homing: 0, en: 0, color: 0xc07aff, sfx: 'funnel', recoil: 0, model: '' }, B); } };
    case 'lance': return (_dt, tt) => { const q = Math.floor(tt / 0.9), s = tt - q * 0.9; if (q > 2) return; muz(_a); if (u instanceof Mech) u.aimR = 0.5; if (s < 0.68) { if (s < 0.52) { t.center(_b).addScaledVector(t.vel, 0.12); dir.subVectors(_b, _a).normalize(); } B.laserSight(_a, _b.copy(_a).addScaledVector(dir, B.arena.ray(_a, dir, 320)), s / 0.68); } else if (n <= q) { n = q + 1; const e = _a.clone().addScaledVector(dir, B.arena.ray(_a, dir, 320)); B.fx.beam(_a, e, 0xff5a4a, 1.1, 0.32); audio.play('rail', { at: u.pos }); B.fx.explode(e, 0.8, 0xff5a4a); B.beamHit(u, _a, e, 1.4, 820 * u.dmg, 90, 'eng'); } };
  }
}
