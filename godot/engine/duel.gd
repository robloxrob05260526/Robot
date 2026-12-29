class_name Duel extends Battle
## 線上一對一。每一方負責自己的位置、血量與失衡；子彈、光束與近戰由開火方判定命中，
## 追蹤飛彈飛得慢，由被瞄準的一方判定，閃得掉才算閃掉。回合勝負由房主裁定

const SCALE := 1.0; const SKILL := .22; const ULT := .11; const LIMIT := 150.0; const TYPES := ["kin", "eng", "exp"]; const PLACE := ["city", "desert", "snow", "orbit"]
var net: Net; var me: Mech; var foe: Puppet; var cfg2: Dictionary; var sk2: SkillRunner; var seat := 0; var rnd := 0; var wins := [0, 0]; var need := 2; var clock := LIMIT; var over_t := 0.0; var brk := 0.0; var frozen := 0.0; var gone := ""; var speed0 := 1.0; var flipped := false; var _remote := false; var _shot := false; var _hits := []; var _ht := 0.0; var _cnt := [0, 0, 0, 0, 0]; var _was := {}; var _here := false; var _there := false; var _tip := 0.0; var _ult := false


# ── 配裝資料 ──
## 要給對手看的資料：只送出擊中的九個零件，不送整份存檔
static func card() -> Dictionary:
	var s: Dictionary = Sv.s; var eq := {}; var items := []
	for k: String in Sv.SLOTS: var i := Sv.worn(k); eq[k] = i.uid; items.append({"uid": i.uid, "id": i.id, "lv": i.lv, "rar": i.rar, "aff": i.aff})
	var f := Sv.frame_of(); var ld := {f: s.sk.load[f]}; var own := {}
	for id: Variant in s.sk.load[f]:
		if id: own[id] = s.sk.own.get(id, 1)
	return {"name": nick(), "power": Sv.frame().power, "sv": {"v": 1, "items": items, "eq": eq, "talents": s.talents, "lv": s.lv, "paint": s.paint, "custom": s.get("custom", false), "sk": {"own": own, "load": ld}}, "spec": Sv.spec()}
static func nick() -> String: return clean(str(Sv.s.set.get("nick", "")))
static func clean(t: String) -> String:
	var f: Font = load("res://assets/font/tc500.ttf"); var o := ""
	for c in t.strip_edges().left(10):
		if c.unicode_at(0) >= 32 and (f.has_char(c.unicode_at(0)) or not OS.has_feature("web")): o += c
	return o if o else "駕駛員"
## 由對方的資料重新計算數值，不採用對方宣稱的數字；fair 時兩邊的強化、天賦與等級都拉成一樣
static func build(sv_: Variant, spec_: Variant, fair: bool) -> Dictionary:
	var sv := Sv.sanitize(sv_)
	if sv.is_empty(): sv = Sv.blank()
	for i: Dictionary in sv.items:
		i.aff = i.aff.map(func(a: Array) -> Array: return [a[0], minf(a[1], DB.affix[a[0]].max * 1.4)])
		if fair: i.lv = 5; i.rar = 2; i.aff = []
	for t: Dictionary in DB.talents: sv.talents[t.id] = 0 if fair else clampi(int(sv.talents.get(t.id, 0)), 0, int(t.max))
	if fair: sv.lv = 20
	var fr: String = DB.parts[Sv.worn("core", sv).id].series; var sp := Sv.spec(sv); var look: Variant = spec_.get("look") if spec_ is Dictionary else null
	if look is Dictionary and ResourceLoader.exists("res://engine/look.gd"): sp.look = load("res://engine/look.gd").clean(look)
	return {"frame": Sv.frame(sv), "spec": sp, "skills": sv.sk.load[fr].map(func(id: Variant) -> Variant: return {"id": id, "lv": 3 if fair else sv.sk.own.get(id, 1)} if id else null)}
## rule：{theme, seed, fair, need}
static func make(rule: Dictionary) -> Dictionary:
	var th: String = str(rule.get("theme", "city")); var c := {"obj": "pvp", "theme": th if th in PLACE else "city", "seed": clampi(int(rule.get("seed", 1)), 0, 9999), "diff": 0, "power": 1.0, "waves": [], "ally": false, "tutorial": false, "time": 0.0, "intro": [], "mid": [], "outro": [], "need": clampi(int(rule.get("need", 2)), 1, 3), "fair": rule.get("fair", true) == true, "title": "線上對戰", "brief": "先取得足夠局數的一方獲勝。"}
	var mine := card(); c.merge(build(mine.sv, mine.spec, c.fair)); c.goal = "擊敗 " + clean(str(Net.cur.peer.get("name", ""))) if Net.cur else "擊敗對手"; return c


func setup(c: Dictionary) -> Battle:
	net = Net.cur; seat = 0 if net.host else 1; need = c.need; super.setup(c); cfg2 = c.duplicate(); cfg2.merge(build(net.peer.get("sv"), net.peer.get("spec"), c.fair), true); sk2 = SkillRunner.new(); sk2.B = self; add_child(sk2); net.closed.connect(_lost); Au.music(arena.look.music); player.queue_free(); units.clear(); _spawn(); state = "wait"; net.drain.call_deferred(_got); return self
func _exit_tree() -> void:
	super()
	if is_instance_valid(net): net.state = []; net.sink = Callable()
func _spot(s: int) -> Vector3:
	for r in range(56, 110, 4):
		for a in [0.0, .12, -.12, .24, -.24, .36, -.36]: var g: float = a + s * PI; var p := Vector3(sin(g), 0, cos(g)) * r; if arena._free(p.x, p.z, 6): return Vector3(p.x, arena.hy(p.x, p.z), p.z)
	return Vector3(0, arena.hy(0, 60 if s == 0 else -60), 60 if s == 0 else -60)
func _spawn() -> void:
	for u in units: u.queue_free()
	units.clear(); shots.clear(); lock = null; ult_t = null; freeze = 0.0; frozen = 0.0; _hits = []; _cnt = [0, 0, 0, 0, 0]; _was = {}
	for r: SkillRunner in [sk, sk2]:
		for a: Dictionary in r.acts:
			if a.has("stop"): a.stop.call()
		r.acts.clear()
	var f: Dictionary = cfg.frame.duplicate(true); me = Mech.new().setup(self, 0, cfg.spec, f, f.right, f.left, f.shoulder); me.player = true; me.uname = nick(); player = me; me.position = _spot(seat); me.yaw = atan2(-me.position.x, -me.position.z); me.set_meta("cnt", _cnt); add_unit(me); speed0 = me.mods.speed
	var g: Dictionary = cfg2.frame.duplicate(true); foe = Puppet.new(); foe.setup(self, 1, cfg2.spec, g, g.right, g.left, g.shoulder); foe.ace = true; foe.breakable = false; foe.uname = clean(str(net.peer.get("name", ""))); foe.position = _spot(1 - seat); foe.net_pos = foe.position; foe.yaw = atan2(-foe.position.x, -foe.position.z); foe.view = foe.yaw; foe.ctl.face = foe.yaw; foe.target = me; add_unit(foe)
	cy = me.yaw; cp = -.05; me.ctl.face = cy; aim = foe.center(); me.aim = aim; cam_pos = me.position + Vector3(0, 9, 0); _pv = Vector3.ZERO; _fpon = false
	for s: Variant in skills:
		if s: s.cd = 0.0
func _begin(n: int) -> void:
	net.patience = 9.0; rnd = n; clock = LIMIT; over_t = 0.0; brk = 0.0; _spawn(); t = 0.0; state = "intro"; net.inbox = []; banner.emit("第 %d 局" % n, "%s　對　%s" % [me.uname, foe.uname], "goal"); Au.play("drum")


# ── 事件 ──
func _got(k: String, d: Variant) -> void:
	match k:
		"ready": _there = true
		"go":
			if not net.host and (d is float): _begin(int(d))
		"hit":
			if d is Array and d.size() == 2 and d[0] is float and int(d[0]) == rnd and d[1] is Array: for h: Variant in d[1]: _take(h)
		"dealt":
			if d is Array and d.size() == 4 and d.all(func(x: Variant) -> bool: return x is float): _credit(d[0], Vector3(d[1], d[2], d[3]), Color.WHITE, true)
		"stun":
			if d is float and me.alive and state == "play": stagger(me, clampf(d, .2, 1.8))
		"cast":
			if d is Array and d.size() == 2 and d[0] is String and DB.skills.has(d[0]) and d[1] is float and state == "play" and foe.alive:
				var df: Dictionary = DB.skills[d[0]]; _flip(func() -> void: sk2.cast(d[0], clampi(int(d[1]), 1, 5))); toast.emit("對手施放「%s」" % df.name); Au.play("alert", foe.position)
		"round":
			if not net.host and d is Array and d.size() == 3: wins = [int(d[1]), int(d[2])]; _round(int(d[0]))
func _take(h: Variant) -> void:
	if not (h is Array) or h.size() != 7 or state != "play": return
	for x: Variant in h:
		if not (x is float) or not is_finite(x): return
	var f := int(h[6]); var c0: float = foe.mods.crit; foe.mods.crit = 0.0; _remote = true; damage(me, clampf(h[0], 0, 60000), clampf(h[1], 0, 2000), TYPES[clampi(int(h[2]), 0, 2)], foe, Vector3(h[3], h[4], h[5]).limit_length(400), f & 1 != 0, f & 2 != 0); _remote = false; foe.mods.crit = c0
func _lost(why: String) -> void:
	if state in ["end", "done"]: return
	gone = why; toast.emit(why); finish(true)


# ── 以對手的身分執行（播放對手的技能時用） ──
func _flip(fn: Callable) -> void:
	if flipped: fn.call(); return
	var o := [player, lock, cy, zoom, zoom_t, cam_yaw, white, stop, cfg, fov_kick, slow]; player = foe; lock = me; cy = foe.view; cfg = cfg2; flipped = true; fn.call(); flipped = false; var w := white
	player = o[0]; lock = o[1]; cy = o[2]; zoom = o[3]; zoom_t = o[4]; cam_yaw = o[5]; white = minf(.35, maxf(o[6], w)); stop = o[7]; cfg = o[8]; fov_kick = o[9]; slow = o[10]
	if freeze > 0: frozen = minf(freeze, 3.0); freeze = 0.0
func foes(team: int) -> Array[Unit]: return super.foes(1 - team if flipped else team)
func shake(n: float, at: Variant = null) -> void:
	if not flipped: super.shake(n, at); return
	player = me; super.shake(n * .8, at if at is Vector3 else foe.position); player = foe
func recoil(n: float) -> void: if not flipped: super.recoil(n)
func jolt(v: Vector3) -> void: if not flipped: super.jolt(v)
func rumble(a: float, b: float, s: float) -> void: if not flipped: super.rumble(a, b, s)
func vibrate(ms: int) -> void: if not flipped: super.vibrate(ms)
func add_od(n: float) -> void: if not flipped: super.add_od(n)
func melee_target() -> Unit: return me if flipped else super.melee_target()


# ── 傷害 ──
func shoot(s: Dictionary) -> void:
	if flipped: s.team = 1
	var mis: bool = s.k == "missile"
	if s.own == me and mis or s.own == foe and not mis: s.dmg = 0.0; s.imp = 0.0
	elif s.own == foe: s.dmg *= SKILL if flipped else SCALE
	super.shoot(s)
func _fly(dt: float) -> void: _shot = true; super._fly(dt); _shot = false
func damage(e: Unit, raw: float, imp: float, type: String, from: Unit, at: Vector3, mel := false, big := false) -> void:
	if state != "play" or raw <= 0 or not e.alive: return
	if from and not is_instance_valid(from): from = null
	if e == me:
		if _remote: super.damage(e, raw, imp, type, from, at, mel, big)
		elif _shot and from == foe:
			var was := me.hp; super.damage(e, raw, imp, type, from, at, mel, big)
			if me.hp < was: net.send("dealt", [roundf(was - me.hp), snappedf(at.x, .1), snappedf(at.y, .1), snappedf(at.z, .1)])
		return
	if e != foe or from != me: return
	if foe.inv > 0:
		if _ht <= 0: _ht = .5; nums.append({"p": at, "n": -1.0, "t": 0.0, "c": Color(.8, .9, 1), "big": false})
		return
	var dm := raw * (ULT if _ult else SKILL if in_skill else SCALE); var crit: bool = randf() < me.mods.crit
	if crit: dm *= me.mods.critDmg
	_push(dm, imp * .8, TYPES.find(type), at, (1 if mel else 0) | (2 if big else 0))
	var est: float = dm * 100 / (100 + foe.def[type]) * foe.mods.taken * (.25 if foe.ward > 0 else 1.0) * (.2 if foe.guard_on else 1.0) * (1.25 if foe.stag_t > 0 else 1.0)
	foe.flash = minf(.9, foe.flash + (.6 if big else .22)); fx.hit(at, Color(.62, .82, 1) if type == "eng" else Color(1, .75, .44), 1.9 if big else 1.05, (at - me.center()).normalized()); foe.jit = minf(1.1, foe.jit + (.9 if big else .3)); foe.on_hit(me.position, .55 if big else .1)
	if (big or crit) and not mel and t - _stop_at > .3: _stop_at = t; stop = maxf(stop, .04); fov_kick -= 1.5
	Au.play("shield" if foe.guard_on or foe.ward > 0 else "clang" if mel else "hit", at)
	_credit(est, at, Color(1, .81, .25) if crit else Color(1, .6, .29) if foe.stag_t > 0 else Color.WHITE, big or crit)
func _push(dm: float, imp: float, ty: int, at: Vector3, f: int) -> void:
	for h: Array in _hits:
		if h[2] == ty and h[6] == f: h[0] += dm; h[1] += imp; return
	_hits.append([dm, imp, ty, snappedf(at.x, .1), snappedf(at.y, .1), snappedf(at.z, .1), f])
func _credit(dm: float, at: Vector3, c: Color, big: bool) -> void:
	dealt += dm; hit_t = .12; add_od(dm / foe.max_hp * 60); combo += 1; combo_t = 3; max_combo = maxi(max_combo, combo)
	if not opt.numbers: return
	var l := nums.filter(func(n: Dictionary) -> bool: return n.t < .14 and not n.big and not big and n.n > 0 and (n.p as Vector3).distance_to(at) < 5)
	if l.size(): l[0].n += dm; l[0].t = minf(l[0].t, .05)
	elif nums.size() < 36: nums.append({"p": at + Fx.rnd(.8), "n": dm, "t": 0.0, "c": c, "big": big})
func stagger_fx(e: Unit) -> void:
	super.stagger(e, .1); add_od(8); stat("staggers"); toast.emit("敵機失衡！傷害提升"); shake(.4)
func stagger(e: Unit, s: float) -> void:
	if e == me: super.stagger(e, s)
	elif not flipped: net.send("stun", snappedf(minf(s, 1.8), .01))
## 電磁脈衝之類的控制：對手的技能在我這台結算，我的技能由對手那台結算
func stun(e: Unit, k: float, s: float) -> void:
	if e == me and state == "play" and me.inv <= 0: super.stun(me, k * .75, minf(s, 1.5))
func ult_tick(u: Mech, dt: float) -> void:
	if u != foe: _ult = true; super.ult_tick(u, dt); _ult = false; return
	_flip(func() -> void: var o := ult_t; ult_t = me; super.ult_tick(foe, dt); ult_t = o)
func cast(i: int) -> void:
	var s: Variant = skills[i]; var was: float = s.cd if s else 0.0; super.cast(i)
	if s and s.cd > was: net.send("cast", [s.id, s.lv])
func _kill(e: Unit, _from: Unit) -> void:
	if e == me and me.alive: me.die(); banner.emit("機體大破", "", "fail"); white = .3; shake(1)


# ── 回合 ──
func _retarget(_u: Unit) -> void: pass
func _pickups(dt: float) -> void: _flip(func() -> void: sk2.tick(dt)); _count()
## 開火、瞬衝與近戰的累計次數，讓對手那台照次數重播
func _count() -> void:
	var a := [me.right, me.left, me.shoulder]
	for i in 3:
		if a[i]: var n: int = a[i].ammo; _cnt[i] += maxi(0, int(_was.get(i, n)) - n) if a[i].w.kind != "melee" else 0; _was[i] = n
	if me.dash_t > _was.get("d", 0.0) + .05: _cnt[3] += 1
	_was.d = me.dash_t
	if me.melee and not is_same(me.melee, _was.get("m")): _cnt[4] += 1
	_was.m = me.melee
func update(real: float, a: Dictionary) -> void:
	if not is_instance_valid(net): return
	if state == "play": slow = 0.0; stop = minf(stop, .05)
	if frozen > 0: frozen -= real; me.vel *= exp(-2.5 * real)
	me.mods.speed = speed0 * (.4 if frozen > 0 else 1.0); _ht -= real
	if net.inbox: foe.feed(net.inbox, net.age(), rnd)
	if foe.alive and foe.fl & Puppet.DEAD and state in ["play", "break"]: foe.die(); kill_t = .35; kills += 1; white = .3; shake(1)
	super.update(real, a); net.state = Puppet.pack(me, rnd, snappedf(cy, .01))
	if _hits: net.send("hit", [rnd, _hits.map(func(h: Array) -> Array: return [snappedf(h[0], .1), snappedf(h[1], .1)] + h.slice(2))]); _hits = []
func _flow(dt: float) -> void:
	match state:
		"wait":
			_tip -= dt
			if not _here: _here = true; net.send("ready", 0)
			if _there and net.host: _go(1)
			elif _tip <= 0: _tip = 1.7; toast.emit("等待對手載入戰場")
		"intro":
			if t > 3.2: state = "play"; banner.emit("開始戰鬥", "先取 %d 局" % need, "goal"); Au.play("bassboom")
		"play":
			time += dt; clock -= dt; low_warn -= dt
			if me.alive and me.hp < me.max_hp * .25 and low_warn <= 0: low_warn = 4; Au.play("alert")
			if not net.host: return
			if not me.alive or not foe.alive: over_t += dt
			if over_t > .45: _judge(-1 if me.alive == foe.alive else 0 if me.alive else 1)
			elif clock <= 0 and over_t <= 0: var x := me.hp / me.max_hp; var y := foe.hp / foe.max_hp; _judge(-1 if absf(x - y) < .01 else 0 if x > y else 1)
		"break":
			brk += dt
			if brk > 3.4 and net.host: _go(rnd + 1)
func _go(n: int) -> void: net.send("go", n); _begin(n)
func _judge(w: int) -> void:
	if w >= 0: wins[w] += 1
	net.send("round", [w] + wins); _round(w)
func _round(w: int) -> void:
	state = "break"; brk = 0.0; shots.clear()
	if wins.max() >= need or rnd >= need * 2 + 1: finish(wins[seat] > wins[1 - seat]); return
	banner.emit("平手" if w < 0 else "拿下這一局" if w == seat else "失去這一局", "目前比數 %d：%d" % [wins[seat], wins[1 - seat]], "goal" if w < 0 else "win" if w == seat else "fail"); Au.play("victory" if w == seat else "powerdown", null, .6)
func finish(w: bool) -> void:
	if state in ["end", "done"]: return
	state = "end"; win = w; end_t = 0; slow = 1.0; Au.quiet(); Au.music(""); shots.clear(); var dr: bool = wins[0] == wins[1] and gone == ""; Au.play("victory" if w else "powerdown"); banner.emit("平手" if dr else "勝利" if w else "落敗", gone if gone else "最終比數 %d：%d" % [wins[seat], wins[1 - seat]], "win" if w or dr else "fail")
func quit() -> void: win = false; gone = "你離開了對戰"; state = "end"; end_t = 99; paused = false; net.close()
func result() -> Dictionary: var r := super.result(); r.score = 0; r.stars = 0; r.wins = wins[seat]; r.loss = wins[1 - seat]; r.draw = wins[0] == wins[1] and gone == ""; r.gone = gone; r.foe = foe.uname; r.rounds = rnd; return r
func objective() -> String: return "%d：%d　剩 %s　延遲 %d 毫秒" % [wins[seat], wins[1 - seat], K.time(maxf(0, clock)), roundi(net.rtt * 1000)] if is_instance_valid(net) else ""
