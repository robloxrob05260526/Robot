extends Node
## 技能實景：把敵機擺在正前方後施放，連拍數張。參數：輸出前綴 技能 戰場 機型 時刻,時刻…
var B: Battle; var A: PackedStringArray; var shots: Array; var t0 := -1.0; var busy := false; const Z := {"mx": 0.0, "mz": 0.0, "lx": 0.0, "ly": 0.0, "boost": false, "dash": false, "jump": false, "right": false, "left": false, "shoulder": false, "cast": -1, "od": false, "lock": false, "reload": false}
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; A = OS.get_cmdline_user_args(); shots = Array(A[4].split(",")).map(func(x: String) -> float: return float(x)); Gfx.quality = 2
	Sv.s = Sv.blank(); Sv.s.set.sfx = 0.0; Sv.s.set.music = 0.0; Sv.s.set.numbers = false; seed(5); Sv.s.items = []; var u := 1
	for k in Sv.SLOTS:
		var l: Array = DB.parts_list.filter(func(p: Dictionary) -> bool: return p.slot == k and p.series == A[3]); var p: Dictionary = l[0] if l.size() else DB.parts_list.filter(func(q: Dictionary) -> bool: return q.slot == k)[0]; Sv.s.items.append({"uid": u, "id": p.id, "lv": 0, "rar": 0, "aff": []}); Sv.s.eq[k] = u; u += 1
	var sid: String = A[1] if DB.skills.has(A[1]) else "salvo"; Sv.s.sk.own[sid] = 1; Sv.s.sk.load[Sv.frame_of()][0] = sid; var c := Sv.make_cfg({"kind": "mission", "id": {"city": "m1", "desert": "m5", "snow": "m7", "orbit": "m11"}[A[2]], "diff": 0}); c.obj = "annihilate"; c.waves = [{"heavy": 1, "raider": 2, "grunt": 1}]; c.tutorial = false; c.ally = false; B = Battle.new(); add_child(B); B.setup(c); B.player.hp *= .6
func _process(_dt: float) -> void:
	if busy: return
	var a := Z.duplicate(); var P := [Vector3(2, 0, 46), Vector3(-17, 0, 54), Vector3(20, 0, 60), Vector3(-4, 0, 76)]; var F := B.foes(0); var p := B.player
	if t0 < 0 and B.t > 5.5 and F.size() >= 4: t0 = B.t; p.position = Vector3(0, 0, -20); p.yaw = 0; B.cy = 0; B.cp = .02; B.cam_pos = p.position + Vector3(0, 9, 0); B.lock = F[0]; a.cast = 0; for i in 4: F[i].position = P[i] + p.position; F[i].max_hp = 1e6; F[i].hp = 1e6
	if t0 >= 0:
		p.energy = 100
		for i in mini(4, F.size()):
			if A[1] in ["storm", "napalm", "nuke", "orbital", "air", "salvo", "blades", "tempest", "chrono", "rail"]: F[i].position.x = lerpf(F[i].position.x, P[i].x, .2); F[i].position.z = lerpf(F[i].position.z, P[i].z + p.position.z, .2)
	if A.size() > 5 and t0 >= 0: B.cam_yaw = float(A[5]); B.zoom = 1.25; B.zoom_t = 1.0  # 拍劇照用的側面鏡頭
	B.shots = B.shots.filter(func(s: Dictionary) -> bool: return s.team == 0); B.update(1 / 60.0, a)
	if t0 >= 0 and shots.size() and B.t - t0 >= shots[0]:
		var n: float = shots.pop_front(); busy = true; B.nums = []; RenderingServer.render_loop_enabled = true
		for i in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%05.2f.png" % [A[0], n]); RenderingServer.render_loop_enabled = false; busy = false
	if shots.is_empty() and not busy: get_tree().quit()
