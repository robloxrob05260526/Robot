// 地面：三層掃描材質依高度咬合，近處視差凹凸、遠處換尺度去重複；城市畫標線與積水，雪地有冰晶閃光
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D a1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // 底色，透明層＝高度
uniform sampler2D n1 : filter_linear_mipmap_anisotropic, repeat_enable; // RG 法線、B 粗糙度
uniform sampler2D a2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n2 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D a3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n3 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float s1 = 0.07;
uniform float s2 = 0.07;
uniform float s3 = 0.1;
uniform vec3 t1 : source_color = vec3(1.0);
uniform vec3 t2 : source_color = vec3(1.0);
uniform vec3 t3 : source_color = vec3(1.0);
uniform float city = 0.0;
uniform float cell = 74.0;
uniform float road = 13.0;
uniform float cover = 0.45;
uniform float cover3 = 0.62; // 第三層（碎石）的門檻，越小越多
uniform float gloss = 1.0; // 粗糙度倍率
uniform float metal = 0.0;
uniform float wet = 0.0; // 積水量
uniform float spark = 0.0; // 冰晶閃光
uniform float para = 0.0; // 視差深度（公尺），0 為關
uniform float relief = 0.0; // 有高低起伏時：陡坡露出岩層、坑洞焦黑、凹處壓暗、冰面反光
varying vec3 wp;
varying vec3 wn;
varying vec3 vc;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; vc = COLOR.rgb * relief; }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = wp.xz; float dist = -VERTEX.z; float far = smoothstep(25.0, 110.0, dist);
	float m1 = texture(noise, p * 0.004).r, m2 = texture(noise, p * 0.021 + 0.37).r, m3 = texture(noise, p * 0.11 + 0.71).r;
	float k = smoothstep(cover - 0.12, cover + 0.12, m1 * 0.65 + m2 * 0.35); vec3 gn = normalize(wn);
	float st = relief * smoothstep(0.93, 0.8, gn.y + (m2 - 0.5) * 0.12); if (city < 0.5) k = max(k, st);
	float line = 0.0, crater = smoothstep(0.1, 0.5, vc.r), ice = smoothstep(0.4, 0.7, vc.b);
	if (city > 0.5) {
		vec2 g = abs(fract(p / cell + 0.5) - 0.5) * cell; float d = min(g.x, g.y); vec2 al = g.x < g.y ? vec2(g.x, p.y) : vec2(g.y, p.x); k = smoothstep(road, road + 0.25, d);
		float cross_ = step(max(g.x, g.y), road + 4.0); float dash = step(fract(al.y / 9.0), 0.5); line = (smoothstep(0.2, 0.12, abs(al.x)) * dash + smoothstep(0.2, 0.12, abs(al.x - road + 1.4))) * (1.0 - cross_) + step(max(g.x, g.y), road + 3.4) * step(road + 0.6, max(g.x, g.y)) * step(fract(min(g.x, g.y) / 1.5), 0.5) * step(min(g.x, g.y), road - 1.5); line *= (1.0 - k) * (0.35 + 0.5 * m2);
	}
	// 近處視差：沿視線往下找高度，碎石與裂縫有真的深度
	vec2 o = vec2(0.0);
	if (para > 0.0 && dist < 42.0 && gn.y > 0.75) {
		vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); vec2 dr = -v.xz / max(v.y, 0.22) * para * smoothstep(42.0, 16.0, dist) / 8.0; float h = 1.0, hp = 1.0; vec2 sc = k > 0.5 ? vec2(s2) : vec2(s1);
		for (int i = 0; i < 8; i++) { float t = k > 0.5 ? textureLod(a2, (p + o) * s2, 1.0).a : textureLod(a1, (p + o) * s1, 1.0).a; if (t >= h) break; hp = h - t; h -= 0.125; o += dr; }
		p += o;
	}
	vec2 q = vec2(p.y, -p.x);
	vec4 c1 = texture(a1, p * s1); c1.rgb = mix(c1.rgb, texture(a1, q * s1 * 0.29).rgb, 0.25 + 0.45 * far) * t1;
	vec4 c2; vec3 b2;
	if (st > 0.3 && city < 0.5) { vec2 w = abs(gn.x) > abs(gn.z) ? wp.zy : wp.xy; c2 = texture(a2, w * s2); b2 = texture(n2, w * s2).rgb; } else { c2 = texture(a2, p * s2); b2 = texture(n2, p * s2).rgb; }
	c2.rgb = mix(c2.rgb, texture(a2, q * s2 * 0.31).rgb, 0.2 + 0.4 * far) * t2;
	float w2 = smoothstep(-0.12, 0.12, (k * 2.0 - 1.0) * 0.75 + (c2.a - c1.a) * 0.5 * (1.0 - city)); if (city > 0.5) w2 = k;
	vec3 c = mix(c1.rgb, c2.rgb, w2); vec3 b1 = texture(n1, p * s1).rgb; vec3 b = mix(b1, b2, w2); float h = mix(c1.a, c2.a, w2);
	float k3 = max(smoothstep(cover3, cover3 + 0.16, m2 * 0.5 + m3 * 0.5 + (m1 - 0.5) * 0.3) * (1.0 - st * 0.6) * (1.0 - city * 0.55), crater) * (1.0 - ice);
	if (k3 > 0.01) { vec4 c3 = texture(a3, p * s3); float w3 = smoothstep(-0.1, 0.14, k3 * 1.5 - 0.95 + (c3.a - h * 0.5) * 0.8 * step(0.02, k3)); c = mix(c, c3.rgb * t3, w3); b = mix(b, texture(n3, p * s3).rgb, w3); h = mix(h, c3.a, w3); line *= 1.0 - w3; }
	c *= mix(0.8, 1.14, m1 * 0.5 + m2 * 0.5); if (city > 0.5) c = mix(c, vec3(0.03), smoothstep(0.62, 0.9, m2 * 0.6 + m1 * 0.5) * 0.35 * (1.0 - k));
	float band = 0.82 + 0.3 * texture(noise, vec2(wp.y * 0.09, dot(p, vec2(0.0012)))).r; c *= mix(1.0, band, st * (1.0 - city)); // 岩層的水平紋理
	float ro = clamp(b.b * gloss, 0.12, 1.0);
	c = mix(c, vec3(0.72) * (0.75 + 0.35 * h), line * smoothstep(0.1, 0.4, h + m3 * 0.5)); c *= 1.0 - 0.4 * vc.g; float sc = smoothstep(0.25, 0.85, vc.r + (m2 - 0.5) * 0.5); c = mix(c, c * 0.12 + vec3(0.008), sc * 0.9);
	vec2 nx = b.rg * 2.0 - 1.0; nx *= mix(1.25, 0.7, far);
	if (wet > 0.0) { // 積水：低處先滿，邊緣是濕痕
		float lv = (m2 * 0.62 + m1 * 0.38) * 1.5 - 0.5 + vc.g * 0.25 - h * 0.16; float dp = smoothstep(1.0 - wet, 1.0 - wet * 0.72, lv + 0.5) * (1.0 - st); float pool = smoothstep(0.5, 0.75, dp) * smoothstep(0.97, 0.995, gn.y);
		c *= mix(1.0, 0.52, dp); ro = mix(ro, mix(0.34, 0.03, pool), dp); nx *= 1.0 - pool; nx += pool * 0.012 * (vec2(texture(noise, p * 0.3 + TIME * 0.02).r, texture(noise, p * 0.3 - TIME * 0.017 + 0.5).r) - 0.5);
	}
	if (ice > 0.0) { float ck = smoothstep(0.03, 0.0, abs(texture(noise, p * 0.03).r - 0.5)) + smoothstep(0.02, 0.0, abs(texture(noise, p * 0.017 + 0.2).r - 0.48)); vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); vec2 dp = p - v.xz / max(v.y, 0.25) * 1.1; float ck2 = smoothstep(0.05, 0.0, abs(texture(noise, dp * 0.03).r - 0.5)); // 冰層深處的裂紋
		c = mix(c, mix(vec3(0.10, 0.19, 0.25), vec3(0.26, 0.38, 0.45), m1) + 0.11 * min(ck, 1.0) + 0.06 * ck2 + 0.2 * smoothstep(0.55, 0.75, m2), ice * 0.92); ro = mix(ro, 0.07 + 0.3 * smoothstep(0.5, 0.75, m2) + 0.2 * min(ck, 1.0), ice); nx *= 1.0 - ice * 0.9; }
	ALBEDO = c; ROUGHNESS = mix(ro, 0.95, sc * 0.8); METALLIC = metal * (1.0 - w2 * 0.5); SPECULAR = mix(0.4, 0.5, wet);
	NORMAL_MAP = vec3(nx * 0.5 + 0.5, 1.0); NORMAL_MAP_DEPTH = 1.0;
	if (spark > 0.0 && dist < 60.0) { vec2 g = floor(wp.xz * 9.0); float r = h2(g); vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); EMISSION = vec3(1.0, 0.98, 0.94) * spark * step(0.985, r) * pow(max(0.0, sin(r * 400.0 + dot(v, vec3(53.0, 31.0, 47.0)))), 24.0) * smoothstep(60.0, 20.0, dist) * (1.0 - ice) * (1.0 - st) * smoothstep(0.4, 0.1, length(fract(wp.xz * 9.0) - 0.5)); }
}
