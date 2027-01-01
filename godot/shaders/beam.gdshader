// 光束與閃電：永遠面向鏡頭的緞帶，內部用電弧與流動條紋貼圖
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D arc : filter_linear_mipmap, repeat_enable;
uniform vec3 col : source_color = vec3(1.0);
uniform float k = 1.0;
uniform float now = 0.0;
uniform float len = 1.0;
uniform float wid = 1.0;
uniform float row = -1.0; // <0 光束；0–2 閃電
uniform float seed = 0.0;
varying vec2 q;
void vertex() {
	vec3 a = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz - MODEL_MATRIX[1].xyz * 0.5, 1.0)).xyz; vec3 b = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + MODEL_MATRIX[1].xyz * 0.5, 1.0)).xyz; vec3 ax = normalize(b - a); vec3 p = mix(a, b, UV.y);
	vec3 sd = normalize(cross(ax, -p) + 1e-6); q = vec2(UV.x * 2.0 - 1.0, UV.y); VERTEX = p + sd * q.x * wid;
}
float strip(float r, float x, float y) { return textureGrad(arc, vec2(x, (r + clamp(y * 0.5 + 0.5, 0.03, 0.97)) / 4.0), dFdx(vec2(x, y * 0.125)), dFdy(vec2(x, y * 0.125))).r; }
void fragment() {
	float x = q.y * len / (wid * 7.0) + seed; float y = q.x;
	if (row >= 0.0) { float h = strip(row, x, y); float f = 0.65 + 0.35 * sin(now * 90.0 + seed * 9.0); float ends = smoothstep(0.0, 0.02, q.y) * smoothstep(1.0, 0.98, q.y); ALBEDO = (col * h * 2.4 + vec3(1.0) * pow(h, 3.0) * 6.0) * k * f * ends; ALPHA = 0.0; }
	else {
		float w = 0.55 + 0.45 * k; float e = abs(y) / w; float fl = strip(3.0, x * 0.6 - now * 3.0, y * 1.5 / w); float el = strip(0.0, x * 0.8 - now * 1.4, y * 0.95) * 0.8 + strip(1.0, x * 0.5 + now * 0.9, y * 0.85) * 0.7;
		float core = exp(-pow(e / 0.17, 4.0)); float body = exp(-pow(e / 0.34, 2.0)); float halo = exp(-e * e * 7.0) * smoothstep(1.0, 0.7, abs(y)); float cap = smoothstep(0.0, min(0.2, wid * 1.6 / len), q.y) * smoothstep(1.0, 1.0 - min(0.2, wid * 0.8 / len), q.y);
		vec3 c = mix(col, vec3(1.0), 0.75) * core * 3.0 + col * body * (0.5 + 1.9 * fl) + col * halo * 0.45 + mix(col, vec3(1.0), 0.4) * el * 1.3 * smoothstep(1.0, 0.6, abs(y)); ALBEDO = c * k * cap; ALPHA = clamp(body * 0.45 * k * cap, 0.0, 1.0);
	}
}
