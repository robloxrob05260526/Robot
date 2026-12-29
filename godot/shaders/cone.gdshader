// 音爆雲：垂直於前進方向、往後張開的白色凝結氣錐
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D arc : filter_linear_mipmap, repeat_enable;
uniform vec3 col : source_color = vec3(0.95, 0.96, 1.0);
uniform float k = 0.0;
varying float v;
void vertex() { v = UV.y; float r = mix(0.35, 1.0, pow(UV.y, 0.6)); VERTEX = vec3(sin(UV.x * TAU) * r, UV.y * 0.55, cos(UV.x * TAU) * r); NORMAL = normalize(vec3(sin(UV.x * TAU), 0.5, cos(UV.x * TAU))); }
void fragment() {
	float s = textureLod(arc, vec2(floor(UV.x * 5.0 + 0.5) * 0.0 + UV.x * 3.0, (3.0 + clamp(v, 0.03, 0.97)) / 4.0), 0.0).r; float f = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 1.5);
	float e = smoothstep(1.0, 0.86, v) * smoothstep(0.0, 0.5, v); ALBEDO = col * 1.25; ALPHA = clamp(e * (0.18 + 0.75 * f) * (0.45 + 0.9 * s) * pow(1.0 - k, 1.5), 0.0, 1.0);
}
