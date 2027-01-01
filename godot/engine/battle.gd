class_name Battle extends Node3D
## 一場戰鬥的完整模擬：單位、彈道、傷害、鎖定、鏡頭與任務流程

signal ended(result: Dictionary)
signal line(who: String, text: String)
signal banner(t: String, sub: String, kind: String)
signal toast(t: String)
signal buff_pick
signal skill_cast(d: Dictionary)
var cfg: Dictionary; var opt: Dictionary; var arena: Arena; var fx: Fx; var cam := Camera3D.new(); var units: Array[Unit] = []; var shots := []; var player: Mech; var ally: Mech; var reactor: Machine
var state := "intro"; var t := 0.0; var time := 0.0; var boss_busy := 0.0; var tokens := {}; var lock: Unit; var aim := Vector3.ZERO; var cy := 0.0; var cp := -.05; var cam_pos := Vector3.ZERO; var fov_kick := 0.0; var tr := 0.0; var kick := 0.0; var kick_v := 0.0; var kick_y := 0.0; var sway := Vector3.ZERO; var sway_v := Vector3.ZERO; var _pv := Vector3.ZERO; var _acc := Vector3.ZERO; var _roll := 0.0; var _cyl := 0.0; var fpv := 0.0; var cockpit: Node3D; var _lag := Vector2.ZERO; var _fpon := false
var stop := 0.0; var slow := 0.0; var slow_k := 1.0; var wave := -1; var kills := 0; var bosses := 0; var dealt := 0.0; var score := 0.0; var combo := 0; var combo_t := 0.0; var max_combo := 0; var stats := {}; var left := 0.0; var spawn_q := []; var lines := []; var end_t := 0.0; var win := false; var mid_done := false; var picks := []; var wave_wait := 0.0; var buff_wait := false
var nums := []; var hit_t := 0.0; var kill_t := 0.0; var hurt_dir := []; var hurt := 0.0; var white := 0.0; var dodge_cd := 0.0; var skills: Array; var sk: SkillRunner; var freeze := 0.0; var zoom := 1.0; var zoom_t := 0.0; var reactors_total := 0; var paused := false; var low_warn := 0.0; var intro_yaw := 0.0; var tut := 0; var ult_t: Unit; var in_skill := false; var acc := {}; var paint_shake := 1.0


func setup(c: Dictionary) -> Battle:
	cfg = c; opt = Sv.s.set; arena = Arena.new(); add_child(arena); arena.setup(cfg.theme, int(cfg.seed)); fx = Fx.new(Gfx.quality); fx.dust_col = arena.look.dust; add_child(fx); fx.relief(arena); var L: Dictionary = arena.look; fx.pm.set_shader_parameter("sun", Vector3(L.sun_c.r, L.sun_c.g, L.sun_c.b) * .95); fx.pm.set_shader_parameter("amb", Vector3(.62, .64, .68))
	add_child(cam); cam.far = 1800; cam.near = .3; cam.fov = 58; cam.make_current(); sk = SkillRunner.new(); sk.B = self; add_child(sk); skills = cfg.skills.map(func(s: Variant) -> Variant: return {"id": s.id, "lv": int(s.lv), "def": DB.skills[s.id], "cd": 0.0, "max": Sv.sk_cd(DB.skills[s.id], int(s.lv))} if s else null)
	var f: Dictionary = cfg.frame; player = Mech.new().setup(self, 0, cfg.spec, f, f.right, f.left, f.shoulder); player.player = true; player.uname = "零號"; var s := arena.spot(20, 34, 8) if cfg.obj == "defend" else arena.spot(4, 30, 8); player.position = s; player.yaw = atan2(-s.x, -s.z); add_unit(player)
	if cfg.obj == "defend":
		reactor = Machine.new().setup(self, 0, DB.enemies.reactor, 16000 + 9000 * cfg.power, 0); reactor.uname = "友軍反應爐"; reactor.position = arena.spot(0, 18, 8); _block(reactor.position); add_unit(reactor); player.yaw = atan2(s.x - reactor.position.x, s.z - reactor.position.z)
	if cfg.ally:
		var e: Dictionary = DB.enemies.a3.duplicate(true); e.merge({"id": "lia", "name": "莉雅", "right": DB.enemies.elite.right.duplicate(), "left": null, "shoulder": null, "speed": 40, "ace": false}, true); e.brain.acc = .55; e.brain.rest = 1.6
		ally = Mech.from_def(self, e, 9000 * cfg.power, .45 * cfg.power, 0); ally.position = arena.spot(8, 22, 6, s); add_unit(ally)
	cy = player.yaw; intro_yaw = cy; player.ctl.face = cy; left = cfg.time; cam_pos = player.position + Vector3(0, 9, 0)
	for w: Dictionary in cfg.waves: reactors_total += int(w.get("reactor", 0))
	var bw: bool = cfg.waves.size() and (cfg.waves[0] as Dictionary).keys().any(func(k: String) -> bool: return DB.enemies[k].get("boss", false)); Au.music("boss" if bw else L.music); Au.loop("hum" if cfg.theme == "orbit" else "wind", .12 if cfg.theme == "orbit" else .3); Au.play("drum"); say(cfg.intro, 1.2)
	if cfg.tutorial: tut = 1
	return self
func _block(p: Vector3) -> void: arena.boxes.append([p.x - 2.7, p.x + 2.7, p.z - 2.7, p.z + 2.7, p.y + 12.0, p.y - 30])
func add_unit(u: Unit) -> void: units.append(u); add_child(u); u.rotation.y = u.yaw
func say(l: Array, delay := 0.0) -> void:
	var at := t + delay
	if lines.size(): at = maxf(at, lines[-1].t + 3.6)
	for x: Dictionary in l: lines.append({"l": x, "t": at}); at += 2.2 + x.t.length() * .085


# ── 生成 ──
func spawn(id: String, n: int) -> void:
	for i in n: spawn_q.append({"id": id, "t": t + i * .35})
func _born(id: String) -> void:
	var e: Dictionary = DB.enemies[id]; var D: Dictionary = DB.diffs[int(cfg.diff)]; var k: float = 1 + wave * .17 if cfg.obj == "endless" else cfg.power; var bs: bool = e.get("boss", false); var solo: bool = bs or e.get("ace", false); var hp: float = e.hp * (.62 + k * .38 if solo else k) * (3.1 if e.get("ace", false) else 1.7 if id == "b_kain" else 1.15 if bs else 1.0) * D.hp; var dm: float = e.dmg * (.7 + .3 * k) * D.dmg; var u: Unit
	var st: Array = _stock.get(id, [])
	if st.size(): u = st.pop_back(); u.hp = hp; u.max_hp = hp; u.dmg = dm; u.visible = true
	else: u = _make(id, hp, dm)
	u.phases = int(e.get("phases", 1)); var c := reactor.position if reactor else player.position; var s := arena.spot(48, 74, 13, c) if bs else arena.spot(50, 125, 9) if e.kind == "reactor" else arena.spot(45, 125, 7) if e.kind == "turret" else arena.spot(58, 100, 6, c); u.position = s
	if e.kind == "drone": u.position.y = s.y + 34
	elif e.kind == "mech": u.position.y = s.y + (58.0 if not bs else 40.0 if e.get("fly", false) else 50.0)
	if e.kind == "reactor": _block(s)
	u.yaw = atan2(player.position.x - s.x, player.position.z - s.z); u.target = player; add_unit(u)
	if e.kind == "mech": fx.smoke(u.position, Vector3(0, 12, 0), 8, 18, 1.4, Color(.8, .8, .8), .4)
	if solo:
		banner.emit(e.name, "目標接近", "boss"); Au.play("siren"); Au.play("subdrop"); Au.music("boss")
		if e.has("quote"): say([{"who": (e.name as String).split("・")[0], "t": e.quote}], 1.4)
func _make(id: String, hp: float, dm: float) -> Unit:
	var e: Dictionary = DB.enemies[id]; return Mech.from_def(self, e, hp, dm, 1) if e.kind == "mech" else Machine.new().setup(self, 1, e, hp, dm)
## 進場前先把會出場的敵機組好、把所有特效與材質畫過一次，戰鬥中就不必臨時載入模型或編譯著色器
var _amb := 0.0; var _stock := {}; var _want := {}; var _refill := 0.0
func warm(show := true) -> void:
	var need := {}
	for w: Dictionary in cfg.waves:
		for id: String in w: need[id] = maxi(need.get(id, 0), int(w[id]))
	if cfg.obj == "endless":
		for id: String in ["drone", "grunt", "raider", "tank", "sniper", "missiler", "heavy", "elite"]: need[id] = 2
		for id: String in ["b_spider", "b_kain", "b_colossus", "b_seraph"]: need[id] = 1
	for id: String in need.keys():
		if "summon" in DB.enemies[id].get("abilities", []): need.drone = maxi(need.get("drone", 0), 3); need.grunt = maxi(need.get("grunt", 0), 1)
	var st := Node3D.new(); add_child(st); st.global_transform = cam.global_transform; var n := 0
	for id: String in need:
		_want[id] = mini(int(need[id]), 4); _stock[id] = []
		for i in _want[id]:
			var u := _make(id, 1, 1); _stock[id].append(u)
			if i == 0: st.add_child(u); u.position = Vector3((n % 7 - 3) * 9.0, -4, -46 - n / 7 * 12); u.reset_physics_interpolation(); n += 1
		if show: await get_tree().process_frame
	for k: String in ["hit0", "hit1", "hit2", "hit3", "clang0", "clang1", "clang2", "boom0", "boom1", "boom2", "boom3", "boom4", "step0", "step1", "stomp", "mech1", "mech2", "dash", "bassboom", "subdrop", "missile", "beam1", "laser1", "rifle1", "rifle2", "cannon", "rail", "slam", "thunder", "slash3", "metalhit", "metalbig", "shield", "charge", "powerup", "powerdown", "siren", "alert", "lock", "latch", "reload", "denied", "equip", "funnel", "drum", "scan", "radio", "tick"]: Au._stream(k)
	fx.warm(cam); sk.warm(st)
	if show:
		for i in 4: await get_tree().process_frame
	for id: String in _stock:
		for u: Unit in _stock[id]:
			if u.get_parent() == st: st.remove_child(u)
			u.position = Vector3.ZERO; u.rotation = Vector3.ZERO
	st.queue_free(); fx.cool()
## 用掉的敵機趁空檔一台一台補回來，下一波才不會同時組裝
func _restock(dt: float) -> void:
	_refill -= dt
	if _refill > 0 or spawn_q.size(): return
	_refill = .5
	for id: String in _want:
		if _stock[id].size() < _want[id] and not DB.enemies[id].get("boss", false) and not DB.enemies[id].get("ace", false): _stock[id].append(_make(id, 1, 1)); return
func _exit_tree() -> void:
	for l: Array in _stock.values(): for u: Unit in l: u.free()
	_stock = {}
func next_wave() -> void:
	wave += 1
	if cfg.obj == "endless":
		var n := wave + 1; var b := 2.4 + n * .75
		if n % 5 == 0: spawn(["b_spider", "b_kain", "b_colossus", "b_seraph"].slice(0, mini(4, ceili(n / 5.0))).pick_random(), 1); b *= .25
		else: Au.music(arena.look.music)
		var cost := [["drone", .5, 1], ["grunt", 1.0, 1], ["raider", 1.2, 2], ["tank", 1.1, 3], ["sniper", 1.3, 4], ["missiler", 1.6, 5], ["heavy", 2.6, 6], ["elite", 3.0, 8]]
		for g in 30:
			var o := cost.filter(func(x: Array) -> bool: return x[2] <= n and x[1] <= b + .6)
			if b <= .4 or o.is_empty() or spawn_q.size() >= 11: break
			var x: Array = o.pick_random(); spawn(x[0], 1); b -= x[1]
		banner.emit("第 %d 波" % n, "敵軍來襲", ""); Au.play("scan"); return
	if wave >= cfg.waves.size(): return
	var w: Dictionary = cfg.waves[wave]
	for id: String in w: spawn(id, int(w[id]))
	if wave > 0 and not w.keys().any(func(k: String) -> bool: return DB.enemies[k].get("boss", false)): toast.emit("敵方增援抵達"); Au.play("scan")
	if wave >= ceili(cfg.waves.size() / 2.0) and not mid_done:
		mid_done = true
		if cfg.waves.size() > 1: say(cfg.mid, 1.5)
func foes(team: int) -> Array[Unit]: return units.filter(func(u: Unit) -> bool: return u.alive and u.team != team)
## 限制同時開火的敵機數，避免被集火
func token(u: Unit) -> bool:
	for k in tokens.keys():
		if tokens[k] < t or not is_instance_valid(k) or not k.alive: tokens.erase(k)
	if u.boss or u.ace or u.team == 0 or tokens.has(u): return true
	if tokens.size() >= 3 + int(cfg.diff): return false
	tokens[u] = t + 1.5; return true
func threat(u: Unit) -> bool:
	var c := u.center()
	for s: Dictionary in shots:
		if s.team == u.team: continue
		var q: Vector3 = c - s.p; var v: Vector3 = s.v; var l := v.length(); var a := q.dot(v) / maxf(l, 1)
		if a > 0 and a < l * .4 and (q - v / l * a).length() < u.r + 2.5: return true
	return false


# ── 彈道 ──
func shoot(s: Dictionary) -> void:
	if shots.size() < 420: s.t = 0.0; s.get_or_add("sk", in_skill); shots.append(s)
func missile(o: Unit, p: Vector3, v: Vector3, dm: float, imp: float, tg: Unit, speed: float, homing: float, splash: float, delay: float) -> void: shoot({"k": "missile", "p": p, "v": v, "life": 5.5, "dmg": dm, "imp": imp, "type": "exp", "own": o, "team": o.team, "splash": splash, "col": Color(1, .63, .31), "w": 1.0, "len": 1.0, "homing": homing, "target": tg, "delay": delay, "speed": speed})
func missiles(u: Mech, w: Dictionary, mul: float) -> void:
	var list := []
	if u.player: list = foes(0).filter(func(e: Unit) -> bool: return e.center().distance_to(u.position) < 190 and absf(wrapf(atan2(e.position.x - u.position.x, e.position.z - u.position.z) - cy, -PI, PI)) < .95); list.sort_custom(func(a: Unit, b: Unit) -> bool: return a == lock or (b != lock and a.position.distance_to(u.position) < b.position.distance_to(u.position)))
	elif u.target: list = [u.target]
	for i in int(w.count): var q := u.muzzle("shoulder", i); var s := 1.0 if i % 2 else -1.0; var f := u.forward(); var v: Vector3 = Vector3(f.x * .9 + f.z * s * randf_range(.2, .8), (1.6 if w.model == "vls" else .5) + randf() * .5, f.z * .9 - f.x * s * randf_range(.2, .8)).normalized() * w.speed * randf_range(.5, .8); missile(u, q, v, w.dmg * mul, w.impact, list[i % mini(list.size(), 6 if u.player else 1)] if list.size() else null, w.speed * 1.15, w.homing * (1.6 if u.player else 1.0), w.splash, .18 + i * .035); fx.muzzle(q, v.normalized(), Color(1, .6, .3), 1.35); fx.p(q - v.normalized() * 1.5, -v.normalized() * 16, 1.6, 6, .9, Color(.8, .78, .75), Fx.WISP if i % 2 else Fx.SMOKE, false, 0, 2.6, 0, .6); fx.p(q - v.normalized(), -v.normalized(), 2.2, 3, .1, Color(1, .7, .4) * 4, Fx.MUZ, true, -1.8)
	if u.player: fov_kick += 5; shake(.35); jolt(Vector3(0, -3, 6)); rumble(.6, .9, .25); vibrate(26); Au.play("bassboom", null, .4, 1.6)
func slash_wave(u: Unit, p: Vector3, dir: Vector3, dm: float, w: Dictionary) -> void:
	var tg := melee_target() if u == player else u.target
	if tg and tg.alive: dir = (tg.center() - p).normalized()
	shoot({"k": "wave", "p": p + dir * 4, "v": dir * 120, "life": 1.1, "dmg": dm, "imp": w.impact * .5, "type": w.type, "own": u, "team": u.team, "splash": 0.0, "col": DB.hex(w.color), "w": 7.0, "len": 1.0, "hits": {}, "fxt": 0.0})
func hitscan(u: Unit, o: Vector3, dir: Vector3, w: Dictionary, mul: float) -> void:
	var L := arena.ray(o, dir, w.range); var e := o + dir * L; var big: bool = w.dmg > 4000; fx.beam(o, e, DB.hex(w.color), 1.9 if big else .5, .55 if big else .32)
	for i in 7: fx.smoke(o + dir * L * i / 7 * .5, Vector3(0, 1, 0), 1, 3, .8, Color(.8, .8, .85), .2)
	if L < w.range: fx.explode(e, 1.6 if big else .6)
	beam_hit(u, o, e, 2.0 if big else .8, w.dmg * mul, w.impact, w.type)
	if u == player: shake(.8 if big else .45)
func beam_hit(u: Unit, a: Vector3, b: Vector3, w: float, dm: float, imp: float, type: String) -> void:
	for e: Unit in foes(u.team):
		var c := e.center(); var q := Geometry3D.get_closest_point_to_segment(c, a, b); var dv := q - c
		if Vector2(dv.x, dv.z).length() < e.r + w and absf(dv.y) < e.h * .55 + w: damage(e, dm, imp, type, u, q, false, true)
func blast(p: Vector3, rad: float, dm: float, imp: float, type: String, from: Unit, team: int, skip: Unit = null) -> void:
	for e: Unit in units:
		if not e.alive or e == skip or e.team == team: continue
		var dd := maxf(0, e.center().distance_to(p) - e.r)
		if dd < rad: var k := 1 - .6 * dd / rad; damage(e, dm * k, imp * k, type, from, e.center(), false, true)
func _fly(dt: float) -> void:
	var cnt := {"bullet": 0, "beam": 0, "orb": 0, "missile": 0}; var en := [foes(0), foes(1)]
	for i in range(shots.size() - 1, -1, -1):
		if not is_instance_valid(shots[i].own): shots[i].own = null
		var s: Dictionary = shots[i]; var h := dt * (.05 if freeze > 0 and s.team == 1 else 1.0); s.t += h; s.life -= h; var p: Vector3 = s.p; var v: Vector3 = s.v; var dead: bool = s.life <= 0
		if s.k == "missile":
			var tg: Unit = s.target if is_instance_valid(s.target) else null
			if s.t < s.delay: v *= exp(-1.5 * h)
			else:
				var sp := minf(s.speed, v.length() + 130 * h); var dir := v.normalized()
				if tg and tg.alive: dir = dir.slerp((tg.center() - p).normalized(), clampf(s.homing * h * (1 + s.t * .8), 0, 1)) if dir.dot((tg.center() - p).normalized()) > -.99 else dir
				var far := tg != null and tg.alive and p.distance_to(tg.center()) > 26; var ph: float = s.get_or_add("ph", randf() * TAU)  # 群飛時互相纏繞，接近目標才收束
				if far: var up := dir.cross(Vector3.UP).normalized(); dir = (dir + (up * cos(s.t * 7 + ph) + up.cross(dir) * sin(s.t * 7 + ph)) * minf(.9, 5.0 * h)).normalized()
				v = dir * sp
				if not s.has("tr"): s.tr = fx.trail(1, Color(.86, .84, .81), .85, .035); fx.p(p, -dir, 2.4, 3.4, .1, Color(1, .7, .4) * 5, Fx.MUZ, true, -2.2)
				if s.tr: s.tr.add(p - dir, Vector3.ZERO, 1.0)
				if randf() < h * (14 if s.tr else 42): fx.smoke(p - dir, Vector3.ZERO, .8, 3.2, 1.1, Color(.82, .8, .78), .3)
			s.v = v
		if not dead:
			var n := p + v * h; var hit: Unit; var best := 2.0; var seg := n - p; var sl := seg.length_squared()
			for e: Unit in en[s.team]:
				if not e.alive: continue
				var c := e.center(); var k := clampf((c - p).dot(seg) / maxf(sl, 1e-6), 0, 1); var q := p + seg * k - c; var rr: float = e.r + s.w * .5
				if absf(q.y) < e.h * .55 + s.w * .5 and q.x * q.x + q.z * q.z < rr * rr and k < best:
					if s.k == "wave" and s.hits.has(e): continue
					hit = e; best = k
			if hit:
				var at := p + seg * best
				if s.k == "wave": s.hits[hit] = true; damage(hit, s.dmg, s.imp, s.type, s.own, at, true, true)
				elif s.team == 1 and hit.ward > 0: s.team = 0; s.v = ((s.own.center() - at).normalized() + Fx.rnd(.12)).normalized() * v.length() if is_instance_valid(s.own) else -v; s.own = hit; s.life = 1.5; s.target = null; fx.hit(at, Color(.6, .8, 1), 1); Au.play("shield", at, .5); continue
				else:
					in_skill = s.sk; damage(hit, s.dmg, s.imp, s.type, s.own, at, false, s.splash > 0); in_skill = false
					if s.splash > 0: _boom(s, at, hit)
					dead = true
			elif arena.inside(n):
				if s.k != "wave":
					dead = true
					if s.splash > 0: _boom(s, p, null)
					else:
						fx.sparks(p, 3, Color(1, .8, .5), 18, Vector3.UP); fx.dust(p, 1, .7, 3)
						if s.own == player: fx.chips(p, 1, Vector3.UP, .5, fx.dust_col * .6); if randf() < .4 and p.y - fx.gnd(p.x, p.z) < 3: fx.dirt(p, .28)
			s.p = n; p = n
		if i >= shots.size(): return  # 首領倒下時會清掉所有彈體
		if dead: shots[i] = shots[-1]; shots.pop_back(); continue
		if s.k == "wave":
			s.fxt -= dt
			if s.fxt <= 0: s.fxt = .05; fx.slash(p, atan2(v.x, v.z), PI * .5 - .3, 7, s.col, .16); fx.slash(p, atan2(v.x, v.z), .1, 6, s.col, .14)
			continue
		var kk: String = s.k; var m: MultiMesh = fx.trace[kk]; var j: int = cnt[kk]
		if j >= m.instance_count: continue
		cnt[kk] = j + 1
		if kk == "missile":
			m.set_instance_transform(j, Transform3D(Basis(Rig.arc(Vector3.UP, v)), p)); m.set_instance_color(j, Color(.72, .7, .66))
			if s.t >= s.delay: fx.p(p - v.normalized() * .8, -v.normalized(), 1.5, 1.2, .045, Color(1, .7, .38) * 5, Fx.MUZ, true, -3.0); fx.p(p - v.normalized() * 1.2, Vector3.ZERO, 3.2, 1.4, .05, Color(1, .6, .28) * 3, Fx.GLOW)
		else: m.set_instance_transform(j, Transform3D(Basis(Rig.arc(Vector3.UP, v)) * Basis.from_scale(Vector3(s.w, s.len, s.w)), p)); m.set_instance_color(j, Fx.tone(s.col) * (3.4 if kk != "orb" else 2.6))
	for k in cnt: fx.trace[k].visible_instance_count = cnt[k]
func _boom(s: Dictionary, at: Vector3, hit: Unit) -> void:
	var pl: bool = is_instance_valid(s.own) and s.own == player; fx.explode(at, clampf(s.splash / 8.0, .55, 1.6) * (1.2 if pl else 1.0)); shake(.14 if pl else .1, at); if s.splash > 7: sk.dome(at, s.splash * 1.5, .3, .06)
	Au.play("boom", at, .8 if s.splash > 7 else .5); in_skill = s.sk; blast(at, s.splash, s.dmg * .75, s.imp * .7, s.type, s.own if is_instance_valid(s.own) else null, s.team, hit); in_skill = false


# ── 傷害 ──
func damage(e: Unit, raw: float, imp: float, type: String, from: Unit, at: Vector3, mel := false, big := false) -> void:
	if not e.alive or state == "end": return
	if from and not is_instance_valid(from): from = null
	var pl := e == player; var me := from == player and from != null
	if e.inv > 0:
		if pl and player.dash_t > 0 and dodge_cd <= 0: dodge_cd = 2.2; slow = .75; add_od(9); stat("dodges"); toast.emit("極限閃避"); Au.play("subdrop", null, .6)
		return
	var g := e.guard(raw, from)
	if g <= 0: return
	var dm: float = raw * g * 100 / (100 + e.def[type]); var crit := false
	if e is Mech: dm *= e.mods.taken * (.25 if e.ward > 0 else 1.0)
	if from is Mech and randf() < from.mods.crit: crit = true; dm *= from.mods.critDmg
	if e.stag_t > 0: dm *= 1.25 if pl else 1.6
	dm *= randf_range(.95, 1.05)
	if e == ally: dm *= .4
	e.hp -= dm; e.last_hit = t; e.flash = minf(.9, e.flash + (.6 if big else .22)); fx.hit(at, Color(.62, .82, 1) if type == "eng" else Color(1, .75, .44), 1.9 if big else 1.05 if me else .8, (at - from.center()).normalized() if from else Vector3.ZERO); e.jit = minf(1.1, e.jit + (.9 if big else .3)); e.wear(from.position if from else at)
	if e is Mech and from: e.on_hit(from.position, .55 if big else .1)
	if not pl: Au.play("clang" if mel else "hit", at, 1.0 if me else .4)
	if e.stag_t <= 0 and e.stag_max < 1e8:
		e.stag += imp * g; e.stag_hold = 1.6
		if e.stag >= e.stag_max:
			stagger(e, 1.1 if pl else 3.2 if e.boss else 2.6)
			if me:
				stat("staggers"); add_od(8); toast.emit("敵機失衡！傷害提升")
				if e.boss: slow = maxf(slow, .5); shake(.6)
	if me:
		if (big or crit or dm > e.max_hp * .1) and not mel and t - _stop_at > .3: _stop_at = t; stop = maxf(stop, .055 if big else .03); fov_kick -= 1.5
		dealt += dm; hit_t = .12; add_od(minf(5, dm / 2600) if in_skill else dm / 900 * 1.1); combo += 1; combo_t = 3; max_combo = maxi(max_combo, combo)
		if opt.numbers:
			var l := nums.filter(func(n: Dictionary) -> bool: return n.t < .14 and not n.big and not big and not crit and (n.p as Vector3).distance_to(at) < 5)
			if l.size(): l[0].n += dm; l[0].t = minf(l[0].t, .05)
			elif nums.size() < 36: nums.append({"p": at + Fx.rnd(.8), "n": dm, "t": 0.0, "c": Color(1, .81, .25) if crit else Color(1, .6, .29) if e.stag_t > 0 else Color.WHITE, "big": big or crit})
	if pl:
		if mel: e.inv = maxf(e.inv, .35)
		hurt = minf(1, hurt + .12 + dm / e.max_hp * 5); shake(clampf(dm / e.max_hp * 9, .08, .8)); add_od(dm / e.max_hp * 55); vibrate(45 if big else 14); Au.play("clang", null, .5)
		if from: hurt_dir.append({"a": atan2(from.position.x - e.position.x, from.position.z - e.position.z), "t": 0.0})
		if hurt_dir.size() > 6: hurt_dir.pop_front()
	if e.hp <= 0: e.hp = 0; _kill(e, from)
var _stop_at := -1.0; var breaks := 0
## 部位被打斷：短暫定格、鏡頭衝擊與提示
func part_broken(e: Mech, k: String) -> void:
	breaks += 1; stat("breaks"); toast.emit("部位破壞　" + Mech.PART[k]); stop = maxf(stop, .11); shake(.45, e.position); fov_kick -= 5; score += 40; add_od(5); rumble(.6, .9, .16)
func stagger(e: Unit, s: float) -> void: e.stag = e.stag_max; e.stag_t = s; e.on_stagger(); Au.play("metalbig", e.position); fx.sparks(e.center(), 16, Color(1, .8, .4), 30); fx.smoke(e.center(), Vector3(0, 4, 0), 5, 10, .8, Color(.3, .3, .3), .4)
func stun(e: Unit, k: float, s: float) -> void:
	if e.stag_max > 1e8: return
	e.stag = minf(e.stag_max, e.stag + e.stag_max * k)
	if e.stag >= e.stag_max and e.stag_t <= 0: stagger(e, s)
func _kill(e: Unit, from: Unit) -> void:
	e.die()
	if from == player and e.team == 1 and not e.boss: stop = maxf(stop, .08); fov_kick -= 4; rumble(.8, .9, .2)
	if e == player: finish(false); return
	if e.team == 0:
		if e == reactor: toast.emit("反應爐被摧毀"); finish(false)
		else: toast.emit("莉雅的機體脫離戰場")
		return
	kills += 1; bosses += 1 if e.boss else 0; kill_t = .35 if from == player or from == null else kill_t; score += roundf(e.score * (1 + combo * .004) * (1 + cfg.diff * .5)); add_od(40 if e.boss else 6)
	if player.alive and player.mods.heal > 0: player.hp = minf(player.max_hp, player.hp + player.max_hp * player.mods.heal)
	if not e.boss and randf() < (.75 if e.score > 200 else .28 if e.score > 100 else .1): _pick(e.center(), .16 if e.score > 200 else .1)
	if e.boss or e.ace:
		slow = 1.6; white = .3; shake(1); shots.clear()
		if cfg.obj in ["boss", "duel"]:
			for u: Unit in units:
				if u.team == 1 and u.alive and not u.objective: u.hp = 0; u.die()
	if cfg.obj == "destroy" and e.objective:
		var l := reactors_left(); toast.emit("反應爐已摧毀，剩餘 %d 座" % l if l else "所有反應爐已摧毀")
		if l: next_wave()
		else: finish(true)
func reactors_left() -> int: return units.filter(func(u: Unit) -> bool: return u.alive and u.objective and u.team == 1).size() + spawn_q.filter(func(q: Dictionary) -> bool: return q.id == "reactor").size()
func perfect_guard(u: Mech, from: Unit) -> void:
	Au.play("metalhit", u.position); fx.p(u.center() + u.forward() * 3, Vector3.ZERO, 7, 3, .14, Color(1, .86, .69) * 5, Fx.STAR); fx.sparks(u.center() + u.forward() * 3, 14, Color(.7, .85, 1), 34)
	if from and not from.boss: stagger(from, 1.8)
	elif from: from.stag += from.stag_max * .12
	if u.player: stop = maxf(stop, .09); add_od(8); toast.emit("完美格擋")
func _pick(p: Vector3, heal: float) -> void: var n := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(1.5, .9, 1.5); n.mesh = b; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.2, .32, .22); mt.emission_enabled = true; mt.emission = Color(.2, 1, .45); mt.emission_energy_multiplier = .5; n.material_override = mt; add_child(n); n.position = p; picks.append({"m": n, "t": 0.0, "heal": heal})
func stat(k: String, n := 1) -> void: stats[k] = stats.get(k, 0) + n
func add_od(n: float) -> void:
	if player.od_t > 0 or not player.alive: return
	var was := player.od; player.od = minf(100, player.od + n * player.mods.od)
	if was < 100 and player.od >= 100: Au.play("powerup"); toast.emit("覺醒就緒")
func overdrive() -> void:
	var p := player
	if p.od_t > 0:
		if p.ult <= 0 and p.od_t > .5: p.ult = 1.7; ult_t = lock; Au.play("charge", null, 1, .8); Au.play("subdrop"); banner.emit("天穹崩落", "終結技", "ult"); slow = .5; stat("ults")
		return
	if p.od < 100 or p.stag_t > 0: Au.play("denied"); return
	p.od_t = p.mods.odTime; p.inv = .8; stat("ods"); Au.play("powerup"); Au.play("bassboom"); white = .12; shake(.8); fx.wave(p.position, 30, .7); fx.dust(p.position, 14, 2, 26); blast(p.center(), 18, 600, 200, "eng", p, 0); banner.emit("覺醒", "限制解除", "ult"); vibrate(80)
func ult_tick(u: Mech, dt: float) -> void:
	var tg: Unit = ult_t if is_instance_valid(ult_t) and ult_t.alive else lock; u.aim_r = .4; u.inv = maxf(u.inv, .1); u.vel *= exp(-6 * dt)
	if tg and tg.alive: u.aim = u.aim.lerp(tg.center(), 1 - exp(-9 * dt)); u.yaw = lerp_angle(u.yaw, atan2(u.aim.x - u.position.x, u.aim.z - u.position.z), 1 - exp(-14 * dt))
	var o := u.center() + u.forward() * 4 + Vector3(0, 1.4, 0)
	if u.ult > 1.2: fx.p(o, Vector3.ZERO, (1.7 - u.ult) * 12, 1, .06, Color(1, .7, .44) * 5, Fx.FLARE); return
	var dir := (u.aim - o).normalized(); var e := o + dir * arena.ray(o, dir, 380); fx.beam(o, e, Color(1, .35, .16), 3.4, .1); fx.beam(o, e, Color(1, .88, .7), 1.6, .08); fx.sparks(e, 5, Color(1, .63, .31), 50); shake(.3)
	if randf() < dt * 20: fx.explode(e, 1.5)
	if int(t * 12) != int((t - dt) * 12): beam_hit(u, o, e, 4, (cfg.frame.power * 1.7 + 1200) * u.dmg_mul(), 160, "eng"); Au.play("beam1", null, 1, .6)
	if u.ult - dt <= 0: u.od_t = minf(u.od_t, .01)
func phase_shift(u: Unit) -> void:
	banner.emit("第 %d 階段" % (u.phase + 1), "敵機限制解除", "boss"); Au.play("siren"); Au.play("thunder"); white = .12; shake(1); slow = .7; fx.wave(u.position, 45, .9); fx.explode(u.center(), 1.6); blast(u.center(), 20, 300 * u.dmg, 60, "eng", u, 1)
	if cfg.obj == "boss" and not mid_done: mid_done = true; say(cfg.mid, .8)


# ── 手感 ──
func shake(n: float, at: Variant = null) -> void:
	if at is Vector3: n *= clampf(1 - at.distance_to(player.position) / 90, 0, 1)
	tr = minf(1, tr + n * .7 * opt.shake)
func recoil(n: float) -> void: kick_v += n * .19; kick_y += randf_range(-.4, .6) * n * .05; tr = minf(1, tr + n * .05 * opt.shake); jolt(Vector3(0, 0, -n * .9)); rumble(.0 if n < 1 else .5, minf(1, .18 + n * .3), .06)
## 鏡頭彈簧的衝量：x 右、y 上、z 向後（機體座標）
func jolt(v: Vector3) -> void: sway_v += v * opt.shake
## 手把震動
func rumble(weak: float, strong: float, s: float) -> void:
	if opt.vibrate and Input.get_connected_joypads().size(): Input.start_joy_vibration(Input.get_connected_joypads()[0], clampf(weak, 0, 1), clampf(strong, 0, 1), s)
func vibrate(ms: int) -> void:
	if opt.vibrate: Input.vibrate_handheld(ms)
func melee_target() -> Unit:
	if lock and lock.alive and lock.position.distance_to(player.position) < 60: return lock
	var b: Unit; var bd := 40.0
	for e: Unit in foes(0):
		var q := e.position.distance_to(player.position)
		if q < bd and absf(wrapf(atan2(e.position.x - player.position.x, e.position.z - player.position.z) - cy, -PI, PI)) < 1.1: bd = q; b = e
	return b


# ── 任務流程 ──
func finish(w: bool) -> void:
	if state == "end": return
	state = "end"; win = w; end_t = 0; slow = maxf(slow, 1.2); Au.quiet(); Au.music(""); shots.clear()
	if w:
		say(cfg.outro, 1.6); Au.play("victory"); banner.emit("任務完成", cfg.title, "win")
		for u: Unit in units:
			if u.team == 1 and u.alive: u.hp = 0; u.die()
	else: banner.emit("任務失敗", cfg.title, "fail"); Au.play("powerdown")
func quit() -> void: win = false; state = "end"; end_t = 99; paused = false
func result() -> Dictionary:
	var hp := maxf(0, player.hp / player.max_hp); var par := 1e9 if cfg.obj == "defend" else 210.0 if cfg.obj in ["boss", "duel"] else 240.0
	return {"win": win, "time": time, "hp": hp, "kills": kills, "bosses": bosses, "dmg": dealt, "score": int(score + (500 + hp * 1500 if win else 0.0)), "stars": 1 + (1 if hp >= .5 else 0) + (1 if time <= par else 0) if win else 0, "wave": wave + 1, "combo": max_combo, "stats": stats}
func apply_buff(id: String) -> void:
	var p := player; var m := p.mods
	match id:
		"dmg": m.dmg *= 1.18
		"rate": m.rate *= 1.15; m.reload *= 1.15
		"ap": p.max_hp *= 1.15; p.hp = minf(p.max_hp, p.hp + p.max_hp * .4)
		"regen": p.st.enCap *= 1.25; p.st.enRegen *= 1.25
		"melee": m.melee *= 1.35
		"crit": m.crit += .12
		"speed": m.speed *= 1.12
		"def": m.taken *= .86
		"od": m.od *= 1.4
		"leech": m.heal += .05
	Au.play("upgrade"); buff_wait = false; next_wave()
func _flow(dt: float) -> void:
	while lines.size() and lines[0].t <= t: var l: Dictionary = lines.pop_front().l; line.emit(l.who, l.t)
	if state == "intro":
		if t > 3.2: state = "play"; banner.emit(cfg.goal, "任務開始", "goal"); Au.play("bassboom"); next_wave()
		return
	if state == "end": return
	time += dt
	for i in range(spawn_q.size() - 1, -1, -1):
		if spawn_q[i].t <= t: _born(spawn_q.pop_at(i).id)
	var n := units.filter(func(u: Unit) -> bool: return u.team == 1 and u.alive and not u.solid).size() + spawn_q.size(); var more: bool = cfg.obj == "endless" or wave + 1 < cfg.waves.size()
	if cfg.obj == "defend":
		left = maxf(0, left - dt); wave_wait += dt
		if left <= 0: finish(true); return
		if n == 0 or (wave_wait > 24 and n < 6):
			wave_wait = 0
			if not more: wave = maxi(0, cfg.waves.size() - 3)
			next_wave()
	elif cfg.obj != "destroy":
		if n == 0:
			wave_wait += dt
			if wave_wait > 1.6 and not buff_wait:
				wave_wait = 0
				if cfg.obj == "endless" and wave >= 0 and (wave + 1) % 3 == 0: buff_wait = true; buff_pick.emit(); return
				if more:
					if cfg.obj == "endless": player.hp = minf(player.max_hp, player.hp + player.max_hp * .06)
					next_wave()
				else: finish(true)
		else: wave_wait = 0
	low_warn -= dt
	if player.hp < player.max_hp * .25 and low_warn <= 0: low_warn = 4; Au.play("alert")
func objective() -> String:
	if cfg.obj == "defend": return "堅守 %d:%02d" % [int(left) / 60, int(left) % 60]
	if cfg.obj == "destroy": return "反應爐 %d / %d" % [reactors_total - (reactors_left() if wave >= 0 else reactors_total), reactors_total]
	var n := units.filter(func(u: Unit) -> bool: return u.team == 1 and u.alive).size() + spawn_q.size()
	if cfg.obj == "endless": return "第 %d 波　敵機 %d" % [maxi(1, wave + 1), n]
	if cfg.obj in ["boss", "duel"]: return cfg.goal
	return "第 %d/%d 波　敵機 %d" % [maxi(1, wave + 1), cfg.waves.size(), n]


# ── 技能 ──
func can_cast(i: int) -> bool: var s: Variant = skills[i]; return s != null and (player.od_t > 0 or (not player.dry and player.energy >= s.def.cost))
func cast(i: int) -> void:
	var s: Variant = skills[i]; var p := player
	if s == null or state != "play" or not p.alive: return
	if s.cd > 0 or p.stag_t > 0 or p.ult > 0 or p.hold > .05: Au.play("denied", null, .6); return
	if not can_cast(i): Au.play("denied"); toast.emit("電能不足"); return
	var err := sk.cast(s.id, s.lv)
	if err != "": Au.play("denied"); toast.emit(err); return
	if p.od_t <= 0:
		p.energy -= s.def.cost; p.en_wait = .7
		if p.energy <= .5: p.energy = 0; p.dry = true
	p.melee = {}; s.cd = s.max; stat("skills"); skill_cast.emit(s.def); vibrate(30)


# ── 主迴圈 ──
func update(real: float, a: Dictionary) -> void:
	if paused: return
	var dt := minf(real, .05); stop -= real
	if stop > 0: dt *= .04
	slow = maxf(0, slow - real); slow_k = lerpf(slow_k, .28 if slow > 0 else 1.0, 1 - exp(-12 * real)); dt *= slow_k; _control(a, real); var steps := 2 if dt > .026 else 1; var h := dt / steps
	for q in steps:
		t += h; _flow(h); fx.update(h)
		for u: Unit in units:
			var hh := h * .06 if freeze > 0 and u.team == 1 else h
			if u.team == 1 or u == ally: _retarget(u)
			if u is Mech and u != player: Ai.mech(u, hh, self)
			if u.boss or (u.ace and u is Mech): Ai.boss(u, hh, self)
			u.tick(hh)
		if not units.any(func(u: Unit) -> bool: return u.alive and (u.boss or u.ace)): boss_busy = 0
		for s: Variant in skills:
			if s: s.cd = maxf(0, s.cd - h)
		freeze = 0.0 if state == "end" else maxf(0, freeze - h); in_skill = true; sk.tick(h); in_skill = false; _separate(); _fly(h); _pickups(h)
		for i in range(units.size() - 1, -1, -1):
			var u := units[i]
			if u.gone and u != player:
				if u == lock: lock = null
				units.remove_at(i); u.queue_free()
				for x: Unit in units:
					if x.target == u: x.target = player
	_restock(real); _amb -= real
	if _amb <= 0:  # 戰場殘骸持續冒煙
		_amb = .45
		for q: Vector3 in arena.fires: if q.distance_to(cam_pos) < 130: fx.p(q, Vector3(randf_range(1, 3), randf_range(5, 8), randf_range(-.6, .6)), 2.2, 11, randf_range(3.2, 4.4), Color(.11, .105, .1), Fx.WISP, false, 0, .3, 0, .6); fx.p(q - Vector3(0, .8, 0), Vector3.UP * .4, 2.6, 2.2, 1.0, Color(1, .88, .78), Fx.FLAME, false, -1.8)
	dodge_cd -= dt; combo_t -= dt; hit_t -= real; kill_t -= real; hurt = lerpf(hurt, (.3 + .12 * sin(t * 6)) if player.alive and player.hp < player.max_hp * .25 else 0.0, 1 - exp(-4 * real)); white = lerpf(white, 0, 1 - exp(-5 * real))
	if combo_t <= 0: combo = 0
	for n: Dictionary in nums: n.t += real
	nums = nums.filter(func(n: Dictionary) -> bool: return n.t < .85)
	for x: Dictionary in hurt_dir: x.t += real
	hurt_dir = hurt_dir.filter(func(x: Dictionary) -> bool: return x.t < 1); _camera(real); Au.ear = cam.global_position
	if cfg.theme == "snow" and randf() < real * 60: fx.p(cam_pos + Vector3(randf_range(-40, 40), randf_range(5, 25), randf_range(-40, 40)), Vector3(-6, -7, 3), .22, .22, 3.5, Color(.95, .97, 1), Fx.GLOW, false, 0, 0, 0, .8)
	if cfg.theme == "desert" and randf() < real * 5: var q := player.position + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)); q.y = arena.hy(q.x, q.z) + 1.5; fx.smoke(q, Vector3(9, .5, 3), 6, 14, 3, arena.look.dust, .1)
	if state != "end": Au.loop("thruster", clampf(.12 + player.vel.length() * .0035, 0, .42) if player.rig.pose.boost > 0 or not player.grounded else .03, .75 + player.vel.length() * .007); var tn := clampf(absf(wrapf(player.ctl.face - player.yaw, -PI, PI)) * 3.0, 0, 1); _srv = lerpf(_srv, maxf(tn, .35 if player.rig._turn else 0.0), 1 - exp(-10 * real)); Au.loop("servo", _srv * .16, .8 + _srv * .5); Au.loop("skid", player.skid * .4 * clampf(player.vel.length() / 45, 0, 1), .8 + player.vel.length() * .006)
	else:
		end_t += real
		if end_t > (4.2 if win else 3.2) + (cfg.outro.size() * 2.2 if win else 0.0): state = "done"; ended.emit(result())


func _retarget(u: Unit) -> void:
	if u == ally:
		if not u.target or not u.target.alive or u.target.team == u.team or randf() < .004: var l := foes(0); l.sort_custom(func(a: Unit, b: Unit) -> bool: return a.position.distance_squared_to(u.position) < b.position.distance_squared_to(u.position)); u.target = l[0] if l.size() else null
		return
	if not u.target or not u.target.alive or randf() < .006:
		var c := [player, player]
		if reactor and reactor.alive: c.append_array([reactor, reactor, reactor])
		if ally and is_instance_valid(ally) and ally.alive: c.append(ally)
		u.target = c.pick_random() if not u.boss else player
func _separate() -> void:
	for i in units.size():
		for j in range(i + 1, units.size()):
			var a := units[i]; var b := units[j]
			if not a.alive or not b.alive or absf(a.position.y - b.position.y) > maxf(a.h, b.h) * .8: continue
			var q := Vector3(b.position.x - a.position.x, 0, b.position.z - a.position.z); var m := (a.r + b.r) * .92; var l := q.length()
			if l < m and l > .01: q = q / l * (m - l); var ka := 0.0 if a.solid or a.boss else 1.0 if b.solid or b.boss else .5; a.position -= q * ka; b.position += q * (0.0 if b.solid or b.boss else 1 - ka)
func _pickups(dt: float) -> void:
	for i in range(picks.size() - 1, -1, -1):
		var x: Dictionary = picks[i]; x.t += dt; var m: Node3D = x.m; var q := player.center() - m.position; m.rotation.y += dt * 2
		if q.length() < 24 and x.t > .5: m.position += q.normalized() * dt * (30 + x.t * 20)
		else: m.position.y = maxf(arena.floor_at(m.position.x, m.position.z, m.position.y) + 1.2, m.position.y - 12 * dt)
		if q.length() < 4 and player.alive: player.hp = minf(player.max_hp, player.hp + player.max_hp * x.heal); Au.play("equip"); toast.emit("回收維修組件，AP 回復 %d%%" % int(x.heal * 100)); m.queue_free(); picks.remove_at(i)
		elif x.t > 25: m.queue_free(); picks.remove_at(i)


func _control(a: Dictionary, real: float) -> void:
	var p := player; var c := p.ctl; var play := state == "play" and p.alive; var fine := .55 if zoom > 1.3 else 1.0; cy = wrapf(cy - a.lx * fine, -PI, PI); cp = clampf(cp + a.ly * fine, -.75, .95); var f := Vector3(sin(cy), 0, cos(cy)); var rt := Vector3(-f.z, 0, f.x); var mv: Vector3 = rt * a.mx + f * a.mz
	c.x = mv.x if play else 0.0; c.z = mv.z if play else 0.0; c.boost = a.boost and play; c.dash = a.dash and play; c.jump = a.jump and play; c.rush = a.get("rush", false) and play; c.look = cp + .05; c.right = a.right and play; c.left = a.left and play; c.shoulder = a.shoulder and play
	# 鎖定
	var eye := cam.global_position; var fwd := -cam.global_basis.z; var L: float = cfg.frame.lock
	if lock and (not is_instance_valid(lock) or not lock.alive or lock.position.distance_to(p.position) > L * 1.25): lock = null
	var best: Unit; var bs := 1e9; var alt: Unit; var as_ := 1e9
	for e: Unit in foes(0):
		var q := e.center() - eye; var dd := q.length(); var an := fwd.angle_to(q)
		if e.position.distance_to(p.position) > L or an > .85: continue
		var s := an * 60 + dd * .1 + (0.0 if arena.sees(eye, e.center()) else 40.0)
		if s < bs: bs = s; best = e
		if e != lock and s < as_: as_ = s; alt = e
	if a.lock: lock = alt if lock else best; Au.play("lock", null, .6)
	elif opt.autoLock and not lock and best: lock = best; Au.play("lock", null, .5)
	elif opt.autoLock and lock and best and best != lock and fwd.angle_to(lock.center() - eye) > .5: lock = best
	var w: Dictionary = p.right.w if p.right else {}
	if lock:
		var tc := lock.center(); var sp: float = w.get("speed", 300) if w.get("kind") != "rail" else 1e5; aim = aim.lerp(tc + lock.vel * (tc.distance_to(p.center()) / sp), 1 - exp(-(9 + 8 * cfg.frame.lockSpd) * real))
		if absf(a.lx) + absf(a.ly) < .0004 or opt.autoLock: var q := tc - p.center() - Vector3(0, 1.5, 0); var k := 1 - exp(-(2.2 if absf(a.lx) + absf(a.ly) < .002 else .4) * real); cy = lerp_angle(cy, atan2(q.x, q.z), k); cp = lerpf(cp, clampf(atan2(q.y, Vector2(q.x, q.z).length()) - .06, -.6, .8), k)
	else: aim = eye + fwd * clampf(arena.ray(eye, fwd, 220), 30, 220)
	p.aim = aim; var m := aim - p.center(); c.face = atan2(m.x, m.z) if lock or c.right or c.left else cy; c.pitch = atan2(m.y, Vector2(m.x, m.z).length())
	if opt.autoFire and play and lock and p.position.distance_to(lock.position) < w.get("range", 200) * .9 and arena.sees(p.center(), lock.center()): c.right = true
	if a.get("view", false): opt.view = 0 if int(opt.get("view", 0)) == 1 else 1; Sv.store(); Au.play("mech1", null, .5)
	if play and a.od: overdrive()
	if play and tut > 0: _tutor(a, real)
	if play and a.cast >= 0: cast(a.cast)
	if play and a.reload and p.right: p.reload(p.right)


## 第一關的操作教學：做到了才換下一步；太久沒做到就略過，不會卡住
var _tut_t := 0.0; var _tut_ok := 0.0
func _tutor(a: Dictionary, real: float) -> void:
	_tut_t += real; var ok := false
	match tut:
		1: ok = Vector2(a.mx, a.mz).length() > .5
		2: ok = player.dash_t > 0
		3: ok = a.right and lock != null
		4: ok = a.left
		5: ok = a.shoulder
		6: ok = player.od_t > 0
	if ok: _tut_ok += real if tut in [1, 3] else 9.0
	if _tut_ok > 1.2 or _tut_t > (40.0 if tut == 6 else 14.0): tut = 0 if tut >= 6 else tut + 1; _tut_t = 0; _tut_ok = 0


var cam_yaw := 0.0; var _cyw := 0.0; var _srv := 0.0
func _camera(real: float) -> void:
	if zoom_t <= 0: cam_yaw = 0.0
	_cyw = lerpf(_cyw, cam_yaw, 1 - exp(-5 * real)); var p := player; var h := minf(real, .033); fov_kick = lerpf(fov_kick, 0, 1 - exp(-5 * real)); tr = maxf(0, tr - real * 1.5); zoom_t -= real; zoom = lerpf(zoom, zoom if zoom_t > 0 else 1.0, 1 - exp(-4 * real))
	# 後座力與慣性：都是欠阻尼彈簧，開火上揚後自己回正、加減速時鏡頭落後再追上
	kick_v += (-kick * 230 - kick_v * 21) * h; kick += kick_v * h; kick_y = lerpf(kick_y, 0, 1 - exp(-10 * real)); var la := Vector3.ZERO
	if real > .0005: la = ((p.vel - _pv) / maxf(real, .008)).limit_length(170); _pv = p.vel
	_acc = _acc.lerp(la, 1 - exp(-10 * real)); var c := cos(cy); var sn := sin(cy); var al := Vector3(-(_acc.x * c - _acc.z * sn), _acc.y, -(_acc.x * sn + _acc.z * c)); sway_v += ((Vector3(-al.x * .011, -al.y * .006, -al.z * .013) - sway) * 105 - sway_v * 13) * h; sway = (sway + sway_v * h).clamp(Vector3(-2.2, -1.6, -2.6), Vector3(2.2, 1.6, 3.2)); var rate := wrapf(cy - _cyl, -PI, PI) / maxf(real, .008); _cyl = cy
	var ls := p.vel.x * -c + p.vel.z * sn; _roll = lerpf(_roll, clampf(ls * .0011 - rate * .012, -.09, .09) * opt.shake, 1 - exp(-5 * real))
	var first: bool = int(opt.get("view", 0)) == 1 and state == "play" and p.alive and zoom < 1.1 and p.over.is_empty() and p.melee.is_empty(); fpv = move_toward(fpv, 1.0 if first else 0.0, real * 5); _fp(fpv > .5)
	var s := tr * tr; var bz: float = (.012 if p.rig.pose.boost > .3 else 0.0) * opt.shake; var nz: Vector3 = Vector3(sin(t * 61), sin(t * 53 + 2), sin(t * 47 + 4)) * (s * .9 + bz)
	if fpv > .5: _first(real, nz); return
	var yaw := cy + _cyw + kick_y; var pit := cp + kick; var dist := 14.6 + minf(4.5, p.vel.length() * .05) + p.rush_k * 2.2 + (6.0 if lock and lock.h > 16 else 0.0); var focus := p.position + Vector3(0, 9.6, 0); var side := 3.2; var ta := get_viewport().get_visible_rect().size.aspect() < 1.0; dist *= zoom; dist += sway.z
	if ta: side = 1.2; dist *= 1.35; focus.y += 1.5
	if state == "intro": var k := smoothstep(0, 3.0, t); yaw += (1 - k) * 2.5; dist = lerpf(10, dist, k); pit = lerpf(.12, pit, k); side *= k
	if state in ["end", "done"]: yaw += end_t * .22; dist += end_t * 1.4; pit = lerpf(pit, -.12, minf(1, end_t))
	var f := Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit)); var rt := Vector3(-cos(yaw), 0, sin(yaw)); cam_pos = cam_pos.lerp(focus, 1 - exp(-19 * real)); var ct := cam_pos + rt * sway.x + Vector3(0, sway.y, 0); var o := ct + rt * minf(side, maxf(0, arena.ray(ct, rt, side + 1.5) - 1.5)); var L := minf(arena.ray(o, -f, dist + 2), arena.ray(ct, -f, dist + 2)); var at := o - f * maxf(3, minf(dist, L - 1.8))
	for i in 6:
		if not arena.inside(at - f * 1.2): break
		at = at.lerp(o, .3)
	at.y = maxf(arena.hy(at.x, at.z) + 1.2, at.y); cam.global_position = at + nz; cam.look_at(at + f * 30, Vector3.UP); cam.rotate_object_local(Vector3.BACK, sin(t * 40) * s * .03 + _roll); cam.fov = 58 + minf(18, fov_kick) + minf(8, p.vel.length() * .075) + p.rush_k * 9; arena.lens.rush(clampf(p.rush_k * .38 + fov_kick * .03, 0, .7))


## 駕駛艙視角：鏡頭在機體胸口，儀表板以自己的慣性跟隨視線，隨步伐與受擊晃動
func _fp(on: bool) -> void:
	if on == _fpon: return
	_fpon = on
	if not cockpit: cockpit = Cockpit.new().setup(); cam.add_child(cockpit)
	cockpit.visible = on; player.rig.first(on)
func _first(real: float, nz: Vector3) -> void:
	var p := player; var yaw := cy + kick_y; var pit := cp + kick; var f := Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit)); var rt := Vector3(-cos(yaw), 0, sin(yaw)); var rig := p.rig; var bob: Vector3 = rig.body.position - rig.rest; var at := p.position + Vector3(0, rig.tall * .87 * p.sc, 0) + Vector3(sin(p.yaw), 0, cos(p.yaw)) * 1.3 + Vector3(0, bob.y * .75 + sway.y * .35, 0) + rt * (bob.x * .8 + sway.x * .3) - f * sway.z * .22
	if arena.inside(at + f * .9): at -= f * 1.8
	cam_pos = cam_pos.lerp(p.position + Vector3(0, 9.6, 0), 1 - exp(-14 * real)); cam.global_position = at + nz * .5; cam.look_at(at + f * 30, Vector3.UP); cam.rotate_object_local(Vector3.BACK, _roll * 1.2 + bob.x * .03); cam.fov = 66 + fov_kick * .8 + minf(6, p.vel.length() * .06)
	var a := cam.global_rotation; var d := Vector2(wrapf(a.y - _lag.x, -PI, PI), a.x - _lag.y); d = Vector2(clampf(d.x, -.09, .09), clampf(d.y, -.06, .06)); _lag = Vector2(a.y - d.x * exp(-9 * real), a.x - d.y * exp(-9 * real))
	cockpit.position = Vector3(sway.x * -.02, sway.y * .035 + sin(t * 47) * tr * tr * .02, sway.z * -.012); cockpit.rotation = Vector3(-d.y * .7 - kick * .6, -d.x * .7, -_roll * .5); cockpit.tick(self)
