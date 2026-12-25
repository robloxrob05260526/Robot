import * as THREE from 'three';

/** 掃描材質（public/tex，由 tools/make_textures.py 產生）的載入與共用快取 */
const cache = new Map<string, THREE.Texture>();
const load = (src: string) => new Promise<HTMLImageElement>((ok, no) => { const i = new Image(); i.onload = () => ok(i); i.onerror = () => no(new Error(`載入失敗：${src}`)); i.src = src; });

export type TexName = 'asphalt' | 'sand' | 'rock' | 'snow' | 'grass' | 'metal' | 'concrete' | 'paving' | 'plaster' | 'f_office' | 'f_flats' | 'f_curtain' | 'f_fins' | 'f_brick';
async function one(key: string, src: string, srgb: boolean) {
  if (cache.has(key)) return; const i = await load(src); if (cache.has(key)) return;
  const t = new THREE.Texture(i); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.anisotropy = 8; if (srgb) t.colorSpace = THREE.SRGBColorSpace; t.needsUpdate = true; cache.set(key, t);
}
export const preload = (names: TexName[]) => Promise.all(names.flatMap((n) => [one(n, `./tex/${n}.webp`, true), one(`${n}_n`, `./tex/${n}_n.webp`, false)]));
export const preloadLeaf = () => one('leaf', './tex/leaf.webp', true);
export const preloadSky = async () => { await one('sky', './sky/day.webp', true); const t = cache.get('sky')!; t.wrapT = THREE.ClampToEdgeWrapping; t.generateMipmaps = false; t.minFilter = THREE.LinearFilter; };
export const tex = (k: string) => { const t = cache.get(k); if (!t) throw new Error(`材質尚未載入：${k}`); return t; };

/** 日間天空的 HDR 光照：無損 PNG 內存 RGBE，上半為 RGB、下半為指數 */
export async function dayHDR() {
  const i = await load('./sky/day-hdr.png'), w = i.width, h = i.height / 2, c = document.createElement('canvas'); c.width = w; c.height = h * 2;
  const g = c.getContext('2d', { willReadFrequently: true })!; g.drawImage(i, 0, 0); const d = g.getImageData(0, 0, w, h * 2).data, o = new Uint16Array(w * h * 4);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const s = (y * w + x) * 4, e = 2 ** (d[s + w * h * 4]! - 136), q = ((h - 1 - y) * w + x) * 4; for (let k = 0; k < 3; k++) o[q + k] = THREE.DataUtils.toHalfFloat(d[s + k]! * e); o[q + 3] = 0x3c00; }
  return { data: o, width: w, height: h, format: THREE.RGBAFormat as THREE.PixelFormat, type: THREE.HalfFloatType as THREE.TextureDataType };
}

const GLSL_TRI = `
  uniform sampler2D tA, tN; uniform float tS, tNs; varying vec3 vW, vWN; uniform vec3 snowC; uniform float snowK;
  float vh(vec2 i){ return fract(sin(dot(mod(i,289.),vec2(12.9898,78.233)))*4375.5453); }
  float vn(vec2 p){ vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f); return mix(mix(vh(i),vh(i+vec2(1.,0.)),f.x),mix(vh(i+vec2(0.,1.)),vh(i+1.),f.x),f.y); }
  vec3 triW(){ vec3 b = pow(abs(normalize(vWN)), vec3(5.)); return b/(b.x+b.y+b.z); }`;

/**
 * 世界座標投影的 PBR 材質：任何幾何都有一致的材質密度，不需要 UV。
 * size：一張貼圖涵蓋的公尺數；flat：只用於地面（單面投影＋兩種尺度混合去除重複感）；snow：朝上的面覆雪。
 */
export function pbr(name: TexName, size: number, o: { color?: number; gain?: number; rough?: number; metal?: number; ns?: number; flat?: boolean; snow?: number; vertexColors?: boolean; env?: number } = {}) {
  const m = new THREE.MeshStandardMaterial({ color: o.color ?? 0xffffff, roughness: o.rough ?? 0.85, metalness: o.metal ?? 0, vertexColors: !!o.vertexColors, envMapIntensity: o.env ?? 1 }), flat = !!o.flat; m.color.multiplyScalar(o.gain ?? 1);
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, { tA: { value: tex(name) }, tN: { value: tex(`${name}_n`) }, tS: { value: 1 / size }, tNs: { value: o.ns ?? 1 }, snowC: { value: new THREE.Color(0xeef3f8) }, snowK: { value: o.snow ?? 0 } });
    s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vW, vWN;').replace('#include <project_vertex>', `#include <project_vertex>
      { vec4 q = vec4(transformed, 1.); vec3 nn = objectNormal;
      #ifdef USE_INSTANCING
        q = instanceMatrix * q; nn = mat3(instanceMatrix) * nn;
      #endif
      vW = (modelMatrix * q).xyz; vWN = normalize(mat3(modelMatrix) * nn); }`);
    s.fragmentShader = s.fragmentShader.replace('#include <common>', `#include <common>${GLSL_TRI}`)
      .replace('#include <map_fragment>', flat ? `
        vec2 gu = vW.xz*tS; float gk = smoothstep(.35,.65,vn(vW.xz*.045)); vec2 gv = mat2(.8,.6,-.6,.8)*gu*.63+.37;
        vec3 alb = mix(texture2D(tA,gu).rgb, texture2D(tA,gv).rgb, gk); alb *= .86+.28*vn(vW.xz*.021+7.); diffuseColor.rgb *= alb; float snowA = 0.;` : `
        vec3 tb = triW(); vec3 alb = texture2D(tA,vW.zy*tS).rgb*tb.x + texture2D(tA,vW.xz*tS).rgb*tb.y + texture2D(tA,vW.xy*tS).rgb*tb.z;
        alb *= .84+.32*vn(vW.xz*.06+vW.y*.09); diffuseColor.rgb *= alb; float snowA = snowK*smoothstep(.2,.42,normalize(vWN).y+(vn(vW.xz*.9+vW.y*.35)-.5)*.5+(alb.g-.35)*.35); diffuseColor.rgb = mix(diffuseColor.rgb, snowC, snowA);`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = clamp(roughness*(1.12-.35*dot(alb,vec3(.333))), .05, 1.); roughnessFactor = mix(roughnessFactor, .8, snowA);')
      .replace('#include <normal_fragment_maps>', flat ? `
        vec3 tn = mix(texture2D(tN,gu).xyz, texture2D(tN,gv).xyz, gk)*2.-1.; vec3 wn = normalize(vec3(tn.x*tNs, 1., -tn.y*tNs)); normal = normalize((viewMatrix*vec4(wn,0.)).xyz);` : `
        vec3 gn = normalize(vWN); float k0 = tNs*(1.-snowA*.7); vec3 ax = texture2D(tN,vW.zy*tS).xyz*2.-1., ay = texture2D(tN,vW.xz*tS).xyz*2.-1., az = texture2D(tN,vW.xy*tS).xyz*2.-1.;
        vec3 wn = gn + vec3(0.,ax.y,ax.x)*tb.x*k0 + vec3(ay.x,0.,ay.y)*tb.y*k0 + vec3(az.x,az.y,0.)*tb.z*k0; normal = normalize((viewMatrix*vec4(normalize(wn),0.)).xyz);`);
  };
  m.customProgramCacheKey = () => `pbr${flat ? 'F' : 'T'}`; return m;
}

/** 建築外牆：貼圖 alpha 為玻璃遮罩，玻璃部分會反射天空 */
export function facadeMat(name: TexName, color = 0xffffff) {
  const m = new THREE.MeshStandardMaterial({ map: tex(name), normalMap: tex(`${name}_n`), color, roughness: 0.88, metalness: 0 });
  m.onBeforeCompile = (s) => { s.fragmentShader = s.fragmentShader
    .replace('#include <map_fragment>', '#include <map_fragment>\nfloat gls = diffuseColor.a; diffuseColor.a = 1.; diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb*1.5+vec3(.05,.065,.075), gls);')
    .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = mix(roughness, .07, gls);').replace('#include <metalnessmap_fragment>', 'float metalnessFactor = gls*.8;'); };
  m.customProgramCacheKey = () => 'facade'; return m;
}
/** 樹冠：法線由樹冠中心向外，讓葉叢有柔和的體積光影 */
export function leafMat() {
  const m = new THREE.MeshStandardMaterial({ map: tex('leaf'), alphaTest: 0.35, side: THREE.DoubleSide, roughness: 0.8 });
  m.onBeforeCompile = (s) => { s.fragmentShader = s.fragmentShader.replace('#include <alphatest_fragment>', '#include <alphatest_fragment>\nif (length(vViewPosition) < 9. + 9.*fract(52.98*fract(dot(gl_FragCoord.xy, vec2(.0671,.00584))))) discard;').replace('#include <normal_fragment_begin>', 'vec3 normal = normalize(vNormal); vec3 nonPerturbedNormal = normal;'); }; m.customProgramCacheKey = () => 'leaf'; return m;
}
