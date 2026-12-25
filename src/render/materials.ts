import * as THREE from 'three';
import { panelTextures } from './textures';

/** 每台機體獨立的 uniform（受擊閃光、覺醒光暈、溶解） */
export interface MechUniforms { uFlash: { value: number }; uGlow: { value: number }; uRim: { value: THREE.Color }; uDissolve: { value: number }; uBurn: { value: number } }
export const mechUniforms = (): MechUniforms => ({
  uFlash: { value: 0 }, uGlow: { value: 1 }, uRim: { value: new THREE.Color(0, 0, 0) }, uDissolve: { value: 0 }, uBurn: { value: 0 },
});

/**
 * 機體專用材質：單一 draw call 內以頂點屬性 aMR（金屬度、粗糙度、自發光）
 * 混合烤漆、裸金屬、發光元件，減少手機上的繪製次數。
 */
export function mechMaterial(u: MechUniforms) {
  const t = panelTextures();
  const m = new THREE.MeshStandardMaterial({
    vertexColors: true, map: t.map, normalMap: t.normal, roughnessMap: t.rough,
    metalness: 1, roughness: 1, normalScale: new THREE.Vector2(0.8, 0.8), envMapIntensity: 1.25,
  });
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, u);
    s.vertexShader = s.vertexShader
      .replace('#include <common>', '#include <common>\nattribute vec3 aMR; varying vec3 vMR; varying vec3 vLocal;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nvMR = aMR; vLocal = position;');
    s.fragmentShader = s.fragmentShader
      .replace('#include <common>', `#include <common>
        varying vec3 vMR; varying vec3 vLocal;
        uniform float uFlash, uGlow, uDissolve, uBurn; uniform vec3 uRim;
        float h31(vec3 p){ p = fract(p*.3183+.1); p *= 17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
        float n31(vec3 x){ vec3 i=floor(x), f=fract(x); f=f*f*(3.-2.*f);
          return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
                     mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor = clamp(texture2D(roughnessMap, vRoughnessMapUv).g * 1.4 * vMR.y, .06, 1.);')
      .replace('#include <metalnessmap_fragment>', 'float metalnessFactor = vMR.x;')
      .replace('#include <emissivemap_fragment>', `
        float dn = n31(vLocal*2.6);
        if (uDissolve > 0.) { if (dn < uDissolve) discard; totalEmissiveRadiance += vec3(1.,.42,.12)*smoothstep(uDissolve+.09, uDissolve, dn)*6.; }
        diffuseColor.rgb *= 1. - uBurn*.72*smoothstep(.25,.7,dn);
        totalEmissiveRadiance += vec3(1.,.28,.05)*uBurn*smoothstep(.66,.8,n31(vLocal*3.7+4.))*1.4;
        totalEmissiveRadiance += vColor.rgb * vMR.z * uGlow;
        diffuseColor.rgb *= 1. - min(vMR.z, .9);`)
      .replace('#include <opaque_fragment>', `
        float fr = pow(1. - clamp(dot(normalize(vViewPosition), normal), 0., 1.), 3.);
        outgoingLight += uRim * fr + vec3(1.,.95,.9) * uFlash * (.35 + fr);
        #include <opaque_fragment>`);
  };
  m.customProgramCacheKey = () => 'mech';
  return m;
}
