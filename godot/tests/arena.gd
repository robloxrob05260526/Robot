extends Node3D
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args(); var ar := Arena.new(); add_child(ar); ar.setup(a[1], 3); var cam := Camera3D.new(); add_child(cam); cam.fov = 58; cam.far = 2000
	var r := Rig.new().setup(Sv.spec(Sv.blank())); add_child(r); r.position = Vector3(0, 0, 0); r.pose.aim_r = 1
	var e := Rig.new().setup({"head": "grunt", "core": "grunt", "arms": "grunt", "legs": "grunt"}); add_child(e); e.position = Vector3(-14, 0, 40); e.rotation.y = 2.8
	for i in 30: r.update(1 / 60.0); e.update(1 / 60.0)
	cam.position = Vector3(5, 11, -19); cam.look_at(Vector3(-1, 9, 20))
	if a.size() > 2: cam.position = Vector3(90, 90, -150); cam.look_at(Vector3(0, 0, 0))
	RenderingServer.render_loop_enabled = true
	for q in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
