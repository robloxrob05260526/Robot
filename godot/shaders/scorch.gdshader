shader_type spatial;
render_mode depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
uniform sampler2D sp : filter_linear_mipmap, repeat_disable;
uniform float heat = 0.0;
uniform float fade = 1.0;
float s(vec2 uv, vec2 c) { return texture(sp, (c + 0.02 + clamp(uv, 0.0, 1.0) * 0.96) / 8.0).r; }
void fragment() { float a = s(UV, vec2(1.0, 6.0)); float b = s(UV.yx, vec2(3.0, 5.0)); vec2 u = UV * 2.0 - 1.0; float e = length(u); float m = clamp(a * 1.6 + b * 0.8 + smoothstep(0.75, 0.0, e) * 0.75, 0.0, 1.0) * smoothstep(1.0, 0.8, e); ALBEDO = vec3(0.016, 0.014, 0.013); ROUGHNESS = 1.0; EMISSION = vec3(2.2, 0.42, 0.06) * smoothstep(0.35, 1.0, a) * heat * 0.8; ALPHA = m * 0.85 * fade; }
