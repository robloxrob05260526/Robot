// 引擎後製（第二段）：銳化、電影調色、暗角、底片顆粒；高速時邊緣徑向模糊與輕微色散
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float sharp = 0.5;
uniform float speed = 0.0;
uniform float grain = 0.018;
uniform float vig = 0.28;
uniform vec3 lift = vec3(0.0); // 暗部偏色
uniform vec3 gain = vec3(1.0); // 亮部偏色
void fragment() {
	vec2 u = SCREEN_UV, px = SCREEN_PIXEL_SIZE; vec3 c = textureLod(scr, u, 0.0).rgb;
	if (sharp > 0.0) { // 對比自適應銳化
		vec3 a = textureLod(scr, u + vec2(px.x, 0.0), 0.0).rgb, b = textureLod(scr, u - vec2(px.x, 0.0), 0.0).rgb, d = textureLod(scr, u + vec2(0.0, px.y), 0.0).rgb, e = textureLod(scr, u - vec2(0.0, px.y), 0.0).rgb;
		vec3 mn = min(c, min(min(a, b), min(d, e))), mx = max(c, max(max(a, b), max(d, e))); vec3 w = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, 1e-3), 0.0, 1.0)) * -mix(0.09, 0.2, sharp); c = clamp((c + (a + b + d + e) * w) / (1.0 + 4.0 * w), 0.0, 1.0);
	}
	vec2 q = u - 0.5; float r = dot(q, q);
	if (speed > 0.01) { float k = smoothstep(0.05, 0.42, r) * speed; if (k > 0.004) { float n = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))); vec3 s = vec3(0.0); for (int i = 0; i < 7; i++) { float t = (float(i) + n) / 7.0 * 0.11 * k; vec2 v = u - q * t; s += vec3(textureLod(scr, v + q * 0.006 * k, 0.0).r, textureLod(scr, v, 0.0).g, textureLod(scr, v - q * 0.006 * k, 0.0).b); } c = mix(c, s / 7.0, min(1.0, k * 3.0)); } }
	float l = dot(c, vec3(0.25, 0.6, 0.15)); c += lift * (1.0 - smoothstep(0.0, 0.5, l)); c *= mix(vec3(1.0), gain, smoothstep(0.35, 0.95, l));
	c *= 1.0 - vig * smoothstep(0.12, 0.55, r); c += (fract(sin(dot(FRAGCOORD.xy + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * grain * (1.0 - l * 0.6);
	COLOR = vec4(c, 1.0);
}
