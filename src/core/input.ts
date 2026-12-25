import { clamp } from './math';

export interface Actions { mx: number; my: number; lx: number; ly: number; right: boolean; left: boolean; shoulder: boolean; dash: boolean; jump: boolean; od: boolean; lock: boolean; swap: boolean; pause: boolean }
type Btn = 'right' | 'left' | 'shoulder' | 'dash' | 'jump' | 'od' | 'lock' | 'swap' | 'pause';
const KEYS: Record<string, Btn> = { ShiftLeft: 'dash', ShiftRight: 'dash', Space: 'jump', KeyQ: 'shoulder', KeyE: 'left', KeyF: 'od', KeyR: 'lock', Tab: 'swap', Escape: 'pause', KeyP: 'pause' };
const PAD: [number, Btn][] = [[7, 'right'], [6, 'left'], [5, 'shoulder'], [4, 'dash'], [1, 'dash'], [0, 'jump'], [3, 'od'], [11, 'lock'], [2, 'swap'], [9, 'pause']];

/** 統一鍵鼠、觸控、手把輸入；按鍵類為「本幀按下」與「持續」兩種 */
export class Input {
  held = new Set<Btn>(); private edge = new Set<Btn>(); private keys = new Set<string>(); private look = { x: 0, y: 0 }; private padPrev = new Set<Btn>(); private padHeld = new Set<Btn>();
  touch = matchMedia('(pointer: coarse)').matches || 'ontouchstart' in window; mode: 'touch' | 'key' | 'pad' = this.touch ? 'touch' : 'key'; active = false; stick = { x: 0, y: 0 }; locked = false; private canvas: HTMLElement; private drag = -1; private last = { x: 0, y: 0 };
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
    // 觸控：畫面空白處拖曳視角
    canvas.addEventListener('touchstart', (e) => { if (!this.active) return; this.mode = 'touch'; const t = e.changedTouches[0]!; if (this.drag < 0) { this.drag = t.identifier; this.last = { x: t.clientX, y: t.clientY }; } e.preventDefault(); }, { passive: false });
    canvas.addEventListener('touchmove', (e) => { for (const t of Array.from(e.changedTouches)) if (t.identifier === this.drag) this.dragBy(t.clientX, t.clientY); e.preventDefault(); }, { passive: false });
    const end = (e: TouchEvent) => { for (const t of Array.from(e.changedTouches)) if (t.identifier === this.drag) this.drag = -1; }; canvas.addEventListener('touchend', end); canvas.addEventListener('touchcancel', end);
  }
  private dragBy(x: number, y: number) { this.look.x += (x - this.last.x) * 0.0062; this.look.y += (y - this.last.y) * 0.0052; this.last = { x, y }; }
  grab() { try { const p = this.canvas.requestPointerLock?.() as unknown as Promise<void> | undefined; p?.catch?.(() => {}); } catch { /* 內嵌頁面可能禁止，改以按住拖曳 */ } }
  release() { if (document.pointerLockElement) document.exitPointerLock(); }
  down(b: Btn) { this.held.add(b); this.edge.add(b); }
  reset() { this.held.clear(); this.edge.clear(); this.keys.clear(); this.stick.x = this.stick.y = 0; this.drag = -1; this.look.x = this.look.y = 0; }
  hit(b: Btn) { return this.edge.has(b); }

  /** 綁定虛擬按鈕；同一根手指按住攻擊鈕仍可拖曳視角 */
  button(el: HTMLElement, b: Btn, aim = false) {
    let id = -1; el.addEventListener('touchstart', (e) => { e.preventDefault(); e.stopPropagation(); const t = e.changedTouches[0]!; id = t.identifier; this.mode = 'touch'; this.down(b); el.classList.add('on'); if (aim && this.drag < 0) { this.drag = id; this.last = { x: t.clientX, y: t.clientY }; } }, { passive: false });
    el.addEventListener('touchmove', (e) => { e.preventDefault(); for (const t of Array.from(e.changedTouches)) if (t.identifier === id && this.drag === id) this.dragBy(t.clientX, t.clientY); }, { passive: false });
    const up = (e: TouchEvent) => { for (const t of Array.from(e.changedTouches)) if (t.identifier === id) { this.held.delete(b); el.classList.remove('on'); if (this.drag === id) this.drag = -1; id = -1; } }; el.addEventListener('touchend', up); el.addEventListener('touchcancel', up);
    el.addEventListener('mousedown', (e) => { if (this.mode === 'touch') return; e.stopPropagation(); this.down(b); }); el.addEventListener('mouseup', () => this.held.delete(b));
  }
  joystick(zone: HTMLElement, knob: HTMLElement, base: HTMLElement) {
    let id = -1, ox = 0, oy = 0; const R = 52; const set = (x: number, y: number) => { const d = Math.hypot(x, y), k = d > R ? R / d : 1; knob.style.transform = `translate(${x * k}px,${y * k}px)`; this.stick.x = clamp((x * k) / R, -1, 1); this.stick.y = clamp((-y * k) / R, -1, 1); };
    zone.addEventListener('touchstart', (e) => { e.preventDefault(); if (id >= 0) return; const t = e.changedTouches[0]!; id = t.identifier; this.mode = 'touch'; const r = zone.getBoundingClientRect(); ox = t.clientX; oy = t.clientY; base.style.left = `${ox - r.left}px`; base.style.top = `${oy - r.top}px`; base.classList.add('on'); set(0, 0); }, { passive: false });
    zone.addEventListener('touchmove', (e) => { e.preventDefault(); for (const t of Array.from(e.changedTouches)) if (t.identifier === id) set(t.clientX - ox, t.clientY - oy); }, { passive: false });
    const up = (e: TouchEvent) => { for (const t of Array.from(e.changedTouches)) if (t.identifier === id) { id = -1; set(0, 0); base.classList.remove('on'); base.style.left = base.style.top = ''; } }; zone.addEventListener('touchend', up); zone.addEventListener('touchcancel', up);
  }

  read(sens: number, invert: boolean, dt: number): Actions {
    const k = (c: string) => (this.keys.has(c) ? 1 : 0); let mx = k('KeyD') + k('ArrowRight') - k('KeyA') - k('ArrowLeft') + this.stick.x, my = k('KeyW') + k('ArrowUp') - k('KeyS') - k('ArrowDown') + this.stick.y; let lx = this.look.x * sens, ly = this.look.y * sens; this.look.x = this.look.y = 0;
    const g = navigator.getGamepads?.().find((p) => p?.connected); if (g) {
      const dz = (v: number) => (Math.abs(v) < 0.16 ? 0 : (v - Math.sign(v) * 0.16) / 0.84), ax = dz(g.axes[0] ?? 0), ay = dz(g.axes[1] ?? 0), rx = dz(g.axes[2] ?? 0), ry = dz(g.axes[3] ?? 0); if (ax || ay || rx || ry) this.mode = 'pad'; mx += ax; my -= ay; lx += rx * Math.abs(rx) * 3.4 * dt * sens; ly += ry * Math.abs(ry) * 2.2 * dt * sens;
      const now = new Set<Btn>(); for (const [i, b] of PAD) if (g.buttons[i]?.pressed) now.add(b); for (const b of now) if (!this.padPrev.has(b)) { this.edge.add(b); this.mode = 'pad'; } this.padPrev = now; this.padHeld = now;
    } else this.padHeld.clear();
    const m = Math.hypot(mx, my); if (m > 1) { mx /= m; my /= m; } const h = (b: Btn) => this.held.has(b) || this.padHeld.has(b);
    const a: Actions = { mx, my, lx, ly: invert ? -ly : ly, right: h('right'), left: h('left'), shoulder: h('shoulder'), dash: this.edge.has('dash'), jump: h('jump'), od: this.edge.has('od'), lock: this.edge.has('lock'), swap: this.edge.has('swap'), pause: this.edge.has('pause') }; this.edge.clear(); return a;
  }
}
