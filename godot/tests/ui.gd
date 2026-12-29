extends Node
## 介面截圖：參數 輸出前綴 畫面,畫面…（可用 battle:<任務>:<秒>、draw、result、pause）
var M: Node; var A: PackedStringArray
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; A = OS.get_cmdline_user_args(); seed(4); Sv.s = Sv.blank(); var s: Dictionary = Sv.s; s.at = 1; s.set.sfx = 0.0; s.set.music = 0.0; s.credits = 148200; s.alloy = 420; s.chips = 31; s.lv = 12; s.tp = 3; s.sk.tix = 14; s.arena = 3; s.endless = 14
	for i in 5: s.clear["m%d:0" % (i + 1)] = 1 + (i + 1) % 3
	for i in 14: s.items.append(Sv.roll_item(3, 2))
	for k in ["salvo", "rail", "nuke", "vortex", "shield", "blades"]: s.sk.own[k] = 2
	s.sk.load.vanguard = ["salvo", "nuke", "vortex"]; if OS.has_environment("LOOK"): s.look = Look.clean(JSON.parse_string(OS.get_environment("LOOK")))
	s.talents = {"dmg": 4, "crit": 2}; M = load("res://main.tscn").instantiate(); add_child(M)
	for i in 5: await get_tree().process_frame
	for q in A[1].split(","): await shot(q)
	get_tree().quit()
func shot(q: String) -> void:
	var m: Menu = M.menu; var a := q.split(":"); var n := 30
	match a[0]:
		"battle", "arena":
			if a.size() > 3: M.pad.mode = a[3]
			M.start({"kind": "mission", "id": a[1], "diff": 0} if a[0] == "battle" else {"kind": "arena", "i": int(a[1])})
			while M.loading: await get_tree().process_frame
			M.pad.active = a.size() < 4 or a[3] == "touch"
			while M.battle.t < float(a[2]): await get_tree().process_frame
			n = 2
		"pause": M.pause()
		"keys": m.go("set"); m.key_page()
		"view": Sv.s.set.view = 1; await get_tree().create_timer(1.2).timeout; n = 2
		"result": M.battle.win = true; M.battle.state = "done"; M._ended(M.battle.result())
		"buff": m.visible = true; m.buff(func(_x: String) -> void: pass)
		"draw": seed(int(a[2]) if a.size() > 2 else 9); m.go("skill"); m.pull(10); n = int(float(a[1]) * 60)
		"custom":
			Custom.tab = a[1]
			if a.size() > 2:
				match a[1]:
					"paint": Custom.reg = a[2]
					"mark": Custom.pos = a[2]
					"body": Custom.slot = a[2]
					"gun": Custom.gun = a[2]
			m.go("paint")
			if a.size() > 3:
				await get_tree().process_frame; await get_tree().process_frame
				for sc: ScrollContainer in m.page.find_children("*", "ScrollContainer", true, false): sc.scroll_vertical = int(a[3])
		"photo": m.hangar.act = a[1]; m.go("photo"); n = 60
		"tap": m._draw_page()
		_:
			m.close_all()
			if a.size() > 1: m.set({"sortie": "tab", "gear": "slot", "shop": "shop_tab", "skill": "sk_tab"}[a[0]], a[1])
			m.go(a[0])
			if a.size() > 2: m.sel = int(a[2]); m.go(a[0])
	for i in n: await get_tree().process_frame
	if a[0] == "gear" and a.size() > 2:
		pass
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [A[0], q.replace(":", "-")]); RenderingServer.render_loop_enabled = false
