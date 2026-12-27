shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.55, 0.22);
void fragment() {
	float z = UV.y; float n = 0.75 + 0.25 * sin(z * 34.0 - TIME * 70.0); float e = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float body = pow(1.0 - z, 1.7) * e; ALBEDO = (col * body * 1.8 * n + vec3(1.0, 0.9, 0.75) * pow(1.0 - z, 4.0) * pow(e, 4.0) * 2.4);
}
