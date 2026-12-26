import * as THREE from 'three';
import { audio } from '../core/audio';
import { clamp, rand, wrapPi } from '../core/math';
import { skCd, skPower, SKILL, type SkillDef, type SkillId } from '../data/skills';
import type { Battle } from './battle';
import { F } from './fx';
import { COLD, face, HOT, WHITE } from './skillfx';
import type { Unit } from './units';

const V = THREE.Vector3, _a = new V(), _b = new V(), _c = new V(), DOWN = new V(0, -1, 0);
export interface SkillRt { def: SkillDef; lv: number; cd: number; max: number }
/** 進行中的技能：seq 為定時事件，tick 每步執行，end 在結束或戰鬥中止時清理 */
export interface Act { t: number; dur: number; seq: [number, () => void][]; tick?: (dt: number, t: number) => void; end?: () => void }
export const skillRt = (id: SkillId, lv: number): SkillRt => ({ def: SKILL[id], lv, cd: 0, max: skCd(SKILL[id], lv) });

/** 目標點：鎖定目標 → 視野內最近敵機 → 鏡頭前方地面 */
function aimAt(B: Battle, range = 130, ahead = 46): { u: Unit | null; p: THREE.Vector3 } {
  const p = B.player, l = B.lockTarget; let u: Unit | null = l?.alive && l.pos.distanceTo(p.pos) < range ? l : null;
  if (!u) u = inView(B, range)[0] ?? null; const q = u ? u.pos.clone() : p.pos.clone().add(_a.set(Math.sin(B.cam.yaw), 0, Math.cos(B.cam.yaw)).multiplyScalar(ahead)); q.y = B.arena.floor(q.x, q.z, u ? u.pos.y + 2 : p.pos.y); return { u, p: q };
}
/** 轟炸航線：優先橫越畫面，若被高樓擋住則改走最空曠的方向 */
function clearRun(B: Battle, q: THREE.Vector3, side: number) { let best = side, sc = -1; for (const o of [0.3, Math.PI - 0.3, 0, Math.PI, 0.8, -0.8, 1.571, -1.571]) { let n = 0; for (let s = -39; s <= 39; s += 13) if (B.arena.floor(q.x + Math.sin(side + o) * s, q.z + Math.cos(side + o) * s, 60) <= q.y + 3) n++; if (n > sc) { sc = n; best = side + o; } } return best; }
const inView = (B: Battle, range: number, ang = 0.95) => B.foes(0).filter((e) => e.pos.distanceTo(B.player.pos) < range && Math.abs(wrapPi(Math.atan2(e.pos.x - B.player.pos.x, e.pos.z - B.player.pos.z) - B.cam.yaw)) < ang).sort((a, b) => (a === B.lockTarget ? -1 : b === B.lockTarget ? 1 : a.pos.distanceTo(B.player.pos) - b.pos.distanceTo(B.player.pos)));
const near = (B: Battle, p: THREE.Vector3, r: number) => B.foes(0).filter((e) => Math.hypot(e.pos.x - p.x, e.pos.z - p.z) < r + e.r);
const inside = (B: Battle, p: THREE.Vector3) => { const L = Math.hypot(p.x, p.z), R = B.arena.R - 4; if (L > R) { p.x *= R / L; p.z *= R / L; } return p; };

/** 建立技能動作；回傳字串代表目前不能施放的原因（不消耗電能） */
export function make(B: Battle, id: SkillId, lv: number): Act | string {
  const p = B.player, fx = B.fx, S = B.sfx, K = skPower(SKILL[id], lv), U = B.cfg.frame.power * p.dmgMul * (id === 'repair' || id === 'shield' || id === 'chrono' ? 1 : K), dust = B.arena.look.dust, big = { big: true };
  const hurt = (e: Unit, k: number, imp: number, type: 'kin' | 'eng' | 'exp', at = e.center(new V())) => B.damage(e, U * k, imp, type, p, at, big);
  switch (id) {
    case 'salvo': {
      const list = inView(B, 190), seq: Act['seq'] = []; audio.play('alert', { v: 0.5 });
      for (let i = 0; i < 18; i++) seq.push([0.12 + i * 0.045, () => { const s = i % 2 ? 1 : -1, a = p.yaw; p.muzzle('shoulder', i, _a); if (!p.shoulder) p.center(_a).add(_b.set(-Math.cos(a) * s * 1.6, 3, Math.sin(a) * s * 1.6)); const side = s * rand(0.15, 0.75), up = rand(0.9, 1.9); _b.set(Math.sin(a) * 0.8 - Math.cos(a) * side, up, Math.cos(a) * 0.8 + Math.sin(a) * side).normalize(); const t = list.length ? list[i % Math.min(list.length, 6)]! : null; B.skillMissile(_a.clone(), _b.clone().multiplyScalar(rand(46, 66)), (U / 18) * 0.62, 26, t, { speed: 105, homing: 4.4, splash: 6, delay: 0.3 + i * 0.012 }); fx.muzzle(_a, _b, 0xffb060, 1.5); fx.smoke(_a.x, _a.y, _a.z, 6, 1.4, 0xb8b4ae, 0.4, -_b.x * 12, -3, -_b.z * 12); audio.play('missile', { at: p.pos, rate: rand(0.9, 1.2) }); B.shake(0.09); }]);
      return { t: 0, dur: 1.1, seq, tick: () => { p.aimR = 0.3; } };
    }
    case 'napalm': {
      const yaw = B.cam.yaw, d = new V(Math.sin(yaw), 0, Math.cos(yaw)), o = p.pos.clone().addScaledVector(d, 9), N = 11, on: { p: THREE.Vector3; t: number }[] = [], seq: Act['seq'] = []; let acc = 0; audio.play('cannon', { at: p.pos }); p.center(_a).addScaledVector(d, 3); fx.muzzle(_a, d, 0xff9040, 3); B.recoil(1.6);
      for (let i = 0; i < N; i++) { const q = inside(B, o.clone().addScaledVector(d, i * 6)); q.y = B.arena.floor(q.x, q.z, p.pos.y + 1); seq.push([0.12 + i * 0.07, () => { on.push({ p: q, t: 0 }); fx.explode(_a.copy(q).setY(q.y + 1.5), 0.85, 0xff8a3c); fx.scorch(q.x, q.z, 6); audio.play('boom', { at: q, v: 0.7 }); B.shake(0.3, q); for (const e of near(B, q, 6)) hurt(e, 0.16, 40, 'exp'); }]); }
      return { t: 0, dur: 6.2, seq, tick: (dt, t) => {
        const fade = clamp((6.2 - t) / 1.2, 0, 1); for (const s of on) { s.t += dt; if (Math.random() < dt * 9 * fade) { const x = s.p.x + rand(-3.4, 3.4), z = s.p.z + rand(-3.4, 3.4); fx.p({ x, y: s.p.y + 1.6, z, vx: rand(-1, 1), vy: rand(3, 7), vz: rand(-1, 1), s0: rand(4, 6), s1: rand(7, 10), life: rand(0.8, 1.3), color: 0x4a4038, a: 1, f: F.Fire, drag: 0.4 }); } if (Math.random() < dt * 2.4 * fade) fx.smoke(s.p.x, s.p.y + 7, s.p.z, rand(8, 13), rand(1.6, 2.6), 0x37322e, 0.42, rand(-1, 2), rand(4, 8), 0); if (Math.random() < dt * 5 * fade) fx.p({ x: s.p.x + rand(-3, 3), y: s.p.y + 1, z: s.p.z + rand(-3, 3), vx: rand(-3, 3), vy: rand(9, 17), vz: rand(-3, 3), s0: 0.5, s1: 0.2, life: rand(0.7, 1.4), color: 0xff9a4a, hdr: 7, f: F.Glow, g: -2, drag: 0.8 }); }
        if (on.length && Math.random() < dt * 14) { const s = on[Math.floor(Math.random() * on.length)]!.p; fx.light(s.x, s.y + 4, s.z, 0xff8038, 420 * fade, 0.25, 50); }
        acc += dt; if (acc > 0.4 && t < 5.6) { acc = 0; const hit = new Set<Unit>(); for (const s of on) for (const e of near(B, s.p, 5)) if (!hit.has(e) && e.pos.y < s.p.y + 9) { hit.add(e); hurt(e, 0.075, 14, 'exp', e.center(new V()).setY(e.pos.y + 2)); } }
      } };
    }
    case 'quake': {
      let done = false; p.vel.y = 36; p.grounded = false; p.iT = Math.max(p.iT, 0.5); audio.play('dash', { at: p.pos, rate: 0.7 }); fx.dust(p.pos.x, p.pos.y, p.pos.z, 12, dust, 2, 18);
      return { t: 0, dur: 1.9, seq: [], tick: (dt, t) => {
        if (done) return; p.hold = 0.1; if (t > 0.36) { p.vel.set(p.vel.x * 0.9, -125, p.vel.z * 0.9); p.center(_a); fx.p({ x: _a.x + rand(-1, 1), y: _a.y + 4, z: _a.z + rand(-1, 1), s0: 5, s1: 2, life: 0.12, color: 0xffd8b0, hdr: 1.6 }); }
        if (t > 0.42 && p.grounded || t > 1.7) { done = true; const c = p.pos.clone(), g = c.clone().setY(c.y + 0.5); p.model.land(7); p.hold = 0.22; B.hitstop(0.09); B.shake(1); B.radial(0.7); S.crack(c.x, c.y, c.z, 30); S.dome(g, 32, 0.6); S.wave(g, 40, 0.55, 0.045); fx.ring(g, 58, 1, 0xb8a88c, true, 0.95); fx.dust(c.x, c.y, c.z, 34, dust, 4, 40); fx.wreck(g, 16, 1.5); audio.play('slam', { at: c }); audio.play('bassboom', { at: c });
          for (let i = 0; i < 16; i++) { const a = (i / 16) * 6.283 + rand(-0.2, 0.2), r = rand(7, 24); fx.p({ x: c.x + Math.cos(a) * r, y: c.y + 3.4, z: c.z + Math.sin(a) * r, vy: rand(12, 24), vx: Math.cos(a) * 6, vz: Math.sin(a) * 6, s0: rand(5, 8), s1: rand(10, 16), life: rand(0.7, 1.2), color: 0x84786a, a: 0.85, f: F.Dirt, g: 26, drag: 0.5 }); }
          for (const e of near(B, c, 26)) { if (e.pos.y > c.y + 9) continue; const d = Math.hypot(e.pos.x - c.x, e.pos.z - c.z); hurt(e, 1 - clamp(d / 26, 0, 1) * 0.4, 260, 'kin'); if (!e.boss && !e.solid) { _a.subVectors(e.pos, c).setY(0).normalize(); e.vel.addScaledVector(_a, 30); e.vel.y = 24; } } }
        void dt;
      } };
    }
    case 'repair': {
      const bits = [0, 1, 2, 3].map(() => S.bit()), tot = p.maxHp * K; for (const b of bits) { b.visible = true; b.position.copy(p.center(_a)); } audio.play('powerup', { v: 0.7 }); audio.play('scan');
      return { t: 0, dur: 3.2, seq: [], tick: (dt, t) => {
        if (t < 3) p.hp = Math.min(p.maxHp, p.hp + (tot * dt) / 3); const c = p.center(_c), out = clamp((t - 2.9) * 4, 0, 1);
        bits.forEach((b, i) => { const a = t * 2.4 + i * 1.571, r = 6 + out * 14 - clamp(0.5 - t, 0, 0.5) * 9; _a.set(c.x + Math.cos(a) * r, c.y + Math.sin(t * 3 + i * 1.9) * 3.4 + out * 12, c.z + Math.sin(a) * r); b.position.copy(_a); face(b, _b.subVectors(c, _a)); b.scale.setScalar(1.5);
          if (t > 0.35 && !out) { _b.set(c.x + Math.cos(a) * 1.6, _a.y * 0.6 + c.y * 0.4, c.z + Math.sin(a) * 1.6); S.line(_a.x, _a.y, _a.z, _b.x, _b.y, _b.z, 0.12, 0.05, COLD, 5); if (Math.random() < dt * 16) { fx.sparks(_b, 5, 0xffe0b0, 17, undefined, 0.24); fx.p({ x: _b.x, y: _b.y, z: _b.z, s0: 3.2, s1: 1.5, life: 0.07, color: 0xe4eeff, hdr: 6, f: F.Star }); } if (Math.random() < dt * 5) fx.smoke(_b.x, _b.y, _b.z, 5, 1, 0xd2d4d4, 0.3, 0, 5, 0); } });
        if (Math.floor(t * 4) !== Math.floor((t - dt) * 4) && t < 3) audio.play('hit', { v: 0.5, rate: 1.6 });
      }, end: () => bits.forEach((b) => b.removeFromParent()) };
    }
    case 'storm': {
      let acc = 0, n = 0; audio.play('metalbig', { v: 0.6 });
      return { t: 0, dur: 2.5, seq: [], tick: (dt, t) => {
        if (t < 0.12 || t > 2.42) return; p.aimR = p.aimL = 0.3; acc += dt; if (Math.random() < dt * 26) B.recoil(0.5); const list = inView(B, 170);
        while (acc > 0.021) { acc -= 0.021; const s = n % 4; if (s < 2 && p.shoulder) p.muzzle('shoulder', s, _a); else if (s === 2) p.muzzle('right', 0, _a); else p.muzzle('left', 0, _a); const e = list.length ? list[Math.floor(n / 9) % Math.min(5, list.length)]! : null;
          if (e) { e.center(_b); _b.addScaledVector(e.vel, (_b.distanceTo(_a) / 330) * 0.9); } else { const a = B.cam.yaw + Math.sin(t * 5) * 0.35; _b.set(_a.x + Math.sin(a) * 100, _a.y + Math.sin(B.cam.pitch) * 100, _a.z + Math.cos(a) * 100); }
          const d = _c.subVectors(_b, _a).normalize(), q = 0.022; d.x += rand(-q, q); d.y += rand(-q, q); d.z += rand(-q, q); d.normalize(); if (n % 2 === 0) fx.muzzle(_a, d, 0xffb060, 1.9); B.skillShot(_a.clone(), d.clone().multiplyScalar(330), U / 110, 9, 0.75, 15); if (n % 3 === 0) fx.p({ x: _a.x, y: _a.y, z: _a.z, vx: -Math.cos(p.yaw) * rand(6, 12), vy: rand(6, 13), vz: Math.sin(p.yaw) * rand(6, 12), s0: 0.5, s1: 0.4, life: 0.8, color: 0xffb870, hdr: 2.5, f: F.Spark, stretch: 0.5, g: 36 }); if (n % 5 === 0) audio.play(n % 2 ? 'rifle1' : 'rifle2', { at: p.pos, rate: rand(0.8, 1), v: 1.2 }); n++; }
      } };
    }
    case 'rail': {
      const dir = new V(); let shot = false; audio.play('charge', { rate: 0.75 }); audio.play('subdrop', { v: 0.6 }); S.dim(0.42, 0.9);
      return { t: 0, dur: 1.25, seq: [], tick: (dt, t) => {
        p.hold = 0.12; p.aimR = 0.4; const m = p.muzzle('right', 0, _a); dir.subVectors(p.aimPoint, m).normalize();
        if (t < 0.72) { const k = t / 0.72; S.line(m.x, m.y, m.z, m.x + dir.x * 200, m.y + dir.y * 200, m.z + dir.z * 200, 0.05 + k * 0.07, 0.05, HOT, 1.5 + k * 3); fx.p({ x: m.x, y: m.y, z: m.z, s0: 2 + k * 7, s1: 1, life: 0.06, color: 0xcfe0ff, hdr: 4 + k * 4, f: F.Star }); if (Math.random() < dt * 40) { _b.set(rand(-1, 1), rand(-1, 1), rand(-1, 1)).normalize().multiplyScalar(5 + k * 4); S.bolt(_c.copy(m).add(_b), m, 0.16, 0.1, { fork: 1, hdr: 5, amp: 0.2 }); fx.p({ x: m.x + _b.x, y: m.y + _b.y, z: m.z + _b.z, vx: -_b.x * 5, vy: -_b.y * 5, vz: -_b.z * 5, s0: 0.9, s1: 0.2, life: 0.2, color: 0xcfe0ff, hdr: 6, f: F.Spark, stretch: 0.7 }); } B.shake(0.03 + k * 0.05); return; }
        if (shot) return; shot = true; const o = m.clone(), L = 300, e = o.clone().addScaledVector(dir, L), wall = B.arena.ray(o, dir, L);
        B.beamHit(p, o, e, 3, U, 320, 'kin'); fx.beam(o, e, 0xffd0a0, 4.6, 0.55); fx.beam(o, e, 0xcfe0ff, 1.8, 0.85); for (let s = 14; s < Math.min(wall, 150); s += 13) { _b.copy(o).addScaledVector(dir, s); const g = B.arena.floor(_b.x, _b.z, _b.y); if (_b.y - g < 16) { fx.p({ x: _b.x, y: g + 3, z: _b.z, vy: 20, s0: 6, s1: 14, life: 0.9, color: dust, a: 0.75, f: F.Dirt, g: 24, drag: 0.5 }); fx.dust(_b.x, g, _b.z, 4, dust, 1.8, 20); } } S.cut(o, e, 0.7, 0.9, WHITE, 8); const x = new V().crossVectors(dir, _b.set(0, 1, 0)).normalize(), y = new V().crossVectors(x, dir);
        // 音爆錐與電離螺旋
        const hel: number[] = []; for (let i = 0; i <= 130; i++) { const s = i * 1.5, a = i * 0.62, r = 1.3 + i * 0.008; hel.push(o.x + dir.x * s + (x.x * Math.cos(a) + y.x * Math.sin(a)) * r, o.y + dir.y * s + (x.y * Math.cos(a) + y.y * Math.sin(a)) * r, o.z + dir.z * s + (x.z * Math.cos(a) + y.z * Math.sin(a)) * r); } S.path(hel, 0.22, 1.1, COLD, 4);
        for (let r = 0; r < 5; r++) for (let i = 0; i < 12; i++) { const a = (i / 12) * 6.283, s = 5 + r * 13; _b.copy(x).multiplyScalar(Math.cos(a)).addScaledVector(y, Math.sin(a)); fx.smoke(o.x + dir.x * s + _b.x * 1.5, Math.max(0.4, o.y + dir.y * s + _b.y * 1.5), o.z + dir.z * s + _b.z * 1.5, 5 - r * 0.4, rand(0.5, 0.8), 0xdcdcd8, 0.42, _b.x * 26 + dir.x * 14, _b.y * 26, _b.z * 26 + dir.z * 14); }
        fx.muzzle(o, dir, 0xffe0c0, 5); if (wall < L) fx.explode(_b.copy(o).addScaledVector(dir, wall), 2.2); S.wave(o, 26, 0.4, 0.05); fx.dust(p.pos.x, p.pos.y, p.pos.z, 22, dust, 3, 30); p.vel.addScaledVector(dir, -52); p.vel.y = Math.max(p.vel.y, 4); B.hitstop(0.08); B.shake(1); B.recoil(4); B.radial(1.1); B.whiteout(0.22); audio.play('rail', { rate: 0.7 }); audio.play('bigboom', { at: p.pos }); audio.play('thunder', { v: 0.8 });
      } };
    }
    case 'emp': {
      const stunned: { e: Unit; t: number }[] = [], R = 45; audio.play('charge', { rate: 1.4 }); S.dim(0.5, 1); const c = p.center(new V());
      return { t: 0, dur: 3, seq: [[0.28, () => {
        p.center(c); S.wave(c, R * 1.3, 0.7, 0.055); S.dome(c, R, 0.55); fx.p({ x: c.x, y: c.y, z: c.z, s0: 34, s1: 10, life: 0.16, color: 0xdce8ff, hdr: 6, f: F.Star }); B.whiteout(0.3); B.shake(0.8); fx.dust(p.pos.x, p.pos.y, p.pos.z, 20, dust, 3, 34); audio.play('thunder'); audio.play('bassboom'); fx.light(c.x, c.y, c.z, 0xcfdcff, 2400, 0.35, 90);
        for (let i = 0; i < 20; i++) { const a = (i / 20) * 6.283 + rand(-0.1, 0.1), r = rand(16, R); _a.set(p.pos.x + Math.cos(a) * r, p.pos.y + rand(0.3, 1.2), p.pos.z + Math.sin(a) * r); S.bolt(i % 3 ? _b.set(c.x, p.pos.y + 0.6, c.z) : c, _a, 0.34, rand(0.35, 0.7), { fork: 2, hdr: 8, amp: 0.16 }); }
        for (const s of B.shots) if (s.team === 1 && s.pos.distanceTo(c) < R * 1.3) { s.life = 0; s.splash = 0; s.kind = 'bullet'; fx.hit(s.pos, 0x9adfff, 0.8); }
        for (const e of B.foes(0)) if (e.pos.distanceTo(p.pos) < R + e.r) { const q = e.center(new V()); S.bolt(c, q, 0.6, 0.5, { fork: 4, hdr: 12 }); hurt(e, 1, 0, 'eng', q); if (e.alive) { B.stun(e, e.boss ? 0.4 : 1, 2.8); stunned.push({ e, t: 0 }); } }
      }]], tick: (dt, t) => { if (t < 0.28) { p.center(c); if (Math.random() < dt * 60) { _a.set(rand(-1, 1), rand(-1, 1), rand(-1, 1)).normalize().multiplyScalar(11); fx.p({ x: c.x + _a.x, y: c.y + _a.y, z: c.z + _a.z, vx: -_a.x * 5, vy: -_a.y * 5, vz: -_a.z * 5, s0: 1.2, s1: 0.3, life: 0.2, color: 0xcfe0ff, hdr: 7, f: F.Spark, stretch: 0.8 }); } }
        for (const s of stunned) if (s.e.alive && Math.random() < dt * 11) { const q = s.e.center(_a), h = s.e.h * 0.5; S.bolt(_b.set(q.x + rand(-1, 1) * s.e.r, q.y + rand(-h, h), q.z + rand(-1, 1) * s.e.r), _c.set(q.x + rand(-1, 1) * s.e.r * 1.4, q.y + rand(-h, h), q.z + rand(-1, 1) * s.e.r * 1.4), 0.2, 0.14, { fork: 1, hdr: 7, amp: 0.25 }); } } };
    }
    case 'shield': {
      const c = p.center(new V()), R = 8.6; S.shield = { p: c, r: 0.1, k: 0 }; audio.play('shield'); audio.play('powerup', { v: 0.6 }); S.wave(c, 16, 0.4, 0.03); p.ward = K;
      return { t: 0, dur: K, seq: [], tick: (dt, t) => {
        p.center(c); const s = S.shield; if (s) { s.r = R * (1 - Math.exp(-t * 11)); s.k = clamp(Math.min(t * 5, (K - t) * 3), 0, 1); }
        for (const s of B.shots) { if (s.team !== 1 || s.kind === 'wave' || s.pos.distanceTo(c) > R + 1 + s.vel.length() * dt) continue; S.ripple(s.pos); fx.sparks(s.pos, 3, 0xffe0b0, 24, undefined, 0.3); audio.play('hit', { at: s.pos, rate: 1.5 }); const f = near(B, p.pos, 130).sort((a, b) => a.pos.distanceTo(s.pos) - b.pos.distanceTo(s.pos))[0], sp = Math.max(150, s.vel.length() * 1.3); if (f) s.vel.subVectors(f.center(_a), s.pos).normalize().multiplyScalar(sp); else s.vel.negate(); s.team = 0; s.owner = p; s.target = f ?? null; s.homing = s.kind === 'missile' ? 4 : 0; s.speed = sp; s.life = Math.max(s.life, 1.6); s.dmg *= 1.5; s.sk = true; }
      }, end: () => { p.ward = 0; S.shield = null; } };
    }
    case 'blink': {
      const list = B.foes(0).filter((e) => e.pos.distanceTo(p.pos) < 75).sort((a, b) => (a === B.lockTarget ? -1 : b === B.lockTarget ? 1 : a.pos.distanceTo(p.pos) - b.pos.distanceTo(p.pos))).slice(0, 7); if (!list.length) return '附近沒有敵機';
      const N = 7, STEP = 0.19, T0 = 0.22, END = T0 + N * STEP + 0.42, cuts: [THREE.Vector3, THREE.Vector3, Unit][] = [], from = p.pos.clone(), to = p.pos.clone(); let cur = -1, tgt: Unit | null = null, struck = false, burst = false, gt = 0; S.dim(0.6, END); audio.play('charge', { rate: 1.6 }); audio.play('subdrop', { v: 0.7 }); B.slow = Math.max(B.slow, 0.18);
      return { t: 0, dur: END + 0.45, seq: [], tick: (dt, t) => {
        if (t < END) { p.hold = 0.1; p.iT = Math.max(p.iT, 0.35); p.vel.set(0, 0, 0); } const i = Math.floor((t - T0) / STEP);
        if (i >= 0 && i < N) {
          if (i !== cur) { cur = i; struck = false; const live = list.filter((e) => e.alive); tgt = live.length ? live[i % live.length]! : null; from.copy(p.pos); if (tgt) { let a = Math.atan2(tgt.pos.x - from.x, tgt.pos.z - from.z) + (live.length > 1 ? 0 : rand(-0.7, 0.7)); if (from.distanceTo(tgt.pos) < 3) a = rand(6.28); const d = tgt.r + 9; to.set(tgt.pos.x + Math.sin(a) * d, tgt.pos.y + rand(0, 3) + (tgt.h > 14 ? rand(0, 7) : 0), tgt.pos.z + Math.cos(a) * d); inside(B, to); to.y = Math.max(to.y, B.arena.floor(to.x, to.z, to.y)); p.yaw = Math.atan2(to.x - from.x, to.z - from.z); audio.play(i % 2 ? 'slash1' : 'slash2', { rate: rand(1.1, 1.35) }); audio.play('dash', { v: 0.6, rate: 1.5 }); } }
          const k = clamp((t - T0 - i * STEP) / (STEP * 0.62), 0, 1), e = k * k * (3 - 2 * k); if (tgt) { p.pos.lerpVectors(from, to, e); p.over = { stage: i % 4, t: 0.25 + k * 0.6, last: false }; gt -= dt; if (gt <= 0) { gt = 0.05; S.ghost(p.root, 0.42); } }
          if (tgt && k > 0.45 && !struck) { struck = true; const q = tgt.center(new V()), d = _a.subVectors(to, from).normalize(), up = rand(-0.5, 0.5), w = 13 + tgt.r * 2.4, a = q.clone().add(_b.set(-d.x * w, -up * w, -d.z * w)), b = q.clone().add(_b.set(d.x * w, up * w, d.z * w)); cuts.push([a, b, tgt]); S.cut(a, b, 0.5, END - t + 0.12, WHITE, 5); fx.slash(q, p.yaw, rand(0, 3.1), 11 + tgt.r, 0xe8eeff, 0.3); fx.sparks(q, 14, 0xffe0c0, 46, d, 0.4); hurt(tgt, 0.6 / N, 60, 'kin', q); B.hitstop(0.025); B.shake(0.35); }
        } else if (i >= N) { p.over = null; if (!burst && t >= END) { burst = true; B.whiteout(0.4); B.shake(1); B.radial(0.9); B.hitstop(0.1); audio.play('slash3'); audio.play('bigboom'); audio.play('metalbig'); for (const [a, b] of cuts) { S.cut(a, b, 1.7, 0.3, WHITE, 14); for (let j = 0; j < 2; j++) fx.sparks(_a.lerpVectors(a, b, rand(0.3, 0.7)), 10, 0xffb060, 52, undefined, 0.5); }
          const alive = new Map<Unit, number>(); for (const c of cuts) alive.set(c[2], (alive.get(c[2]) ?? 0) + 1); for (const [e, n] of alive) { const q = e.center(new V()); fx.explode(q, 1.2 + e.r * 0.16); if (e.alive) hurt(e, (0.4 * n) / N, 120, 'kin', q); } S.wave(p.center(_a), 46, 0.5, 0.04); } }
      }, end: () => { p.over = null; } };
    }
    case 'air': {
      const { u, p: q } = aimAt(B, 160, 60), yaw = clearRun(B, q, B.cam.yaw + Math.PI / 2), d = new V(Math.sin(yaw), 0, Math.cos(yaw)), sd = new V(d.z, 0, -d.x), H = 40, SP = 215, T = 1.25, jets = [0, 1, 2].map(() => S.jet()), drops: { m: THREE.Mesh; p: THREE.Vector3; v: THREE.Vector3; g: number }[] = [], cnt = [0, 0, 0], trail = jets.map(() => [[], []] as number[][]); jets.forEach((j) => { j.visible = true; j.scale.setScalar(1.25); }); audio.play('radio'); audio.play('siren', { v: 0.5 }); for (let i = -2; i <= 2; i++) fx.telegraph(q.x + d.x * i * 13, q.z + d.z * i * 13, 9, 1.6); let boom = false;
      return { t: 0, dur: 3.9, seq: [[0.35, () => audio.play('missile', { rate: 0.5, v: 1.6 })]], tick: (dt, t) => {
        if (t < T && u?.alive) { q.x = u.pos.x; q.z = u.pos.z; } if (!boom && t > T - 0.12) { boom = true; audio.play('thunder', { v: 1 }); audio.play('dash', { rate: 0.5, v: 1.6 }); B.shake(0.5); }
        jets.forEach((j, i) => { const s = (t - T) * SP - (i ? 16 : 0), l = (i - (i ? 1.5 : 0)) * 26 * (i ? 1 : 0); j.position.set(q.x + d.x * s + sd.x * l, H + (i ? 3 : 0) + clamp(t - T - 0.5, 0, 3) ** 2 * 26, q.z + d.z * s + sd.z * l); face(j, _a.set(d.x, clamp(t - T - 0.5, 0, 1) * 0.5, d.z)); if (i) j.rotateZ(i === 1 ? 0.12 : -0.12); const P = j.position; for (const x of [-0.9, 0.9]) fx.p({ x: P.x - d.x * 8.6 + sd.x * x, y: P.y, z: P.z - d.z * 8.6 + sd.z * x, vx: -d.x, vy: 0, vz: -d.z, s0: 6, s1: 5, life: 0.04, color: 0xffb478, hdr: 5, f: F.Jet, stretch: 1 });
          if (Math.random() < dt * 40) fx.smoke(P.x - d.x * 10, P.y, P.z - d.z * 10, 4, 1.3, 0xd8d8d6, 0.22); trail[i]!.forEach((a, k) => { const x = k ? 8.2 : -8.2; a.push(P.x + sd.x * x - d.x * 3.6, P.y, P.z + sd.z * x - d.z * 3.6); if (a.length > 75) a.splice(0, 3); for (let m = 0; m + 5 < a.length; m += 3) { const w = m / a.length; S.line(a[m]!, a[m + 1]!, a[m + 2]!, a[m + 3]!, a[m + 4]!, a[m + 5]!, 0.3 * w, 0.3 * w, WHITE, 0.5 * w); } });
          while (cnt[i]! < 7 && s > -62 + cnt[i]! * 13) { cnt[i]!++; const m = S.bomb(); m.visible = true; m.scale.setScalar(1.3); const v = new V(d.x * 58 + sd.x * rand(-2, 2), -16, d.z * 58 + sd.z * rand(-2, 2)); drops.push({ m, p: P.clone().add(_a.set(0, -2, 0)), v, g: 0 }); } });
        for (let i = drops.length - 1; i >= 0; i--) { const b = drops[i]!; b.v.y -= 95 * dt; b.p.addScaledVector(b.v, dt); b.m.position.copy(b.p); face(b.m, b.v); const g = B.arena.floor(b.p.x, b.p.z, b.p.y); if (b.p.y > g + 0.8) continue; b.m.removeFromParent(); drops.splice(i, 1); b.p.y = g + 1; fx.explode(b.p, rand(1.7, 2.2)); S.dome(b.p, 13, 0.35); if (i % 2 === 0) S.crack(b.p.x, g, b.p.z, 11, 7); fx.p({ x: b.p.x, y: g + 6, z: b.p.z, vy: 18, s0: 8, s1: 17, life: 1.1, color: 0x74695a, a: 0.8, f: F.Dirt, g: 20, drag: 0.6 }); audio.play(Math.random() < 0.5 ? 'bigboom' : 'boom', { at: b.p }); B.shake(0.8, b.p); for (const e of near(B, b.p, 12)) hurt(e, 1 / 6.5, 70, 'exp'); for (const o of [...B.arena.props]) if (Math.hypot(o.x - b.p.x, o.z - b.p.z) < 10) B.hitProp(o, 999); }
      }, end: () => { jets.forEach((j) => j.removeFromParent()); drops.forEach((b) => b.m.removeFromParent()); } };
    }
    case 'tempest': {
      let nx = 0.55; const R = 72; S.dim(0.66, 5.2); audio.play('thunder', { rate: 0.7 }); audio.play('subdrop'); B.zoom(5, 5.2);
      return { t: 0, dur: 5.4, seq: [], tick: (dt, t) => {
        if (Math.random() < dt * 9 && t < 4.6) { const a = rand(6.28), r = rand(10, 85); fx.p({ x: p.pos.x + Math.cos(a) * r, y: rand(52, 66), z: p.pos.z + Math.sin(a) * r, vx: 5, vy: 0, vz: 2, s0: 34, s1: 52, life: rand(2, 3), color: 0x4a4e56, a: 0.62, f: F.Smoke, drag: 0 }); }
        if (Math.random() < dt * 5) { const a = rand(6.28), r = rand(20, 70); S.bolt(_a.set(p.pos.x + Math.cos(a) * r, rand(56, 64), p.pos.z + Math.sin(a) * r), _b.set(_a.x + rand(-30, 30), _a.y + rand(-5, 5), _a.z + rand(-30, 30)), 0.35, 0.25, { fork: 3, hdr: 6 }); }
        nx -= dt; if (nx > 0 || t > 5) return; nx = rand(0.11, 0.2); const l = near(B, p.pos, R), e = l.length && Math.random() < 0.82 ? l[Math.floor(Math.random() * l.length)]! : null; let q: THREE.Vector3; if (e) q = e.center(new V()); else { const a = rand(6.28), r = rand(14, R * 0.8); q = inside(B, new V(p.pos.x + Math.cos(a) * r, 0, p.pos.z + Math.sin(a) * r)); q.y = B.arena.floor(q.x, q.z, 60) + 0.4; }
        S.strike(q, e ? 1.5 : 1); audio.play(Math.random() < 0.4 ? 'thunder' : 'boom', { at: q, rate: rand(1, 1.4) }); B.shake(0.4, q); if (q.y < 1.5) fx.scorch(q.x, q.z, 4); if (e) { hurt(e, 1 / 26, 60, 'eng', q); for (const o of near(B, q, 14)) if (o !== e) { S.bolt(q, o.center(_a), 0.35, 0.25, { fork: 1, hdr: 7 }); hurt(o, 0.4 / 26, 25, 'eng'); } }
      } };
    }
    case 'vortex': {
      const { p: g } = aimAt(B, 120, 42), c = g.clone().setY(g.y + 9), from = p.center(new V()), R = 40, T = 3.1; let acc = 0, done = false; S.dim(0.5, T + 0.2); audio.play('subdrop'); audio.play('charge', { rate: 0.55 });
      return { t: 0, dur: T + 0.9, seq: [], tick: (dt, t) => {
        if (t < 0.3) { _a.lerpVectors(from, c, t / 0.3); fx.p({ x: _a.x, y: _a.y, z: _a.z, s0: 5, s1: 2, life: 0.1, color: 0xffd0a0, hdr: 5, f: F.Star }); S.line(from.x, from.y, from.z, _a.x, _a.y, _a.z, 0.05, 0.4, HOT, 3); return; }
        if (t < T) {
          const k = clamp((t - 0.3) / 0.5, 0, 1), sh = clamp((T - t) / 0.22, 0, 1); S.hole = { p: c, r: (3.4 + Math.sin(t * 31) * 0.12) * k * (0.25 + 0.75 * sh) + 0.05 }; B.shake(0.05, c); if (Math.floor(t * 2.2) !== Math.floor((t - dt) * 2.2)) audio.play('lowboom', { at: c, rate: 0.6, v: 0.7 });
          for (let i = 0; i < 3; i++) { if (Math.random() > dt * 60) continue; const a = rand(6.28), r = rand(14, R), y = g.y + rand(0.5, 16); _a.set(c.x + Math.cos(a) * r, y, c.z + Math.sin(a) * r); _b.subVectors(c, _a); const L = _b.length(); _b.divideScalar(L); const v = L * 1.7; fx.p({ x: _a.x, y, z: _a.z, vx: _b.x * v - Math.sin(a) * v * 0.55, vy: _b.y * v, vz: _b.z * v + Math.cos(a) * v * 0.55, s0: i ? 5 : 1.1, s1: i ? 1 : 0.2, life: 0.55, ...(i ? { color: dust, a: 0.45, f: F.Smoke } : { color: 0xffc890, hdr: 7, f: F.Spark, stretch: 0.9 }) }); }
          if (Math.random() < dt * 7) { const a = rand(6.28); S.bolt(c, _a.set(c.x + Math.cos(a) * rand(6, 16), g.y + rand(0, 10), c.z + Math.sin(a) * rand(6, 16)), 0.24, 0.2, { fork: 2, hdr: 6, amp: 0.2, c: HOT }); }
          for (const e of B.foes(0)) { if (e.solid || e.objective) continue; const dx = c.x - e.pos.x, dz = c.z - e.pos.z, d = Math.hypot(dx, dz); if (d > R) continue; const f = (e.boss ? 9 : 34) * dt * (1 - (d / R) * 0.4); if (d > 1.5) { e.pos.x += (dx / d) * Math.min(f, d); e.pos.z += (dz / d) * Math.min(f, d); if (!e.boss) { e.pos.x += (-dz / d) * f * 0.5; e.pos.z += (dx / d) * f * 0.5; e.vel.multiplyScalar(Math.exp(-6 * dt)); if (e.pos.y < c.y - e.h * 0.5) e.vel.y = Math.max(e.vel.y, 7); } } }
          acc += dt; if (acc > 0.3) { acc = 0; for (const e of near(B, c, 17)) hurt(e, 0.45 / 9, 34, 'eng'); } return;
        }
        if (done) return; done = true; S.hole = null; B.whiteout(0.5); B.hitstop(0.12); B.shake(1); B.radial(1); S.wave(c, 75, 0.8, 0.07); S.dome(c, 34, 0.6); S.crack(g.x, g.y, g.z, 24); fx.explode(c, 3.2, 0xffd0a0); fx.ring(g.clone().setY(g.y + 0.5), 60, 1, 0xb8ac9a, true, 0.9); fx.wreck(c, 18, 1.4); for (let i = 0; i < 12; i++) { const a = rand(6.28); S.bolt(c, _a.set(c.x + Math.cos(a) * rand(14, 28), g.y + rand(0, 14), c.z + Math.sin(a) * rand(14, 28)), 0.4, rand(0.25, 0.5), { fork: 2, hdr: 9, c: HOT }); } audio.play('bigboom', { at: c }); audio.play('slam', { at: c }); audio.play('bassboom'); for (const e of near(B, c, 24)) { hurt(e, 0.55, 260, 'eng'); if (!e.boss && !e.solid) { _a.subVectors(e.pos, c).setY(0).normalize(); e.vel.addScaledVector(_a, 34); e.vel.y = 18; } }
      }, end: () => { S.hole = null; } };
    }
    case 'orbital': {
      const A = aimAt(B, 170), q = A.p, T = 1.35, D = 2.5; let acc = 0, ex = 0; const pl = { p: q.clone(), r: 0.1, k: 0 }; S.dim(0.7, T + D); B.zoom(11, T + D + 0.6); audio.play('siren', { v: 0.7 }); audio.play('charge', { rate: 0.6 }); fx.telegraph(q.x, q.z, 13, T);
      const move = (dt: number, sp: number) => { let u = A.u?.alive ? A.u : null; if (!u) u = A.u = near(B, q, 90).sort((a, b) => a.pos.distanceTo(q) - b.pos.distanceTo(q))[0] ?? null; if (u) { _a.set(u.pos.x - q.x, 0, u.pos.z - q.z); const L = _a.length(); if (L > 0.1) q.addScaledVector(_a, Math.min(1, (sp * dt) / L)); } q.y = B.arena.floor(q.x, q.z, u ? u.pos.y + 2 : q.y + 2); };
      return { t: 0, dur: T + D + 0.8, seq: [[T, () => { S.pillars.push(pl); B.whiteout(0.65); B.shake(1); B.hitstop(0.08); B.slow = Math.max(B.slow, 0.45); S.wave(q, 95, 0.9, 0.07); S.dome(q, 36, 0.7); S.crack(q.x, q.y, q.z, 32, 12); fx.explode(q.clone().setY(q.y + 2), 3.4, 0xffd0a0); fx.ring(q.clone().setY(q.y + 0.6), 75, 1.1, 0xb8ac9a, true, 0.95); fx.dust(q.x, q.y, q.z, 40, dust, 6, 52); audio.play('bigboom'); audio.play('beam1', { rate: 0.4 }); audio.play('slam'); }]], tick: (dt, t) => {
        if (t < T) { move(dt, 60); const k = t / T, r = 26 * (1 - k * k) + 0.4; for (let i = 0; i < 6; i++) { const a = (i / 6) * 6.283 + k * k * 7; S.line(q.x + Math.cos(a) * r * 0.5, 260, q.z + Math.sin(a) * r * 0.5, q.x + Math.cos(a) * r, q.y, q.z + Math.sin(a) * r, 0.4, 0.16 + k * 0.2, HOT, 2 + k * 6); if (Math.random() < dt * 40) fx.sparks(_a.set(q.x + Math.cos(a) * r, q.y + 0.3, q.z + Math.sin(a) * r), 2, 0xffc080, 14, undefined, 0.3); } return; }
        const s = t - T, on = clamp((D - s) / 0.35, 0, 1); pl.p.copy(q); pl.k = on * (1 + 1.6 * Math.exp(-s * 9)); pl.r = (5.2 + Math.sin(s * 40) * 0.25) * (0.15 + 0.85 * on) * (1 + 0.9 * Math.exp(-s * 7)); if (s > D) return; move(dt, 17); B.shake(0.16); B.radial(0.16); fx.light(q.x, q.y + 9, q.z, 0xffb070, 3400, 0.12, 110);
        for (let i = 0; i < 2; i++) { const a = rand(6.28), v = rand(16, 40); if (Math.random() < dt * 40) fx.p({ x: q.x + Math.cos(a) * 5, y: q.y + 1.5, z: q.z + Math.sin(a) * 5, vx: Math.cos(a) * v, vy: rand(3, 12), vz: Math.sin(a) * v, s0: 6, s1: 15, life: rand(0.6, 1.1), color: 0x5c5248, a: 0.9, f: Math.random() < 0.55 ? F.Fire : F.Smoke, drag: 2 }); if (Math.random() < dt * 34) fx.p({ x: q.x + Math.cos(a) * 7, y: q.y + 1, z: q.z + Math.sin(a) * 7, vx: 0, vy: rand(30, 60), vz: 0, s0: 1, s1: 0.3, life: 0.8, color: 0xffb070, hdr: 8, f: F.Spark, stretch: 0.8 }); }
        ex += dt; if (ex > 0.24) { ex = 0; fx.scorch(q.x, q.z, 10); fx.explode(_a.set(q.x + rand(-6, 6), q.y + 1.5, q.z + rand(-6, 6)), 1.5); audio.play('boom', { at: q, rate: 0.7 }); } acc += dt; if (acc > 0.125) { acc = 0; for (const e of near(B, q, 9)) hurt(e, 1 / 20, 80, 'eng', e.center(new V()).setY(e.pos.y + rand(0.3, 0.9) * e.h)); for (const o of [...B.arena.props]) if (Math.hypot(o.x - q.x, o.z - q.z) < 10) B.hitProp(o, 999); }
      }, end: () => { S.pillars = S.pillars.filter((x) => x !== pl); } };
    }
    case 'nuke': {
      const A = aimAt(B, 170, 70), q = A.p, m = S.bomb(), T = 2.05, R = 55, c = new V(), pos = p.center(new V()).add(_a.set(0, 5, 0)), v = new V(0, 30, 0); m.visible = true; m.scale.setScalar(1.9); let low = false, done = false; audio.play('missile', { rate: 0.6 }); audio.play('siren'); fx.telegraph(q.x, q.z, 30, T); B.zoom(15, 6.5);
      return { t: 0, dur: 9, seq: [], tick: (dt, t) => {
        if (t < T) {
          if (A.u?.alive && t < 1.5) { q.x = A.u.pos.x; q.z = A.u.pos.z; q.y = B.arena.floor(q.x, q.z, A.u.pos.y + 2); }
          if (t < 1) { v.y += 210 * dt; pos.addScaledVector(v, dt); face(m, v); } else { if (!low) { low = true; audio.play('dash', { rate: 0.5 }); } const k = (t - 1) / (T - 1); pos.set(q.x + (1 - k) * 34, q.y + 1 + (1 - k * k) * 190, q.z + (1 - k) * 22); face(m, _a.set(-34, -190 * 2 * Math.max(k, 0.2), -22)); }
          m.position.copy(pos); fx.p({ x: pos.x, y: pos.y - (low ? -3 : 3), z: pos.z, s0: 7, s1: 3, life: 0.08, color: 0xffb070, hdr: 7 }); for (let i = 0; i < 2; i++) if (Math.random() < dt * 60) fx.smoke(pos.x + rand(-1, 1), pos.y - (low ? -5 : 5), pos.z + rand(-1, 1), 8, 2, 0xd0ccc6, 0.5, 0, low ? 4 : -10, 0); if (t > T - 0.35) S.dim(0.55, 0.3); return;
        }
        const s = t - T; if (!done) { done = true; m.visible = false; c.copy(q).setY(q.y + 6); B.whiteout(0.95); B.shake(1); B.hitstop(0.14); B.slow = Math.max(B.slow, 0.9); B.radial(1.2); S.dim(0.45, 1.6); S.wave(c, 150, 1.5, 0.05); S.dome(c, 95, 1.3); S.crack(q.x, q.y, q.z, 46, 14); fx.scorch(q.x, q.z, 26); fx.light(q.x, q.y + 20, q.z, 0xffc088, 9000, 1.6, 200); audio.play('bigboom'); audio.play('slam'); audio.play('bassboom'); audio.play('thunder', { rate: 0.6 }); B.buzz(180);
          fx.p({ x: c.x, y: c.y + 6, z: c.z, s0: 90, s1: 130, life: 0.5, color: 0xfff0dc, hdr: 6 }); for (let i = 0; i < 15; i++) { const a = rand(6.28), r = rand(0, 11); fx.p({ x: q.x + Math.cos(a) * r, y: q.y + rand(5, 20), z: q.z + Math.sin(a) * r, vx: Math.cos(a) * 15, vy: rand(4, 13), vz: Math.sin(a) * 15, s0: rand(20, 28), s1: rand(34, 46), life: rand(2, 3), color: 0x6a6056, a: 1, f: F.Fire, drag: 1.3 }); }
          for (let i = 0; i < 44; i++) { const a = (i / 44) * 6.283 + rand(-0.1, 0.1), w = rand(50, 78); fx.smoke(q.x + Math.cos(a) * 9, q.y + rand(2, 5), q.z + Math.sin(a) * 9, rand(16, 25), rand(2, 3.6), dust, 0.62, Math.cos(a) * w, 1, Math.sin(a) * w); } fx.wreck(c, 30, 2.4); fx.sparks(c, 40, 0xffb060, 110, undefined, 0.9);
          for (const e of near(B, q, R)) { const d = Math.hypot(e.pos.x - q.x, e.pos.z - q.z); hurt(e, 1 - clamp(d / R, 0, 1) * 0.55, 500, 'exp'); if (!e.boss && !e.solid) { _a.subVectors(e.pos, q).setY(0).normalize(); e.vel.addScaledVector(_a, 55); e.vel.y = 26; } } for (const o of [...B.arena.props]) if (Math.hypot(o.x - q.x, o.z - q.z) < R * 0.8) B.hitProp(o, 999); for (const o of B.shots) if (o.team === 1 && o.pos.distanceTo(c) < R * 1.2) { o.life = 0; o.splash = 0; o.kind = 'bullet'; } }
        // 蕈狀雲：煙柱上升、傘蓋向外翻捲
        if (s < 4.2) { const top = q.y + 20 + 30 * (1 - Math.exp(-s * 0.75)), cap = 13 + 15 * (1 - Math.exp(-s * 0.8)), hot = s < 1.7; for (let i = 0; i < 3; i++) { if (Math.random() > dt * 30) continue; const a = rand(6.28); if (i === 0) fx.p({ x: q.x + rand(-5, 5), y: q.y + rand(4, top - q.y), z: q.z + rand(-5, 5), vy: rand(9, 17), s0: 15, s1: 21, life: rand(1.6, 2.6), color: 0x685d52, a: hot ? 1 : 0.7, f: hot && Math.random() < 0.6 ? F.Fire : F.Smoke, drag: 0.4 }); else { const r = cap * rand(0.45, 1); fx.p({ x: q.x + Math.cos(a) * r, y: top + rand(-3, 6) + (cap - r) * 0.4, z: q.z + Math.sin(a) * r, vx: Math.cos(a) * 8, vy: r > cap * 0.8 ? -5 : 4, vz: Math.sin(a) * 8, s0: 20, s1: 31, life: rand(1.9, 3.1), color: i === 1 ? 0x7a6e62 : 0x5a5048, a: hot ? 1 : 0.7, f: hot && Math.random() < 0.7 ? F.Fire : F.Smoke, drag: 0.5 }); } } if (Math.random() < dt * 9 * (1 - s / 4.2)) B.shake(0.3); }
      }, end: () => { m.removeFromParent(); } };
    }
    case 'blades': {
      const A = aimAt(B, 150), q = A.p.clone(), N = 16, T = 1.05, GAP = 0.09, HIT = T + N * GAP + 0.35, END = HIT + 0.85, sw = Array.from({ length: N + 1 }, () => S.sword()), st = sw.map((_, i) => ({ fall: i < N ? T + i * GAP : HIT - 0.32, down: false, to: new V(), from: new V(), lean: new V(rand(-0.16, 0.16), 0, rand(-0.16, 0.16)), yaw: rand(6.28) })); let boom = false; S.dim(0.5, END); B.zoom(9, END + 0.6); audio.play('subdrop'); audio.play('scan', { rate: 0.6 }); fx.telegraph(q.x, q.z, 22, HIT);
      sw.forEach((m, i) => { m.visible = true; m.scale.setScalar(i < N ? 1.4 : 2.8); const a = (i / N) * 6.283, r = i < N ? (i % 2 ? 19 : 11) : 0; st[i]!.from.set(q.x + Math.cos(a) * r, q.y + (i < N ? (i % 2 ? 27 : 35) : 48), q.z + Math.sin(a) * r); st[i]!.yaw = B.cam.yaw + rand(-0.5, 0.5); });
      return { t: 0, dur: END + 0.5, seq: [], tick: (dt, t) => {
        S.swordLook(clamp(1 - t / 0.7, 0, 1), clamp((t - HIT) / (END - HIT), 0, 1)); if (Math.floor(t * 9) !== Math.floor((t - dt) * 9) && t < 0.8) audio.play('slash3', { v: 0.35, rate: rand(1.3, 1.7) });
        sw.forEach((m, i) => { const s = st[i]!, f = t - s.fall; if (boom) return;
          if (f < 0) { const bob = Math.sin(t * 3 + i) * 0.6; m.position.set(s.from.x, s.from.y + bob - clamp(0.7 - t, 0, 0.7) * -16, s.from.z); m.rotation.set(0, s.yaw + (1 - clamp(t / 0.8, 0, 1)) * 5, 0); if (t > 0.5 && Math.random() < dt * 2.4) fx.p({ x: s.from.x, y: s.from.y + rand(2, 11), z: s.from.z, s0: 5, s1: 1, life: 0.16, color: 0xffffff, hdr: 4, f: F.Star }); if (f > -0.12) { const l = near(B, q, 40); const e = i < N && l.length ? l[i % l.length]! : null; s.to.set(e ? e.pos.x + rand(-5.5, 5.5) : i < N ? s.from.x : q.x, 0, e ? e.pos.z + rand(-5.5, 5.5) : i < N ? s.from.z : q.z); if (i === N && l[0]) s.to.set(l[0].pos.x, 0, l[0].pos.z); inside(B, s.to); s.to.y = B.arena.floor(s.to.x, s.to.z, e ? e.pos.y + 2 : q.y + 2); } return; }
          if (s.down) return; const k = Math.min(1, f / 0.17), top = _a.copy(m.position).clone(); m.position.lerpVectors(s.from, s.to, k * k); m.rotation.set(s.lean.x * k, s.yaw, s.lean.z * k); const z = i < N ? 1.4 : 2.8; S.cut(_b.set(top.x, top.y + 13 * z, top.z), _c.set(m.position.x, m.position.y + 13 * z, m.position.z), 0.55 * z, 0.3, WHITE, 3.4); if (k < 1) return;
          s.down = true; m.position.y -= 2.4 * z; const o = s.to; if (i < N) { fx.dust(o.x, o.y, o.z, 9, dust, 1.8, 17); fx.sparks(_a.set(o.x, o.y + 1, o.z), 12, 0xffd0a0, 42, undefined, 0.45); S.crack(o.x, o.y, o.z, 9, 6); fx.p({ x: o.x, y: o.y + 4, z: o.z, vy: 13, s0: 5, s1: 11, life: 0.8, color: 0x7a6e60, a: 0.8, f: F.Dirt, g: 22 }); audio.play('metalhit', { at: o, rate: rand(0.8, 1.2) }); audio.play('clang', { at: o }); B.shake(0.35, o); for (const e of near(B, o, 8)) hurt(e, 0.055, 60, 'kin'); }
          else { S.dome(o, 40, 0.6); S.wave(o, 70, 0.7, 0.06); S.crack(o.x, o.y, o.z, 32, 12); fx.ring(_a.set(o.x, o.y + 0.5, o.z), 62, 1, 0xb8ac9a, true, 0.95); fx.dust(o.x, o.y, o.z, 34, dust, 5, 44); fx.wreck(o, 16, 1.7); B.shake(1); B.hitstop(0.1); B.whiteout(0.3); audio.play('slam', { at: o }); audio.play('metalbig'); for (const e of near(B, o, 22)) hurt(e, 0.22, 260, 'kin'); } });
        if (t > HIT && !boom && Math.random() < dt * 24) { const a = st[Math.floor(Math.random() * N)]!.to, b = st[N]!.to; S.bolt(_a.set(a.x, a.y + rand(2, 9), a.z), _b.set(b.x, b.y + rand(4, 24), b.z), 0.3, 0.2, { fork: 2, hdr: 8, c: HOT }); }
        if (t > END && !boom) { boom = true; B.whiteout(0.6); B.shake(1); B.hitstop(0.1); B.slow = Math.max(B.slow, 0.5); B.radial(1); sw.forEach((m, i) => { m.visible = false; const o = st[i]!.to; fx.explode(_a.set(o.x, o.y + 3, o.z), i < N ? 1.5 : 4); if (i % 2) fx.wreck(o, 3, 1.2); }); const o = st[N]!.to; S.wave(o, 100, 0.9, 0.07); S.dome(o, 50, 0.8); audio.play('bigboom'); audio.play('bassboom'); for (const e of near(B, o, 34)) hurt(e, 0.42, 320, 'exp'); }
      }, end: () => { sw.forEach((m) => m.removeFromParent()); } };
    }
    case 'chrono': {
      const c = p.center(new V()); B.freeze = K; B.whiteout(0.35); S.wave(c, 170, 1.4, 0.08); S.dome(c, 90, 1.1); audio.play('subdrop'); audio.play('bassboom', { rate: 0.7 }); audio.play('powerdown', { rate: 0.6 }); let k = 0;
      for (let i = 0; i < 70; i++) { const a = rand(6.28), r = rand(6, 70); fx.p({ x: c.x + Math.cos(a) * r, y: rand(1, 26), z: c.z + Math.sin(a) * r, vy: 0.2, s0: rand(0.3, 0.8), s1: 0.3, life: K * rand(0.7, 1), color: 0xe4ecff, hdr: 2.4 }); }
      return { t: 0, dur: K, seq: [], tick: (dt, t) => { if (Math.floor(t * 2) > k) { k = Math.floor(t * 2); audio.play('tick', { v: 1.6, rate: k % 2 ? 0.8 : 1 }); for (const e of B.foes(0).slice(0, 8)) fx.p({ x: e.center(_a).x, y: _a.y, z: _a.z, s0: e.h * 1.3, s1: e.h * 0.9, life: 0.4, color: 0xaebfd8, hdr: 0.7 }); } if (p.vel.length() > 25 && Math.random() < dt * 14) S.ghost(p.root, 0.5); }, end: () => { if (B.state === 'play') { S.wave(p.center(_a), 90, 0.6, 0.05); B.whiteout(0.2); audio.play('powerup', { rate: 0.8 }); } } };
    }
  }
}
void DOWN;
