// 迷彩圖樣：機體材質與選單縮圖共用。回傳 x＝迷彩色、y＝副色的覆蓋量
float lh3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float ln3(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(lh3(i), lh3(i + vec3(1, 0, 0)), f.x), mix(lh3(i + vec3(0, 1, 0)), lh3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(lh3(i + vec3(0, 0, 1)), lh3(i + vec3(1, 0, 1)), f.x), mix(lh3(i + vec3(0, 1, 1)), lh3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fb3(vec3 p) { return ln3(p) * 0.65 + ln3(p * 2.3 + 7.0) * 0.35; }
float tri1(float x) { return abs(fract(x) * 2.0 - 1.0); }
vec2 look_pat(int k, vec3 p, vec3 n) {
	if (k == 1) { return vec2(smoothstep(0.52, 0.535, fb3(p * vec3(0.75, 1.0, 0.75) + 3.0)), smoothstep(0.62, 0.635, fb3(p * vec3(0.8, 1.05, 0.8) + 41.0))); }
	if (k == 2) { vec3 c = floor(p * 5.5) / 5.5; return vec2(step(0.52, fb3(c * vec3(0.8, 1.2, 0.8) + 3.0)), step(0.61, fb3(c * vec3(0.85, 1.25, 0.85) + 41.0))); }
	if (k == 3) { float a = tri1(dot(p, vec3(0.42, 0.21, 0.13))) + tri1(dot(p, vec3(-0.19, 0.37, 0.24)) + 0.3) + tri1(dot(p, vec3(0.11, -0.45, 0.33)) + 0.6); float b = tri1(dot(p, vec3(0.31, 0.33, -0.17)) + 0.2) + tri1(dot(p, vec3(-0.4, 0.16, 0.21)) + 0.7); return vec2(smoothstep(1.58, 1.6, a), smoothstep(1.4, 1.42, b)); }
	if (k == 4) { float s = sin(p.y * 4.6 + (ln3(p * 0.8) - 0.5) * 9.0) * 0.5 + 0.5; return vec2(smoothstep(0.62, 0.66, s - ln3(p * 1.1 + 5.0) * 0.45 + 0.16), 0.0); }
	if (k == 5) { return vec2(smoothstep(0.6, 0.63, ln3(p * 2.6)), smoothstep(0.74, 0.77, ln3(p * 2.1 + 19.0))); }
	if (k == 6) { float s = tri1(dot(p, vec3(0.55, 0.55, 0.0)) + p.z * 0.55); return vec2(smoothstep(0.49, 0.51, s), 0.0); }
	if (k == 7) { float b = fract(p.y * 0.36 + 0.12); return vec2(step(0.36, b) * step(b, 0.5), step(0.56, b) * step(b, 0.6)); }
	if (k == 8) { return vec2(smoothstep(-0.9, 0.9, -p.y + (fb3(p * 3.0) - 0.5) * 1.4), 0.0); }
	if (k == 9) { vec3 a = abs(n); vec2 u = (a.z > a.x && a.z > a.y ? p.xy : a.x > a.y ? p.zy : p.xz) * 1.5; vec2 r = vec2(1.0, 1.732); vec2 g = mod(u, r) - r * 0.5; vec2 h = mod(u - r * 0.5, r) - r * 0.5; vec2 q = abs(dot(g, g) < dot(h, h) ? g : h); return vec2(smoothstep(0.42, 0.45, max(q.x, dot(q, vec2(0.5, 0.866)))), 0.0); }
	return vec2(0.0);
}
