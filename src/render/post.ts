import * as THREE from 'three';

const VS = 'varying vec2 vUv; void main(){ vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }';
const pass = (frag: string, uniforms: Record<string, THREE.IUniform>, blending: THREE.Blending = THREE.NoBlending) =>
  new THREE.ShaderMaterial({ vertexShader: VS, fragmentShader: 'varying vec2 vUv;\n' + frag, uniforms, depthTest: false, depthWrite: false, blending, transparent: blending !== THREE.NoBlending });

export interface Grade { lift: THREE.Color; gain: THREE.Color; sat: number; contrast: number; exposure: number; vignette: number; bloom: number }
export const defaultGrade = (): Grade => ({ lift: new THREE.Color(0, 0, 0), gain: new THREE.Color(1, 1, 1), sat: 0.82, contrast: 1.08, exposure: 1, vignette: 0.32, bloom: 0.4 });

/** 後製管線：HDR 場景 → 多層 bloom → ACES 色調映射、調色、色散、放射模糊 */
export class Post {
  private scene = new THREE.Scene();
  private cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
  private quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2));
  rt!: THREE.WebGLRenderTarget;
  private mips: THREE.WebGLRenderTarget[] = [];
  private down = pass(`uniform sampler2D t; uniform vec2 px; uniform float thr;
    vec3 s(vec2 o){ return min(texture2D(t, vUv + o*px).rgb, vec3(40.)); }
    void main(){ vec3 c = s(vec2(0))*.25 + (s(vec2(-1,-1))+s(vec2(1,-1))+s(vec2(-1,1))+s(vec2(1,1)))*.125
      + (s(vec2(-2,0))+s(vec2(2,0))+s(vec2(0,-2))+s(vec2(0,2)))*.0625;
      if (thr > 0.) { float l = max(c.r, max(c.g, c.b)); float k = max(l - thr, 0.) / max(l, 1e-4); c *= k; c /= 1. + max(c.r, max(c.g, c.b))*.06; }
      gl_FragColor = vec4(c, 1.); }`, { t: { value: null }, px: { value: new THREE.Vector2() }, thr: { value: 0 } });
  private up = pass(`uniform sampler2D t; uniform vec2 px; uniform float k;
    void main(){ vec3 c = vec3(0.); for (int x=-1;x<=1;x++) for (int y=-1;y<=1;y++) { float w = float((2-abs(x))*(2-abs(y)))/16.; c += texture2D(t, vUv + vec2(float(x),float(y))*px).rgb*w; }
      gl_FragColor = vec4(c*k, 1.); }`, { t: { value: null }, px: { value: new THREE.Vector2() }, k: { value: 1 } }, THREE.AdditiveBlending);
  /** 半解析度環境光遮蔽：由深度重建位置，讓裝甲接縫、腳下與牆角有接觸陰影 */
  private ao = pass(`uniform sampler2D z; uniform vec2 px, nf, pj;
    float lin(float d){ return nf.x*nf.y / (nf.y - d*(nf.y - nf.x)); }
    vec3 P(vec2 u){ float d = lin(texture2D(z, u).r); return vec3((u*2.-1.)*pj*d, d); }
    void main(){ vec3 p = P(vUv); if (p.z > 260.) { gl_FragColor = vec4(1., 0., 0., 1.); return; }
      vec3 a = P(vUv+vec2(px.x,0.))-p, b = p-P(vUv-vec2(px.x,0.)), c = P(vUv+vec2(0.,px.y))-p, e = p-P(vUv-vec2(0.,px.y)); vec3 n = normalize(cross(abs(a.z)<abs(b.z)?a:b, abs(c.z)<abs(e.z)?c:e)); if (n.z > 0.) n = -n;
      float R = 1.1 + p.z*.012, r = min(R/(p.z*pj.y*2.), .12), o = 0., s = fract(52.9829189*fract(dot(floor(gl_FragCoord.xy), vec2(.06711056,.00583715))))*6.2832;
      for (int i=0;i<10;i++) { float f = (float(i)+.5)/10., g = s + float(i)*2.4; vec3 v = P(vUv + vec2(cos(g)*pj.y/pj.x, sin(g))*r*f) - p; float l = length(v); o += max(0., dot(n, v)/max(l,.001) - .08 - p.z*.0004) * smoothstep(R*1.6, R*.3, l); }
      gl_FragColor = vec4(clamp(1. - o*.24, 0., 1.), p.z, 0., 1.); }`, { z: { value: null }, px: { value: new THREE.Vector2() }, nf: { value: new THREE.Vector2() }, pj: { value: new THREE.Vector2() } });
  private aoBlur = pass(`uniform sampler2D t; uniform vec2 px; void main(){ vec2 c = texture2D(t, vUv).rg; float s = 0., w = 0.; for (int x=-2;x<2;x++) for (int y=-2;y<2;y++) { vec2 q = texture2D(t, vUv + (vec2(float(x),float(y))+.5)*px).rg; float k = 1./(.02 + abs(q.g-c.g)/max(c.g,1.)*14.); s += q.r*k; w += k; } gl_FragColor = vec4(s/w, 0., 0., 1.); }`, { t: { value: null }, px: { value: new THREE.Vector2() } });
  private aoRt: THREE.WebGLRenderTarget[] = []; aoOn = true;
  final = pass(`uniform sampler2D t, b, occ; uniform float aoK; uniform float bloom, time, ca, radial, sat, contrast, exposure, vig, flash, hurt, desat, glitch, fade, dim, asp; uniform vec4 wv[2], lens; uniform vec3 lift, gain, flashCol;
    float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898,78.233)))*43758.5453); }
    vec3 aces(vec3 x){ const mat3 A=mat3(.59719,.076,.0284,.35458,.90834,.13383,.04823,.01566,.83777); const mat3 B=mat3(1.60475,-.10208,-.00327,-.53108,1.10813,-.07276,-.07367,-.00605,1.07602);
      x = A*x; x = (x*(x+.0245786)-.000090537)/(x*(.983729*x+.4329510)+.238081); return clamp(B*x,0.,1.); }
    void main(){
      vec2 uv = vUv, d = uv - .5;
      // 震波折射（xy 中心、z 半徑、w 強度）與重力透鏡
      for (int i=0;i<2;i++) if (wv[i].w > 0.) { vec2 q = (vUv-wv[i].xy)*vec2(asp,1.); float L = max(length(q),1e-4), b = (L-wv[i].z)/(.022+wv[i].z*.16); uv -= q/L/vec2(asp,1.)*exp(-b*b)*wv[i].w; }
      if (lens.w > 0.) { vec2 q = (vUv-lens.xy)*vec2(asp,1.); float L = max(length(q),1e-4), z = lens.z; uv -= q/L/vec2(asp,1.)*min(L*.9, z*z*1.5/(L+z*.15))*smoothstep(z*6., z*1.2, L)*lens.w; }
      if (glitch > 0.) { float y = floor(uv.y*36.); float g = step(1.-glitch*.35, h(vec2(y, floor(time*24.)))); uv.x += (h(vec2(y, floor(time*31.)))-.5)*.09*g*glitch; }
      float r2 = dot(d,d); vec2 o = d*(ca + r2*ca*4.);
      vec3 c;
      if (radial > .002) { c = vec3(0.); for (int i=0;i<6;i++) { vec2 q = uv - d*radial*float(i)*.03*smoothstep(.02,.3,r2); c += vec3(texture2D(t,q-o).r, texture2D(t,q).g, texture2D(t,q+o).b); } c /= 6.; }
      else c = vec3(texture2D(t,uv-o).r, texture2D(t,uv).g, texture2D(t,uv+o).b);
      if (aoK > 0.) { float l = dot(c, vec3(.3,.6,.1)); c *= mix(1., mix(.28, 1., texture2D(occ, uv).r), aoK * smoothstep(3., 1., l)); }
      c += texture2D(b, uv).rgb * bloom;
      c = aces(c * exposure * 1.55 * (1.-dim));
      c = c*gain + lift*(1.-c); { float y = dot(c, vec3(.2126,.7152,.0722)); c *= mix(vec3(.985,1.,1.02), vec3(1.03,1.,.95), smoothstep(.05,.7,y)); } // 暗部偏冷、亮部偏暖的底片色調
      c = mix(vec3(dot(c, vec3(.2126,.7152,.0722))), c, sat*(1.-desat));
      c = mix(vec3(.42), c, contrast);
      c *= 1. - vig*smoothstep(.12,.62,r2);
      c = mix(c, vec3(.85,.05,.04), hurt*smoothstep(.06,.5,r2)*.75);
      c = mix(c*(1.+flash*2.2), flashCol, flash*flash);
      c = pow(max(c, 0.), vec3(1./2.2));
      c += (h(vUv*vec2(931.,717.)+fract(time))-.5)*.022;
      gl_FragColor = vec4(c*fade, 1.);
    }`, { t: { value: null }, b: { value: null }, occ: { value: null }, aoK: { value: 0 }, bloom: { value: 0.5 }, time: { value: 0 }, ca: { value: 0 }, radial: { value: 0 }, sat: { value: 1 }, contrast: { value: 1 }, exposure: { value: 1 }, vig: { value: 0.3 }, flash: { value: 0 }, flashCol: { value: new THREE.Color(1, 1, 1) }, hurt: { value: 0 }, desat: { value: 0 }, glitch: { value: 0 }, fade: { value: 1 }, dim: { value: 0 }, asp: { value: 1 }, wv: { value: [new THREE.Vector4(), new THREE.Vector4()] }, lens: { value: new THREE.Vector4() }, lift: { value: new THREE.Color(0, 0, 0) }, gain: { value: new THREE.Color(1, 1, 1) } });

  bloomOn = true;
  constructor(private r: THREE.WebGLRenderer) { this.quad.frustumCulled = false; this.scene.add(this.quad); }

  resize(w: number, h: number, samples: number, levels: number, ao = false) {
    this.aoOn = ao; this.aoRt.forEach((m) => m.dispose()); this.aoRt = ao ? [0, 1].map(() => new THREE.WebGLRenderTarget(Math.max(2, w >> 1), Math.max(2, h >> 1), { type: THREE.HalfFloatType, depthBuffer: false })) : []; this.rt?.depthTexture?.dispose();
    this.rt?.dispose(); this.mips.forEach((m) => m.dispose());
    this.rt = new THREE.WebGLRenderTarget(w, h, { type: THREE.HalfFloatType, samples, ...(ao ? { depthTexture: new THREE.DepthTexture(w, h, THREE.UnsignedIntType) } : {}) });
    this.mips = [];
    let a = w, b = h;
    for (let i = 0; i < levels; i++) {
      a = Math.max(2, a >> 1); b = Math.max(2, b >> 1);
      this.mips.push(new THREE.WebGLRenderTarget(a, b, { type: THREE.HalfFloatType, depthBuffer: false }));
    }
  }
  private blit(m: THREE.ShaderMaterial, to: THREE.WebGLRenderTarget | null) {
    this.quad.material = m; this.r.setRenderTarget(to); this.r.render(this.scene, this.cam);
  }
  setGrade(g: Grade) {
    const u = this.final.uniforms;
    u.lift!.value.copy(g.lift); u.gain!.value.copy(g.gain); u.sat!.value = g.sat; u.contrast!.value = g.contrast; u.exposure!.value = g.exposure; u.vig!.value = g.vignette; u.bloom!.value = g.bloom;
  }
  render(scene: THREE.Scene, cam: THREE.Camera, time: number) {
    const r = this.r;
    r.autoClear = true;
    r.setRenderTarget(this.rt); r.render(scene, cam);
    r.autoClear = false;
    let src = this.rt;
    if (this.bloomOn) {
      const d = this.down.uniforms, u = this.up.uniforms;
      this.mips.forEach((m, i) => { d.t!.value = src.texture; d.px!.value.set(1 / src.width, 1 / src.height); d.thr!.value = i ? 0 : 0.95; this.blit(this.down, m); src = m; });
      for (let i = this.mips.length - 1; i > 0; i--) {
        const m = this.mips[i]!; u.t!.value = m.texture; u.px!.value.set(1 / m.width, 1 / m.height); u.k!.value = 0.85; this.blit(this.up, this.mips[i - 1]!);
      }
    }
    const f = this.final.uniforms; f.aoK!.value = 0;
    if (this.aoOn && cam instanceof THREE.PerspectiveCamera) {
      const [A, B] = this.aoRt as [THREE.WebGLRenderTarget, THREE.WebGLRenderTarget], u = this.ao.uniforms, v = this.aoBlur.uniforms, th = Math.tan((cam.fov * Math.PI) / 360) / cam.zoom;
      u.z!.value = this.rt.depthTexture; u.px!.value.set(1 / this.rt.width, 1 / this.rt.height); u.nf!.value.set(cam.near, cam.far); u.pj!.value.set(th * cam.aspect, th); this.blit(this.ao, A); v.t!.value = A.texture; v.px!.value.set(1 / A.width, 1 / A.height); this.blit(this.aoBlur, B); f.occ!.value = B.texture; f.aoK!.value = 1;
    }
    f.t!.value = this.rt.texture; f.b!.value = this.mips[0]?.texture ?? null; f.time!.value = time % 100;
    const keep = f.bloom!.value; if (!this.bloomOn) f.bloom!.value = 0;
    this.blit(this.final, null);
    f.bloom!.value = keep; r.autoClear = true;
  }
}
