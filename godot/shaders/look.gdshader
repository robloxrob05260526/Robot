// 玩家自訂塗裝：mech.gdshader 的共用參數（焦損、閃白、溶解、塵土、邊光）之上，加入迷彩、漆面、掉漆、油污與標誌
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/look_pat.gdshaderinc"
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D to_ : filter_linear_mipmap, repeat_disable;
uniform sampler2D tn : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 pri : source_color = vec4(1.0);
uniform vec4 sec : source_color = vec4(1.0);
uniform vec4 pat : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform vec3 lum = vec3(0.1, 0.1, 0.0); // 原貼圖主漆面、其餘部分的平均亮度；z＝沒有塗裝遮罩
uniform int kind = 0;
uniform float size = 1.0;
uniform vec4 fin = vec4(0.7, 0.0, 0.45, 0.0); // 粗糙度、金屬度、鏡面、變色
uniform float stock = 0.0; // 1＝保留原廠塗裝，只加標誌
uniform float wear = 0.2;
uniform float dirt = 0.1;
uniform float glow_tint = 0.75;
uniform float emit = 2.2;
uniform float burn = 0.0;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform float bright = 1.0;
uniform float dust = 0.0;
uniform vec3 dust_col : source_color = vec3(0.5, 0.45, 0.38);
uniform sampler2D det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dk = 0.0;
uniform vec3 rim : source_color = vec3(0.0);
uniform vec4 mcol : source_color = vec4(1.0);
uniform vec4 mo[2]; // 標誌中心；w＝字數，0 為不用
uniform vec3 mr[2]; // 右方向除以寬
uniform vec3 mu[2]; // 上方向除以高
uniform vec3 mn[2];
uniform vec3 mc[2]; // 每個字在圖集裡的格號
varying vec3 lp;
varying vec3 lnm;
varying float wy;
void vertex() { lp = VERTEX; lnm = NORMAL; wy = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
float mark(int i, vec3 n) {
	if (mo[i].w < 0.5) return 0.0;
	vec3 d = lp - mo[i].xyz; vec2 u = vec2(dot(d, mr[i]), dot(d, mu[i])) + 0.5; vec2 gx = vec2(dot(dFdx(lp), mr[i]), dot(dFdx(lp), mu[i])), gy = vec2(dot(dFdy(lp), mr[i]), dot(dFdy(lp), mu[i]));
	float x = u.x * mo[i].w; float c = clamp(floor(x), 0.0, mo[i].w - 1.0); float id = c < 0.5 ? mc[i].x : c < 1.5 ? mc[i].y : mc[i].z; float w = mo[i].w > 1.5 ? 0.72 : 1.0;
	vec2 q = vec2((x - c - 0.5) * w + 0.5, 1.0 - u.y); vec2 cell = vec2(mod(id, 8.0), floor(id / 8.0)); vec2 k = vec2(mo[i].w * w, -1.0) / 8.0;
	float a = textureGrad(tm, (cell + clamp(q, 0.02, 0.98)) / 8.0, gx * k, gy * k).r;
	return smoothstep(0.35, 0.65, a) * step(0.0, id) * step(0.0, u.x) * step(u.x, 1.0) * step(0.0, u.y) * step(u.y, 1.0) * smoothstep(0.3, 0.5, dot(normalize(n), mn[i])) * step(-0.9, dot(d, mn[i]));
}
void fragment() {
	vec3 a0 = texture(ta, UV).rgb; vec3 o = texture(to_, UV).rgb; vec3 n = texture(tn, UV).rgb;
	if (dissolve > 0.0) { float d = ln3(lp * 1.7) * 0.7 + ln3(lp * 5.0) * 0.3; if (d < dissolve) discard; }
	float l = dot(a0, vec3(0.3, 0.55, 0.15)); float gl = smoothstep(0.1, 0.4, o.r), kp = 1.0 - stock;
	float wp = (lum.z > 0.5 ? smoothstep(0.35, 0.8, l / lum.y) : smoothstep(0.15, 0.6, n.b)) * (1.0 - gl) * kp;
	float ws = kp * (1.0 - wp) * (1.0 - gl) * smoothstep(0.08, 0.5, l / lum.y) * 0.85;
	float vp = clamp(pow(l / (lum.z > 0.5 ? lum.y : lum.x), 0.8), 0.12, 1.5) * 0.47, vs = clamp(pow(l / lum.y, 0.85), 0.08, 1.5) * 0.46; // 漆面反照率約為色票的一半，日光下才不會過曝
	vec2 k = look_pat(kind, lp / size, lnm); vec3 c = mix(mix(pri.rgb, sec.rgb, k.y), pat.rgb, k.x);
	float fr = clamp(dot(NORMAL, VIEW), 0.0, 1.0); c = mix(c, mix(pat.rgb, c, smoothstep(0.25, 0.85, fr)), fin.w);
	float m = max(mark(0, lnm), mark(1, lnm)); c = mix(c, mcol.rgb, m);
	vec2 q = n.xy * 2.0 - 1.0; float edge = clamp(length(q) * 1.6, 0.0, 1.0);
	float chip = 0.0;
	if (wear > 0.0) { float nw = ln3(lp * 5.3) * 0.5 + ln3(lp * 14.0) * 0.32 + ln3(lp * vec3(31.0, 9.0, 31.0)) * 0.18; chip = smoothstep(0.0, 0.05, nw + edge * 0.22 - (1.0 - wear * 0.36)); }
	vec3 a = mix(a0 * bright, c * vp, max(wp, m * (1.0 - gl))); a = mix(a, sec.rgb * vs, ws * (1.0 - m));
	float pw = max(wp, m); float rough = mix(o.g, clamp(fin.x + (o.g - 0.5) * 0.3, 0.08, 1.0), pw); float met = mix(o.b * 0.92, fin.y, pw); rough = mix(rough, clamp(fin.x + 0.12, 0.2, 0.85), ws * 0.6); met = mix(met, max(fin.y * 0.7, 0.1), ws * 0.6);
	a = mix(a, vec3(0.2, 0.196, 0.19), chip * pw); rough = mix(rough, 0.42, chip * pw); met = mix(met, 0.65, chip * pw);
	float gr = 0.0;
	if (dirt > 0.0) { gr = dirt * smoothstep(0.35, 0.8, ln3(lp * vec3(3.2, 0.7, 3.2)) * 0.6 + ln3(lp * 1.3 + 9.0) * 0.4 + (0.47 - vp) * 0.4 + dirt * 0.18); }
	a = mix(a, a * 0.25 + vec3(0.024, 0.019, 0.013), gr * 0.85); rough = mix(rough, 0.92, gr * 0.8); met *= 1.0 - gr * 0.6;
	a = mix(a, dust_col, dust * smoothstep(0.1, 0.9, wy) * 0.55);
	float b = 0.0;
	if (burn > 0.0) { b = burn * smoothstep(0.75 - burn * 0.55, 0.95, ln3(lp * 1.3) * 0.65 + ln3(lp * 4.1) * 0.35 + burn * 0.25); }
	a = mix(a, vec3(0.012), b * 0.92);
	ALBEDO = a; ROUGHNESS = clamp(mix(rough, 0.95, b), 0.08, 1.0); METALLIC = met * (1.0 - b); SPECULAR = mix(0.45, fin.z, pw);
	NORMAL_MAP = vec3(n.xy, sqrt(max(0.0, 1.0 - dot(q, q))) * 0.5 + 0.5);
	if (dk > 0.0 && -VERTEX.z < 90.0) { vec3 an = abs(lnm); vec2 duv = (an.x > an.y && an.x > an.z ? lp.zy : an.y > an.z ? lp.xz : lp.xy) * 0.34; float df = dk * smoothstep(90.0, 30.0, -VERTEX.z) * (1.0 - o.r); vec3 dx = texture(det, duv).rgb; NORMAL_MAP.xy += (dx.rg - 0.5) * 1.1 * df; float w = (dx.b - 0.5) * df; ROUGHNESS = clamp(ROUGHNESS + w * 0.5, 0.08, 1.0); ALBEDO *= 1.0 + w * 0.45; }
	float f = pow(1.0 - fr, 2.5); vec3 e = mix(a0, glow.rgb * max(max(a0.r, a0.g), a0.b), glow_tint) * o.r * emit * (1.0 - b);
	EMISSION = e + vec3(1.0, 0.92, 0.82) * flash * 0.9 + rim * f;
	if (dissolve > 0.0) { float d2 = ln3(lp * 1.7) * 0.7 + ln3(lp * 5.0) * 0.3; EMISSION += vec3(3.0, 0.9, 0.15) * smoothstep(dissolve + 0.07, dissolve, d2); }
}
