import { clamp, rand } from './math';

/** 每種音效：檔名清單、音量、最長秒數、同時上限 */
const DEF: Record<string, [string[], number, number?, number?]> = {
  rifle1: [['rifle1'], 0.42, 0.5, 5], rifle2: [['rifle2'], 0.3, 0.35, 5], shotgun: [['shotgun'], 0.75, 1.2, 3], cannon: [['cannon'], 0.8, 1.6, 3], beam1: [['beam1'], 0.6, 1, 4], rail: [['rail'], 0.9, 1, 3], laser1: [['laser1', 'laser2'], 0.3, 0.4, 5], funnel: [['funnel'], 0.22, 0.3, 4],
  boom: [['boom0', 'boom1', 'boom2', 'boom3'], 0.7, 1.6, 5], bigboom: [['boom4'], 1, 2.2, 2], lowboom: [['lowboom'], 0.9, 2, 2], hit: [['hit0', 'hit1', 'hit2', 'hit3'], 0.3, 0.5, 5], clang: [['clang0', 'clang1', 'clang2'], 0.55, 1, 3], step: [['step0', 'step1'], 0.42, 0.7, 4],
  shield: [['shield'], 0.6, 1, 2], lock: [['lock'], 0.35, 0.7, 2], dash: [['dash'], 0.55, 0.8, 4], missile: [['missile'], 0.4, 1.2, 5], reload: [['reload'], 0.5, 1.4, 2], siren: [['siren'], 0.35, 4, 1], slash1: [['slash1'], 0.8, 0.5, 3], slash2: [['slash2'], 0.9, 0.5, 3], slash3: [['slash3'], 0.8, 0.8, 3],
  slam: [['slam'], 0.9, 3.2, 1], metalhit: [['metalhit'], 0.8, 2, 2], metalbig: [['metalbig'], 0.9, 3, 1], thunder: [['thunder'], 0.5, 3.8, 1], drum: [['drum'], 0.9, 3.3, 1], bassboom: [['bassboom'], 0.9, 1.7, 2], subdrop: [['subdrop'], 0.8, 3, 1],
  powerup: [['powerup'], 0.7, 1.2, 1], powerdown: [['powerdown'], 0.6, 1, 1], denied: [['denied'], 0.4, 0.4, 1], blip: [['blip'], 0.4, 0.2, 2], tick: [['tick'], 0.3, 0.2, 2], radio: [['radio'], 0.35, 0.6, 1], scan: [['scan'], 0.4, 0.9, 1], alert: [['alert'], 0.45, 0.8, 1],
  equip: [['equip'], 0.8, 0.5, 2], latch: [['latch'], 0.6, 0.3, 2], upgrade: [['upgrade'], 0.8, 0.6, 1], click: [['click'], 0.5, 0.2, 2], shutter: [['shutter'], 0.5, 0.3, 1], victory: [['victory'], 0.9, 2.7, 1], title: [['title'], 0.8, 4.4, 1], charge: [['charge'], 0.5, 1.4, 2],
};
const LOOPS = ['thruster', 'wind', 'rain', 'hum'];

export class AudioSys {
  private ctx: AudioContext | null = null; private master!: GainNode; private sfxG!: GainNode; private musG!: GainNode; private low!: BiquadFilterNode;
  private buf = new Map<string, AudioBuffer>(); private raw = new Map<string, Promise<ArrayBuffer | null>>(); private live = new Map<string, number>(); private loops = new Map<string, { g: GainNode; s: AudioBufferSourceNode }>();
  private cur: { name: string; g: GainNode; s: AudioBufferSourceNode } | null = null; private want = ''; vSfx = 0.85; vMus = 0.6; ear = { x: 0, y: 0, z: 0, rx: 1, rz: 0 };
  private fetchRaw(p: string) { let r = this.raw.get(p); if (!r) { r = fetch(p).then((x) => (x.ok ? x.arrayBuffer() : null)).catch(() => null); this.raw.set(p, r); } return r; }
  preload() { const s = new Set(Object.values(DEF).flatMap((d) => d[0]).concat(LOOPS)); return Promise.all([...s].map((n) => this.fetchRaw(`sfx/${n}.mp3`))); }
  /** 須在使用者手勢內呼叫 */
  unlock() {
    if (this.ctx) { if (this.ctx.state === 'suspended') void this.ctx.resume(); return; }
    try { this.ctx = new AudioContext(); } catch { return; }
    const c = this.ctx, comp = c.createDynamicsCompressor(); comp.threshold.value = -14; comp.ratio.value = 5; this.master = c.createGain(); this.low = c.createBiquadFilter(); this.low.type = 'lowpass'; this.low.frequency.value = 20000; this.sfxG = c.createGain(); this.musG = c.createGain(); this.volumes(this.vMus, this.vSfx);
    this.sfxG.connect(this.low); this.musG.connect(this.low); this.low.connect(comp); comp.connect(this.master); this.master.connect(c.destination);
    for (const [p, r] of [...this.raw]) if (p.startsWith('sfx/')) void this.decode(p, r); if (this.want) { const w = this.want; this.want = ''; this.music(w); }
    document.addEventListener('visibilitychange', () => { if (document.hidden) void c.suspend(); else void c.resume(); });
  }
  private async decode(p: string, r = this.fetchRaw(p)) { const b = await r; if (!b || !this.ctx || this.buf.has(p)) return this.buf.get(p); try { const d = await this.ctx.decodeAudioData(b.slice(0)); this.buf.set(p, d); this.raw.set(p, Promise.resolve(null)); return d; } catch { return undefined; } }
  volumes(m: number, s: number) { this.vMus = m; this.vSfx = s; if (this.ctx) { this.sfxG.gain.value = s; this.musG.gain.value = m * 0.62; } }
  /** 慢動作時壓低高頻 */
  muffle(on: boolean) { if (this.ctx) this.low.frequency.setTargetAtTime(on ? 620 : 20000, this.ctx.currentTime, on ? 0.04 : 0.18); }
  play(name: string, o: { v?: number; rate?: number; at?: { x: number; y: number; z: number } } = {}) {
    const d = DEF[name], c = this.ctx; if (!d || !c || c.state !== 'running' || this.vSfx <= 0) return; const b = this.buf.get(`sfx/${d[0][Math.floor(Math.random() * d[0].length)]}.mp3`); if (!b) return; const n = this.live.get(name) ?? 0; if (n >= (d[3] ?? 4)) return;
    let v = d[1] * (o.v ?? 1), pan = 0; if (o.at) { const dx = o.at.x - this.ear.x, dy = o.at.y - this.ear.y, dz = o.at.z - this.ear.z, D = Math.hypot(dx, dy, dz); v *= 1 / (1 + (D / 42) ** 1.6); if (v < 0.015) return; pan = clamp((dx * this.ear.rx + dz * this.ear.rz) / (D + 8), -0.85, 0.85); }
    const s = c.createBufferSource(), g = c.createGain(), p = c.createStereoPanner(); s.buffer = b; s.playbackRate.value = (o.rate ?? 1) * rand(0.94, 1.06); p.pan.value = pan; const L = Math.min(d[2] ?? 9, b.duration), t = c.currentTime; g.gain.setValueAtTime(v, t); if (L < b.duration) { g.gain.setValueAtTime(v, t + L * 0.7); g.gain.linearRampToValueAtTime(0, t + L); }
    s.connect(g); g.connect(p); p.connect(this.sfxG); s.start(t, 0, L); this.live.set(name, n + 1); s.onended = () => { this.live.set(name, (this.live.get(name) ?? 1) - 1); p.disconnect(); };
  }
  loop(name: string, v: number, rate = 1) {
    const c = this.ctx; if (!c) return; let l = this.loops.get(name); if (!l) { const b = this.buf.get(`sfx/${name}.mp3`); if (!b || v <= 0) return; const s = c.createBufferSource(), g = c.createGain(); s.buffer = b; s.loop = true; s.loopStart = 0.06; s.loopEnd = b.duration - 0.08; g.gain.value = 0; s.connect(g); g.connect(this.sfxG); s.start(); l = { g, s }; this.loops.set(name, l); }
    l.g.gain.setTargetAtTime(v, c.currentTime, 0.09); l.s.playbackRate.setTargetAtTime(rate, c.currentTime, 0.1);
  }
  quiet() { for (const n of LOOPS) this.loop(n, 0); }
  async music(name: string) {
    if (this.want === name) return; this.want = name; const c = this.ctx; if (!c) return; const b = name ? await this.decode(`music/${name}.mp3`) : null; if (this.want !== name) return;
    if (this.cur) { const o = this.cur; o.g.gain.setTargetAtTime(0, c.currentTime, 0.5); o.s.stop(c.currentTime + 2.5); this.cur = null; } if (!b) return;
    const s = c.createBufferSource(), g = c.createGain(); s.buffer = b; s.loop = true; g.gain.value = 0; g.gain.setTargetAtTime(1, c.currentTime, 0.35); s.connect(g); g.connect(this.musG); s.start(); this.cur = { name, g, s };
  }
}
export const audio = new AudioSys();
