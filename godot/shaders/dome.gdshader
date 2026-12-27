// 空氣折射：爆震波、力場與重力透鏡
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float bend = 0.06;
uniform float edge = 0.5;
uniform vec3 tint : source_color = vec3(0.8, 0.9, 1.0);
uniform float hole = 0.0;
uniform float hex = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0); vec2 n = NORMAL.xy; float k = mix(pow(f, 2.0), pow(1.0 - f, 1.2), hole); vec2 uv = SCREEN_UV - n * bend * k * mix(1.0, 2.4, hole);
	vec3 c = textureLod(scr, clamp(uv, 0.001, 0.999), 0.0).rgb; float e = pow(f, 4.0) * edge; float hx = 0.0;
	if (hex > 0.0) { vec2 q = vec2(atan(lp.x, lp.z) * 4.4563, lp.y * 5.2); vec2 s = vec2(1.0, 1.7320508); vec4 hc = floor(vec4(q, q - vec2(0.5, 1.0)) / s.xyxy) + 0.5; vec4 h = vec4(q - hc.xy * s, q - (hc.zw + 0.5) * s); vec2 g = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw); hx = smoothstep(0.445, 0.49, max(dot(g, s * 0.5), g.x)) * hex * (0.25 + 0.75 * f); }
	float bh = hole * smoothstep(0.30, 0.36, 1.0 - sqrt(max(0.0, 1.0 - pow(1.0 - f, 2.0)))); 
	ALBEDO = mix(c, vec3(0.0), hole * smoothstep(0.62, 0.70, 1.0 - f)) + tint * (e + hx); ALPHA = smoothstep(1.0, 0.86, f) * 0.999;
}
