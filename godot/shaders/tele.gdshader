shader_type spatial;
render_mode world_vertex_coords, unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.25, 0.12);
uniform float k = 0.0;
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float relief = 0.0;
float gh(vec2 p) { return relief > 0.5 ? textureLod(hmap, (p / 320.0 + 0.5) * (128.0 / 129.0) + 0.5 / 129.0, 0.0).r : 0.0; }
void vertex() { VERTEX.y += gh(VERTEX.xz); VERTEX += normalize(CAMERA_POSITION_WORLD - VERTEX) * 0.3; }
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float d = length(u), a = atan(u.y, u.x); float o = smoothstep(1.0, 0.985, d) * smoothstep(0.93, 0.95, d); float f = step(d, k) * 0.28 * (0.6 + 0.4 * d);
	float t = smoothstep(0.86, 0.84, d) * smoothstep(0.78, 0.8, d) * step(0.5, fract(a * 3.8197 + k * 0.8)); ALBEDO = col * 1.4; ALPHA = clamp((o * 0.95 + f + t * 0.4) * step(d, 1.0), 0.0, 0.9);
}
