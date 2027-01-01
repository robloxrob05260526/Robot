// 軌道環：星空、太陽與下方的地球
shader_type sky;
uniform vec3 sun_col : source_color = vec3(1.0, 0.96, 0.9);
float h(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fb(vec3 p) { return n(p) * 0.5 + n(p * 2.1) * 0.25 + n(p * 4.3) * 0.125 + n(p * 8.7) * 0.0625; }
void sky() {
	vec3 d = EYEDIR; vec3 L = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.4, 0.7, 0.5); vec3 c = vec3(0.004, 0.006, 0.012); float st = h(floor(d * 260.0)); c += vec3(step(0.9985, st)) * fract(st * 977.0) * 0.8;
	vec3 e = normalize(vec3(0.45, -0.5, 0.9)); float R = 0.86; float b = dot(d, e); float ang = acos(clamp(b, -1.0, 1.0)); float rim = ang - R;
	if (rim < 0.0) {
		float z = sqrt(max(0.0, 1.0 - pow(ang / R, 2.0))); vec3 nn = normalize(d - e * b + 1e-5) * (ang / R) - e * z; vec3 q = nn * 3.0 + vec3(4.0, 1.0, 2.0); float land = smoothstep(0.47, 0.53, fb(q)); vec3 g = mix(vec3(0.02, 0.09, 0.22), mix(vec3(0.12, 0.17, 0.07), vec3(0.34, 0.27, 0.16), n(q * 3.0)), land);
		float cl = smoothstep(0.42, 0.66, fb(q * vec3(1.6, 3.0, 1.6) + fb(q * 2.0))); g = mix(g, vec3(0.86), cl * 0.9); float li = clamp(dot(nn, L) * 1.1 + 0.25, 0.02, 1.0); c = g * li * 1.15; c = mix(c, vec3(0.25, 0.5, 0.95) * li, pow(1.0 - z, 3.0) * 0.8);
	} else c += vec3(0.2, 0.45, 1.0) * exp(-rim * 26.0) * 0.75;
	float s = max(dot(d, L), 0.0); c += sun_col * (smoothstep(0.9994, 0.9998, s) * 30.0 + pow(s, 300.0) * 0.8 + pow(s, 24.0) * 0.12); if (AT_CUBEMAP_PASS) c = min(c, vec3(0.9)) * 0.6 + mix(vec3(0.3, 0.34, 0.42), vec3(0.62, 0.68, 0.78), smoothstep(-0.4, 0.9, d.y)) * 0.85; COLOR = clamp(c, vec3(0.0), vec3(8.0));  // 反射用的補光，避免金屬變全黑
}
