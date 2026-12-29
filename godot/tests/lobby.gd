extends Node
## 線上對戰的完整流程測試：真正的遊戲外殼，從大廳開房、加入、準備、打完到再戰。參數 host|join 截圖前綴 [mode=lan|web] [port=] [rounds=場數] [leave=秒]
var M: Main; var V: Versus; var A: PackedStringArray; var o := {}; var tag := ""; var busy := false
func say(t: String) -> void: print("%s %.1f %s" % [tag, Time.get_ticks_msec() / 1000.0, t])
func snap(n: String) -> void:
	if A[1] == "-": return
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [A[1], tag, n]); RenderingServer.render_loop_enabled = false
func until(f: Callable, s := 40.0) -> bool:
	var t := Time.get_ticks_msec() + s * 1000
	while not f.call():
		if Time.get_ticks_msec() > t: say("逾時"); await snap("timeout"); get_tree().quit(1); return false
		await get_tree().process_frame
	return true
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; Engine.max_fps = 60; A = OS.get_cmdline_user_args(); tag = A[0]
	for x in A.slice(2): o[x.split("=")[0]] = x.split("=")[1]
	Sv.s = Sv.blank(); Sv.s.set.sfx = 0.0; Sv.s.set.music = 0.0; Sv.s.set.nick = "赤狼" if tag == "host" else "夜鷹"; M = load("res://main.tscn").instantiate(); add_child(M); V = M.menu.vs; await get_tree().create_timer(.5).timeout; M.menu.tab = "versus"; M.menu.go("sortie"); await get_tree().create_timer(.4).timeout; await snap("1entry"); V.side = "enter"; V.typed = "7KM"; M.menu.go("sortie"); await snap("1enter"); V.side = "open"; V.typed = ""
	V.net = Net.new(); V.add_child(V.net); V._bind(); var md: String = o.get("mode", "lan"); V.mode = md; V.net.port += int(o.get("port", "0")); V.rule.need = 1; V._check(V.net.open(md, Duel.card(), "ABCDE") if tag == "host" else V.net.enter(md, "ABCDE", Duel.card(), "127.0.0.1")); await get_tree().process_frame
	if tag == "host": await snap("2wait")
	if not await until(func() -> bool: return V.net and V.net.on, 60): return
	for n in int(o.get("rounds", "1")):
		say("進入房間"); await get_tree().create_timer(1.0).timeout
		if n == 0: await snap("3lobby")
		V.ready_()
		if not await until(func() -> bool: return M.battle is Duel and not M.loading and M.battle.state == "play"): return
		say("開打，規則 %s" % V.rule); await get_tree().create_timer(1.2).timeout; await snap("4battle")
		if tag == "join": M.pause(); await get_tree().create_timer(.5).timeout; await snap("5pause"); M.menu.close_all(); M.resume()
		if o.has("leave") and tag == "join": M.battle.quit()
		elif tag == "host" and not o.has("leave"): M.battle.me.hp = 1.0; M.battle.me.die()
		if not await until(func() -> bool: return M.over): return
		await get_tree().create_timer(.5).timeout; say("結算 %s 房間還在=%s 戰績 %d/%d" % [M.battle.result(), V.net != null, Sv.s.stats.vw, Sv.s.stats.vl]); await snap("6result")
		if V.net == null: break
		M.menu.close_all(); M.home(); M.menu.tab = "versus"; M.menu.go("sortie")
	await get_tree().create_timer(1.0).timeout; say("完成"); get_tree().quit()
