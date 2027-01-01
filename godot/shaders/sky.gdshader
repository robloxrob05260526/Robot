// 上半球照片天空＋太陽光暈；地平線以下用霧色接合地面
shader_type sky;
uniform sampler2D pano : source_color, filter_linear, repeat_enable;
uniform float yaw = 0.0;
uniform float energy = 1.0;
uniform vec3 haze : source_color = vec3(0.7);
uniform float storm = 0.0;
uniform float haze_h = 0.12;
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 grd : source_color = vec3(0.5); // 反射用的地面顏色
uniform float sil = 0.0; // 反射用的天際線高度（建築或山）
uniform float blocky = 0.0; // 1 為樓房、0 為山稜
float hs(float x) { return fract(sin(x * 127.1) * 43758.5); }
void sky() {
	vec3 d = EYEDIR; float u = atan(d.x, -d.z) / TAU + 0.5 + yaw; float v = 1.0 - clamp(asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5), 0.002, 0.998);
	vec3 c = textureLod(pano, vec2(u, v), 0.0).rgb; c = c * (1.0 + 1.6 * pow(max(max(c.r, c.g), c.b), 6.0)) * energy;
	c = mix(c, haze, smoothstep(haze_h, 0.0, d.y));
	if (d.y < 0.0) c = haze * mix(1.0, 0.55, smoothstep(0.0, -0.5, d.y));
	if (LIGHT0_ENABLED) { float s = max(dot(d, LIGHT0_DIRECTION), 0.0); c += sun_col * (pow(s, 900.0) * 14.0 + pow(s, 40.0) * 0.22) * step(0.0, d.y); }
	if (AT_CUBEMAP_PASS) { // 把地面與天際線放進反射，裝甲、玻璃、積水才映得出環境，而不是只有天空
		float a = u * 46.0, i = floor(a), f = fract(a); float h = mix(mix(hs(i), hs(i + 1.0), smoothstep(0.0, 1.0, f)), hs(i) * step(0.12, f), blocky) * sil;
		vec3 w = mix(grd * 0.75, haze, 0.25) * mix(1.0, 0.72 + 0.4 * step(0.5, fract(d.y * 60.0)), blocky); c = mix(c, w, smoothstep(0.012, -0.012, d.y - h)); c = mix(c, grd * mix(1.0, 0.7, smoothstep(0.0, -0.8, d.y)), smoothstep(0.01, -0.03, d.y));
	}
	COLOR = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * vec3(0.2, 0.23, 0.28), storm);
}
