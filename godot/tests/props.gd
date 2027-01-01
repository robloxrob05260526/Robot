extends Node3D
## 道具總覽
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var ar := Arena.new(); add_child(ar); ar.theme = "desert"; ar.look = Arena.LOOK.desert; ar._light(); ar.env.fog_enabled = false; var cam := Camera3D.new(); add_child(cam); cam.fov = 40; cam.far = 3000; var i := 0
	for n in a[1].split(","):
		var m := Gfx.prop(n, "body" if Gfx.meshes("prop", n).has("body") else Gfx.meshes("prop", n).keys()[0]); var b: AABB = m.mesh.get_aabb(); var k := 10.0 / maxf(b.size.y, maxf(b.size.x, b.size.z)); m.scale = Vector3.ONE * k; m.position = Vector3((i % 6) * 12 - 30, -(i / 6) * 11, 0) - b.get_center() * k; add_child(m); i += 1
	cam.position = Vector3(0, -6, 88); cam.position.y += 14; cam.look_at(Vector3(0, -11, 0))
	for q in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(a[0]); get_tree().quit()
