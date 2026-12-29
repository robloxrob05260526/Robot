extends Node3D
## 產生介面用圖：零件縮圖 p_<id>、王牌肖像 a1–a8。godot … res://tests/shoot.tscn -- 輸出目錄 parts|aces
var out := ""; var pose_cam := Camera3D.new(); var env := Environment.new(); var vp := SubViewport.new(); var root := Node3D.new()
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); out = a[0]; Gfx.quality = 2; add_child(vp); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X; vp.add_child(root); vp.add_child(pose_cam); pose_cam.make_current()
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we); var sk := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); sm.set_shader_parameter("energy", 1.0); sk.sky_material = sm; env.sky = sk; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.adjustment_enabled = true; env.adjustment_saturation = .9
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 30, 0); sun.light_energy = 1.7; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 60; vp.add_child(sun); var rim := DirectionalLight3D.new(); rim.rotation_degrees = Vector3(-20, 205, 0); rim.light_energy = 1.1; rim.light_color = Color(.85, .92, 1); vp.add_child(rim)
	sm.set_shader_parameter("pano", load("res://assets/sky/city.webp"))
	if a[1] == "parts": await parts()
	elif a[1] == "look": await looks()
	else: await aces(sm)
	get_tree().quit()
func snap(name_: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; vp.get_texture().get_image().save_png("%s/%s.png" % [out, name_]); RenderingServer.render_loop_enabled = false
## 讓鏡頭剛好框住物件
func frame(n: Node3D, dir: Vector3, pad := 1.06) -> void:
	var b := AABB(); var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		if not m.visible: continue
		var x: AABB = m.global_transform * m.mesh.get_aabb(); b = x if first else b.merge(x); first = false
	var c := b.get_center(); var r := 0.0; pose_cam.fov = 22; pose_cam.position = c + dir.normalized() * 50; pose_cam.look_at(c)
	for i in 8: var q := pose_cam.global_transform.affine_inverse() * b.get_endpoint(i); r = maxf(r, maxf(absf(q.x), absf(q.y)))
	pose_cam.position = c + dir.normalized() * (r * pad / tan(deg_to_rad(11)) + b.size.length() * .3)
func parts() -> void:
	vp.size = Vector2i(320, 320); vp.transparent_bg = true; env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.ambient_light_energy = .55; env.tonemap_exposure = .85
	for p: Dictionary in DB.parts_list:
		for c in root.get_children(): c.free()
		var k: String = DB.KIT[p.series]; var dir := Vector3(.75, .35, 1.2); var n: Node3D
		if p.slot in ["right", "left", "shoulder"]:
			if DB.props.has(p.weapon.model): n = Gfx.prop(p.weapon.model)
			else: var W: Array = {"katana": ["samurai", "w_katana"], "greatsword": ["titan", "w_greatsword"], "tachi": ["shogun", "w_tachi"]}[p.weapon.model]; var mi := MeshInstance3D.new(); mi.mesh = Gfx.meshes("mech", W[0])[W[1]].mesh; mi.material_override = Gfx.new_mat("mech", W[0]); n = mi
			root.add_child(n); var s: Vector3 = n.mesh.get_aabb().size
			if s.y > s.x * 1.6 and s.y > s.z * 1.6: n.rotation.z = -.9; dir = Vector3(.9, .1, .5) if s.x < s.z else Vector3(.3, .1, 1)
			elif s.z > s.x: dir = Vector3(1.4, .45, .8)
		elif p.slot == "generator": n = Gfx.prop({"vanguard": "tanks", "azure": "silo", "bastion": "tanks", "yaksha": "silo", "seraph": "tanks"}[p.series]); root.add_child(n); n.rotation.y = p.id.hash() % 4 * PI / 2
		else:
			n = Rig.new().setup({"head": k, "core": k, "arms": k, "legs": k, "right": "", "left": "", "shoulder": ""}); root.add_child(n); n.update(.016)
			var keep := {"head": ["head", "torso"] if k == "kaino" else ["head"], "core": ["torso", "launcher"], "arms": ["uarm_R", "uarm_L", "farm_R", "farm_L"], "legs": ["hips", "thigh_R", "thigh_L", "shin_R", "shin_L", "foot_R", "foot_L"], "booster": ["torso", "launcher"]}[p.slot] as Array
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				var ok := false; var src: Mesh = m.mesh
				for q in keep: if Gfx.meshes("mech", k).has(q) and Gfx.meshes("mech", k)[q].mesh == src: ok = true
				if p.slot == "head" and k == "alien": ok = src == Gfx.meshes("prop", "head_seraph").body.mesh
				m.visible = ok
			if p.slot == "booster":
				dir = Vector3(-.8, .3, -1.2)
				for j in n.jets: j.visible = true; j.scale = Vector3(1, 1.2, 1)
		frame(n, dir); await snap("p_" + p.id)
## 自訂用縮圖：x_<機體>_<部位>、x_<外掛>、x_tachi
func looks() -> void:
	vp.size = Vector2i(320, 320); vp.transparent_bg = true; env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.ambient_light_energy = .55; env.tonemap_exposure = .85; var P := {"head": ["head"], "core": ["torso", "launcher"], "arms": ["uarm_R", "uarm_L", "farm_R", "farm_L"], "legs": ["hips", "thigh_R", "thigh_L", "shin_R", "shin_L", "foot_R", "foot_L"]}
	for k: String in Look.BODY:
		if k in DB.KIT.values(): continue
		for sl: String in Look.BODY[k][1]:
			for c in root.get_children(): c.free()
			var n := Rig.new().setup({"head": k, "core": k, "arms": k, "legs": k, "right": "", "left": "", "shoulder": ""}); root.add_child(n); n.update(.016)
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): m.visible = P[sl].any(func(q: String) -> bool: return Gfx.meshes("mech", k).has(q) and Gfx.meshes("mech", k)[q].mesh == m.mesh)
			frame(n, Vector3(.75, .35, 1.2)); await snap("x_%s_%s" % [k, sl])
	for k: String in Look.ADD:
		for c in root.get_children(): c.free()
		var n := Rig.new().setup({"head": "titan", "core": "titan", "arms": "titan", "legs": "titan", "right": "", "left": "", "shoulder": ""}); root.add_child(n); var old := n.find_children("*", "MeshInstance3D", true, false); n.look = Look.blank(); Look._add(n, k); n.look = {}; n.update(.016)
		for m: MeshInstance3D in old: m.visible = false
		frame(n, Vector3(-.5, .25, -1.2) if Look.ADD[k][1] == "back" else Vector3(.75, .3, 1.2)); await snap("x_" + k)
	for c in root.get_children(): c.free()
	var mi := MeshInstance3D.new(); mi.mesh = Gfx.meshes("mech", "shogun").w_tachi.mesh; mi.material_override = Gfx.new_mat("mech", "shogun"); root.add_child(mi); mi.rotation.z = -.9; frame(mi, Vector3(.9, .1, .5)); await snap("x_tachi")
func aces(sm: ShaderMaterial) -> void:
	vp.size = Vector2i(480, 360); env.background_mode = Environment.BG_SKY; env.ambient_light_energy = .5; env.tonemap_exposure = .75; sm.set_shader_parameter("energy", .7)
	var ids := []
	for x in DB.arena: ids.append([x.id, x.theme])
	for i in ids.size():
		for c in root.get_children(): c.free()
		sm.set_shader_parameter("pano", load("res://assets/sky/%s.webp" % ("city" if ids[i][1] == "orbit" else ids[i][1]))); var e: Dictionary = DB.enemies[ids[i][0]]; var m := Mech.from_def(null, e, 1000, 1, 1); root.add_child(m); m.rig.pose.aim_r = .8; m.rig.pose.yaw = -.25 if i % 2 else .3
		for q in 40: m.rig.update(1 / 60.0)
		var t := m.rig.tall * m.sc; pose_cam.fov = 26; pose_cam.position = Vector3((3.0 if i % 2 else -3.0), t * .62, t * 1.75); pose_cam.look_at(Vector3(0, t * .72, 0)); await snap("a%d" % (i + 1))
