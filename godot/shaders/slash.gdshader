shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float k = 0.0;
varying vec2 q;
void vertex() { q = VERTEX.xz; }
void fragment() {
	float d = length(q); float s = (atan(q.x, q.y) + 2.0) / 4.0; float head = smoothstep(k * 1.9 - 0.75, k * 1.9, s) * step(s, k * 1.9) * step(0.0, s) * step(s, 1.0);
	float rr = smoothstep(0.42, 0.97, d) * smoothstep(1.0, 0.985, d); float e = pow(smoothstep(0.72, 0.985, d), 3.0); float f = head * rr * (1.0 - k * k); ALBEDO = (col * 0.5 * rr + mix(col, vec3(1.0), 0.6) * 3.6 * e * e) * f; ALPHA = clamp(rr * f * 0.7, 0.0, 1.0);
}
