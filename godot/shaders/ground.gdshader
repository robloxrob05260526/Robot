// 地面：世界座標雙材質混合、去重複感的低頻變化；城市模式畫道路標線
shader_type spatial;
uniform sampler2D a1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n1 : filter_linear_mipmap, repeat_enable;
uniform sampler2D a2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n2 : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float s1 = 0.07;
uniform float s2 = 0.07;
uniform vec3 t1 : source_color = vec3(1.0);
uniform vec3 t2 : source_color = vec3(1.0);
uniform float city = 0.0;
uniform float cell = 74.0;
uniform float road = 13.0;
uniform float cover = 0.45;
uniform float rough = 0.92;
uniform float metal = 0.0;
uniform float relief = 0.0; // 有高低起伏時：陡坡露出岩層、坑洞焦黑、凹處壓暗、冰面反光
varying vec3 wp;
varying vec3 wn;
varying vec3 vc;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; vc = COLOR.rgb * relief; }
void fragment() {
	vec2 p = wp.xz; float m1 = texture(noise, p * 0.004).r, m2 = texture(noise, p * 0.021 + 0.37).r; float k = smoothstep(cover - 0.12, cover + 0.12, m1 * 0.65 + m2 * 0.35); vec2 q = vec2(p.y, -p.x);
	float st = relief * smoothstep(0.93, 0.8, normalize(wn).y + (m2 - 0.5) * 0.12); if (city < 0.5) k = max(k, st);
	float line = 0.0;
	if (city > 0.5) {
		vec2 g = abs(fract(p / cell + 0.5) - 0.5) * cell; float d = min(g.x, g.y); vec2 al = g.x < g.y ? vec2(g.x, p.y) : vec2(g.y, p.x); k = smoothstep(road, road + 0.25, d);
		float cross_ = step(max(g.x, g.y), road + 4.0); float dash = step(fract(al.y / 9.0), 0.5); line = (smoothstep(0.2, 0.12, abs(al.x)) * dash + smoothstep(0.2, 0.12, abs(al.x - road + 1.4))) * (1.0 - cross_) + step(max(g.x, g.y), road + 3.4) * step(road + 0.6, max(g.x, g.y)) * step(fract(min(g.x, g.y) / 1.5), 0.5) * step(min(g.x, g.y), road - 1.5); line *= (1.0 - k) * (0.35 + 0.5 * m2);
	}
	vec3 c1 = mix(texture(a1, p * s1).rgb, texture(a1, q * s1 * 0.37).rgb, 0.4) * t1; vec3 c2 = mix(texture(a2, p * s2).rgb, texture(a2, q * s2 * 0.41).rgb, 0.35) * t2;
	vec3 c = mix(c1, c2, k) * mix(0.78, 1.16, m1 * 0.5 + m2 * 0.5); if (city > 0.5) c = mix(c, vec3(0.03), smoothstep(0.62, 0.9, m2 * 0.6 + m1 * 0.5) * 0.35 * (1.0 - k));
	float band = 0.82 + 0.3 * texture(noise, vec2(wp.y * 0.09, dot(p, vec2(0.0012)))).r; c *= mix(1.0, band, st * (1.0 - city)); // 岩層的水平紋理
	c = mix(c, vec3(0.75), line); c *= 1.0 - 0.45 * vc.g; float sc = smoothstep(0.25, 0.85, vc.r + (m2 - 0.5) * 0.5); c = mix(c, vec3(0.028, 0.026, 0.024), sc * 0.86);
	float ice = smoothstep(0.4, 0.7, vc.b); float ck = smoothstep(0.03, 0.0, abs(texture(noise, p * 0.03).r - 0.5)) + smoothstep(0.02, 0.0, abs(texture(noise, p * 0.017 + 0.2).r - 0.48)); c = mix(c, mix(vec3(0.2, 0.31, 0.38), vec3(0.36, 0.47, 0.54), m1) + 0.3 * min(ck, 1.0) + 0.18 * smoothstep(0.55, 0.75, m2), ice * 0.9);
	ALBEDO = c; ROUGHNESS = mix(rough, 0.16 + 0.3 * m2, ice); METALLIC = metal * (1.0 - k); SPECULAR = 0.3;
	NORMAL_MAP = mix(texture(n1, p * s1).rgb, texture(n2, p * s2).rgb, k); NORMAL_MAP_DEPTH = 0.9 * (1.0 - ice);
}
