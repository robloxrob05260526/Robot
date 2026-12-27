class_name Arena extends Node3D
## 戰場：地形、建築、天光，以及以軸對齊盒為主的碰撞、射線與落點查詢

const R := 150.0
const LOOK := {
	"city": {"sky": "city", "sun": Vector3(-46, 38, 0), "sun_c": Color(1, .95, .86), "e": 1.35, "amb": .62, "haze": Color(.66, .72, .78), "fog": .0011, "dust": Color(.56, .53, .49), "music": "battle1"},
	"desert": {"sky": "desert", "sun": Vector3(-42, -50, 0), "sun_c": Color(1, .92, .78), "e": 1.5, "amb": .58, "haze": Color(.78, .68, .55), "fog": .0016, "dust": Color(.68, .54, .38), "music": "battle2"},
	"snow": {"sky": "snow", "sun": Vector3(-34, 40, 0), "sun_c": Color(1, .95, .9), "e": 1.05, "amb": .55, "haze": Color(.66, .73, .81), "fog": .0021, "dust": Color(.86, .9, .95), "music": "battle1"},
	"orbit": {"sky": "", "sun": Vector3(-44, 25, 0), "sun_c": Color(1, .97, .93), "e": 1.7, "amb": 1.0, "haze": Color(.05, .06, .09), "fog": 0.0, "dust": Color(.5, .5, .52), "music": "orbit"}}
var sky_mat: ShaderMaterial; var theme := ""; var look: Dictionary; var boxes := []; var rng := RandomNumberGenerator.new(); var env := Environment.new(); var sun := DirectionalLight3D.new(); var clear_r := 34.0


func setup(t: String, sd: int) -> Arena:
	theme = t; look = LOOK[t]; rng.seed = sd * 7919 + 13; _light(); _ground()
	match t:
		"city": _city()
		"desert": _desert()
		"snow": _snow()
		"orbit": _orbit()
	return self


func _light() -> void:
	var q: int = Gfx.quality; var we := WorldEnvironment.new(); we.environment = env; add_child(we); var sm := ShaderMaterial.new(); var sky := Sky.new()
	if look.sky != "":
		sm.shader = load("res://shaders/sky.gdshader"); sm.set_shader_parameter("pano", load("res://assets/sky/%s.webp" % look.sky)); sm.set_shader_parameter("energy", .8); sm.set_shader_parameter("haze", look.haze); sm.set_shader_parameter("sun_col", look.sun_c)
	else: sm.shader = load("res://shaders/space.gdshader")
	sky_mat = sm; sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_QUALITY if q else Sky.PROCESS_MODE_INCREMENTAL; env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(.42, .5, .62); env.ambient_light_energy = look.amb; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = .92; env.tonemap_white = 5.0
	env.fog_enabled = look.fog > 0; env.fog_light_color = look.haze; env.fog_density = look.fog; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.0; env.fog_sun_scatter = .12
	env.glow_enabled = q > 0; env.glow_intensity = .55; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.15; env.glow_strength = .9
	env.adjustment_enabled = true; env.adjustment_saturation = .88; env.adjustment_contrast = 1.05
	sun.rotation_degrees = look.sun; sun.light_color = look.sun_c; sun.light_energy = look.e; sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q else DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = [70.0, 130.0, 190.0][q]; sun.directional_shadow_split_1 = .25; sun.shadow_blur = 1.2; sun.shadow_bias = .06; sun.shadow_normal_bias = 1.4; sun.light_angular_distance = 0.4; add_child(sun)


func _ground() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader"); var T: Array = {"city": ["asphalt", "paving"], "desert": ["sand", "rock"], "snow": ["snow", "rock"], "orbit": ["hangar", "metal"]}[theme]
	for i in 2: m.set_shader_parameter("a%d" % (i + 1), load("res://assets/tex/%s.webp" % T[i])); m.set_shader_parameter("n%d" % (i + 1), load("res://assets/tex/%s_n.webp" % T[i]))
	var nt := NoiseTexture2D.new(); var fn := FastNoiseLite.new(); fn.frequency = .012; fn.fractal_octaves = 4; nt.noise = fn; nt.width = 256; nt.height = 256; nt.seamless = true; nt.generate_mipmaps = true; m.set_shader_parameter("noise", nt)
	var P := {"city": {"city": 1.0, "s1": .06, "s2": .12, "t1": Color(.72, .72, .74), "t2": Color(.72, .7, .68)}, "desert": {"cover": .6, "s1": .05, "s2": .035, "t1": Color(.78, .7, .6), "t2": Color(1, .85, .68)}, "snow": {"cover": .68, "s1": .05, "s2": .04, "t1": Color(.66, .7, .76), "t2": Color(.6, .62, .66), "rough": .8}, "orbit": {"cover": .55, "s1": .05, "s2": .05, "t1": Color(.62, .64, .68), "t2": Color(.5, .52, .56), "rough": .6, "metal": .4}}
	for k in P[theme]: m.set_shader_parameter(k, P[theme][k])
	var g := MeshInstance3D.new(); g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if theme == "orbit": var c := CylinderMesh.new(); c.top_radius = R + 14; c.bottom_radius = R + 4; c.height = 6; c.radial_segments = 96; g.mesh = c; g.position.y = -3
	else: g.mesh = _terrain(0.0 if theme == "city" else 34.0 if theme == "desert" else 60.0)
	add_child(g)


## 場內平坦、場外隆起的地形
func _terrain(h: float) -> Mesh:
	if h == 0: var p := PlaneMesh.new(); p.size = Vector2(1100, 1100); return p
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var fn := FastNoiseLite.new(); fn.seed = rng.seed % 9999; fn.frequency = .006; fn.fractal_octaves = 5; var n := 90; var s := 1500.0
	for z in n + 1:
		for x in n + 1:
			var u := x * 2.0 / n - 1; var v := z * 2.0 / n - 1; u *= .35 + .65 * absf(u); v *= .35 + .65 * absf(v); var p := Vector2(u, v) * s / 2; var k := smoothstep(R + 8, R + 210, p.length()); st.set_uv(p * .01); st.add_vertex(Vector3(p.x, k * h * (.55 + 1.5 * fn.get_noise_2d(p.x, p.y) + .7 * k), p.y))
	for z in n:
		for x in n:
			var a := z * (n + 1) + x
			for i: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]: st.add_index(i)
	st.generate_normals(); st.generate_tangents(); return st.commit()


## 放置模型；q 為 90 度的倍數時加入碰撞盒
func put(n: String, x: float, z: float, q := 0, s := 1.0, solid := .92, node := "body", dust := 0.0) -> MeshInstance3D:
	var mt := Gfx.prop_mat(n)
	if n == "hangar": mt.set_shader_parameter("bright", .5)
	if dust > 0: mt.set_shader_parameter("dust", dust); mt.set_shader_parameter("dust_col", Color(.9, .93, .97) if theme == "snow" else look.dust)
	var m := Gfx.prop(n, node); m.position = Vector3(x, 0, z); m.rotation.y = q * PI / 2; m.scale = Vector3.ONE * s; add_child(m)
	if solid > 0:
		var a := (m.mesh.get_aabb() if node != "body" else AABB(DB.v3(DB.props[n].min), DB.v3(DB.props[n].max) - DB.v3(DB.props[n].min))); var c := a.get_center() * s; var h := a.size * s * .5 * solid
		if q % 2: h = Vector3(h.z, h.y, h.x)
		c = Basis(Vector3.UP, q * PI / 2) * c; boxes.append([x + c.x - h.x, x + c.x + h.x, z + c.z - h.z, z + c.z + h.z, a.end.y * s * .97])
	return m
func _free(x: float, z: float, r: float) -> bool:
	for b in boxes:
		if x > b[0] - r and x < b[1] + r and z > b[2] - r and z < b[3] + r: return false
	return true
func _scatter(names: Array, n: int, r0: float, r1: float, pad: float, s0: float, s1: float, solid := .7, dust := 0.0) -> void:
	for i in n:
		for t in 20:
			var a := rng.randf() * TAU; var r := lerpf(r0, r1, sqrt(rng.randf())); var x := cos(a) * r; var z := sin(a) * r
			if _free(x, z, pad): put(names[rng.randi() % names.size()], x, z, rng.randi() % 4, rng.randf_range(s0, s1), solid, "body", dust); break


func _city() -> void:
	var C := 74.0; var tall := ["b_glass", "b_dark", "b_twin", "b_flats", "b_office"]; var low := ["b_office", "b_low", "b_block", "b_mall", "b_glass"]
	for i in range(-5, 5):
		for j in range(-5, 5):
			var x := (i + .5) * C; var z := (j + .5) * C; var d := Vector2(x, z).length()
			if d > 420: continue
			if absf(x) < C and absf(z) < C:  # 中央四個街廓：低矮掩體
				if rng.randf() < .7: put(["b_low", "tanks", "entry", "depot"][rng.randi() % 4], x, z, rng.randi() % 4, .75)
				continue
			var n: String = (low if d < 190 else tall + ["b_tower"])[rng.randi() % 5]; put(n, x, z, rng.randi() % 4, rng.randf_range(.92, 1.05) if n != "b_mall" else .95, .95 if d < 230 else 0.0)
	for i in range(-2, 3):
		for j in range(-14, 15):
			var k := j * 11.0
			if absf(fposmod(k + C / 2, C) - C / 2) < 16: continue
			var f := rng.randf()
			if f < .2: put("car", i * C + (9.5 if rng.randf() < .5 else -9.5), k, 0, 1.0, 0.0)
			elif f < .38: put("car", k, i * C + (9.5 if rng.randf() < .5 else -9.5), 1, 1.0, 0.0)
			if j % 4 == 0: put("lamp", i * C + 13.6, k, 1, 1.2, 0.0); put("lamp", k, i * C + 13.6, 0, 1.2, 0.0)
	_scatter(["jersey"], 26, 12, 130, 3, 1.2, 1.4, 0.0); _scatter(["barrier", "entry"], 9, 30, 125, 10, .8, 1.0, .85)
func _ring(names: Array, n: int, r0: float, r1: float, s0: float, s1: float, dust := 0.0) -> void:
	for i in n: var a := (i + rng.randf() * .7) / n * TAU; var r := rng.randf_range(r0, r1); var m := put(names[rng.randi() % names.size()], cos(a) * r, sin(a) * r, 0, rng.randf_range(s0, s1), 0.0, "body", dust); m.rotation.y = -a + PI / 2 + rng.randf_range(-.5, .5); m.position.y = -3; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _desert() -> void:
	for i in 6: var a := i * TAU / 6 + rng.randf(); var r := rng.randf_range(70, 128); put("ruins", cos(a) * r, sin(a) * r, rng.randi() % 4, rng.randf_range(.45, .8), .85, "r%d" % i, .5)
	put("bunker", 66, -58, 0, 1.0, .9, "body", .4); put("hangar", -84, 74, 1, .5, .95, "body", .4); _scatter(["tanks", "silo"], 3, 60, 125, 22, .8, 1.0, .9, .3)
	_scatter(["rock1", "rock2", "rock3"], 15, 40, 140, 12, .5, 1.15, .68); _scatter(["cliff1", "cliff2"], 4, 95, 142, 20, .6, .9, .75); _ring(["cliff1", "cliff2", "butte", "cliff2"], 26, 172, 215, 1.1, 1.9); _ring(["butte", "cliff1"], 16, 270, 380, 2.0, 3.6)
	_scatter(["barrier"], 5, 30, 110, 9, .8, 1.0, .85)
func _snow() -> void:
	put("bunker", -70, -52, 0, 1.0, .9, "body", .9); put("hangar", 86, 66, 0, .55, .95, "body", .8); put("bunker", 60, -92, 1, .9, .9, "body", .9); _scatter(["silo", "tanks"], 6, 55, 130, 22, .9, 1.15, .9, .7); _scatter(["entry"], 3, 50, 110, 12, 1, 1, .9, .8)
	_scatter(["rock1", "rock2", "rock3"], 14, 38, 140, 12, .5, 1.2, .68, 1.0); _scatter(["cliff1"], 4, 95, 142, 20, .6, .9, .75, 1.0); _ring(["cliff1", "cliff2", "butte"], 24, 175, 220, 1.2, 2.0, 1.0); _ring(["butte", "cliff1"], 18, 290, 420, 3.0, 5.4, 1.0); _scatter(["barrier"], 8, 30, 120, 9, .8, 1.0, .85, .6)
func _orbit() -> void:
	_scatter(["silo", "tanks"], 7, 55, 135, 22, .8, 1.1, .9); put("bunker", 72, 56, 1, .9); put("hangar", -86, -60, 1, .5, .95); _scatter(["entry", "barrier"], 14, 32, 135, 11, .9, 1.2, .88)
	var tm := StandardMaterial3D.new(); tm.albedo_color = Color(.4, .42, .46); tm.metallic = .7; tm.roughness = .45
	for k in 2:  # 軌道環本體：環繞甲板的巨型弧樑
		var t := MeshInstance3D.new(); var tr := TorusMesh.new(); tr.inner_radius = 640 + k * 60; tr.outer_radius = 668 + k * 60; tr.rings = 96; tr.ring_segments = 8; t.mesh = tr; t.material_override = tm; t.position = Vector3(0, 60 + k * 20, -560); t.rotation = Vector3(1.1 + k * .08, .3, .2); add_child(t)
	for i in 48: var a := i * TAU / 48; var m := put("barrier", cos(a) * (R + 9), sin(a) * (R + 9), 0, 1.0, 0.0); m.rotation.y = -a


# ── 查詢 ──
func floor_at(x: float, z: float, y: float) -> float:
	var f := 0.0
	for b in boxes:
		if x > b[0] and x < b[1] and z > b[2] and z < b[3] and y >= b[4] - 1.6 and b[4] > f: f = b[4]
	return f
## 推出碰撞盒並限制在場內
func push(p: Vector3, r: float) -> Vector3:
	for b in boxes:
		if p.y >= b[4] - 1.2: continue
		var cx := clampf(p.x, b[0], b[1]); var cz := clampf(p.z, b[2], b[3]); var dx := p.x - cx; var dz := p.z - cz; var d := dx * dx + dz * dz
		if d >= r * r: continue
		if d > 1e-6: d = sqrt(d); p.x = cx + dx / d * r; p.z = cz + dz / d * r
		else:
			var e := [p.x - b[0], b[1] - p.x, p.z - b[2], b[3] - p.z]; var k := e.find(e.min())
			match k:
				0: p.x = b[0] - r
				1: p.x = b[1] + r
				2: p.z = b[2] - r
				_: p.z = b[3] + r
	var l := Vector2(p.x, p.z).length()
	if l > R - 3: p.x *= (R - 3) / l; p.z *= (R - 3) / l
	return p
## 射線到第一個障礙的距離
func ray(o: Vector3, d: Vector3, L: float) -> float:
	var t := L
	if d.y < -1e-4: t = minf(t, -o.y / d.y)
	var ix := 1.0 / d.x if absf(d.x) > 1e-6 else 1e9; var iz := 1.0 / d.z if absf(d.z) > 1e-6 else 1e9; var iy := 1.0 / d.y if absf(d.y) > 1e-6 else 1e9
	for b in boxes:
		var x0: float = (b[0] - o.x) * ix; var x1: float = (b[1] - o.x) * ix; var z0: float = (b[2] - o.z) * iz; var z1: float = (b[3] - o.z) * iz; var y0 := -o.y * iy; var y1: float = (b[4] - o.y) * iy
		var a := maxf(maxf(minf(x0, x1), minf(z0, z1)), minf(y0, y1)); var e := minf(minf(maxf(x0, x1), maxf(z0, z1)), maxf(y0, y1))
		if e >= maxf(a, 0) and a < t and a > 0: t = a
	return maxf(t, 0)
func sees(a: Vector3, b: Vector3) -> bool: var d := b - a; var L := d.length(); return ray(a, d / maxf(L, .01), L) >= L - .5
func inside(p: Vector3) -> bool:
	if p.y <= 0: return true
	for b in boxes:
		if p.y < b[4] and p.x > b[0] and p.x < b[1] and p.z > b[2] and p.z < b[3]: return true
	return false
func spot(r0: float, r1: float, pad: float, c := Vector3.ZERO) -> Vector3:
	var best := Vector3(c.x, 0, c.z)
	for i in 80:
		var a := randf() * TAU; var r := randf_range(r0, r1); var x := c.x + cos(a) * r; var z := c.z + sin(a) * r
		if Vector2(x, z).length() > R - 12: continue
		best = Vector3(x, 0, z)
		if _free(x, z, pad): return best
	return best
