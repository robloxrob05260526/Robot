// GPU 粒子：軌跡由頂點著色器依出生時間解析計算，CPU 只在生成時寫入一次
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, blend_premul_alpha, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform float now = 0.0;
uniform vec3 sun = vec3(1.0);
uniform vec3 amb = vec3(0.5);
varying flat vec4 col;
varying flat vec4 mode; // 幀進度、加法、不透明度、噴流
varying vec4 uvs;
vec2 cell(float f, vec2 uv) { f = floor(f); return (vec2(mod(f, 8.0), floor(f / 8.0)) + 0.02 + uv * 0.96) / 8.0; }
void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz; vec3 k = MODEL_MATRIX[1].xyz; vec3 s = MODEL_MATRIX[2].xyz; vec3 p = MODEL_MATRIX[3].xyz;
	float t = now - k.x; float q = t / k.y; float kind = floor(INSTANCE_CUSTOM.x + 0.5); float add = INSTANCE_CUSTOM.y; float st = INSTANCE_CUSTOM.z; float rot = INSTANCE_CUSTOM.w;
	if (q < 0.0 || q >= 1.0 || k.y <= 0.0) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		float dr = max(k.z, 0.001); float e = exp(-dr * t); vec3 w = p + vel * (1.0 - e) / dr; w.y -= 0.5 * s.z * t * t; vec3 cv = vel * e; cv.y -= s.z * t;
		float sz = mix(s.x, s.y, 1.0 - (1.0 - q) * (1.0 - q)); vec4 c = VIEW_MATRIX * vec4(w, 1.0); vec2 u = VERTEX.xy; vec2 o;
		if (st > 0.0) { vec3 vv = (VIEW_MATRIX * vec4(cv, 0.0)).xyz; vec2 ax = normalize(vv.xy + vec2(1e-4, 0.0)); float ln = sz * 0.5 + min(length(vv.xy) * st * 0.05, sz * 14.0); o = ax * u.x * 2.0 * ln + vec2(-ax.y, ax.x) * u.y * sz; }
		else { float r = rot + rot * t * 0.35; o = vec2(u.x * cos(r) - u.y * sin(r), u.x * sin(r) + u.y * cos(r)) * sz; }
		c.xy += o; c.z += sz * 0.25; POSITION = PROJECTION_MATRIX * c;
		float fr = 0.0; float f0 = kind; vec2 uv = vec2(u.x, -u.y) + 0.5; float a = 1.0;
		if (kind == 0.0) { float f = q * 35.0; f0 = floor(f); fr = fract(f); a = smoothstep(1.0, 0.72, q); }
		else if (kind < 52.0 && kind >= 36.0) a = smoothstep(0.0, 0.12, q) * pow(1.0 - q, 1.3);
		else a = pow(1.0 - q, 0.8);
		uvs = vec4(cell(f0, uv), cell(min(f0 + 1.0, 35.0), uv)); col = COLOR; mode = vec4(kind == 0.0 ? fr : -1.0, add, a, st);
	}
}
void fragment() {
	vec3 t = texture(atlas, uvs.xy).rgb; if (mode.x >= 0.0) t = mix(t, texture(atlas, uvs.zw).rgb, mode.x);
	if (mode.y > 0.5) { float h = t.g; vec3 c = mix(col.rgb, vec3(dot(col.rgb, vec3(0.4))), h * h * 0.6) * h; ALBEDO = c * col.a * mode.z; ALPHA = 0.0; }
	else {
		float a = clamp(t.b * col.a * mode.z, 0.0, 1.0); vec3 lit = amb * (0.35 + 0.45 * t.r) + sun * pow(t.r, 1.5) * 0.85; vec3 fire = vec3(0.0);
		if (mode.x >= 0.0) { float g = t.g; fire = (vec3(3.2, 0.9, 0.14) * pow(g, 1.4) + vec3(3.0, 2.2, 1.2) * pow(g, 5.0)) * mode.z; }
		ALBEDO = col.rgb * lit * a + fire; ALPHA = a;
	}
}
