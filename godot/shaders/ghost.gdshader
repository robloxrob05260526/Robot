// 殘影：只剩輪廓的熱浪影子
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.55, 0.25);
uniform float k = 0.0;
void fragment() { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.8) * (1.0 - smoothstep(0.04, 0.4, length(fwidth(NORMAL)))); ALBEDO = col * (f * f * 1.7 + 0.02) * pow(1.0 - k, 1.6); }
