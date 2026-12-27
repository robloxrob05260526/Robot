// 地裂：Voronoi 裂紋與餘熱
shader_type spatial;
render_mode depth_draw_never, shadows_disabled, blend_mix;
uniform float heat = 1.0;
uniform float fade = 1.0;
uniform float seed = 0.0;
vec2 h(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5); }
void fragment() {
	vec2 u = (UV * 2.0 - 1.0); float d = length(u); vec2 x = u * (5.0 - d * 1.6) + seed; vec2 n = floor(x), f = fract(x), mr = vec2(0.0); float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { vec2 g = vec2(float(i), float(j)); vec2 r = g + h(n + g) - f; float q = dot(r, r); if (q < md) { md = q; mr = r; } }
	md = 8.0; for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) { vec2 g = vec2(float(i), float(j)); vec2 r = g + h(n + g) - f; if (dot(mr - r, mr - r) > 1e-5) md = min(md, dot(0.5 * (mr + r), normalize(r - mr))); }
	float w = 0.13 * (1.0 - d); float c = smoothstep(w, w * 0.35, md) * smoothstep(1.0, 0.75, d); ALBEDO = vec3(0.015); ROUGHNESS = 1.0; EMISSION = vec3(2.6, 0.6, 0.08) * c * heat * smoothstep(w * 0.5, 0.0, md); ALPHA = max(c * 0.95, smoothstep(0.5, 0.0, d) * 0.4) * fade;
}
