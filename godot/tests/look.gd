extends Node3D
## 自訂外觀檢查：每台一組設定並排截圖。godot … res://tests/look.tscn -- 輸出檔 <JSON 檔>；JSON 為 [{spec 欄位…, look:{…}, yaw, pose}]
func _ready() -> void:
	RenderingServer.render_loop_enabled = false  # 需搭配 --fixed-fps；若改用 GPU 粒子要移除
	var a := OS.get_cmdline_user_args(); var L: Array = JSON.parse_string(FileAccess.get_file_as_string(a[1])); var h := Hangar.new(); add_child(h); if h.rig: h.rig.queue_free()
	h.set_process(false); h.enter(); var n := L.size(); var w := 8.4
	for c in h.get_children(): if c is MeshInstance3D and c.mesh is CylinderMesh: c.visible = false
	for i in n:
		var s: Dictionary = L[i]; var b: String = s.get("body", "titan"); var sp := {"head": b, "core": b, "arms": b, "legs": b, "right": "rifle", "left": "blade", "shoulder": "pod"}; sp.merge(s, true); sp.look = Look.clean(s.get("look")); for k in Look.PARTS + Look.GUNS: if sp.look.part.has(k): sp[k] = sp.look.part[k]
		var r := Rig.new().setup(sp); h.add_child(r); r.position.x = (i - (n - 1) / 2.0) * w; r.rotation.y = s.get("yaw", .5); r.pose.aim_r = s.get("aim", .25); r.pose.fwd = s.get("fwd", 0.0); r.pose.boost = s.get("boost", 0.0)
		for q in 60: r.update(1 / 60.0)
	h.cam.fov = 26; var asp := get_viewport().get_visible_rect().size.aspect(); h.cam.position = Vector3(0, 6.5, maxf(12 / tan(deg_to_rad(13)) / 2, n * w / asp / tan(deg_to_rad(13)) / 2 + 4)); h.cam.look_at(Vector3(0, 5.2, 0)); RenderingServer.render_loop_enabled = true
	for q in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
