shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float k = 1.0;
uniform float now = 0.0;
varying float z;
varying vec3 ax;
void vertex() { z = VERTEX.y; ax = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); }
void fragment() { vec3 v = normalize(VIEW - ax * dot(VIEW, ax) + 1e-5); float e = abs(dot(NORMAL, v)); float f = 0.8 + 0.2 * sin(z * 90.0 - now * 60.0); ALBEDO = (col * pow(e, 2.2) * f + mix(col, vec3(1.0), 0.5) * 3.2 * pow(e, 8.0)) * k * k; ALPHA = clamp(pow(e, 1.6) * 0.85 * k, 0.0, 1.0); }
