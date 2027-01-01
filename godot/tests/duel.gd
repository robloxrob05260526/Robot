extends Node
## 線上對戰測試：兩個行程各跑一台，用本機網路互打。參數 host|join [sk=a,b,c] [all=系列] [lag=秒] [drop=機率] [need=局] [seed=] [theme=] [look=1 兩邊用不同的自訂外觀] [idle=1] [quit=秒] [shot=前綴:秒,秒]
var N: Net; var B: Duel; var o := {}; var tag := ""; var nextsk := 6.0; var log_t := 0.0; var gap := []; var shots := []; var pre := ""; var busy := false; var T := 0.0; var hp0 := []
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; Engine.max_fps = 60; var A := OS.get_cmdline_user_args(); tag = A[0]
	for x in A.slice(1): o[x.split("=")[0]] = x.split("=")[1]
	seed(int(o.get("seed", "1")) + (0 if tag == "host" else 100)); Sv.s = Sv.blank(); Sv.s.set.sfx = 0.0; Sv.s.set.music = 0.0; Sv.s.set.nick = "赤狼" if tag == "host" else "夜鷹"
	if o.has("all"):
		var u := 1; Sv.s.items = []
		for k in Sv.SLOTS: var l: Array = DB.parts_list.filter(func(p: Dictionary) -> bool: return p.slot == k); var m := l.filter(func(p: Dictionary) -> bool: return p.series == o.all); var p: Dictionary = m[0] if m.size() else l[-1]; Sv.s.items.append({"uid": u, "id": p.id, "lv": 0, "rar": 2, "aff": []}); Sv.s.eq[k] = u; u += 1
	if o.has("look"):
		var h := tag == "host"; var l := {"on": true, "reg": {}, "num": "77", "mcol": 0xd9dcd8, "mark": {"armR": 0, "armL": 200, "chest": 103, "back": 201, "legR": 0, "legL": 0}, "part": {"head": "samurai", "legs": "kaino"} if h else {"core": "walker", "arms": "walker"}, "add": {"back": "backblade", "ant": "whip"}, "beam": 0x7ff0c8 if h else 0xff5a3c}
		for k: String in Look.REG: l.reg[k] = Look.scheme(4 if h else 5)
		Sv.s.look = Look.clean(l)
	if o.has("sk"):
		var l := Array(o.sk.split(","))
		for i in l.size(): Sv.s.sk.own[l[i]] = 3; Sv.s.sk.load[Sv.frame_of()][i] = l[i]
	if o.has("shot"): pre = o.shot.split(":")[0]; shots = Array(o.shot.split(":")[1].split(",")).map(func(x: String) -> float: return float(x)); Gfx.quality = 2
	N = Net.new(); add_child(N); N.lag = float(o.get("lag", "0")); N.drop = float(o.get("drop", "0")); N.closed.connect(func(w: String) -> void: print(tag, " CLOSED ", w))
	N.port += int(o.get("port", "0")); var e := N.open("lan", Duel.card(), "22222") if tag == "host" else N.enter("lan", "22222", Duel.card(), "127.0.0.1")
	if e: print(tag, " ERR ", e); get_tree().quit(1); return
	await N.joined; print(tag, " joined ", N.peer.name); B = Duel.new(); add_child(B); B.setup(Duel.make({"theme": o.get("theme", "city"), "seed": 7, "fair": o.get("fair", "1") == "1", "need": int(o.get("need", "2"))}))
	B.ended.connect(func(r: Dictionary) -> void: gap.sort(); print(tag, " END ", r, " gap50=%.1f gap95=%.1f rtt=%.0fms" % [gap[gap.size() / 2], gap[int(gap.size() * .95)], N.rtt * 1000]); await get_tree().create_timer(.6).timeout; get_tree().quit()); B.banner.connect(func(t: String, s: String, _k: String) -> void: print("%s %.1f [%s/%s]" % [tag, T, t, s])); B.toast.connect(func(t: String) -> void: if not t.begins_with("等待"): print("%s %.1f <%s>" % [tag, T, t]))
func bot() -> Dictionary:
	var p := B.player; var idle: bool = o.has("idle"); var ph := 0.0 if tag == "host" else 1.7; var c := {"mx": 0.0 if idle else sin(B.t * .9 + ph), "mz": 0.0 if idle else .4, "lx": 0.0, "ly": 0.0, "boost": true, "dash": not idle and (randf() < .008 or B.threat(p) and randf() < .05), "jump": not idle and fmod(B.t + ph, 5) < .7, "right": true, "left": false, "shoulder": fmod(B.t, 3) < .1, "cast": -1, "od": p.od >= 100, "lock": false, "reload": false}
	if B.lock: var d := B.lock.position.distance_to(p.position); c.mz = 0.0 if idle else clampf((d - 34) / 20, -1, 1); c.left = d < 26 and fmod(B.t, 4) < 2; c.right = not c.left
	else: var e := B.foe; c.lx = -clampf(wrapf(atan2(e.position.x - p.position.x, e.position.z - p.position.z) - B.cy, -PI, PI), -.05, .05)
	if o.has("sk") and T > nextsk and B.state == "play": nextsk = T + 1.5; c.cast = randi() % 3
	return c
func _process(dt: float) -> void:
	if not B or busy: return
	T += dt; B.update(minf(dt, .1), bot()); gap.append(B.foe.position.distance_to(B.foe.net_pos)); log_t -= dt
	if log_t < 0: log_t = 5; print("%s %.1f r%d %s me=%d foe=%d dist=%.0f %s" % [tag, T, B.rnd, B.state, B.me.hp, B.foe.hp, B.me.position.distance_to(B.foe.position), B.objective()])
	if o.has("quit") and T > float(o.quit): print(tag, " QUIT"); B.quit()
	if shots.size() and T >= shots[0]: var n: float = shots.pop_front(); busy = true; RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s_%05.1f.png" % [pre, tag, n]); RenderingServer.render_loop_enabled = false; busy = false
