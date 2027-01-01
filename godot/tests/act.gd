extends "res://tests/skills.gd"
## 動作特效實景：借用技能測試的佈置。技能欄填 dash、rush、fly、melee、gun、shoulder、break
const K := {"dash": [[0.0, .1]], "rush": [[0.0, 3.0]], "fly": [[0.0, 3.0]], "melee": [[0.0, 3.0]], "gun": [[0.0, 3.0]], "shoulder": [[0.0, .12]], "break": [[0.0, 3.0]]}
func _process(_dt: float) -> void:
	if busy: return
	var a := Z.duplicate(); var F := B.foes(0); var p := B.player; var k := A[1]; var P := [Vector3(1, 0, 13 if k == "melee" else 36), Vector3(-17, 0, 54), Vector3(20, 0, 60), Vector3(-4, 0, 76)]
	if t0 < 0 and B.t > 5.5 and F.size() >= 4:
		t0 = B.t; p.position = Vector3(0, 0, -20); p.position.y = B.arena.floor_at(0, -20, 90) + (22 if k == "fly" else 0); p.yaw = 0; B.cy = 0; B.cp = .02; B.cam_pos = p.position + Vector3(0, 9, 0); B.lock = F[0]
		for i in 4: F[i].position = P[i] + p.position; F[i].position.y = B.arena.floor_at(F[i].position.x, F[i].position.z, 90); F[i].max_hp = 6000 if k == "break" else 1e6; F[i].hp = F[i].max_hp
	if t0 >= 0:
		p.energy = 100; p.hp = p.max_hp; var u := B.t - t0; B.opt.autoLock = k in ["melee", "gun", "shoulder", "break"]
		if not B.opt.autoLock: B.lock = null; B.cy = 0; B.cp = .3 if k == "fly" else -.03
		match k:
			"dash": a.mx = .6; a.mz = .8; a.boost = true; a.dash = u < .03
			"rush", "fly": a.mz = 1.0; a.boost = true; a.dash = u < .03; a.rush = true
			"melee": a.left = true
			"gun", "break": a.right = true
			"shoulder": a.shoulder = u < .1
		if k == "break" and F.size() and int(u * 3) != int((u - .017) * 3): B.damage(F[0], 1500, 10, "kin", p, F[0].center(), false, true)
		for e: Unit in F: e.position.x = lerpf(e.position.x, p.position.x if e == B.lock and k == "melee" else e.position.x, .0)
	if A.size() > 5 and t0 >= 0: B.cam_yaw = float(A[5]); B.zoom = 1.15; B.zoom_t = 1.0
	B.shots = B.shots.filter(func(s: Dictionary) -> bool: return s.team == 0); B.update(1 / 60.0, a)
	if t0 >= 0 and shots.size() and B.t - t0 >= shots[0]:
		var n: float = shots.pop_front(); busy = true; B.nums = []; RenderingServer.render_loop_enabled = true
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%05.2f.png" % [A[0], n]); print("顯示記憶體 MB：貼圖 %d、網格 %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576]); RenderingServer.render_loop_enabled = false; busy = false
	if shots.is_empty() and not busy: get_tree().quit()
