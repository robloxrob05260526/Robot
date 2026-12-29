// 曳光彈與能量彈：面向鏡頭的光條，前端亮、尾端拖曳漸淡
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D arc : filter_linear_mipmap, repeat_enable;
uniform float energy = 0.0;
uniform float orb = 0.0;
varying vec2 q;
varying flat vec4 c0;
void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz; vec3 ay = MODEL_MATRIX[1].xyz; float w = length(MODEL_MATRIX[0].xyz); q = UV * 2.0 - 1.0; c0 = COLOR;
	vec3 b = (VIEW_MATRIX * vec4(c, 1.0)).xyz; vec3 a = (VIEW_MATRIX * vec4(c - ay * mix(1.5, 2.6, orb), 1.0)).xyz; vec3 ax = normalize(b - a); w = max(w * mix(1.0, 1.7, orb), -b.z * 0.0016); a -= ax * w; b += ax * w; vec3 p = mix(a, b, UV.y); VERTEX = p + normalize(cross(ax, -p) + 1e-6) * q.x * w;
}
void fragment() {
	float z = q.y * 0.5 + 0.5; float x = abs(q.x); float tp = mix(0.25, 1.0, pow(z, 0.7)); float e = x / tp; float tail = pow(z, 2.2) * smoothstep(1.0, mix(0.94, 0.8, orb), z); vec3 w = mix(c0.rgb, vec3(3.0), 0.55);
	float el = energy * textureLod(arc, vec2(z * 1.3 - TIME * 5.0, (1.0 + clamp(q.x * 0.5 + 0.5, 0.03, 0.97)) / 4.0), 0.0).r;
	ALBEDO = (c0.rgb * exp(-e * e * 6.0) * 0.8 + w * exp(-pow(e / 0.3, 4.0)) * 1.9 + c0.rgb * el * 1.2 * (1.0 - x)) * tail; ALPHA = 0.0;
	if (orb > 0.5) { vec2 h = vec2(q.x, (z - 0.84) * 4.2); float d = length(h); ALBEDO += w * exp(-d * d * 9.0) * 2.0 + c0.rgb * exp(-d * d * 3.0) * smoothstep(1.0, 0.6, d); }
}
