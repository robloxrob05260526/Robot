extends Node3D
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var h := Hangar.new(); add_child(h); h.enter(); h.fit(); h.look(a[1]); h.off = Vector2(float(a[2]), 0)
	RenderingServer.render_loop_enabled = false
	for i in 90: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
