import * as THREE from 'three';
import { seeded } from '../core/math';

const canvas = (w: number, h = w) => {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  return c;
};
const tex = (c: HTMLCanvasElement, srgb = false, repeat = true) => {
  const t = new THREE.CanvasTexture(c);
  if (srgb) t.colorSpace = THREE.SRGBColorSpace;
  if (repeat) t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.anisotropy = 4;
  return t;
};

/** 由灰階高度圖產生可拼接的法線貼圖 */
function heightToNormal(src: HTMLCanvasElement, strength: number) {
  const n = src.width, c = canvas(n);
  const h = src.getContext('2d')!.getImageData(0, 0, n, n).data;
  const g = c.getContext('2d')!, out = g.createImageData(n, n), o = out.data;
  const at = (x: number, y: number) => h[(((y + n) % n) * n + ((x + n) % n)) * 4]! / 255;
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    const dx = (at(x - 1, y) - at(x + 1, y)) * strength, dy = (at(x, y + 1) - at(x, y - 1)) * strength;
    const l = 1 / Math.hypot(dx, dy, 1), i = (y * n + x) * 4;
    o[i] = (dx * l * 0.5 + 0.5) * 255; o[i + 1] = (dy * l * 0.5 + 0.5) * 255; o[i + 2] = (l * 0.5 + 0.5) * 255; o[i + 3] = 255;
  }
  g.putImageData(out, 0, 0);
  return c;
}
function noise(g: CanvasRenderingContext2D, n: number, amp: number, r: () => number) {
  const d = g.getImageData(0, 0, n, n), a = d.data;
  for (let i = 0; i < a.length; i += 4) {
    const v = (r() - 0.5) * amp;
    a[i]! += v; a[i + 1]! += v; a[i + 2]! += v;
  }
  g.putImageData(d, 0, 0);
}

let panel: { map: THREE.Texture; normal: THREE.Texture; rough: THREE.Texture } | null = null;
/** 裝甲板：刻線、鉚釘、檢修蓋、磨損 */
export function panelTextures() {
  if (panel) return panel;
  const n = 1024, r = seeded(42), H = canvas(n), A = canvas(n), R = canvas(n);
  const h = H.getContext('2d', { willReadFrequently: true })!, a = A.getContext('2d', { willReadFrequently: true })!, q = R.getContext('2d')!;
  h.fillStyle = '#b0b0b0'; h.fillRect(0, 0, n, n);
  a.fillStyle = '#f2f2f2'; a.fillRect(0, 0, n, n);
  q.fillStyle = '#b8b8b8'; q.fillRect(0, 0, n, n);
  const rects: [number, number, number, number][] = [];
  const split = (x: number, y: number, w: number, d: number, k: number) => {
    if (k <= 0 || (k < 3 && r() < 0.22) || Math.min(w, d) < 90) { rects.push([x, y, w, d]); return; }
    const t = r.range(0.34, 0.66);
    if (w > d * r.range(0.7, 1.4)) { const s = Math.round(w * t); split(x, y, s, d, k - 1); split(x + s, y, w - s, d, k - 1); }
    else { const s = Math.round(d * t); split(x, y, w, s, k - 1); split(x, y + s, w, d - s, k - 1); }
  };
  split(0, 0, n, n, 5);
  for (const [x, y, w, d] of rects) {
    const tone = r.range(-9, 9), v = 236 + tone;
    a.fillStyle = `rgb(${v},${v},${v})`; a.fillRect(x, y, w, d);
    const rg = 178 + r.range(-26, 26); q.fillStyle = `rgb(${rg},${rg},${rg})`; q.fillRect(x, y, w, d);
    const hv = 176 + r.range(-6, 10); h.fillStyle = `rgb(${hv},${hv},${hv})`; h.fillRect(x, y, w, d);
    h.strokeStyle = '#3c3c3c'; h.lineWidth = 4; h.strokeRect(x, y, w, d);
    a.strokeStyle = 'rgba(30,32,38,.72)'; a.lineWidth = 3; a.strokeRect(x, y, w, d);
    const kind = r();
    if (kind < 0.42) { // 內嵌檢修蓋
      const m = 22, iw = w - m * 2, id = d - m * 2;
      if (iw > 40 && id > 40) {
        h.strokeStyle = '#6a6a6a'; h.lineWidth = 3; a.strokeStyle = 'rgba(40,42,48,.5)'; a.lineWidth = 2;
        const cut = 14;
        for (const g of [h, a]) {
          g.beginPath(); g.moveTo(x + m + cut, y + m); g.lineTo(x + m + iw, y + m); g.lineTo(x + m + iw, y + m + id - cut);
          g.lineTo(x + m + iw - cut, y + m + id); g.lineTo(x + m, y + m + id); g.lineTo(x + m, y + m + cut); g.closePath(); g.stroke();
        }
      }
    } else if (kind < 0.56 && w > 110 && d > 80) { // 散熱格柵
      const c = 5, vx = x + w * 0.25, vw = w * 0.5;
      for (let i = 0; i < c; i++) {
        const vy = y + d * 0.28 + i * d * 0.1;
        h.fillStyle = '#2a2a2a'; h.fillRect(vx, vy, vw, d * 0.045);
        a.fillStyle = 'rgba(18,20,24,.85)'; a.fillRect(vx, vy, vw, d * 0.045);
      }
    }
    for (const [px, py] of [[13, 13], [w - 13, 13], [13, d - 13], [w - 13, d - 13]] as const) {
      h.fillStyle = '#e6e6e6'; h.beginPath(); h.arc(x + px, y + py, 4, 0, 7); h.fill();
      a.fillStyle = 'rgba(50,52,58,.55)'; a.beginPath(); a.arc(x + px, y + py, 4.6, 0, 7); a.fill();
      a.fillStyle = 'rgba(235,235,235,.8)'; a.beginPath(); a.arc(x + px - 0.8, y + py - 0.8, 2.8, 0, 7); a.fill();
    }
  }
  // 細小標示與刮痕
  a.font = '700 15px sans-serif'; a.fillStyle = 'rgba(30,34,42,.62)';
  for (let i = 0; i < 16; i++) {
    const x = r.range(20, n - 160), y = r.range(30, n - 30);
    a.fillText(r.pick(['NO STEP', 'CAUTION', 'EN-04', 'LIFT HERE', 'ZERO-00', 'SF-187', 'VENT', 'LOCK 2']), x, y);
    a.fillRect(x, y + 5, r.range(24, 80), 2);
  }
  for (let i = 0; i < 260; i++) {
    const x = r() * n, y = r() * n, L = r.range(5, 38), t = r() * 6.28;
    const lum = r() < 0.5 ? 255 : 70;
    a.strokeStyle = `rgba(${lum},${lum},${lum},${r.range(0.1, 0.35)})`; a.lineWidth = r.range(0.6, 1.8);
    a.beginPath(); a.moveTo(x, y); a.lineTo(x + Math.cos(t) * L, y + Math.sin(t) * L); a.stroke();
  }
  for (let i = 0; i < 46; i++) { // 油污
    const x = r() * n, y = r() * n, s = r.range(30, 130), g = a.createRadialGradient(x, y, 0, x, y, s);
    g.addColorStop(0, `rgba(48,44,40,${r.range(0.05, 0.17)})`); g.addColorStop(1, 'rgba(48,44,40,0)');
    a.fillStyle = g; a.fillRect(x - s, y - s, s * 2, s * 2);
  }
  noise(a, n, 9, r);
  panel = { map: tex(A, true), normal: tex(heightToNormal(H, 2.6)), rough: tex(R) };
  return panel;
}

/** 特效圖集 2×2：柔光、煙霧、火花、閃光星芒 */
export function fxAtlas() {
  const n = 512, k = n / 2, c = canvas(n), g = c.getContext('2d')!, r = seeded(9);
  const glow = (x: number, y: number, s: number, stops: [number, number][]) => {
    const gr = g.createRadialGradient(x, y, 0, x, y, s);
    for (const [o, al] of stops) gr.addColorStop(o, `rgba(255,255,255,${al})`);
    g.fillStyle = gr; g.fillRect(x - s, y - s, s * 2, s * 2);
  };
  glow(k / 2, k / 2, k / 2 - 2, [[0, 1], [0.12, 0.85], [0.35, 0.28], [0.7, 0.05], [1, 0]]);
  g.save(); g.beginPath(); g.rect(k, 0, k, k); g.clip();
  for (let i = 0; i < 64; i++) {
    const t = r() * 6.28, d = Math.sqrt(r()) * k * 0.27;
    glow(k * 1.5 + Math.cos(t) * d, k / 2 + Math.sin(t) * d, r.range(20, 52), [[0, r.range(0.1, 0.24)], [0.5, 0.08], [1, 0]]);
  }
  g.restore();
  g.save(); g.translate(k / 2, k * 1.5); g.scale(1, 0.13); g.translate(-k / 2, -k * 1.5);
  glow(k / 2, k * 1.5, k / 2 - 4, [[0, 1], [0.3, 0.9], [0.7, 0.25], [1, 0]]); g.restore();
  glow(k * 1.5, k * 1.5, k * 0.24, [[0, 1], [0.3, 0.6], [1, 0]]);
  for (let i = 0; i < 9; i++) {
    g.save(); g.translate(k * 1.5, k * 1.5); g.rotate((i / 9) * 6.28 + r() * 0.5); g.scale(1, r.range(0.03, 0.08));
    glow(0, 0, k * r.range(0.3, 0.49), [[0, 1], [0.4, 0.5], [1, 0]]); g.restore();
  }
  const t = tex(c, false, false); t.generateMipmaps = true;
  return t;
}
