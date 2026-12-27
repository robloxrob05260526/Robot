shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0);
uniform float k = 1.0;
uniform float now = 0.0;
varying float z;
void vertex() { z = VERTEX.y; }
void fragment() { float e = abs(dot(NORMAL, VIEW)); float f = 0.8 + 0.2 * sin(z * 90.0 - now * 60.0); ALBEDO = (col * pow(e, 2.2) * f + mix(col, vec3(1.0), 0.5) * 3.2 * pow(e, 8.0)) * k * k; }
