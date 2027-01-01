// 刀光：沿弧面掃過的薄刃，內側是拉長的氣流條紋
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D arc : filter_linear_mipmap, repeat_enable;
uniform vec3 col : source_color = vec3(1.0);
uniform float k = 0.0;
varying vec2 q;
void vertex() { q = VERTEX.xz; }
void fragment() {
	float d = length(q); float s = (atan(q.x, q.y) + 2.0) / 4.0; float hd = k * 2.1; float head = smoothstep(hd - 0.95, hd - 0.05, s) * smoothstep(hd, hd - 0.02, s) * step(0.0, s) * step(s, 1.0);
	float thin = mix(0.4, 0.75, smoothstep(0.0, 1.0, abs(s - 0.5) * 2.0)); float r = clamp((d - thin) / (1.0 - thin), 0.0, 1.0); float rim = smoothstep(1.0, 0.99, d);
	float st = textureLod(arc, vec2(s * 0.7 - k * 0.8, (3.0 + clamp(r, 0.03, 0.97)) / 4.0), 0.0).r; float st2 = textureLod(arc, vec2(s * 1.7 + 0.3 - k, (3.0 + clamp(r * r, 0.03, 0.97)) / 4.0), 0.0).r;
	float e = pow(r, 7.0); float f = head * rim * pow(1.0 - k, 0.8); float body = r * (0.12 + 0.95 * st + 0.7 * st2 * r);
	ALBEDO = (col * body * 1.5 + mix(col, vec3(1.0), 0.6) * e * 5.0) * f; ALPHA = clamp((body * 0.5 + e) * f * 0.7, 0.0, 1.0);
}
