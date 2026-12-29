// 迷彩圖樣縮圖
shader_type canvas_item;
#include "res://shaders/look_pat.gdshaderinc"
uniform vec4 pri : source_color; uniform vec4 sec : source_color; uniform vec4 pat : source_color; uniform int kind = 0; uniform float size = 1.0; uniform float asp = 2.0;
void fragment() { vec2 w = look_pat(kind, vec3((UV.x - 0.5) * 3.4 * asp, (0.5 - UV.y) * 3.4, 0.3) / size, vec3(0, 0, 1)); COLOR = vec4(mix(mix(pri.rgb, sec.rgb, w.y), pat.rgb, w.x), 1.0); }
