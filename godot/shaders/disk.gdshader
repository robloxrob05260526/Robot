// 吸積盤
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float now = 0.0;
uniform float k = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9, 78.2))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + 1.0), f.x), f.y); }
void fragment() { vec2 u = UV * 2.0 - 1.0; float d = length(u); float a = atan(u.y, u.x) + now * 3.0 / (d + 0.15); vec2 q = vec2(cos(a), sin(a)); float m = n(q * 5.0 + d * 14.0) * 0.6 + n(q * 13.0 - d * 30.0) * 0.4; float r = smoothstep(0.26, 0.34, d) * smoothstep(1.0, 0.4, d); ALBEDO = mix(vec3(1.0, 0.42, 0.12), vec3(1.0, 0.9, 0.8), pow(r, 2.0)) * r * pow(m, 1.6) * 3.4 * k; }
