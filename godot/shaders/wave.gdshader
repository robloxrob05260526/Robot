// 塵土衝擊波（無彩色光圈）
shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(0.7, 0.65, 0.55);
uniform float k = 0.0;
uniform float a = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y); }
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float relief = 0.0;
float gh(vec2 p) { return relief > 0.5 ? textureLod(hmap, (p / 320.0 + 0.5) * (128.0 / 129.0) + 0.5 / 129.0, 0.0).r : 0.0; }
void vertex() { VERTEX.y += gh(VERTEX.xz); VERTEX += normalize(CAMERA_POSITION_WORLD - VERTEX) * 0.3; }
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float d = length(u); vec2 q = u / max(d, 0.01); float m = n(q * 7.0 + d * 5.0) * 0.6 + n(q * 19.0 - d * 9.0) * 0.4; float w = mix(0.5, 0.12, k);
	float e = smoothstep(1.0, 1.0 - w * 0.25, d + m * 0.05) * smoothstep(1.0 - w * 2.0, 1.0 - w * 0.3, d); ALBEDO = col; ALPHA = clamp(e * (0.35 + m) * a * pow(1.0 - k, 1.4), 0.0, 1.0);
}
