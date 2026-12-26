import { audio } from '../core/audio';
import { RARITY } from '../data/parts';
import { SKILL } from '../data/skills';
import type { Pull } from '../meta/gacha';
import { clear, h, icon } from './dom';

interface Opt { again: (() => void) | null; cost(): Node; load(): void; close(): void }
const GLOW = ['190,204,214', '96,178,240', '255,186,84', '255,92,88'];
const still = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

/** 抽獎演出：補給艙門解鎖 → 依最高稀有度漏光並炸開 → 技能卡逐張砸落，SSR 以上先蓋牌再翻開，UR 另有全幅特寫 */
export function reveal(r: Pull[], o: Opt) {
  const best = Math.max(...r.map((p) => p.rar)), cv = h('canvas', { class: 'dv-cv' }), g = cv.getContext('2d')!, stage = h('div', { class: 'dv-in' }), skip = h('button', { class: 'btn dv-skip', on: () => finish() }, '略過'), root = h('div', { class: 'dv', 'data-r': best, style: `--gl:${GLOW[best]}`, role: 'dialog', 'aria-label': '抽獎結果' } as never, stage, cv, skip); document.body.append(root);
  let dead = false, done = false; const timers: number[] = [], at = (ms: number, f: () => void) => timers.push(window.setTimeout(() => { if (!dead && !done) f(); }, ms));
  // 火花
  interface P { x: number; y: number; vx: number; vy: number; t: number; l: number; s: number; c: string } let ps: P[] = [], last = performance.now(), raf = 0; const size = () => { const d = Math.min(devicePixelRatio || 1, 2); cv.width = innerWidth * d; cv.height = innerHeight * d; g.setTransform(d, 0, 0, d, 0, 0); }; size(); addEventListener('resize', size);
  const burst = (x: number, y: number, n: number, sp: number, c: string, w = 0) => { if (still()) return; for (let i = 0; i < n; i++) { const a = Math.random() * 6.283, v = sp * (0.2 + Math.random()); ps.push({ x: x + (Math.random() - 0.5) * w, y: y + (w ? (Math.random() - 0.5) * innerHeight * 0.8 : 0), vx: Math.cos(a) * v, vy: Math.sin(a) * v - sp * 0.25, t: 0, l: 0.4 + Math.random() * 0.9, s: 1 + Math.random() * 2, c }); } };
  const tick = (now: number) => { if (dead) return; raf = requestAnimationFrame(tick); const dt = Math.min(0.05, (now - last) / 1000); last = now; g.clearRect(0, 0, innerWidth, innerHeight); if (!ps.length) return; g.globalCompositeOperation = 'lighter'; g.lineCap = 'round'; ps = ps.filter((p) => (p.t += dt) < p.l); for (const p of ps) { p.vy += 900 * dt; p.vx *= 1 - dt; p.x += p.vx * dt; p.y += p.vy * dt; const k = 1 - p.t / p.l; g.strokeStyle = `rgba(${p.c},${k})`; g.lineWidth = p.s * k + 0.4; g.beginPath(); g.moveTo(p.x, p.y); g.lineTo(p.x - p.vx * 0.026, p.y - p.vy * 0.026); g.stroke(); } }; raf = requestAnimationFrame(tick);
  const close = (f: () => void) => { dead = true; cancelAnimationFrame(raf); timers.forEach(clearTimeout); removeEventListener('resize', size); root.remove(); f(); };
  const shake = (c = 'shk') => { root.classList.remove('shk', 'shk2'); void root.offsetWidth; root.classList.add(c); };

  const label = (p: Pull) => (p.chips ? `滿級，換得 ${p.chips} 晶片` : p.from ? `Lv.${p.from} 升至 Lv.${p.lv}` : '新技能');
  const card = (p: Pull) => { const d = SKILL[p.id]; return h('div', { class: `dc ${p.from ? '' : 'new'}`, 'data-r': p.rar }, h('div', { class: 'dc-b' }, h('div', { class: 'dc-f' }, h('img', { src: `ui/s_${p.id}.webp`, alt: '' } as never), h('em', { class: 'rr' }, RARITY[p.rar].name), h('div', { class: 'dc-t' }, h('b', null, d.name), h('small', null, label(p)))), h('div', { class: 'dc-k' }, icon('skill')))); };
  const foot = () => { skip.remove(); const again = o.again; root.append(h('div', { class: 'acts dv-ft' }, h('button', { class: 'btn', on: () => { audio.play('click'); close(o.close); } }, '完成'), h('button', { class: 'btn', on: () => { audio.play('click'); close(o.load); } }, '前往配裝'), again && h('button', { class: 'btn pri', on: () => { audio.play('click'); close(again); } }, `再抽 ${r.length} 次`, o.cost()))); };
  const grid = () => { clear(stage); const w = h('div', { class: `dg n${r.length}` }); stage.append(w); return w; };
  const finish = () => { if (done || dead) return; done = true; timers.forEach(clearTimeout); root.classList.remove('shk', 'shk2'); root.classList.add('open'); const w = grid(); for (const p of r) { const c = card(p); c.classList.add('in', 'flip'); w.append(c); } foot(); };

  /** UR 全幅特寫，點一下繼續 */
  const hero = (p: Pull, next: () => void) => { const d = SKILL[p.id]; let gone = false; const e = h('div', { class: 'du', on: () => { if (gone || dead) return; gone = true; e.classList.add('out'); setTimeout(() => e.remove(), 260); next(); } }, h('img', { src: `ui/s_${p.id}.webp`, alt: '' } as never), h('div', { class: 'du-t' }, h('small', null, `UR・${label(p)}`), h('b', null, d.name), h('span', null, d.en), h('p', null, d.desc), h('i', null, '點一下繼續'))); root.append(e); audio.play('bassboom'); audio.play('bigboom'); audio.play('title', { v: 0.8 }); shake('shk2'); burst(innerWidth / 2, innerHeight / 2, 150, 900, GLOW[3]!); burst(innerWidth / 2, innerHeight / 2, 60, 600, '255,232,200'); };
  const cards = (i: number, w: HTMLElement) => {
    if (done || dead) return; if (i >= r.length) { at(260, () => { done = true; foot(); }); return; } const p = r[i]!, c = card(p); w.append(c); c.scrollIntoView({ block: 'nearest' }); void c.offsetWidth; c.classList.add('in'); const mid = () => { const q = c.getBoundingClientRect(); return [q.left + q.width / 2, q.top + q.height / 2] as const; };
    if (p.rar < 2) { c.classList.add('flip'); audio.play('latch', { v: 1, rate: 0.9 + i * 0.03 }); at(70, () => { const [x, y] = mid(); burst(x, y, p.rar ? 16 : 7, 260, GLOW[p.rar]!); }); at(130, () => cards(i + 1, w)); return; }
    audio.play('charge', { rate: 1.2 }); at(p.rar === 3 ? 760 : 460, () => { const show = () => { c.classList.add('flip'); const [x, y] = mid(); burst(x, y, 60, 520, GLOW[p.rar]!); audio.play('metalbig', { v: 0.8 }); shake(); at(480, () => cards(i + 1, w)); }; if (p.rar === 3) hero(p, show); else show(); });
  };

  if (still()) { finish(); return; }
  const side = (c: string) => h('div', { class: `dd ${c}` }, h('i', null), h('i', null), h('i', null)); const lock = h('div', { class: 'dl' }, h('div', { class: 'dl-w' }, h('i', null), h('i', null), h('i', null)), h('b', null, '技能艙')); const door = h('div', { class: 'dds' }, h('div', { class: 'dgl' }), side('l'), side('r'), h('div', { class: 'dsm' }), lock); stage.append(door);
  at(60, () => { audio.play('latch'); audio.play('scan', { v: 0.8 }); lock.classList.add('turn'); }); at(420, () => { audio.play('charge', { rate: 0.8 }); door.classList.add('leak'); }); at(700, () => { audio.play('reload'); shake(); });
  const T = 1150 + (best >= 2 ? 420 : 0) + (best === 3 ? 380 : 0); if (best >= 2) at(1080, () => { shake(best === 3 ? 'shk2' : 'shk'); audio.play(best === 3 ? 'siren' : 'alert'); door.classList.add('hot'); burst(innerWidth / 2, innerHeight / 2, 40, 420, GLOW[best]!, 12); });
  at(T, () => { door.classList.add('go'); root.classList.add('open'); audio.play('metalbig'); audio.play('slam', { v: 0.7 }); shake('shk2'); burst(innerWidth / 2, innerHeight / 2, 110, 760, GLOW[best]!, 20); burst(innerWidth / 2, innerHeight / 2, 50, 520, '255,226,190', 20); }); at(T + 430, () => cards(0, grid()));
}
