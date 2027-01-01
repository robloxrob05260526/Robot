// 破片：拋物線與翻滾同樣在頂點著色器解析計算
shader_type spatial;
render_mode skip_vertex_transform, cull_back;
uniform float now = 0.0;
varying flat vec3 col;
varying flat float hot;
mat3 rot(vec3 a, float r) { float c = cos(r), s = sin(r), o = 1.0 - c; return mat3(vec3(o * a.x * a.x + c, o * a.x * a.y + a.z * s, o * a.z * a.x - a.y * s), vec3(o * a.x * a.y - a.z * s, o * a.y * a.y + c, o * a.y * a.z + a.x * s), vec3(o * a.z * a.x + a.y * s, o * a.y * a.z - a.x * s, o * a.z * a.z + c)); }
void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz; vec3 k = MODEL_MATRIX[1].xyz; vec3 s = MODEL_MATRIX[2].xyz; vec3 p = MODEL_MATRIX[3].xyz; float t = now - k.x;
	if (t < 0.0 || t > k.y || k.y <= 0.0) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	else {
		float g = 38.0; float land = (vel.y + sqrt(max(0.0, vel.y * vel.y + 2.0 * g * max(p.y - k.z, 0.0)))) / g; float u = min(t, land); vec3 w = p + vel * u - vec3(0.0, 0.5 * g * u * u, 0.0);
		mat3 r = rot(normalize(INSTANCE_CUSTOM.xyz), INSTANCE_CUSTOM.w * u); vec3 v = r * (VERTEX * s * smoothstep(k.y, k.y * 0.8, t)); VERTEX = (VIEW_MATRIX * vec4(w + v, 1.0)).xyz; NORMAL = normalize((VIEW_MATRIX * vec4(r * NORMAL, 0.0)).xyz); col = COLOR.rgb; hot = COLOR.a * exp(-t * 1.6);
	}
}
void fragment() { ALBEDO = col; ROUGHNESS = 0.75; METALLIC = 0.3; EMISSION = vec3(2.4, 0.6, 0.08) * hot; }
