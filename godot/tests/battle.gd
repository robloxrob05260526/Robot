extends Node
## 自動對戰測試。參數：輸出目錄 任務 秒數 [skill=id,...] [shots=秒,秒] [all=模型系列]
var B: Battle; var a := {}; var dir := ""; var shots := []; var tt := 0.0; var busy := false; var lim := 30.0; var sks := []; var nextsk := 4.0; var ms := 0; var fr := 0
func _ready() -> void:
	RenderingServer.render_loop_enabled = false  # 需搭配 --fixed-fps；沒有使用 GPU 粒子
	Gfx.quality = 2; Gfx.get_tree().root.mesh_lod_threshold = 2.5; var A := OS.get_cmdline_user_args(); dir = A[0]; var id := A[1]; lim = float(A[2]); var o := {}
	for x in A.slice(3): o[x.split("=")[0]] = x.split("=")[1]
	Sv.s = Sv.blank(); if OS.has_environment("LOOK"): Sv.s.look = Look.clean(JSON.parse_string(OS.get_environment("LOOK")))
	Sv.s.set.sfx = 0.0; Sv.s.set.music = 0.0; seed(int(o.get("seed", "1")))
	if o.has("all"):
		var S: String = o.all; Sv.s.items = []; var u := 1
		for k in Sv.SLOTS:
			var l: Array = DB.parts_list.filter(func(p: Dictionary) -> bool: return p.slot == k and p.series == S); var p: Dictionary = l[0] if l.size() else DB.parts_list.filter(func(q: Dictionary) -> bool: return q.slot == k)[-1]; Sv.s.items.append({"uid": u, "id": p.id, "lv": int(o.get("lv", "0")), "rar": 3, "aff": []}); Sv.s.eq[k] = u; u += 1
	if o.has("skill"):
		sks = Array(o.skill.split(","))
		for i in mini(3, sks.size()): Sv.s.sk.own[sks[i]] = 3; Sv.s.sk.load[Sv.frame_of()][i] = sks[i]
	if o.has("fit"):  # 依建議戰力準備裝備
		var pw := 1.0
		if id.begins_with("a"): pw = DB.arena[int(id.substr(1)) - 1].power * 1.1
		for m: Dictionary in DB.missions:
			if m.id == id: pw = m.power
		var n := 0
		while Sv.frame().power < Sv.rec_power(pw, 0) and n < 60:
			for it: Dictionary in Sv.s.items: it.lv = mini(10, n / 4); it.rar = mini(3, n / 12)
			n += 1
		print("%s 戰力 %d／建議 %d（強化 %d）" % [id, Sv.frame().power, Sv.rec_power(pw, 0), Sv.s.items[0].lv])
	if o.has("shots"): shots = Array(o.shots.split(",")).map(func(x: String) -> float: return float(x))
	var so := {"kind": "mission", "id": id, "diff": 0} if id.begins_with("m") else {"kind": "arena", "i": int(id.substr(1)) - 1} if id.begins_with("a") else {"kind": "endless", "theme": id}
	B = Battle.new(); add_child(B); B.setup(Sv.make_cfg(so)); B.ended.connect(func(r: Dictionary) -> void: print("END t=%.1f " % B.t, r); get_tree().quit()); B.banner.connect(func(t: String, s: String, _k: String) -> void: print("%.1f [%s/%s]" % [B.t, t, s])); B.buff_pick.connect(func() -> void: B.apply_buff("dmg"))
	if o.has("view"): Sv.s.set.view = int(o.view)
	if o.has("god"): B.player.max_hp *= 50; B.player.hp = B.player.max_hp
func bot() -> Dictionary:
	var p := B.player; var c := {"mx": sin(B.t * .9), "mz": .4, "lx": 0.0, "ly": 0.0, "boost": true, "dash": randf() < .008 or B.threat(p) and randf() < .06, "jump": fmod(B.t, 5) < .7, "right": true, "left": false, "shoulder": fmod(B.t, 3) < .1, "cast": -1, "od": p.od >= 100, "lock": false, "reload": false}
	if B.lock: var d := B.lock.position.distance_to(p.position); c.mz = clampf((d - 34) / 20, -1, 1); c.left = d < 26 and fmod(B.t, 4) < 2; c.right = not c.left
	elif B.foes(0).size(): var e: Unit = B.foes(0)[0]; c.lx = -clampf(wrapf(atan2(e.position.x - p.position.x, e.position.z - p.position.z) - B.cy, -PI, PI), -.05, .05)
	if sks.size() and B.t > nextsk and B.state == "play": nextsk = B.t + .5; c.cast = randi() % 3
	return c
func _process(dt: float) -> void:
	if busy: return
	var t0 := Time.get_ticks_usec(); B.update(dt, bot()); ms += Time.get_ticks_usec() - t0; fr += 1
	if shots.size() and B.t >= shots[0]: var n: float = shots.pop_front(); busy = true; B.paused = true; RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%05.1f.png" % [dir, n]); print("draws=%d tris=%d vram=%dMB" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576]); RenderingServer.render_loop_enabled = false; B.paused = false; busy = false
	if B.t > lim: print("OUT t=%.1f hp=%d/%d foes=%d wave=%d kills=%d dealt=%d avg=%.2fms shots=%d" % [B.t, B.player.hp, B.player.max_hp, B.foes(0).size(), B.wave, B.kills, B.dealt, ms / 1000.0 / fr, B.shots.size()]); get_tree().quit()
