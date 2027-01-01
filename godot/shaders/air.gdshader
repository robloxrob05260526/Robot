// 引擎後製（第一段）：畫在不透明物之後、煙火之前。用深度算環境遮蔽與接觸陰影（相乘），再加上穿過雲隙與煙塵的陽光（相加）
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled, skip_vertex_transform;
uniform sampler2D dt : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun = vec3(0.0, 1.0, 0.0); // 指向太陽（世界座標）
uniform vec3 sun_c : source_color = vec3(1.0, 0.95, 0.86);
uniform float ao = 1.0;
uniform float ray = 0.5;
uniform int taps = 12;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0); }
float raw(vec2 u) { return textureLod(dt, u, 0.0).r; }
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC(u, d) vec4((u) * 2.0 - 1.0, (d) * 2.0 - 1.0, 1.0)
#else
#define NDC(u, d) vec4((u) * 2.0 - 1.0, d, 1.0)
#endif
vec3 vp(mat4 ip, vec2 u) { vec4 v = ip * NDC(u, raw(u)); return v.xyz / v.w; }
void fragment() {
	vec2 uv = SCREEN_UV, px = 1.0 / VIEWPORT_SIZE; float d = raw(uv); float occ = 0.0; vec3 add = vec3(0.0); vec3 sv = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz);
	float ig = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (d > 0.00001 && ao > 0.0) {
		vec3 P = vp(INV_PROJECTION_MATRIX, uv); float z = -P.z;
		if (z < 170.0) {
			vec3 r = vp(INV_PROJECTION_MATRIX, uv + vec2(px.x, 0.0)) - P, l = P - vp(INV_PROJECTION_MATRIX, uv - vec2(px.x, 0.0)), t = vp(INV_PROJECTION_MATRIX, uv + vec2(0.0, px.y)) - P, b = P - vp(INV_PROJECTION_MATRIX, uv - vec2(0.0, px.y));
			vec3 N = normalize(cross(abs(r.z) < abs(l.z) ? r : l, abs(t.z) < abs(b.z) ? t : b)); if (dot(N, P) > 0.0) N = -N;
			float s = 0.0; float pr = PROJECTION_MATRIX[1][1] * 0.5 / z; // 一公尺佔畫面高度的比例
			for (int i = 0; i < taps; i++) {
				float f = (float(i) + ig) / float(taps); float an = (float(i) * 2.3999632) + ig * TAU; float R = mix(0.15, i % 3 == 0 ? 5.5 : 1.9, f);
				vec2 o = vec2(cos(an), sin(an)) * min(R * pr, 0.16); o.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x; vec3 v = vp(INV_PROJECTION_MATRIX, uv + o) - P; float vv = dot(v, v);
				s += max(0.0, dot(N, v) - 0.03 - z * 0.0022) / (vv + 0.12) * smoothstep(R * 2.6, R * 0.7, sqrt(vv)) * R * 0.8;
			}
			occ = 1.0 - exp(-s / float(taps) * 2.1); occ *= smoothstep(170.0, 70.0, z) * ao;
			if (z < 75.0 && dot(N, sv) > 0.05) { // 接觸陰影：朝太陽走幾步，補上陰影貼圖抓不到的細縫
				float L = min(2.6, z * 0.09) ; float hit = 0.0;
				for (int i = 1; i <= 8; i++) { vec3 q = P + N * z * 0.0016 + sv * L * (float(i) - ig * 0.9) / 8.0; vec4 c = PROJECTION_MATRIX * vec4(q, 1.0); vec2 u = c.xy / c.w * 0.5 + 0.5; float g = vp(INV_PROJECTION_MATRIX, u).z - q.z; if (g > 0.02 + z * 0.0012 && g < 0.9) { hit = 1.0 - float(i) / 11.0; break; } }
				occ = 1.0 - (1.0 - occ) * (1.0 - hit * 0.5 * smoothstep(75.0, 40.0, z));
			}
		}
	}
	if (ray > 0.0) {
		vec4 c = PROJECTION_MATRIX * vec4(sv * 1000.0, 1.0);
		if (c.w > 0.0) {
			vec2 su = c.xy / c.w * 0.5 + 0.5; float fa = smoothstep(1.5, 0.2, length((su - 0.5) * vec2(1.0, 0.8))); 
			if (fa > 0.0) { vec2 st = (su - uv) / 14.0; float g = 0.0, w = 1.0, tw = 0.0; vec2 u = uv + st * ig; for (int i = 0; i < 14; i++) { float in_ = step(0.0, u.x) * step(u.x, 1.0) * step(0.0, u.y) * step(u.y, 1.0); g += w * mix(0.55, 1.0 - step(0.00001, raw(clamp(u, 0.001, 0.999))), in_); tw += w; w *= 0.94; u += st; }
				vec2 dl = (uv - su) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0); add = sun_c * g / tw * fa * ray * (0.5 * exp(-dot(dl, dl) * 2.2) + 0.09 * exp(-dot(dl, dl) * 0.5)) * (d > 0.00001 ? 1.0 : 0.35); }
		}
	}
	ALBEDO = add; ALPHA = clamp(occ, 0.0, 0.92);
}
