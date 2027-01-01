// 標誌圖集的介面圖示：亮度當透明度
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
void fragment() { COLOR = vec4(tint.rgb, tint.a * smoothstep(0.3, 0.7, texture(TEXTURE, UV).r)); }
