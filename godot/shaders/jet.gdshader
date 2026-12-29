// 推進器噴焰：面向鏡頭的模擬火焰序列圖，中心疊上白熱焰心與馬赫環
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform sampler2D ex : filter_linear_mipmap, repeat_disable;
varying vec2 q;
varying flat vec2 fr;
varying flat float pw;
vec2 cell(float f, vec2 uv) { return ((vec2(mod(f, 8.0), floor(f / 8.0 + 0.001)) + 0.02 + uv * 0.96) / vec2(8.0, 4.0) + vec2(0.0, 1.0)) * 0.5; }
void vertex() {
	vec3 o = (MODELVIEW_MATRIX * vec4(0.0, 0.1, 0.0, 1.0)).xyz; vec3 ay = (MODELVIEW_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xyz; float w = length(MODEL_MATRIX[0].xyz) * 0.62; pw = clamp(length(ay) / 3.2, 0.0, 1.0); q = vec2(UV.x * 2.0 - 1.0, UV.y);
	vec3 p = o + ay * 1.9 * q.y; vec3 sd = normalize(cross(normalize(ay), -p) + 1e-6); VERTEX = p + sd * q.x * w; float f = mod(TIME * 34.0 + fract(MODEL_MATRIX[0].x * 7.3 + float(INSTANCE_ID)) * 9.0, 32.0); fr = vec2(floor(f), fract(f));
}
void fragment() {
	vec2 uv = vec2(q.x * 0.5 + 0.5, 0.97 - q.y * 0.92); vec3 t = mix(texture(ex, cell(fr.x, uv)).rgb, texture(ex, cell(mod(fr.x + 1.0, 32.0), uv)).rgb, fr.y); t *= t;
	float e = abs(q.x) / (0.34 * (1.0 - q.y * 0.55)); float core = exp(-e * e * 1.6) * pow(1.0 - q.y, 2.2); float dia = 0.7 + 0.5 * cos(q.y * 42.0) * (1.0 - q.y);
	ALBEDO = (t * vec3(1.5, 1.15, 0.9) * 2.0 + (vec3(0.75, 0.86, 1.0) * core * dia * 2.6) * smoothstep(0.0, 0.04, q.y)) * (0.45 + 0.75 * pw);
}
