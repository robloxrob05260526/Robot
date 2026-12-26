import { clamp } from './math';

export interface Actions { mx: number; my: number; lx: number; ly: number; right: boolean; left: boolean; shoulder: boolean; dash: boolean; jump: boolean; od: boolean; lock: boolean; swap: boolean; pause: boolean; sk: [boolean, boolean, boolean] }
export type Btn = 'right' | 'left' | 'shoulder' | 'dash' | 'jump' | 'od' | 'lock' | 'swap' | 'pause' | 'sk1' | 'sk2' | 'sk3';
const KEYS: Record<string, Btn> = { ShiftLeft: 'dash', ShiftRight: 'dash', Space: 'jump', KeyQ: 'shoulder', KeyE: 'left', KeyF: 'od', KeyR: 'lock', Tab: 'swap', Escape: 'pause', KeyP: 'pause', Digit1: 'sk1', Digit2: 'sk2', Digit3: 'sk3' };
const PAD: [number, Btn][] = [[7, 'right'], [6, 'left'], [5, 'shoulder'], [4, 'dash'], [1, 'dash'], [0, 'jump'], [3, 'od'], [11, 'lock'], [2, 'swap'], [9, 'pause'], [14, 'sk1'], [12, 'sk2'], [15, 'sk3']];

/** 點按後保留的毫秒數：冷卻快結束或低幀率時，提早按的一下也算數 */
const KEEP: Partial<Record<Btn, number>> = { dash: 200, left: 150, shoulder: 170, right: 70, jump: 70 };
interface Pad { b: Btn; el: HTMLElement; x: number; y: number; r: number }
interface Finger { k: 'stick' | 'look' | 'btn'; pad?: Pad; x: number; y: number; ox: number; oy: number; t: number; free: boolean }

/** 統一鍵鼠、觸控、手把輸入；按鍵類為「本幀按下」與「持續」兩種。
 *  觸控由單一表面分派：每根手指落下時找最近的按鈕，判定範圍比看到的圓大，按住任何按鈕拖曳都能轉視角。 */
export class Input {
  held = new Set<Btn>(); private edge = new Set<Btn>(); private keys = new Set<string>(); private look = { x: 0, y: 0 }; private padPrev = new Set<Btn>(); private padHeld = new Set<Btn>();
  touch = matchMedia('(pointer: coarse)').matches || 'ontouchstart' in window; mode: 'touch' | 'key' | 'pad' = this.touch ? 'touch' : 'key'; active = false; stick = { x: 0, y: 0 }; locked = false; private canvas: HTMLElement;
  private pads: Pad[] = []; private fingers = new Map<number, Finger>(); private keep = new Map<Btn, number>(); private joy: { base: HTMLElement; knob: HTMLElement } | null = null; mirror = false; onPress: (b: Btn, el: HTMLElement) => void = () => {};
  constructor(canvas: HTMLElement) {
    this.canvas = canvas;
    addEventListener('keydown', (e) => { if (!this.active) return; if ((e.target as HTMLElement).tagName === 'INPUT') return; if (['Tab', 'Space'].includes(e.code) || e.code.startsWith('Arrow')) e.preventDefault(); if (e.repeat) return; this.mode = 'key'; this.keys.add(e.code); const b = KEYS[e.code]; if (b) this.down(b); });
    addEventListener('keyup', (e) => { this.keys.delete(e.code); const b = KEYS[e.code]; if (b) this.held.delete(b); });
    addEventListener('blur', () => this.reset());
    canvas.addEventListener('contextmenu', (e) => e.preventDefault());
    canvas.addEventListener('mousedown', (e) => { if (!this.active || this.touch && this.mode === 'touch') return; this.mode = 'key'; if (!this.locked) { this.grab(); } if (e.button === 0) this.down('right'); if (e.button === 2) this.down('left'); if (e.button === 1) { e.preventDefault(); this.down('lock'); } });
    addEventListener('mouseup', (e) => { if (e.button === 0) this.held.delete('right'); if (e.button === 2) this.held.delete('left'); if (e.button === 1) this.held.delete('lock'); });
    addEventListener('mousemove', (e) => { if (!this.active || this.mode !== 'key') return; if (this.locked || e.buttons) { this.look.x += e.movementX * 0.0024; this.look.y += e.movementY * 0.0024; } });
    document.addEventListener('pointerlockchange', () => { const l = document.pointerLockElement === canvas; if (this.locked && !l && this.active) this.edge.add('pause'); this.locked = l; });
    this.surface(canvas);
  }

  /** 觸控表面：畫面與按鈕層共用同一套判定 */
  surface(el: HTMLElement) {
    el.addEventListener('touchstart', (e) => { if (!this.active) return; this.mode = 'touch'; e.preventDefault(); for (const t of Array.from(e.changedTouches)) this.begin(t, e.timeStamp); }, { passive: false });
    el.addEventListener('touchmove', (e) => { if (!this.active) return; e.preventDefault(); for (const t of Array.from(e.changedTouches)) this.move(t, e.timeStamp); }, { passive: false });
    const end = (e: TouchEvent) => { for (const t of Array.from(e.changedTouches)) this.lift(t.identifier); }; el.addEventListener('touchend', end); el.addEventListener('touchcancel', end);
  }
  pad(b: Btn, el: HTMLElement) { this.pads.push({ b, el, x: 0, y: 0, r: 0 }); }
  stickEl(base: HTMLElement, knob: HTMLElement) { this.joy = { base, knob }; }
  /** 版面改變後重新量測按鈕位置 */
  measure() { for (const p of this.pads) { const w = p.el.offsetWidth, q = p.el.getBoundingClientRect(); p.x = q.left + q.width / 2; p.y = q.top + q.height / 2; p.r = w / 2; } }
  private begin(t: Touch, at: number) {
    const x = t.clientX, y = t.clientY, f: Finger = { k: 'look', x, y, ox: x, oy: y, t: at, free: true }; let best = 1; for (const p of this.pads) { if (!p.r) continue; const k = Math.hypot(x - p.x, y - p.y) / (p.r + 13); if (k < best) { best = k; f.pad = p; } }
    if (f.pad) { f.k = 'btn'; f.free = false; const p = f.pad; this.down(p.b); p.el.classList.remove('pop'); p.el.classList.add('on'); this.onPress(p.b, p.el); }
    else if ((this.mirror ? x > innerWidth * 0.56 : x < innerWidth * 0.44) && y > innerHeight * 0.26 && ![...this.fingers.values()].some((q) => q.k === 'stick')) { f.k = 'stick'; this.tilt(f); }
    this.fingers.set(t.identifier, f);
  }
  private move(t: Touch, at: number) {
    const f = this.fingers.get(t.identifier); if (!f) return; const x = t.clientX, y = t.clientY; if (f.k === 'stick') { f.x = x; f.y = y; this.tilt(f); return; }
    if (!f.free) { if (Math.hypot(x - f.ox, y - f.oy) < 7) return; f.free = true; f.x = x; f.y = y; f.t = at; return; } // 點按時手指的微動不會帶偏準星
    const dx = x - f.x, dy = y - f.y, v = Math.hypot(dx, dy) / Math.max(4, at - f.t), g = 0.78 + Math.min(1.05, v * 0.55); this.look.x += dx * 0.0062 * g; this.look.y += dy * 0.0052 * g; f.x = x; f.y = y; f.t = at; // 慢移精準、快甩轉得遠
  }
  private lift(id: number) { const f = this.fingers.get(id); if (!f) return; this.fingers.delete(id); if (f.k === 'stick') this.rest(); if (f.pad) { const p = f.pad; if (![...this.fingers.values()].some((q) => q.pad === p)) { this.held.delete(p.b); p.el.classList.remove('on'); p.el.classList.add('pop'); } } }
  /** 浮動搖桿：推過邊界時底座跟著手指走，回拉立即反應 */
  private tilt(f: Finger) { const R = 54; let dx = f.x - f.ox, dy = f.y - f.oy; const d = Math.hypot(dx, dy); if (d > R * 1.18) { const k = 1 - (R * 1.18) / d; f.ox += dx * k; f.oy += dy * k; dx = f.x - f.ox; dy = f.y - f.oy; } const m = Math.min(1, d / R), a = m < 0.1 ? 0 : (m - 0.1) / 0.9, l = Math.hypot(dx, dy) || 1; this.stick.x = clamp((dx / l) * a, -1, 1); this.stick.y = clamp((-dy / l) * a, -1, 1); if (this.joy) { const { base, knob } = this.joy, k = Math.min(1, R / l); base.style.left = `${f.ox}px`; base.style.top = `${f.oy}px`; knob.style.transform = `translate(${dx * k}px,${dy * k}px)`; base.style.setProperty('--dir', `${Math.atan2(dx, -dy)}rad`); base.classList.add('on'); base.classList.toggle('run', a > 0.45); } }
  private rest() { this.stick.x = this.stick.y = 0; if (this.joy) { this.joy.base.classList.remove('on', 'run'); this.joy.base.style.left = this.joy.base.style.top = this.joy.knob.style.transform = ''; } }
  grab() { try { const p = this.canvas.requestPointerLock?.() as unknown as Promise<void> | undefined; p?.catch?.(() => {}); } catch { /* 內嵌頁面可能禁止，改以按住拖曳 */ } }
  release() { if (document.pointerLockElement) document.exitPointerLock(); }
  down(b: Btn) { this.held.add(b); this.edge.add(b); const k = KEEP[b]; if (k) this.keep.set(b, performance.now() + k); }
  reset() { this.held.clear(); this.edge.clear(); this.keys.clear(); this.keep.clear(); for (const id of [...this.fingers.keys()]) this.lift(id); for (const p of this.pads) p.el.classList.remove('on', 'pop'); this.rest(); this.look.x = this.look.y = 0; }
  hit(b: Btn) { return this.edge.has(b); }

  read(sens: number, invert: boolean, dt: number): Actions {
    const k = (c: string) => (this.keys.has(c) ? 1 : 0); let mx = k('KeyD') + k('ArrowRight') - k('KeyA') - k('ArrowLeft') + this.stick.x, my = k('KeyW') + k('ArrowUp') - k('KeyS') - k('ArrowDown') + this.stick.y; let lx = this.look.x * sens, ly = this.look.y * sens; this.look.x = this.look.y = 0;
    const g = navigator.getGamepads?.().find((p) => p?.connected); if (g) {
      const dz = (v: number) => (Math.abs(v) < 0.16 ? 0 : (v - Math.sign(v) * 0.16) / 0.84), ax = dz(g.axes[0] ?? 0), ay = dz(g.axes[1] ?? 0), rx = dz(g.axes[2] ?? 0), ry = dz(g.axes[3] ?? 0); if (ax || ay || rx || ry) this.mode = 'pad'; mx += ax; my -= ay; lx += rx * Math.abs(rx) * 3.4 * dt * sens; ly += ry * Math.abs(ry) * 2.2 * dt * sens;
      const now = new Set<Btn>(); for (const [i, b] of PAD) if (g.buttons[i]?.pressed) now.add(b); for (const b of now) if (!this.padPrev.has(b)) { this.edge.add(b); if (KEEP[b]) this.keep.set(b, performance.now() + KEEP[b]); this.mode = 'pad'; } this.padPrev = now; this.padHeld = now;
    } else this.padHeld.clear();
    const m = Math.hypot(mx, my); if (m > 1) { mx /= m; my /= m; } const now = performance.now(), h = (b: Btn) => this.held.has(b) || this.padHeld.has(b) || this.edge.has(b) || (this.keep.get(b) ?? 0) > now;
    const a: Actions = { mx, my, lx, ly: invert ? -ly : ly, right: h('right'), left: h('left'), shoulder: h('shoulder'), dash: this.edge.has('dash') || (this.keep.get('dash') ?? 0) > now, jump: h('jump'), od: this.edge.has('od'), lock: this.edge.has('lock'), swap: this.edge.has('swap'), pause: this.edge.has('pause'), sk: [this.edge.has('sk1'), this.edge.has('sk2'), this.edge.has('sk3')] }; this.edge.clear(); return a;
  }
}
