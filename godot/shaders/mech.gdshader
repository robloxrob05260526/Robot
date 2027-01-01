// 機體與硬表面道具共用材質：塗裝遮罩、焦損、受擊閃白、溶解、自發光
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D to_ : filter_linear_mipmap, repeat_disable;
uniform sampler2D tn : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 pri : source_color = vec4(1.0);
uniform vec4 sec : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float paint_k = 0.0;
uniform float sec_k = 0.0;
uniform float glow_tint = 0.0;
uniform float emit = 2.2;
uniform float burn = 0.0;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform float bright = 1.0;
uniform float dust = 0.0;
uniform vec3 dust_col : source_color = vec3(0.5, 0.45, 0.38);
uniform float near_fade = 0.0; // 大於 0 時，靠近鏡頭會以網點淡出，避免樹葉擋住視線
uniform sampler2D det : filter_linear_mipmap_anisotropic, repeat_enable; // 近看細節：刮痕與漆面起伏
uniform float dk = 0.0; // 細節強度
uniform float ds = 0.34; // 每公尺重複次數
uniform sampler2D ska : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // 原模型沒有貼圖的道具：以掃描材質三面投影
uniform sampler2D skn : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sfa : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // 朝上的面（地坪、屋頂）
uniform float sk = 0.0;
uniform float sks = 0.1;
uniform vec3 skc : source_color = vec3(1.0);
uniform vec3 skf : source_color = vec3(0.6);
uniform float skm = 0.0;
uniform float grime = 0.0; // 油污與風沙：大面積明暗不均，乾淨的塗裝才不會像塑膠
uniform vec3 rim : source_color = vec3(0.0);
varying vec3 lp;
varying float wy;
varying vec3 lnm;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { lp = VERTEX; lnm = NORMAL; wy = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
void fragment() {
	vec3 a = texture(ta, UV).rgb; vec3 o = texture(to_, UV).rgb; vec3 n = texture(tn, UV).rgb;
	if (sk > 0.0) {
		vec3 an = abs(lnm); bool up = an.y > 0.72; vec2 u2 = (an.x > an.z ? lp.zy : lp.xy) * sks; if (up) u2 = lp.xz * sks;
		vec3 t = up ? texture(sfa, u2).rgb * skf : texture(ska, u2).rgb * skc; vec3 tnr = texture(skn, u2).rgb; float g = n3(lp * vec3(0.5, 0.11, 0.5)) * 0.6 + n3(lp * vec3(2.1, 0.35, 2.1)) * 0.4; float g2 = n3(lp * 0.13);
		t *= mix(0.55, 1.08, smoothstep(0.15, 0.6, g)) * mix(0.8, 1.1, g2); float ru = up ? 0.0 : smoothstep(0.62, 0.78, g) * 0.6; t = mix(t, vec3(0.16, 0.085, 0.045), ru * skm);
		a = mix(a, a * t, sk); o.g = mix(o.g, tnr.b, sk); o.b = mix(o.b, up ? 0.0 : skm * (1.0 - ru), sk); if (!up) n.rg = mix(n.rg, tnr.rg, sk);
	}
	if (dissolve > 0.0) { float d = n3(lp * 1.7) * 0.7 + n3(lp * 5.0) * 0.3; if (d < dissolve) discard; }
	if (near_fade > 0.0) { vec2 g = mod(FRAGCOORD.xy, 4.0); float th = fract(dot(floor(g), vec2(0.4375, 0.8125)) + 0.03); if (th > smoothstep(near_fade * 0.35, near_fade, -VERTEX.z)) discard; }
	float l = dot(a, vec3(0.3, 0.55, 0.15));
	a = mix(a, pri.rgb * clamp(l * 2.6, 0.12, 1.5), n.b * paint_k);
	a = mix(a, sec.rgb * clamp(l * 3.0, 0.1, 1.6), (1.0 - n.b) * (1.0 - o.r) * sec_k * (1.0 - o.b * 0.6));
	a = mix(a * bright, dust_col, dust * smoothstep(0.1, 0.9, wy) * 0.55);
	float b = burn * smoothstep(0.75 - burn * 0.55, 0.95, n3(lp * 1.3) * 0.65 + n3(lp * 4.1) * 0.35 + burn * 0.25);
	a = mix(a, vec3(0.012), b * 0.92);
	ALBEDO = a; ROUGHNESS = clamp(mix(o.g, 0.95, b), 0.16, 1.0); METALLIC = o.b * (1.0 - b) * 0.92; SPECULAR = 0.45;
	vec3 nm = vec3(n.rg, 1.0); vec2 q = nm.xy * 2.0 - 1.0; NORMAL_MAP = vec3(nm.xy, sqrt(max(0.0, 1.0 - dot(q, q))) * 0.5 + 0.5);
	if (dk > 0.0 && -VERTEX.z < 90.0) { vec3 an = abs(lnm); vec2 duv = (an.x > an.y && an.x > an.z ? lp.zy : an.y > an.z ? lp.xz : lp.xy) * ds; float df = dk * smoothstep(90.0, 30.0, -VERTEX.z) * (1.0 - o.r); vec3 dx = texture(det, duv).rgb; NORMAL_MAP.xy += (dx.rg - 0.5) * 1.1 * df; float w = (dx.b - 0.5) * df; if (grime > 0.0) { float g1 = texture(det, duv * 0.19 + 0.37).b, g2 = texture(det, vec2(duv.x * 0.9, duv.y * 0.12)).b; float gg = smoothstep(0.42, 0.72, g1 * 0.6 + g2 * 0.4) * grime * (1.0 - o.r); ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.42, 0.37, 0.31) + vec3(0.012, 0.01, 0.008), gg * 0.8); ROUGHNESS = mix(ROUGHNESS, 0.85, gg * 0.6); METALLIC *= 1.0 - gg * 0.5; } ROUGHNESS = clamp(ROUGHNESS + w * 0.55, 0.12, 1.0); ALBEDO *= 1.0 + w * 0.5; }
	vec3 e = mix(a, glow.rgb * max(max(a.r, a.g), a.b), glow_tint) * o.r * emit * (1.0 - b);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = e + vec3(1.0, 0.92, 0.82) * flash * 0.9 + rim * f;
	if (dissolve > 0.0) { float d2 = n3(lp * 1.7) * 0.7 + n3(lp * 5.0) * 0.3; EMISSION += vec3(3.0, 0.9, 0.15) * smoothstep(dissolve + 0.07, dissolve, d2); }
}
