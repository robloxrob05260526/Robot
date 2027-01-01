class_name Arena extends Node3D
## 戰場：地形、建築、天光，以及以軸對齊盒為主的碰撞、射線與落點查詢

const R := 150.0
const LOOK := {
	"city": {"sky": "city", "sun": Vector3(-40, 122, 0), "sun_c": Color(1, .95, .86), "e": 1.5, "amb": .82, "haze": Color(.66, .72, .78), "fog": .0011, "dust": Color(.56, .53, .49), "music": "battle1"},
	"desert": {"sky": "desert", "sun": Vector3(-42, -50, 0), "sun_c": Color(1, .92, .78), "e": 1.5, "amb": .85, "haze": Color(.78, .68, .55), "fog": .0016, "dust": Color(.68, .54, .38), "music": "battle2"},
	"snow": {"sky": "snow", "sun": Vector3(-27, 118, 0), "sun_c": Color(1, .94, .86), "e": 1.45, "amb": .7, "haze": Color(.66, .73, .81), "fog": .0021, "dust": Color(.86, .9, .95), "music": "battle1"},
	"orbit": {"sky": "", "sun": Vector3(-44, 25, 0), "sun_c": Color(1, .97, .93), "e": 1.7, "amb": 1.0, "haze": Color(.05, .06, .09), "fog": 0.0, "dust": Color(.5, .5, .52), "music": "orbit"}}
var sky_mat: ShaderMaterial; var theme := ""; var look: Dictionary; var boxes := []; var rng := RandomNumberGenerator.new(); var env := Environment.new(); var sun := DirectionalLight3D.new(); var clear_r := 34.0


func setup(t: String, sd: int) -> Arena:
	theme = t; look = LOOK[t]; rng.seed = sd * 7919 + 13; _light(); _plan(); _ground()
	match t:
		"city": _city()
		"desert": _desert()
		"snow": _snow()
		"orbit": _orbit()
	_batch(); _probe(); return self


## 把同模型的擺設併成一次繪製，依方位分塊保留視野裁切
func _batch() -> void:
	var g := {}
	for m in get_children():
		if m is MeshInstance3D and m.has_meta("put"): g.get_or_add([m.mesh, m.material_override, m.cast_shadow, m.position.x > 0, m.position.z > 0, m.position.length() > R + 12], []).append(m)
	for k: Array in g:
		var l: Array = g[k]
		if l.size() < 2: continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = k[0]; mm.instance_count = l.size()
		for i in l.size(): mm.set_instance_transform(i, l[i].transform); l[i].free()
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = k[1]; n.cast_shadow = k[2]; add_child(n)


func _light() -> void:
	var q: int = Gfx.quality; var we := WorldEnvironment.new(); we.environment = env; add_child(we); var sm := ShaderMaterial.new(); var sky := Sky.new()
	if look.sky != "":
		sm.shader = load("res://shaders/sky.gdshader"); sm.set_shader_parameter("pano", load("res://assets/sky/%s.webp" % look.sky)); sm.set_shader_parameter("energy", .8); sm.set_shader_parameter("haze", look.haze); sm.set_shader_parameter("sun_col", look.sun_c); var sd: Vector3 = Basis.from_euler(look.sun * PI / 180).z; sm.set_shader_parameter("yaw", -atan2(sd.x, -sd.z) / TAU)  # 照片裡的太陽對準打光方向
	else: sm.shader = load("res://shaders/space.gdshader")
	sky_mat = sm; sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_256 if q > 1 else Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_QUALITY if q else Sky.PROCESS_MODE_INCREMENTAL; env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_color = Color(.42, .5, .62); env.ambient_light_energy = look.amb; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = .92; env.tonemap_white = 5.0
	if look.sky == "":  # 太空沒有天空散射：以地球反照補光，暗面才看得見細節
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(.36, .44, .56); env.ambient_light_energy = .62; env.ambient_light_sky_contribution = 0.0
		var es := DirectionalLight3D.new(); es.rotation_degrees = Vector3(-18, 200, 0); es.light_color = Color(.6, .76, 1); es.light_energy = .38; es.light_specular = .4; es.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(es)
	env.fog_enabled = look.fog > 0; env.fog_light_color = look.haze; env.fog_density = look.fog; env.fog_sky_affect = 0.0; env.fog_aerial_perspective = 0.0; env.fog_sun_scatter = .12
	env.glow_enabled = q > 0; env.glow_intensity = .55; env.glow_bloom = 0.0; env.glow_hdr_threshold = 1.15; env.glow_strength = .9
	env.adjustment_enabled = true; env.adjustment_saturation = .88; env.adjustment_contrast = 1.05
	sun.rotation_degrees = look.sun; sun.light_color = look.sun_c; sun.light_energy = look.e; sun.shadow_enabled = true; sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q]; sun.directional_shadow_max_distance = [70.0, 130.0, 260.0][q]; sun.directional_shadow_blend_splits = q > 1; sun.directional_shadow_split_1 = .25 if q < 2 else .09; sun.directional_shadow_split_2 = .24; sun.directional_shadow_split_3 = .5; sun.directional_shadow_fade_start = .85; sun.shadow_blur = 1.2; sun.shadow_bias = .05; sun.shadow_normal_bias = 1.3; sun.light_angular_distance = .5; add_child(sun)
	lens = Lens.new().setup(sun, GRADE[theme], {"city": .42, "desert": .6, "snow": .5, "orbit": .12}[theme]); add_child(lens)


## 每個戰場的調色：暗部與亮部的偏色（低飽和、不做霓虹）
const GRADE := {"city": {"lift": Color(.0, .003, .008), "gain": Color(1.01, 1.0, .975)}, "desert": {"lift": Color(.006, .002, .0), "gain": Color(1.02, 1.0, .95)}, "snow": {"lift": Color(.0, .004, .012), "gain": Color(1.02, 1.0, .96)}, "orbit": {"lift": Color(.0, .002, .006), "gain": Color(1.0, 1.0, 1.0)}}
var lens: Lens


## 反射探針：把建築與地形也映進機體裝甲、玻璃、積水與冰面（進場時拍一次）
func _probe() -> void:
	if Gfx.quality < 1: return
	var p := ReflectionProbe.new(); p.size = Vector3(340, 190, 340); p.position = Vector3(0, maxf(hy(0, 0), 0) + 16, 0); p.update_mode = ReflectionProbe.UPDATE_ONCE; p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; p.max_distance = 700; p.intensity = 1.0; p.blend_distance = 30; p.enable_shadows = false; p.mesh_lod_threshold = 8; add_child(p)


func _ground() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader"); var T: Array = {"city": ["asphalt", "paving", "rubble"], "desert": ["sand", "rock", "gravel"], "snow": ["snow", "crag", "clump"], "orbit": ["hangar", "metal", "rubble"]}[theme]
	for i in 3: m.set_shader_parameter("a%d" % (i + 1), load("res://assets/tex/%s.webp" % T[i])); m.set_shader_parameter("n%d" % (i + 1), load("res://assets/tex/%s_n.webp" % T[i]))
	var nt := NoiseTexture2D.new(); var fn := FastNoiseLite.new(); fn.frequency = .012; fn.fractal_octaves = 4; nt.noise = fn; nt.width = 512; nt.height = 512; nt.seamless = true; nt.generate_mipmaps = true; m.set_shader_parameter("noise", nt)
	var P := {"city": {"city": 1.0, "s1": .11, "s2": .13, "s3": .16, "cover3": .74, "t1": Color(.8, .8, .82), "t2": Color(.86, .84, .82), "t3": Color(.7, .66, .6), "wet": .29}, "desert": {"cover": .62, "s1": .07, "s2": .045, "s3": .12, "cover3": .55, "t1": Color(1.6, 1.42, 1.16), "t2": Color(1.2, 1.08, .94), "t3": Color(1.2, 1.08, .94)}, "snow": {"cover": .72, "s1": .06, "s2": .05, "s3": .12, "cover3": .66, "t1": Color(1.05, 1.08, 1.12), "t2": Color(1.6, 1.62, 1.7), "t3": Color(1, 1.03, 1.08), "spark": 1.4}, "orbit": {"cover": .6, "s1": .05, "s2": .06, "s3": .14, "cover3": .95, "t1": Color(.62, .64, .68), "t2": Color(.7, .72, .76), "gloss": .75, "metal": .45}}
	m.set_shader_parameter("para", [0.0, 0.0, .34][Gfx.quality])
	for k in P[theme]: m.set_shader_parameter(k, P[theme][k])
	var g := MeshInstance3D.new(); g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_shader_parameter("relief", 0.0 if theme in ["orbit"] else 1.0)
	if theme == "orbit": var c := CylinderMesh.new(); c.top_radius = R + 14; c.bottom_radius = R + 4; c.height = 6; c.radial_segments = 96; g.mesh = c; g.position.y = -3
	else:
		g.mesh = _grid(); var o := MeshInstance3D.new(); o.mesh = _outer(); o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o)
	add_child(g)


# ── 高低起伏 ──
const HN := 129; const HS := 160.0  ## 高度圖格數與半邊長（每格 2.5 公尺）
var hm := PackedFloat32Array(); var hmax := 0.0; var htex: Texture2D; var pads := []; var pits := []; var _n1 := FastNoiseLite.new(); var _n2 := FastNoiseLite.new(); var _n3 := FastNoiseLite.new(); var _bed := 0.0; var fires := []
## 決定整地的位置、彈坑與地形走向，並算好整張高度圖
func _plan() -> void:
	var sd := int(rng.seed % 99991)
	for x: Array in [[_n1, .0095, 3], [_n2, .03, 3], [_n3, .0062, 2]]: x[0].seed = sd; x[0].frequency = x[1]; x[0].fractal_octaves = x[2]; sd += 77
	_bed = rng.randf() * TAU
	match theme:
		"desert": pads = [[66, -58, 26], [-84, 74, 27]]
		"snow": pads = [[-70, -52, 26], [86, 66, 27], [60, -92, 26]]
	for i in {"city": 9, "desert": 6, "snow": 7}.get(theme, 0): var a := rng.randf() * TAU; var r := rng.randf_range(26, 138); pits.append([cos(a) * r, sin(a) * r, rng.randf_range(5.5, 11)])
	for q: Array in pads: q.append(_raw(q[0], q[1]))
	hm.resize(HN * HN); hm.fill(0.0)
	if theme != "orbit":
		for z in HN:
			for x in HN: var h := _hf(x / float(HN - 1) * HS * 2 - HS, z / float(HN - 1) * HS * 2 - HS); hm[z * HN + x] = h; hmax = maxf(hmax, h)
	var im := Image.create_from_data(HN, HN, false, Image.FORMAT_RF, hm.to_byte_array()); im.convert(Image.FORMAT_RH); htex = ImageTexture.create_from_image(im)
## 天然地形高度（尚未整地與開坑）
func _raw(x: float, z: float) -> float:
	match theme:
		"desert":  # 沙丘、台地，以及一條貫穿戰場的乾河谷
			var a := x * cos(_bed) + z * sin(_bed); var b := -x * sin(_bed) + z * cos(_bed); var d := absf(b + sin(a * .023) * 26 + sin(a * .051 + 1) * 8); var v := smoothstep(9, 38, d); var h := 7.5 + _n1.get_noise_2d(x, z) * 6 + (1 - absf(_n2.get_noise_2d(x * .8, z * 1.5))) * 2.6; h += smoothstep(.08, .34, _n3.get_noise_2d(x, z)) * 11 * smoothstep(20, 60, d); return maxf(0, h) * v
		"snow":  # 中央冰湖，四周雪脊層層抬高
			var d := Vector2(x, z).length(); var h := 5 + _n1.get_noise_2d(x, z) * 11 + (1 - absf(_n2.get_noise_2d(x, z))) * 2.2 + smoothstep(.02, .3, _n3.get_noise_2d(x, z)) * 10; return maxf(.0, h) * smoothstep(24, 62, d + _n2.get_noise_2d(x * .7, z * .7) * 16)
	return 0.0
func _hf(x: float, z: float) -> float:
	var l := Vector2(x, z).length(); var h := _raw(x, z)
	for q: Array in pads: h = lerpf(q[3], h, smoothstep(q[2], q[2] * 1.75, Vector2(x - q[0], z - q[1]).length()))
	for q: Array in pits:
		var d: float = Vector2(x - q[0], z - q[1]).length() / q[2]
		if d < 1.6: h += -q[2] * .24 * (1 - smoothstep(0, 1, d)) + q[2] * .07 * exp(-pow((d - 1.05) / .22, 2))
	if theme in ["desert", "snow"] and l > R + 8: var k := smoothstep(R + 8, R + 210, l); h = lerpf(h, h + (34.0 if theme == "desert" else 60.0) * (.55 + 1.5 * _n1.get_noise_2d(x * .6, z * .6) + .7 * k), k)
	return h
func _add_mesh(P: PackedVector3Array, C: PackedColorArray, I: PackedInt32Array) -> Mesh:
	var N := PackedVector3Array(); N.resize(P.size())
	for i in range(0, I.size(), 3): var n := (P[I[i + 2]] - P[I[i]]).cross(P[I[i + 1]] - P[I[i]]); N[I[i]] += n; N[I[i + 1]] += n; N[I[i + 2]] += n
	var T := PackedFloat32Array(); T.resize(P.size() * 4)
	for i in P.size(): N[i] = N[i].normalized(); T[i * 4] = 1; T[i * 4 + 3] = 1
	var U := PackedVector2Array(); U.resize(P.size())
	for i in P.size(): U[i] = Vector2(P[i].x, P[i].z) * .01
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TANGENT] = T; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_INDEX] = I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
## 場內地形，與高度圖逐格對應。頂點色：R 焦痕、G 凹處陰影、B 冰面
func _grid() -> Mesh:
	var P := PackedVector3Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var s := HS * 2 / (HN - 1)
	for z in HN:
		for x in HN:
			var p := Vector3(x * s - HS, hm[z * HN + x], z * s - HS); P.append(p); var bn := 0.0
			for q: Array in pits: bn = maxf(bn, 1 - smoothstep(.5, 1.7, Vector2(p.x - q[0], p.z - q[1]).length() / q[2]))
			var c := 0.0
			for o: Array in [[-3, 0], [3, 0], [0, -3], [0, 3]]: c += hm[clampi(z + o[1], 0, HN - 1) * HN + clampi(x + o[0], 0, HN - 1)]
			C.append(Color(bn, clampf((c / 4 - p.y) * .22, 0, 1), 1.0 if theme == "snow" and p.y < .12 and bn < .05 else 0.0))
	for z in HN - 1:
		for x in HN - 1: var a := z * HN + x; I.append_array([a, a + 1, a + HN, a + 1, a + HN + 1, a + HN])
	return _add_mesh(P, C, I)
## 場外遠景地形
func _outer() -> Mesh:
	var P := PackedVector3Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var n := 90; var s := 1500.0; var lim := HS - 6
	for z in n + 1:
		for x in n + 1:
			var u := x * 2.0 / n - 1; var v := z * 2.0 / n - 1; u *= .35 + .65 * absf(u); v *= .35 + .65 * absf(v); var q := Vector2(u, v) * s / 2; P.append(Vector3(q.x, (_hf(q.x, q.y) if theme != "city" else 0.0) - (.8 if maxf(absf(q.x), absf(q.y)) < HS else 0.0), q.y)); C.append(Color(0, 0, 0))
	for z in n:
		for x in n:
			var a := z * (n + 1) + x; var inn := true
			for i: int in [a, a + 1, a + n + 1, a + n + 2]: inn = inn and maxf(absf(P[i].x), absf(P[i].z)) < lim
			if not inn: I.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	return _add_mesh(P, C, I)


## 放置模型；q 為 90 度的倍數時加入碰撞盒
func put(n: String, x: float, z: float, q := 0, s := 1.0, solid := .92, node := "body", dust := 0.0) -> MeshInstance3D:
	var mt := Gfx.prop_mat(n)
	if n in ["tree", "log1", "log2", "boulders", "lamp", "shrub"]: mt.set_shader_parameter("near_fade", 24.0 if n == "tree" else 13.0)
	if dust > 0: mt.set_shader_parameter("dust", dust); mt.set_shader_parameter("dust_col", Color(.9, .93, .97) if theme == "snow" else look.dust)
	var m := Gfx.prop(n, node); var gy := hy(x, z) - (.0 if theme in ["city", "orbit"] else .25 * s); m.position = Vector3(x, gy, z); m.rotation.y = q * PI / 2; m.scale = Vector3.ONE * s; add_child(m); m.set_meta("put", 1)
	if solid > 0:
		var a := (m.mesh.get_aabb() if node != "body" else AABB(DB.v3(DB.props[n].min), DB.v3(DB.props[n].max) - DB.v3(DB.props[n].min))); var c := a.get_center() * s; var h := a.size * s * .5 * solid
		if q % 2: h = Vector3(h.z, h.y, h.x)
		c = Basis(Vector3.UP, q * PI / 2) * c; boxes.append([x + c.x - h.x, x + c.x + h.x, z + c.z - h.z, z + c.z + h.z, gy + a.end.y * s * .97, gy - 30])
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
	_overpass(C, -1 if rng.randf() < .5 else 1); _yard(Vector3(-37, 0, 37) if rng.randf() < .5 else Vector3(37, 0, -37)); _scatter(["jersey"], 26, 12, 130, 3, 1.2, 1.4, 0.0); _scatter(["barrier", "entry"], 9, 30, 125, 10, .8, 1.0, .85)
	_wrecks(6); _scatter(["stones"], 24, 10, 140, 1, 1.0, 2.2, 0.0)
func _ring(names: Array, n: int, r0: float, r1: float, s0: float, s1: float, dust := 0.0) -> void:
	for i in n: var a := (i + rng.randf() * .7) / n * TAU; var r := rng.randf_range(r0, r1); var m := put(names[rng.randi() % names.size()], cos(a) * r, sin(a) * r, 0, rng.randf_range(s0, s1), 0.0, "body", dust); m.rotation.y = -a + PI / 2 + rng.randf_range(-.5, .5); m.position.y = hy(m.position.x, m.position.z) - 4; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _desert() -> void:
	for i in 6: var a := i * TAU / 6 + rng.randf(); var r := rng.randf_range(70, 128); put("ruins", cos(a) * r, sin(a) * r, rng.randi() % 4, rng.randf_range(.45, .8), .85, "r%d" % i, .5)
	put("bunker", 66, -58, 0, 1.0, .9, "body", .4); put("hangar", -84, 74, 1, .5, .95, "body", .4); _scatter(["tanks", "silo"], 3, 60, 125, 22, .8, 1.0, .9, .3)
	_scatter(["rock1", "rock2", "rock3"], 15, 40, 140, 12, .5, 1.15, .68); _scatter(["cliff1", "cliff2"], 4, 95, 142, 20, .6, .9, .75); _ring(["cliff1", "cliff2", "butte", "cliff2"], 26, 172, 215, 1.1, 1.9); _ring(["butte", "cliff1"], 16, 270, 380, 2.0, 3.6)
	_scatter(["barrier"], 5, 30, 110, 9, .8, 1.0, .85); _scatter(["face"], 5, 60, 138, 17, .55, .9, .8); _arch(rng.randf_range(38, 58)); _yard(Vector3(66, 0, -92)); _wrecks(7)
	_scatter(["tree"], 26, 18, 146, 4, .55, 1.15, 0.0); _scatter(["log1", "log2"], 10, 20, 140, 5, .9, 1.7, 0.0); _scatter(["boulders"], 12, 24, 145, 9, .5, 1.0, 0.0); _scatter(["shrub", "shrub", "sorrel"], 90, 8, 150, 1, .7, 1.5, 0.0); _scatter(["stones"], 60, 6, 150, 1, .8, 2.4, 0.0)
func _snow() -> void:
	put("bunker", -70, -52, 0, 1.0, .9, "body", .9); put("hangar", 86, 66, 0, .55, .95, "body", .8); put("bunker", 60, -92, 1, .9, .9, "body", .9); _scatter(["silo", "tanks"], 6, 55, 130, 22, .9, 1.15, .9, .7); _scatter(["entry"], 3, 50, 110, 12, 1, 1, .9, .8)
	_scatter(["rock1", "rock2", "rock3"], 14, 38, 140, 12, .5, 1.2, .68, 1.0); _scatter(["cliff1"], 4, 95, 142, 20, .6, .9, .75, 1.0); _ring(["cliff1", "cliff2", "butte"], 24, 175, 220, 1.2, 2.0, 1.0); _ring(["butte", "cliff1"], 18, 290, 420, 3.0, 5.4, 1.0); _scatter(["barrier"], 8, 30, 120, 9, .8, 1.0, .85, .6)
	_scatter(["face"], 6, 66, 138, 17, .6, 1.0, .8, 1.0); _yard(Vector3(-70, 0, -84)); _arch(rng.randf_range(60, 80)); _wrecks(6); _scatter(["log1", "log2"], 16, 34, 145, 4, 1.0, 1.9, 0.0, .8); _scatter(["boulders"], 14, 40, 145, 9, .5, 1.1, 0.0, 1.0); _scatter(["stones"], 50, 30, 150, 1, .9, 2.6, 0.0, .8)
func _orbit() -> void:
	_decks(); _scatter(["silo", "tanks"], 6, 55, 135, 22, .8, 1.1, .9); put("bunker", 72, 56, 1, .9); put("hangar", -86, -60, 1, .5, .95); _scatter(["entry", "barrier"], 14, 32, 135, 11, .9, 1.2, .88)
	var tm := StandardMaterial3D.new(); tm.albedo_color = Color(.4, .42, .46); tm.metallic = .7; tm.roughness = .45
	for k in 2:  # 軌道環本體：環繞甲板的巨型弧樑
		var t := MeshInstance3D.new(); var tr := TorusMesh.new(); tr.inner_radius = 640 + k * 60; tr.outer_radius = 668 + k * 60; tr.rings = 96; tr.ring_segments = 8; t.mesh = tr; t.material_override = tm; t.position = Vector3(0, 60 + k * 20, -560); t.rotation = Vector3(1.1 + k * .08, .3, .2); add_child(t)
	_yard(Vector3(20, 0, -96)); _wrecks(5); _scatter(["moon1", "moon2"], 5, 40, 135, 12, .5, .9, .7)
	for i in 34:  # 飄在甲板外的隕石帶
		var a := rng.randf() * TAU; var r := rng.randf_range(210, 520); var m := Gfx.prop("moon1" if i % 2 else "moon2"); add_child(m); m.position = Vector3(cos(a) * r, rng.randf_range(-60, 130), sin(a) * r); m.rotation = Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU; m.scale = Vector3.ONE * rng.randf_range(.8, 5); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.set_meta("put", 1)
	for i in 48: var a := i * TAU / 48; var m := put("barrier", cos(a) * (R + 9), sin(a) * (R + 9), 0, 1.0, 0.0); m.rotation.y = -a


# ── 結構物 ──
static var _sm := {}
func _smat(tex: String, col: Color, sc := .12, rough := .85, metal := 0.0) -> StandardMaterial3D:
	var k := "%s%s%s" % [tex, col.to_html(), sc]
	if not _sm.has(k): var m := StandardMaterial3D.new(); m.albedo_color = col; m.albedo_texture = load("res://assets/tex/%s.webp" % tex); m.normal_enabled = true; m.normal_texture = load("res://assets/tex/%s_n.webp" % tex); m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE * sc; m.roughness = rough; m.metallic = metal; _sm[k] = m
	return _sm[k]
static var _unit_box: BoxMesh
## 方塊構件；solid 時加入碰撞，bot 為底面高度（高架橋下方可以通過）
func box(c: Vector3, sz: Vector3, mt: Material, solid := true, under := false) -> void:
	if not _unit_box: _unit_box = BoxMesh.new()
	var m := MeshInstance3D.new(); m.mesh = _unit_box; m.material_override = mt; m.position = c; m.scale = sz; m.set_meta("put", 1); add_child(m)
	if solid: boxes.append([c.x - sz.x / 2, c.x + sz.x / 2, c.z - sz.z / 2, c.z + sz.z / 2, c.y + sz.y / 2, c.y - sz.y / 2 if under else c.y - sz.y / 2 - 30])
## 高架道路：橋面可以站上去，也可以從下方穿過；中間有一段被炸斷
func _overpass(C: float, sg: int) -> void:
	var x := sg * C; var con := _smat("concrete", Color(.78, .77, .74), .09); var asp := _smat("asphalt", Color(.6, .6, .62), .07); var gap := rng.randi_range(4, 7)
	for i in 12:
		var z := -150.0 + i * 25 + 12.5
		if i == gap: box(Vector3(x + 3, .9, z - 5), Vector3(11, 1.6, 9), con); box(Vector3(x - 5, .7, z + 6), Vector3(8, 1.3, 7), con); continue
		box(Vector3(x, 13, z), Vector3(17, 1.5, 25), con, true, true); box(Vector3(x, 13.8, z), Vector3(15.6, .12, 25), asp, false)
		for s: float in [-1.0, 1.0]: box(Vector3(x + s * 8.2, 14.6, z), Vector3(.6, 1.8, 25), con, false)
		box(Vector3(x, 6.2, z - 12.5), Vector3(3.2, 12.4, 2.2), con); box(Vector3(x, 11.8, z - 12.5), Vector3(14, 1.4, 2.6), con, false)
## 貨櫃場
func _yard(c: Vector3) -> void:
	var cols := [Color(.45, .3, .22), Color(.3, .36, .4), Color(.42, .43, .38), Color(.55, .5, .4), Color(.26, .3, .27)]
	for i in 11:
		for t in 12:
			var x := c.x + rng.randf_range(-27, 27); var z := c.z + rng.randf_range(-27, 27)
			if Vector2(x, z).length() > R - 14 or not _free(x, z, 7): continue
			var tr := rng.randf() < .5; var sz := Vector3(12.2, 4.4, 4.2) if tr else Vector3(4.2, 4.4, 12.2); var y := hy(x, z)
			for k in (1 if rng.randf() < .5 else 2 if rng.randf() < .7 else 3): box(Vector3(x, y + 2.0 + k * 4.42, z), sz, _smat("corrugated", cols[rng.randi() % 5], .16, .7, .3))
			break
## 天然石拱：飛得過去的地標
func _arch(r: float) -> void:
	var a := rng.randf() * TAU; var o := Vector3(cos(a) * r, 0, sin(a) * r); var mt := Gfx.prop_mat("cliff2"); mt.set_shader_parameter("dust", 1.0 if theme == "snow" else .3); mt.set_shader_parameter("dust_col", Color(.9, .93, .97) if theme == "snow" else look.dust)
	for s: float in [-1.0, 1.0]: put("cliff2", o.x + s * 19, o.z, 1, .95, .7, "body", 1.0 if theme == "snow" else .3)
	var g := hy(o.x, o.z); var m := Gfx.prop("cliff1"); add_child(m); m.position = Vector3(o.x, g + 19, o.z - 3); m.rotation = Vector3(PI, .2, .06); m.scale = Vector3(1.5, .34, .62); m.position.y += 7; boxes.append([o.x - 21, o.x + 21, o.z - 6, o.z + 6, g + 26, g + 18])
## 戰損殘骸：燒毀的機甲、戰車與運輸機，其中幾具還在冒煙
func _wrecks(n: int) -> void:
	for i in n:
		for t in 20:
			var a := rng.randf() * TAU; var r := rng.randf_range(24, 138); var x := cos(a) * r; var z := sin(a) * r
			if not _free(x, z, 8): continue
			var y := hy(x, z); var node := Node3D.new(); add_child(node); node.position = Vector3(x, y, z); node.rotation.y = rng.randf() * TAU; var k: String = ["tank", "grunt", "raider", "heavy", "grunt"][rng.randi() % 5]
			if not Gfx.full and k in ["tank", "heavy"]: k = "grunt"  # 網頁版第一包沒有這兩個模型
			if k == "tank":
				var mt := Gfx.new_mat("prop", "tank"); mt.set_shader_parameter("burn", .85); mt.set_shader_parameter("bright", .6)
				for q: String in ["base", "gun"]: var m := Gfx.prop("tank", q, mt); node.add_child(m); m.position.y -= .5; m.rotation = Vector3(.12, 0, .1) if q == "base" else Vector3(.2, .8, .05)
				boxes.append([x - 3.4, x + 3.4, z - 3.4, z + 3.4, y + 4, y - 30])
			else:
				var mt := Gfx.new_mat("mech", k); mt.set_shader_parameter("burn", .72); mt.set_shader_parameter("emit", 0.0); var M := Gfx.meshes("mech", k)
				for q: Array in [["torso", Vector3(0, 1.6, 0), Vector3(1.35, .3, .2)], ["head", Vector3(1.5, 1.4, 4.2), Vector3(1.2, .8, .3)], ["uarm_R", Vector3(-4, .9, 1), Vector3(1.5, .4, 1)], ["farm_L", Vector3(4.6, .8, -1.5), Vector3(1.4, 1.2, .2)], ["thigh_L", Vector3(1.6, 1.0, -3.4), Vector3(1.5, .2, 1.4)], ["shin_R", Vector3(-2.2, .9, -4.6), Vector3(1.5, .9, 0)], ["gun_R", Vector3(-5.6, .7, 4), Vector3(.1, 1.1, .1)]]:
					if M.has(q[0]): var m := MeshInstance3D.new(); m.mesh = M[q[0]].mesh; m.material_override = mt; node.add_child(m); m.rotation = q[2]; m.position = q[1]
				boxes.append([x - 2.2, x + 2.2, z - 2.2, z + 2.2, y + 2.6, y - 30])
			if i < 3: fires.append(Vector3(x, y + 2, z))
			break
## 軌道甲板的多層平台
func _decks() -> void:
	var top := _smat("hangar", Color(.62, .64, .68), .06, .6, .4); var side := _smat("metal", Color(.42, .44, .48), .1, .5, .6); var trim := _smat("metal", Color(.75, .55, .2), .2, .6, .2)
	for i in 13:
		for t in 30:
			var a := rng.randf() * TAU; var r := rng.randf_range(34, 122); var x := cos(a) * r; var z := sin(a) * r; var w := rng.randf_range(13, 26); var d := rng.randf_range(13, 26)
			if not _free(x, z, maxf(w, d) * .75): continue
			var y: float = [4.0, 7.0, 7.0, 11.0][rng.randi() % 4]; box(Vector3(x, y / 2, z), Vector3(w, y, d), side); box(Vector3(x, y, z), Vector3(w + .5, .5, d + .5), top, false); box(Vector3(x, y - .8, z), Vector3(w + .3, .35, d + .3), trim, false)
			if y > 5: box(Vector3(x + w / 2 + 4, y / 4, z), Vector3(8, y / 2, d * .6), side); box(Vector3(x + w / 2 + 4, y / 2, z), Vector3(8.4, .4, d * .6 + .4), top, false)
			break
	for s: float in [-1.0, 1.0]:  # 橫越甲板的管線橋
		for i in 9: box(Vector3(-128 + i * 32, 17, s * 26), Vector3(32, 1.8, 4.2), side, true, true); box(Vector3(-128 + i * 32, 8, s * 26), Vector3(1.6, 16.4, 1.6), trim)


# ── 查詢 ──
## 地面高度（雙線性取樣高度圖）
func hy(x: float, z: float) -> float:
	if hmax == 0.0 and pits.is_empty(): return 0.0
	if absf(x) >= HS or absf(z) >= HS: return _hf(x, z) if theme != "city" else 0.0
	var u := (x + HS) / (HS * 2) * (HN - 1); var v := (z + HS) / (HS * 2) * (HN - 1); var i := mini(int(u), HN - 2); var j := mini(int(v), HN - 2); u -= i; v -= j; var a := j * HN + i
	return lerpf(lerpf(hm[a], hm[a + 1], u), lerpf(hm[a + HN], hm[a + HN + 1], u), v)
func floor_at(x: float, z: float, y: float) -> float:
	var f := hy(x, z)
	for b in boxes:
		if x > b[0] and x < b[1] and z > b[2] and z < b[3] and y >= b[4] - 1.6 and b[4] > f: f = b[4]
	return f
## 推出碰撞盒並限制在場內
func push(p: Vector3, r: float) -> Vector3:
	for b in boxes:
		if p.y >= b[4] - 1.2 or p.y + 9 < b[5]: continue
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
	if hmax == 0.0:
		if d.y < -1e-4: t = minf(t, -o.y / d.y)
	else:  # 沿射線逼近地形：離地越高跨得越大步
		var s := 0.0
		while s < t:
			var y := o.y + d.y * s
			if y > hmax and d.y >= 0: break
			var g := y - hy(o.x + d.x * s, o.z + d.z * s)
			if g < .02: t = maxf(s, 0); break
			s += maxf(.8, g * .62)
	var ix := 1.0 / d.x if absf(d.x) > 1e-6 else 1e9; var iz := 1.0 / d.z if absf(d.z) > 1e-6 else 1e9; var iy := 1.0 / d.y if absf(d.y) > 1e-6 else 1e9
	for b in boxes:
		var x0: float = (b[0] - o.x) * ix; var x1: float = (b[1] - o.x) * ix; var z0: float = (b[2] - o.z) * iz; var z1: float = (b[3] - o.z) * iz; var y0: float = (b[5] - o.y) * iy; var y1: float = (b[4] - o.y) * iy
		var a := maxf(maxf(minf(x0, x1), minf(z0, z1)), minf(y0, y1)); var e := minf(minf(maxf(x0, x1), maxf(z0, z1)), maxf(y0, y1))
		if e >= maxf(a, 0) and a < t and a > 0: t = a
	return maxf(t, 0)
func sees(a: Vector3, b: Vector3) -> bool: var d := b - a; var L := d.length(); return ray(a, d / maxf(L, .01), L) >= L - .5
func inside(p: Vector3) -> bool:
	if p.y <= hy(p.x, p.z): return true
	for b in boxes:
		if p.y < b[4] and p.y > b[5] and p.x > b[0] and p.x < b[1] and p.z > b[2] and p.z < b[3]: return true
	return false
func spot(r0: float, r1: float, pad: float, c := Vector3.ZERO) -> Vector3:
	var best := Vector3(c.x, 0, c.z)
	for i in 80:
		var a := randf() * TAU; var r := randf_range(r0, r1); var x := c.x + cos(a) * r; var z := c.z + sin(a) * r
		if Vector2(x, z).length() > R - 12: continue
		best = Vector3(x, hy(x, z), z)
		if _free(x, z, pad): return best
	return best
