extends Node3D
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); var ar := Arena.new(); add_child(ar); ar.setup(a[1], 3); var cam := Camera3D.new(); add_child(cam); cam.fov = 58; cam.far = 2000
	var r := Rig.new().setup(Sv.spec(Sv.blank())); add_child(r); r.position = Vector3(0, 0, 0); r.pose.aim_r = 1
	var e := Rig.new().setup({"head": "grunt", "core": "grunt", "arms": "grunt", "legs": "grunt"}); add_child(e); e.position = Vector3(-14, 0, 40); e.rotation.y = 2.8
	for i in 30: r.update(1 / 60.0); e.update(1 / 60.0)
	var V := {"wide": [Vector3(95, 70, -150), Vector3(0, 0, 0)], "low": [Vector3(5, 11, -19), Vector3(-1, 9, 20)], "mid": [Vector3(-40, 22, -70), Vector3(20, 4, 30)], "top": [Vector3(0, 260, -40), Vector3.ZERO]}; r.position.y = ar.hy(0, 0); e.position.y = ar.hy(-14, 40); RenderingServer.render_loop_enabled = true
	for k: String in (a[2] if a.size() > 2 else "wide,low").split(","):
		cam.position = V[k][0]; cam.position.y += ar.hy(cam.position.x, cam.position.z) if k != "top" else 0.0; cam.look_at(V[k][1] + Vector3(0, ar.hy(V[k][1].x, V[k][1].z), 0))
		for q in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [a[0], k])
	print("boxes %d draws %d tris %d" % [ar.boxes.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]); get_tree().quit()
