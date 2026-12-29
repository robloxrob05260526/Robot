// 機體與硬表面道具共用材質：塗裝遮罩、焦損、受擊閃白、溶解、自發光
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform sampler2D ta : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D to_ : filter_linear_mipmap, repeat_disable;
uniform sampler2D tn : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 pri : source_color = vec4(1.0);
uniform vec4 sec : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float paint_k = 0.0;
uniform float sec_k = 0.0;
uniform float glow_tint = 0.0;
uniform float emit = 2.2;
uniform float burn = 0.0;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform float bright = 1.0;
uniform float dust = 0.0;
uniform vec3 dust_col : source_color = vec3(0.5, 0.45, 0.38);
uniform float near_fade = 0.0; // 大於 0 時，靠近鏡頭會以網點淡出，避免樹葉擋住視線
uniform vec3 rim : source_color = vec3(0.0);
varying vec3 lp;
varying float wy;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { lp = VERTEX; wy = (MODEL_MATRIX * vec4(NORMAL, 0.0)).y; }
void fragment() {
	vec3 a = texture(ta, UV).rgb; vec3 o = texture(to_, UV).rgb; vec3 n = texture(tn, UV).rgb;
	if (dissolve > 0.0) { float d = n3(lp * 1.7) * 0.7 + n3(lp * 5.0) * 0.3; if (d < dissolve) discard; }
	if (near_fade > 0.0) { vec2 g = mod(FRAGCOORD.xy, 4.0); float th = fract(dot(floor(g), vec2(0.4375, 0.8125)) + 0.03); if (th > smoothstep(near_fade * 0.35, near_fade, -VERTEX.z)) discard; }
	float l = dot(a, vec3(0.3, 0.55, 0.15));
	a = mix(a, pri.rgb * clamp(l * 2.6, 0.12, 1.5), n.b * paint_k);
	a = mix(a, sec.rgb * clamp(l * 3.0, 0.1, 1.6), (1.0 - n.b) * (1.0 - o.r) * sec_k * (1.0 - o.b * 0.6));
	a = mix(a * bright, dust_col, dust * smoothstep(0.1, 0.9, wy) * 0.55);
	float b = burn * smoothstep(0.75 - burn * 0.55, 0.95, n3(lp * 1.3) * 0.65 + n3(lp * 4.1) * 0.35 + burn * 0.25);
	a = mix(a, vec3(0.012), b * 0.92);
	ALBEDO = a; ROUGHNESS = clamp(mix(o.g, 0.95, b), 0.16, 1.0); METALLIC = o.b * (1.0 - b) * 0.92; SPECULAR = 0.45;
	vec3 nm = vec3(n.rg, 1.0); vec2 q = nm.xy * 2.0 - 1.0; NORMAL_MAP = vec3(nm.xy, sqrt(max(0.0, 1.0 - dot(q, q))) * 0.5 + 0.5);
	vec3 e = mix(a, glow.rgb * max(max(a.r, a.g), a.b), glow_tint) * o.r * emit * (1.0 - b);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = e + vec3(1.0, 0.92, 0.82) * flash * 0.9 + rim * f;
	if (dissolve > 0.0) { float d2 = n3(lp * 1.7) * 0.7 + n3(lp * 5.0) * 0.3; EMISSION += vec3(3.0, 0.9, 0.15) * smoothstep(dissolve + 0.07, dissolve, d2); }
}
