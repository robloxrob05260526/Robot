shader_type spatial;
render_mode depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
uniform float heat = 0.0;
uniform float fade = 1.0;
void fragment() { vec2 u = UV * 2.0 - 1.0; float an = atan(u.y, u.x); float e = length(u) * (1.0 + 0.16 * sin(an * 7.0) + 0.1 * sin(an * 13.0 + 2.0)); ALBEDO = vec3(0.018, 0.016, 0.014); ROUGHNESS = 1.0; EMISSION = vec3(1.6, 0.3, 0.04) * smoothstep(0.4, 0.05, e) * heat; ALPHA = smoothstep(1.0, 0.25, e) * 0.75 * fade; }
