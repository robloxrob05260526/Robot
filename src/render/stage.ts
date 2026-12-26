import * as THREE from 'three';
import { EXRLoader } from 'three/examples/jsm/loaders/EXRLoader.js';
import { setTexQuality, skyHDR, type SkyName } from './tex';
import { Post, defaultGrade, type Grade } from './post';

export type Quality = 'low' | 'medium' | 'high' | 'ultra';
export const QUALITY: Record<Quality, { name: string; scale: number; msaa: number; shadow: number; mips: number; fx: number; lights: number; props: number; ao: boolean }> = {
  low: { name: '流暢', scale: 0.7, msaa: 0, shadow: 1024, mips: 4, fx: 0.45, lights: 0, props: 0.5, ao: false },
  medium: { name: '平衡', scale: 1, msaa: 2, shadow: 1024, mips: 5, fx: 0.7, lights: 2, props: 0.8, ao: true },
  high: { name: '精緻', scale: 1.4, msaa: 4, shadow: 2048, mips: 6, fx: 1, lights: 4, props: 1, ao: true },
  ultra: { name: '極致', scale: 2, msaa: 4, shadow: 4096, mips: 6, fx: 1.3, lights: 4, props: 1, ao: true },
};
export type EnvName = SkyName | 'studio' | 'warehouse';
const HDR: Record<Exclude<EnvName, SkyName>, () => Promise<{ default: string }>> = {
  studio: () => import('@pmndrs/assets/hdri/studio.exr.js'), warehouse: () => import('@pmndrs/assets/hdri/warehouse.exr.js'),
};

/** 渲染器、環境光、動態解析度 */
export class Stage {
  r: THREE.WebGLRenderer; post: Post; grade: Grade = defaultGrade();
  cam = new THREE.PerspectiveCamera(58, 1, 0.3, 2600);
  quality: Quality = 'medium'; private dyn = 1; private slow = 0; private fast = 0; autoRes = true;
  private envs = new Map<EnvName, THREE.Texture>(); private pm: THREE.PMREMGenerator;
  w = 1; h = 1;
  constructor(canvas: HTMLCanvasElement) {
    this.r = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance', stencil: false });
    this.r.toneMapping = THREE.NoToneMapping; this.r.outputColorSpace = THREE.LinearSRGBColorSpace; // 色調與 gamma 由後製處理
    this.r.shadowMap.enabled = true; this.r.shadowMap.type = THREE.PCFShadowMap; this.r.info.autoReset = false;
    this.post = new Post(this.r); this.pm = new THREE.PMREMGenerator(this.r);
    addEventListener('resize', () => this.resize());
  }
  setQuality(q: Quality) { this.quality = q; this.dyn = 1; this.resize(); }
  resize() {
    setTexQuality(this.quality);
    const q = QUALITY[this.quality], W = innerWidth, H = innerHeight, s = Math.min(devicePixelRatio || 1, q.scale) * this.dyn;
    this.w = Math.max(16, Math.round(W * s)); this.h = Math.max(16, Math.round(H * s));
    this.r.setPixelRatio(1); this.r.setSize(this.w, this.h, false); this.post.resize(this.w, this.h, q.msaa, q.mips, q.ao && this.dyn > 0.8);
    this.cam.aspect = W / H; this.cam.updateProjectionMatrix();
  }
  /** 幀時間持續過高即降解析度，寬裕時慢慢升回 */
  adapt(ms: number) {
    if (!this.autoRes || ms > 250) return;
    if (ms > 24) { this.slow++; this.fast = 0; } else if (ms < 17.5) { this.fast++; this.slow = Math.max(0, this.slow - 1); }
    if (this.slow > 45 && this.dyn > 0.55) { this.dyn *= 0.87; this.slow = 0; this.resize(); }
    if (this.fast > 900 && this.dyn < 1) { this.dyn = Math.min(1, this.dyn * 1.1); this.fast = 0; this.resize(); }
  }
  private async exr(name: Exclude<EnvName, SkyName>) {
    const uri = (await HDR[name]()).default, bin = atob(uri.slice(uri.indexOf(',') + 1)), buf = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) buf[i] = bin.charCodeAt(i);
    return new EXRLoader().parse(buf.buffer) as unknown as { data: Uint16Array; width: number; height: number; format: THREE.PixelFormat; type: THREE.TextureDataType };
  }
  async env(name: EnvName) {
    const hit = this.envs.get(name); if (hit) return hit;
    const d = name === 'studio' || name === 'warehouse' ? await this.exr(name) : await skyHDR(name);
    const t = new THREE.DataTexture(d.data, d.width, d.height, d.format, d.type);
    t.mapping = THREE.EquirectangularReflectionMapping; t.minFilter = t.magFilter = THREE.LinearFilter; t.generateMipmaps = false; t.needsUpdate = true;
    const e = this.pm.fromEquirectangular(t).texture; t.dispose(); this.envs.set(name, e); return e;
  }
  render(scene: THREE.Scene, time: number) { this.r.info.reset(); this.post.setGrade(this.grade); this.post.render(scene, this.cam, time); }
}
