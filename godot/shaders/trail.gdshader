// 軌跡緞帶：噴焰尾跡、飛彈煙跡（面向鏡頭）與刀鋒掃過的曲面（兩側點列）
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D arc : filter_linear_mipmap, repeat_enable;
uniform vec3 a[24];
uniform vec3 b[24];
uniform float n = 2.0;
uniform float wid = 0.5;
uniform int mode = 0; // 0 熱焰、1 煙、2 刀鋒
uniform vec3 col : source_color = vec3(1.0, 0.6, 0.3);
uniform float k = 1.0;
varying vec2 q;
varying float nf; // 太靠近鏡頭時淡出，免得變成一大片白帶
void vertex() {
	float i = min(UV.x * 23.0, n - 1.0); int j = int(i + 0.5); q = vec2(i / max(n - 1.0, 1.0), UV.y); vec3 p = (VIEW_MATRIX * vec4(a[j], 1.0)).xyz;
	if (mode == 2) { VERTEX = mix(p, (VIEW_MATRIX * vec4(b[j], 1.0)).xyz, UV.y); }
	else { vec3 u = (VIEW_MATRIX * vec4(a[max(j - 1, 0)] - a[min(j + 1, int(n) - 1)], 0.0)).xyz; vec3 sd = normalize(cross(u + vec3(1e-4, 0.0, 0.0), -p) + 1e-6); float w = wid * (mode == 0 ? mix(1.0, 0.25, q.x) : mix(0.45, 3.2, pow(q.x, 0.7))); VERTEX = p + sd * (UV.y * 2.0 - 1.0) * w; }
	nf = mode == 2 ? smoothstep(5.0, 18.0, -VERTEX.z) : smoothstep(9.0, 25.0, -p.z);
}
void fragment() {
	float t = q.x; float y = q.y * 2.0 - 1.0; float s = textureLod(arc, vec2(t * 2.2 - TIME * (mode == 1 ? 0.15 : 3.0), (3.0 + clamp(q.y, 0.03, 0.97)) / 4.0), 0.0).r; float tail = 1.0 - t;
	if (mode == 0) { float c = exp(-y * y * 16.0); float h = exp(-y * y * 4.0) * (1.0 - y * y); ALBEDO = (mix(col, vec3(1.0), 0.75) * c * 3.2 * tail + col * h * (0.7 + 1.5 * s)) * pow(tail, 1.6) * k * nf; ALPHA = 0.0; }
	else if (mode == 1) { float m = (1.0 - y * y) * (0.55 + 0.7 * s) * smoothstep(0.0, 0.03, t) * pow(tail, 1.3); float g = clamp(m * k * 0.9 * nf, 0.0, 1.0); ALBEDO = col * (0.75 + 0.35 * s) * g + vec3(1.6, 0.7, 0.25) * exp(-t * 26.0) * (1.0 - y * y) * k * nf; ALPHA = g; }
	else { float e = pow(q.y, 9.0); float r = pow(q.y, 2.2); float f = pow(tail, 1.4) * k * nf; ALBEDO = (col * r * (0.12 + 1.7 * s * s) + mix(col, vec3(1.0), 0.6) * e * 6.5) * f; ALPHA = clamp((r * 0.1 + e * 0.5) * f, 0.0, 0.8); }
}
