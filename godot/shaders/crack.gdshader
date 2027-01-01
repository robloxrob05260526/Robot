// 地裂：Voronoi 裂紋與餘熱
shader_type spatial;
render_mode world_vertex_coords, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
vec2 h(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5); }
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float relief = 0.0;
float gh(vec2 p) { return relief > 0.5 ? textureLod(hmap, (p / 320.0 + 0.5) * (128.0 / 129.0) + 0.5 / 129.0, 0.0).r : 0.0; }
void vertex() { VERTEX.y += gh(VERTEX.xz); VERTEX += normalize(CAMERA_POSITION_WORLD - VERTEX) * 0.3; }
void fragment() {
	vec2 u = (UV * 2.0 - 1.0); float d = length(u); vec2 wb = vec2(sin(u.y * 9.0 + seed) + sin(u.y * 23.0 + u.x * 7.0) * 0.5, cos(u.x * 11.0 + seed) + sin(u.x * 27.0 - u.y * 5.0) * 0.5) * 0.09; vec2 x = (u + wb) * (3.4 + d * 3.2) + seed; vec2 n = floor(x), f = fract(x), mr = vec2(0.0); float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 g = vec2(float(i), float(j)); vec2 r = g + h(n + g) - f; float q = dot(r, r); if (q < md) { md = q; mr = r; } }
	md = 8.0; for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) { vec2 g = vec2(float(i), float(j)); vec2 r = g + h(n + g) - f; if (dot(mr - r, mr - r) > 1e-5) md = min(md, dot(0.5 * (mr + r), normalize(r - mr))); }
	float w = 0.15 * (1.0 - d) * (0.35 + 0.9 * h(n + 7.0).x); float w0 = w; w = max(w, length(fwidth(x)) * 0.9); float c = smoothstep(w, w * 0.35, md) * w0 / w * smoothstep(1.0, 0.75, d); ALBEDO = vec3(0.015); ROUGHNESS = 1.0; EMISSION = vec3(2.6, 0.6, 0.08) * c * heat * smoothstep(w * 0.5, 0.0, md); ALPHA = max(c * 0.95, smoothstep(0.5, 0.0, d) * 0.4) * fade;
}
