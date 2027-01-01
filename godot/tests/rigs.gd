extends Node3D
## 檢查用場景：排列各種機體組合與動作並截圖。godot --path . res://tests/rigs.tscn -- 輸出檔 模式
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var mode: String = a[1] if a.size() > 1 else "kits"; var e := Environment.new(); var we := WorldEnvironment.new(); we.environment = e; add_child(we); e.background_mode = Environment.BG_SKY; var sk := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); sm.set_shader_parameter("pano", load("res://assets/sky/desert.webp")); sm.set_shader_parameter("energy", .75); sk.sky_material = sm; e.ambient_light_energy = .55; e.tonemap_exposure = .9; e.sky = sk; e.tonemap_mode = Environment.TONE_MAPPER_ACES
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 35, 0); sun.light_energy = 1.25; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 80; add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(.3, .27, .23); g.material_override = gm; add_child(g)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 40; var L := []
	var kits := ["titan", "walker", "kaino", "samurai", "alien"]
	if mode == "kits":
		var rw := ["rifle", "beamrifle", "gatling", "shotgun", "plasma"]; var lw := ["blade", "smg", "shield", "katana", "greatsword"]; var sw := ["pod", "funnel", "twincannon", "vls", "laser"]
		for i in 5: L.append({"head": kits[i], "core": kits[i], "arms": kits[i], "legs": kits[i], "right": rw[i], "left": lw[i], "shoulder": sw[i]})
	elif mode == "mix":
		for i in 5: L.append({"head": kits[(i + 1) % 5], "core": kits[i], "arms": kits[(i + 2) % 5], "legs": kits[(i + 3) % 5], "right": ["bazooka", "railgun", "smg", "rifle", "beamrifle"][i], "left": ["pile", "blade", "katana", "greatsword", "blade"][i], "shoulder": ["vls", "laser", "pod", "twincannon", "funnel"][i]})
	else:
		for b in mode.split(","): L.append({"head": b, "core": b, "arms": b, "legs": b, "right": "" if b in Rig.GUNARM else "rifle", "left": {"raider": "blade", "shogun": "tachi"}.get(b, ""), "shoulder": ""})
	var n := L.size(); var rows: Array = [["idle"], ["walk", "aim"], ["boost", "melee"]] if a.size() < 3 else [a[2].split(",")]; var k := 0
	for r in rows.size():
		for i in n:
			var rig := Rig.new().setup(L[i]); add_child(rig); rig.position = Vector3((i - (n - 1) / 2.0) * 11, 0, -r * 17); rig.rotation.y = .5 if r != 1 else 2.6; var p := rig.pose; var m: String = rows[r][i % rows[r].size()]; p.aim_r = 0; p.yaw = 0
			match m:
				"walk": p.fwd = 20.0
				"aim": p.aim_r = 1; p.aim_l = 1; p.pitch = .2; p.fwd = 10
				"boost": p.fwd = 45; p.boost = 1; p.aim_r = 1
				"melee": p.melee_stage = i % 3; p.melee_t = .46
				"air": p.grounded = false; p.vy = 12; p.boost = 1; p.fwd = 20; rig.position.y = 4
				"stagger": p.stagger = 1
			for q in 40 + i * 3: rig.update(1 / 60.0)
			k += 1
	cam.position = Vector3(0, 9, 47) if rows.size() > 1 else Vector3(0, 6, 40); cam.look_at(Vector3(0, 5, -4)); cam.fov = 34 if rows.size() > 1 else 33; RenderingServer.render_loop_enabled = true
	for q in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out); get_tree().quit()
