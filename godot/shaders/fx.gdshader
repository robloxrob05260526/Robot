// GPU 粒子：軌跡由頂點著色器依出生時間解析計算，CPU 只在生成時寫入一次
// kind 0–4 為模擬序列圖（高解析爆炸、黑煙爆炸、灰煙爆炸、噴焰、火球），8 以上為 fx_sp 的 64 格
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, blend_premul_alpha, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D hd : filter_linear_mipmap, repeat_disable;
uniform sampler2D ex : filter_linear_mipmap, repeat_disable;
uniform sampler2D sp : filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
uniform vec3 sun = vec3(1.0);
uniform vec3 amb = vec3(0.5);
varying flat vec4 col;
varying flat vec4 mode; // 幀混合、加法、不透明度、類別
varying vec4 uvs;
varying vec2 gnd; // 離地高度與淡出距離：貼地的一側柔和消失，不會切出一條直線
vec2 cell(float f, float c, float r, vec2 uv) { return (vec2(mod(f, c), floor(f / c + 0.001)) + 0.015 + uv * 0.97) / vec2(c, r); }
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float relief = 0.0;
float gh(vec2 p) { return relief > 0.5 ? textureLod(hmap, (p / 320.0 + 0.5) * (128.0 / 129.0) + 0.5 / 129.0, 0.0).r : 0.0; }
void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz; vec3 k = MODEL_MATRIX[1].xyz; vec3 s = MODEL_MATRIX[2].xyz; vec3 p = MODEL_MATRIX[3].xyz;
	float t = now - k.x; float q = t / k.y; float kind = floor(INSTANCE_CUSTOM.x + 0.5); float add = INSTANCE_CUSTOM.y; float st = INSTANCE_CUSTOM.z; float rot = INSTANCE_CUSTOM.w;
	if (q < 0.0 || q >= 1.0 || k.y <= 0.0) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		float dr = max(k.z, 0.001); float e = exp(-dr * t); vec3 w = p + vel * (1.0 - e) / dr; w.y -= 0.5 * s.z * t * t; vec3 cv = vel * e; cv.y -= s.z * t;
		float sz = mix(s.x, s.y, 1.0 - (1.0 - q) * (1.0 - q)); if (st == 0.0 && kind < 24.0) w.y = max(w.y, gh(w.xz) + sz * (kind < 3.0 ? 0.3 : 0.22)); vec4 c = VIEW_MATRIX * vec4(w, 1.0); vec2 u = VERTEX.xy; vec2 o; vec2 uv = vec2(u.x, -u.y) + 0.5;
		if (st > 0.0) { vec3 vv = (VIEW_MATRIX * vec4(cv, 0.0)).xyz; vec2 ax = normalize(vv.xy + vec2(1e-4, 0.0)); float ln = sz * 0.5 + min(length(vv.xy) * st * 0.05, sz * 14.0); o = ax * u.x * 2.0 * ln + vec2(-ax.y, ax.x) * u.y * sz; }
		else if (st < 0.0) { // 圖片朝上的一端順著速度方向，底部固定在原點（槍口焰、火舌）
			vec3 vv = (VIEW_MATRIX * vec4(vel, 0.0)).xyz; float sh = length(vv.xy) / max(length(vv), 1e-4); vec2 ax = normalize(vv.xy + vec2(0.0, 1e-4)); float ln = sz * -st * mix(0.4, 1.0, sh); o = ax * (u.y + 0.46) * ln + vec2(ax.y, -ax.x) * u.x * sz * (fract(rot * 7.0) > 0.5 ? 1.0 : -1.0);
		} else { float r = kind < 3.0 ? sin(rot) * 0.5 : kind < 24.0 ? sin(rot) * 0.6 + t * 0.12 * cos(rot * 3.0) : rot + t * 0.35 * cos(rot); float fl = fract(rot * 5.0) > 0.5 ? 1.0 : -1.0; o = vec2(u.x * cos(r) - u.y * sin(r), u.x * sin(r) + u.y * cos(r)) * sz; uv.x = (uv.x - 0.5) * fl + 0.5; }
		c.xy += o; vec3 cw = (INV_VIEW_MATRIX * c).xyz; gnd = vec2(cw.y - gh(cw.xz), st == 0.0 && add < 0.5 ? sz * 0.16 : 0.01); c.z += min(sz * 0.25, 4.0); POSITION = PROJECTION_MATRIX * c;
		float fr = 0.0; float a = 1.0; vec2 a0; vec2 a1;
		if (kind < 3.0) {
			float f = 2.6 + 21.4 * pow(q, 0.8); fr = fract(f); float f1 = min(floor(f) + 1.0, 24.0); a0 = cell(floor(f), 5.0, 5.0, uv); a1 = cell(f1, 5.0, 5.0, uv); a = smoothstep(1.0, 0.5, q) * smoothstep(-0.02, 0.05, q);
			if (kind > 0.0) { vec2 of = vec2(kind - 1.0, 0.0); a0 = (a0 + of) * 0.5; a1 = (a1 + of) * 0.5; }
		} else if (kind < 5.0) {
			bool fl = kind < 4.0; float n = fl ? 32.0 : 64.0; float f = mod(t * (fl ? 21.0 : 30.0) + rot * 40.0, n); fr = fract(f); vec2 of = vec2(kind - 3.0, 1.0); vec2 g = fl ? vec2(8.0, 4.0) : vec2(8.0);
			a0 = (cell(floor(f), g.x, g.y, uv) + of) * 0.5; a1 = (cell(mod(floor(f) + 1.0, n), g.x, g.y, uv) + of) * 0.5; a = smoothstep(0.0, 0.12, q) * smoothstep(1.0, 0.6, q);
		} else {
			float id = kind - 8.0; float qd = floor(id / 16.0); a0 = (cell(mod(id, 16.0), 4.0, 4.0, uv) + vec2(mod(qd, 2.0), floor(qd / 2.0))) * 0.5; a1 = a0;
			a = kind < 24.0 ? smoothstep(0.0, 0.12, q) * pow(1.0 - q, 1.3) : pow(1.0 - q, 0.8);
		}
		if (add < 0.5) { vec2 nr = kind > 58.0 && kind < 68.0 ? vec2(1.6, 3.2) : kind > 7.0 && kind < 24.0 ? vec2(0.5, 1.5) : vec2(0.2, 0.85); a *= smoothstep(nr.x, nr.y, -(VIEW_MATRIX * vec4(w, 1.0)).z / max(sz, 1.0)); } // 太靠近鏡頭的煙塵淡掉，不擋視線
		uvs = vec4(a0, a1); col = COLOR; mode = vec4(fr, add, a, kind);
	}
}
void fragment() {
	float gf = smoothstep(0.0, gnd.y, gnd.x);
	if (mode.w > 7.5) {
		vec4 t = texture(sp, uvs.xy);
		if (mode.y > 0.5) { float h = t.r; vec3 c = mix(col.rgb, vec3(dot(col.rgb, vec3(0.4))), h * h * 0.6) * h * h; ALBEDO = c * col.a * mode.z; ALPHA = 0.0; }
		else { float l = t.r / max(t.a, 0.02); float a = clamp(t.a * col.a * mode.z * gf, 0.0, 1.0); ALBEDO = col.rgb * (amb * (0.4 + 0.5 * l) + sun * l * l * 0.95) * a; ALPHA = a; }
	} else {
		vec4 t = mode.w < 0.5 ? mix(texture(hd, uvs.xy), texture(hd, uvs.zw), mode.x) : mix(texture(ex, uvs.xy), texture(ex, uvs.zw), mode.x);
		vec3 c = t.rgb; float lum = max(c.r, c.g); vec3 lin = c * c * (0.6 + 0.4 * c); float hot = clamp(max((c.r - c.b) * 1.7, (lum - 0.75) * 4.0), 0.0, 1.0); float g = mode.z * gf;
		if (mode.w > 3.5) { ALBEDO = lin * col.rgb * 6.5 * g * col.a; ALPHA = clamp(t.a * g * 0.6, 0.0, 1.0); }
		else if (mode.w > 2.5) { ALBEDO = lin * col.rgb * (1.8 + 4.6 * lum * lum) * g * col.a; ALPHA = clamp(t.a * g * col.a * 0.8, 0.0, 1.0); }
		else { ALBEDO = ((lin * 0.9 + c * 0.42 + t.a * 0.11) * (amb * 0.6 + sun * 0.8) * (0.35 + 0.65 * col.rgb) * (1.0 - hot) + lin * vec3(1.0, 0.86, 0.72) * hot * (0.9 + 3.4 * lum * lum)) * g * col.a; ALPHA = clamp(t.a * g * col.a, 0.0, 1.0); }
	}
}
