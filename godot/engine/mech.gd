class_name Mech extends Unit
## 人型機：移動、瞬衝、跳躍、武器、近戰連段、覺醒。玩家與 AI 都只透過 ctl 操作

var rig: Rig; var st: Dictionary; var mods: Dictionary; var sc := 1.0
var ctl := {"x": 0.0, "z": 0.0, "boost": false, "dash": false, "jump": false, "right": false, "left": false, "shoulder": false, "face": 0.0, "pitch": 0.0, "rush": false, "look": 0.0}
var right: Dictionary; var left: Dictionary; var shoulder: Dictionary; var energy := 100.0; var en_wait := 0.0; var dry := false; var grounded := true; var dash_t := 0.0; var dash_cd := 0.0; var dash_d := Vector3.ZERO; var jump_t := 0.0
var melee := {}; var melee_wait := 0.0; var guard_on := false; var guard_t := 0.0; var aim := Vector3.ZERO; var aim_r := 0.0; var aim_l := 0.0; var od := 0.0; var skid := 0.0; var was_b := false; var stepn := 0.0; var od_t := 0.0; var ult := 0.0; var fly := false; var hover := 0.0; var player := false; var hold := 0.0; var over := {}
var rushing := false; var rush_d := Vector3.FORWARD; var rush_t := 0.0; var rush_k := 0.0; var _tl := []; var _bl: Trail; var _bx := Transform3D(); var _bt := 0; var _dash_fx := 0.0; var _snap := 0.0
var bits := []; var bit_t := 0.0; var bit_w := {}
const PLAIN := {"dmg": 1.0, "rate": 1.0, "reload": 1.0, "crit": .03, "critDmg": 1.5, "melee": 1.0, "impact": 1.0, "od": 1.0, "eng": 1.0, "taken": 1.0, "heal": 0.0, "odTime": 8.0, "speed": 1.0, "dashCost": 1.0}


static func arm(w: Variant) -> Dictionary: return {} if not w or w.is_empty() else {"w": w, "ammo": w.mag, "cd": 0.0, "rel": 0.0, "chg": 0.0, "spin": 0.0}
func setup(b: Battle, t: int, spec: Dictionary, s: Dictionary, wr: Variant, wl: Variant, ws: Variant, scale_ := 1.0) -> Mech:
	B = b; team = t; st = s; mods = (s.mods as Dictionary).duplicate(); sc = scale_; rig = Rig.new().setup(spec); rig.scale = Vector3.ONE * sc; add_child(rig); mats = rig.mats; rig.hips = true; hp = s.ap; max_hp = hp; def = {"kin": s.defK, "eng": s.defE, "exp": s.defX}; stag_max = s.stability; energy = s.enCap; right = arm(wr); left = arm(wl); shoulder = arm(ws); r = 1.9 * sc; h = 9.2 * sc
	rig.on_step = func(x: float) -> void:
		B.fx.dust(position + Vector3(cos(yaw) * x, 0, -sin(yaw) * x) * sc, 2, .7 * sc, 4); Au.play("step", position, .75 if player else minf(sc, 1.6), .55 if sc > 1.5 else 1.0)
		if player: Au.play("stomp", null, .8, randf_range(.85, 1.0)); Au.play("mech2", null, .22, randf_range(.7, .9)); B.jolt(Vector3(x * .35, -2.6, 0)); B.shake(.09); B.rumble(.12, .3, .07)
		if sc > 1.6: B.shake(.22, position)
	return self
## 由敵機資料建立
static func from_def(b: Battle, e: Dictionary, hp_: float, dm: float, t: int) -> Mech:
	var body: String = DB.BODY.get(e.id, "grunt"); var fixed := body in Rig.GUNARM; var wm := func(k: String) -> String: var w: Variant = e.get(k); return w.model if w and not fixed else ""
	var sp := {"head": body, "core": body, "arms": body, "legs": body, "right": wm.call("right"), "left": wm.call("left"), "shoulder": wm.call("shoulder")}; var spd: float = e.speed
	if body == "shogun": sp.left = "tachi"
	if body == "raider": sp.merge({"paint": {"pri": 0x7a5a44, "sec": 0x33302e, "glow": 0xffa03a}, "paint_k": .85, "sec_k": .35})
	if e.id == "b_seraph": sp.merge({"paint": {"pri": 0x34303c, "sec": 0x1c1a22, "glow": 0xc07aff}, "paint_k": .9, "sec_k": .5})
	if e.id == "a5": sp.merge({"paint": {"pri": 0x8f8f94, "sec": 0x26262a, "glow": 0x9adfff}, "paint_k": .8, "sec_k": .2})
	if e.id == "a1": sp.merge({"paint": {"pri": 0x3f6a50, "sec": 0x2a2e2c, "glow": 0x8affc0}, "paint_k": .9, "sec_k": .1})
	var m := Mech.new().setup(b, t, sp, {"ap": hp_, "defK": e.def[0], "defE": e.def[1], "defX": e.def[2], "stability": e.stag, "speed": spd * .55, "boost": spd, "dash": spd * 2.1, "dashEn": 22.0, "lift": 24.0, "enCap": 120.0, "enRegen": 34.0, "aim": 1.0, "mods": PLAIN}, e.get("right"), e.get("left"), e.get("shoulder"), e.get("scale", 1.0))
	m.d = e; m.dmg = dm; m.score = int(e.score); m.uname = e.name; m.boss = e.get("boss", false); m.ace = e.get("ace", false); m.fly = e.get("fly", false); m.hover = 9.0; return m


func muz(i := 0) -> Vector3: return rig.muzzle("right", i) if right else center()
func muzzle(slot: String, i := 0) -> Vector3: return rig.muzzle(slot, i)
func use(n: float) -> bool:
	if od_t > 0: return true
	if energy <= 0 or dry: return false
	energy -= n; en_wait = .45
	if energy <= 0:
		energy = 0; dry = true
		if player: Au.play("denied")
	return true
func sp_mul() -> float: return mods.speed * (1.22 if od_t > 0 else 1.0)
func dmg_mul() -> float: return dmg * mods.dmg * (1.35 if od_t > 0 else 1.0)
func guard(a: float, from: Unit) -> float:
	if not guard_on: return 1.0
	if guard_t < .28: B.perfect_guard(self, from); return 0.0
	Au.play("shield", position); use(a * .0035); return .2
func on_stagger() -> void:
	melee = {}; guard_on = false; rig.land(1.5)
	for a: Dictionary in [right, shoulder]:
		if a: a.chg = 0.0
	if player: Au.play("powerdown")


func tick(dt: float) -> void:
	base_tick(dt); var p := position; var c := ctl
	if spawn_t < .9: setp("dissolve", maxf(0, 1 - spawn_t * 1.3))
	if not alive:
		dead_t += dt; setp("dissolve", clampf((dead_t - .5) * .7, 0, 1.05)); vel *= exp(-3 * dt); vel.y -= 30 * dt; p += vel * dt; p.y = maxf(B.arena.floor_at(p.x, p.z, p.y), p.y); position = p; rig.pose.stagger = 1; rig.pose.boost = 0
		if randf() < dt * 9: B.fx.explode(center() + Fx.rnd(2 * sc), .45 * sc)
		rig.update(dt)
		if dead_t > 2: gone = true
		return
	var stun := stag_t > 0; var down := stun or ult > 0 or hold > 0; hold -= dt; en_wait -= dt
	if od_t > 0:
		od_t -= dt; energy = st.enCap; dry = false
		if od_t <= 0: od = 0; Au.play("powerdown", p)
	elif en_wait <= 0:
		energy = minf(st.enCap, energy + st.enRegen * (1.0 if grounded else .6 if player else .4) * dt)
		if energy > st.enCap * .35: dry = false
	# 水平移動
	var fast: bool = c.boost or (not grounded and (c.jump or vel.y > 0 or not player))  # 步行走下高台時不會突然加速
	var len := Vector2(c.x, c.z).length(); var dx: float = c.x / len if len > .05 else 0.0; var dz: float = c.z / len if len > .05 else 0.0; var want: float = 0.0 if down else minf(1, len) * (st.boost if fast else st.speed) * sp_mul() * (1.24 if player and fast else 1.0) * (.55 if guard_on else 1.0) * (.55 if right and right.chg > 0 else 1.0)
	dash_cd -= dt
	if c.dash and not down and dash_cd <= 0 and not dry and use(st.dashEn * mods.dashCost):
		dash_d = Vector3(dx, 0, dz) if len > .05 else forward() if player else -forward()
		if player and not grounded and absf(c.look) > .12 and len > .05 and dash_d.dot(Vector3(sin(B.cy), 0, cos(B.cy))) > .7: dash_d = (dash_d * cos(c.look) + Vector3(0, sin(c.look) * .8, 0)).normalized()  # 空中朝準星方向瞬衝
		dash_t = .26 if player else .24; dash_cd = .32 if player else .38; inv = maxf(inv, .26); melee = {}; Au.play("dash", p, 1.0 if player else .7); _dash_burst()
	c.dash = false
	if player: _rush(dt, Vector3(dx, 0, dz), c, down)
	if rushing: pass
	elif dash_t > 0 and player:
		dash_t -= dt; var u := 1 - clampf(dash_t / .26, 0, 1); var k: float = st.dash * sp_mul() * lerpf(1.32, .86, u * u); vel = Vector3(dash_d.x * k, lerpf(vel.y, dash_d.y * k, 1 - exp(-16 * dt)) if not grounded or dash_d.y > 0 else vel.y, dash_d.z * k)
	elif dash_t > 0: dash_t -= dt; var k: float = st.dash * sp_mul() * ((.6 + .55 * clampf(dash_t / .24, 0, 1)) if player else (.55 + .45 * clampf(dash_t / .24, 0, 1))); vel.x = dash_d.x * k; vel.z = dash_d.z * k
	elif not melee and player: _drive(dt, Vector2(dx, dz), want, c.boost)
	elif not melee: var k := 1 - exp(-(4.6 if c.boost else 8.0) * dt) if grounded else 1 - exp(-2.8 * dt); vel.x += (dx * want - vel.x) * k; vel.z += (dz * want - vel.z) * k
	# 垂直移動
	jump_t -= dt
	if c.jump and not down and not melee:
		if grounded and jump_t <= 0:
			vel.y = 15 + st.lift * (.75 if player else .35); jump_t = .3; grounded = false; B.fx.dust(p, 14 if player else 9, 1.5, 18); Au.play("dash", p, .6, .8); rig.land(.35)
			if player: B.fov_kick += 4; B.jolt(Vector3(0, -7, 0)); B.shake(.2); B.rumble(.5, .5, .14); B.fx.cone(p + Vector3(0, 2, 0), Vector3.UP, 7, .4); Au.play("bassboom", null, .3, 1.7)
		elif rushing: pass
		elif not dry and use((13 if player else 17) * dt): vel.y = lerpf(vel.y, st.lift * (1.3 if player else 1.0), 1 - exp(-(6 if player else 4) * dt))
	if fly and not stun: vel.y = lerpf(vel.y, clampf((B.arena.floor_at(p.x, p.z, p.y) + hover - p.y) * 2, -24, 24), 1 - exp(-3 * dt))
	elif rushing or (player and dash_t > 0 and not grounded): pass
	elif player: # 推進中鬆開升空鍵會緩降滑翔，放開搖桿才自由落下
		var hold_up: bool = c.jump and not dry and not down; var gl: bool = c.boost and not dry and len > .5; vel.y -= (6.0 if melee or hold_up else 20.0 if gl and vel.y < 6 else 78.0 if vel.y > 0 else 50.0) * dt
		if gl and not hold_up and vel.y < -17: vel.y = lerpf(vel.y, -17, 1 - exp(-5 * dt))
	else: vel.y -= (6.0 if melee or (c.jump and not dry and not down) else 26.0 if vel.y < 0 and c.boost and not dry else 44.0) * dt
	vel.y = maxf(vel.y, -62)
	if melee: _do_melee(dt)
	p = position + vel * dt
	if p.y > 95: p.y = 95; vel.y = minf(0, vel.y)
	p = B.arena.push(p, r); var fl := B.arena.floor_at(p.x, p.z, p.y - vel.y * dt)
	var spd := Vector2(vel.x, vel.z).length()
	if grounded and p.y > fl and vel.y <= 0 and p.y - fl < .4 + spd * dt * 1.1 and not rushing: p.y = fl  # 下坡時貼著地面走，不會一路小跳
	if p.y <= fl:
		if not grounded and vel.y < -24:
			B.fx.dust(Vector3(p.x, fl, p.z), 10, 1.7 * sc, 15); Au.play("step", p, 1.3, .75); rig.land(-vel.y * .02)
			if player: var hv := clampf(-vel.y / 40, .5, 1.5); B.shake(.2 * hv); B.jolt(Vector3(0, -9 * hv, 0)); B.rumble(.6 * hv, .5, .2); Au.play("stomp", null, 1.2 * hv, .7); var kp := lerpf(.96, .74, clampf(-vel.y / 50, 0, 1)); vel.x *= kp; vel.z *= kp; skid = maxf(skid, .6 * hv)
		p.y = fl; vel.y = 0; grounded = true
	elif p.y > fl + .35: grounded = false
	position = p
	if not stun and not melee: var df := wrapf(c.face - yaw, -PI, PI); var lim := (10.5 if player else 4.4 / maxf(1, sc * .8)) * dt; yaw = wrapf(yaw + clampf(df * (1 - exp(-(22.0 if player else 8.0) * dt)), -lim, lim), -PI, PI)
	rotation.y = yaw
	# 武器
	for a: Dictionary in [right, left, shoulder]:
		if a:
			a.cd -= dt
			if a.rel > 0:
				a.rel -= dt * mods.reload
				if a.rel <= 0:
					a.ammo = a.w.mag
					if player and a.w.kind != "melee": Au.play("latch", null, .7)
	melee_wait -= dt; aim_r = maxf(0, aim_r - dt); aim_l = maxf(0, aim_l - dt)
	if not down:
		if right:
			if c.right: fire(right, "right", dt)
			else: right.chg = 0.0; right.spin = maxf(0, right.spin - dt * 2)
		if left: _use_left(left, dt)
		if shoulder and (c.shoulder or shoulder.chg > 0): fire(shoulder, "shoulder", dt)
	_tick_bits(dt)
	if ult > 0: ult -= dt; B.ult_tick(self, dt)
	# 姿態
	var cs := cos(yaw); var sn := sin(yaw); var P := rig.pose; var sp := Vector2(vel.x, vel.z).length(); P.fwd = (vel.x * sn + vel.z * cs) / sc; P.side = (vel.x * cs - vel.z * sn) / sc; P.vy = vel.y; P.grounded = grounded; P.rush = rush_k; P.boost = 1.0 if dash_t > 0 or rushing else .8 if c.boost and sp > st.speed * 1.05 else .5 if fly else 0.0; P.pitch = c.pitch; P.yaw = wrapf(c.face - yaw, -PI, PI); P.aim_r = 1.0 if aim_r > 0 or c.right or ult > 0 else 0.0; P.aim_l = 1.0 if aim_l > 0 else 0.0; P.stagger = 1.0 if stun else 0.0; P.guard = 1.0 if guard_on else 0.0
	var mv: Dictionary = melee if melee else over
	if mv: P.melee_stage = mv.stage; P.melee_t = mv.t; P.melee_last = mv.get("last", false)
	else: P.melee_stage = -1
	jit = lerpf(jit, 0, 1 - exp(-13 * dt)); rig.position = Fx.rnd(jit * .5) if jit > .02 else Vector3.ZERO
	rig.update(dt)
	if sp > 28 and grounded and randf() < dt * 22: B.fx.dust(p - vel * .05, 1, 1.0 * sc, 3)
	if od_t > 0: setp("rim", Color(1.2, .16, .08) * (.55 + .25 * sin(spawn_t * 18))); setp("emit", 5.0)
	elif player: setp("emit", 2.2)
	if player: _wake(dt, sp)
	_blade(dt)
	if (od_t > 0 or (dash_t > 0 and not player)) and randf() < dt * 28: B.fx.smoke(center() - vel * .03, Vector3.ZERO, 3.5 * sc, 6 * sc, .5, Color(.3, .28, .27) if od_t > 0 else Color(.77, .76, .75), .18)


## 玩家的推進模型：以加速度推動機體，起步要點火、收油會滑行；高速轉向時把動能順著新方向帶過去，急停才會打滑
func _drive(dt: float, d: Vector2, want: float, bst: bool) -> void:
	var v := Vector2(vel.x, vel.z); var sp := v.length(); var on: bool = bst and want > st.speed * 1.05; var ag: float = clampf(st.boost / 52.0, .8, 1.4)
	if on and not was_b and sp < want * .7:  # 點火瞬間的推背感
		v += d * 20 * ag; B.fov_kick += 5; B.jolt(Vector3(0, -.6, 6)); B.shake(.14); B.rumble(.35, .25, .14); Au.play("dash", null, .45, .7); _flare(1.1)
		if grounded: B.fx.dust(position, 11, 1.3, 17)
	was_b = on
	if want > 1 and sp > 6:  # 帶速轉彎
		var an := v.angle_to(d)
		if absf(an) < 2.2: v = v.rotated(clampf(an, -(7.5 if grounded else 4.2) * dt, (7.5 if grounded else 4.2) * dt))
	var brake := grounded and sp > 24 and (want < 4 or v.normalized().dot(d) < -.35); var ac := (165.0 if on else 78.0) * ag if grounded else 105.0 * ag
	if want < 1: ac = 82.0 if grounded else 22.0
	elif brake: ac *= 1.5
	elif sp > want and v.normalized().dot(d) > .6: ac = 46.0  # 瞬衝或突進後的餘速慢慢還回去
	var t := d * want; v = v.move_toward(t, ac * dt)
	if sp <= want * 1.05: v = v.lerp(t, 1 - exp(-(2.2 if grounded else 1.0) * dt))
	vel.x = v.x; vel.z = v.y; skid = move_toward(skid, 1.0 if brake else 0.0, dt * (8 if brake else 5))
	if brake:
		B.rumble(.2, .0, .05); var dir := Vector3(v.x, 0, v.y).normalized()
		for s in [-1.0, 1.0]:
			var q: Vector3 = position + Vector3(cos(yaw), 0, -sin(yaw)) * float(s) * 1.7 + dir * 1.2
			if randf() < dt * 45: B.fx.sparks(q + Vector3(0, .2, 0), 2, Color(1, .7, .35), 20, dir * 1.4 + Vector3(0, .5, 0))
			if randf() < dt * 30: B.fx.p(q, dir * sp * .4 + Vector3(0, 2, 0), 1.6, 6, .9, B.arena.look.dust, Fx.WISP, false, 0, 2.6, 0, .55)
## 突進飛行：瞬衝鍵按住不放，朝準星方向持續高速推進，可以貼地滑行也能直接拉起升空
func _rush(dt: float, mv: Vector3, c: Dictionary, down: bool) -> void:
	var can: bool = c.rush and not down and not melee and not dry and state_ok()
	if not rushing:
		if can and dash_t > 0 and dash_t < .07 or can and rush_t > .18: _rush_on(mv)
		rush_t = rush_t + dt if can and dash_t <= 0 else 0.0; rush_k = move_toward(rush_k, 0, dt * 4)
		if not rushing: return
	if not can or not use((15.0 if not grounded else 11.0) * dt):
		rushing = false; B.jolt(Vector3(0, 0, -6)); was_b = true; Au.play("dash", null, .4, .6); return
	rush_k = move_toward(rush_k, 1, dt * 5); var f := Vector3(sin(B.cy), 0, cos(B.cy)); var w := mv if mv.length() > .1 else f; var fw := w.dot(f); var pit: float = (c.look * 1.1 if c.look > .08 else c.look if not grounded else 0.0) * clampf(fw, 0, 1)
	if c.jump: pit = maxf(pit, .55)
	var to := (w * cos(pit) + Vector3(0, sin(pit), 0)).normalized(); var ang := rush_d.angle_to(to)
	if ang > .001: rush_d = rush_d.slerp(to, clampf(4.6 * dt / ang, 0, 1)) if ang < 3.0 else to
	var s: float = st.dash * sp_mul() * .97; vel = vel.lerp(rush_d * s, 1 - exp(-9 * dt))
	if rush_d.y > .06 and grounded: grounded = false; vel.y = maxf(vel.y, 9)
	if grounded: vel.y = minf(vel.y, 0) - 2
func state_ok() -> bool: return B.state == "play" and alive
func _rush_on(mv: Vector3) -> void:
	rushing = true; rush_t = 0; dash_t = 0; rush_d = mv if mv.length() > .1 else Vector3(sin(B.cy), 0, cos(B.cy)); B.fov_kick += 12; B.shake(.35); B.jolt(Vector3(0, 0, 12)); B.rumble(.8, .8, .25); Au.play("bassboom", null, .7, 1.2); Au.play("thunder", null, .35, 1.6); Au.play("dash", null, 1.0, .8); B.vibrate(28)
	B.fx.cone(center() + rush_d * 3, rush_d, 15 * sc, .5); B.fx.cone(center() - rush_d * 2, rush_d, 9 * sc, .34); B.sk.dome(center(), 15, .32, .07); _flare(2.2)
	if grounded or position.y - B.fx.gnd(position.x, position.z) < 7: B.fx.wave(Vector3(position.x, 0, position.z), 17, .5); B.fx.dust(position, 16, 1.7, 26)
## 背部噴口瞬間爆燃
func _flare(k: float) -> void:
	for j in rig.jets:
		var q := j.global_position; var d := (-Vector3(vel.x, 0, vel.z).normalized() if vel.length() > 4 else -forward()) + Vector3(0, -.25, 0); B.fx.p(q, d, 3.0 * k, 3.8 * k, .1, Color(1, .74, .46) * 4.5, Fx.MUZ, true, -2.1); B.fx.p(q, d * 6, 1.6 * k, 4.2 * k, .22, Color(1, .8, .62), Fx.FIRE, false, 0, 4)
	B.fx.light(center() - forward() * 4, Color(1, .68, .38), 5 * k, 26, .22)
func _dash_burst() -> void:
	var fx := B.fx; var q := center(); var d := dash_d
	for i in 5: fx.smoke(q + Fx.rnd(1.2) * sc, -d * randf_range(10, 34), randf_range(2, 3.5) * sc, randf_range(5, 8) * sc, randf_range(.4, .9), Color(.77, .76, .75), .2)
	var low := position.y - fx.gnd(position.x, position.z) < 4
	if low: fx.dust(position, 8, 1.4 * sc, 13)
	if not player: fx.p(q - d * 2.5 * sc, -d, 4 * sc, 5 * sc, .1, Color(1, .74, .46) * 4, Fx.MUZ, true, -2.0); return
	B.fov_kick += 13; B.shake(.3); B.rumble(.8, .7, .18); B.jolt(Vector3(d.x * cos(yaw) - d.z * sin(yaw), 0, d.x * sin(yaw) + d.z * cos(yaw)) * 13); B.vibrate(18); Au.play("bassboom", null, .5, 1.5); was_b = true; _dash_fx = 0
	# 噴口爆燃、音爆雲、空氣折射、往後甩開的火流
	var side := d.cross(Vector3.UP).normalized(); fx.cone(q + d * 1.5, d, 11, .36); B.sk.dome(q, 11, .24, .05); fx.light(q - d * 3, Color(1, .7, .42), 11, 32, .25); fx.p(q - d * 2.4, Vector3.ZERO, 7, 11, .09, Color(1, .8, .58) * 3.4, Fx.BURST); fx.p(q - d * 2, Vector3.ZERO, 16, 7, .14, Color(1, .62, .34) * 1.5, Fx.GLOW)
	for s in [-1.0, 1.0]:
		var n: Vector3 = q + side * float(s) * 1.3 - d * 1.6 + Vector3(0, .8, 0); fx.p(n, -d, 5.2, 7, .13, Color(1, .76, .48) * 5, Fx.MUZ, true, -2.6); fx.p(n - d * 2, -d * 26, 3, 8, .34, Color(1, .82, .64), Fx.FIRE, false, 0, 4); fx.p(n - d * 3, -d * 17, 3, 7.5, .5, Color(.95, .9, .86), Fx.EXB, false, 0, 3, 0, .85)
	fx.sparks(q - d * 3, 18, Color(1, .7, .36), 46, -d * 2.2)
	if low:  # 兩側掀起的塵牆與腳下火花
		var g := Vector3(position.x, fx.gnd(position.x, position.z) + .4, position.z); fx.sparks(g, 14, Color(1, .72, .38), 34, -d * 1.6 + Vector3(0, .5, 0)); fx.scorch(g.x - d.x * 2, g.z - d.z * 2, 3.4)
		for i in fx.n(9):
			for s in [-1.0, 1.0]: fx.late = i * .018; fx.p(g + d * i * 1.9 + side * s * 1.2, side * s * randf_range(11, 17) - d * 7 + Vector3(0, randf_range(1, 4), 0), 2.2, randf_range(6, 9.5), randf_range(.7, 1.2), fx.dust_col, Fx.SMOKE if i % 2 else Fx.WISP, false, 0, 2.6, 0, .55)
		fx.late = 0
## 高速移動時持續留下的東西：噴焰緞帶、殘影、壓過的塵浪、掠過鏡頭的氣流
func _wake(dt: float, sp: float) -> void:
	var fx := B.fx; var v3 := vel.length(); var hot := dash_t > 0 or rushing; var first: bool = B.fpv > .5
	if _tl.is_empty():
		for i in rig.jets.size(): _tl.append(fx.trail(0, Color(1, .58, .28), .55, .014))
		for i in 2: _tl.append(fx.trail(1, Color(.93, .94, .96), .32, .03))
		for t: Trail in _tl: if t: t.keep = true
	if v3 > 36 and (hot or not grounded or P_boost()) and not first:
		var k := 1.0 if hot else clampf((v3 - 36) / 40, 0, .5)
		for i in rig.jets.size():
			if _tl[i]: _tl[i].mt.set_shader_parameter("wid", .95 if hot else .5); _tl[i].add(rig.jets[i].global_position, Vector3.ZERO, k)
		if not grounded or rushing:  # 肩部拉出的凝結尾
			for i in 2:
				var t: Trail = _tl[rig.jets.size() + i]
				if t: t.add(rig.chest.global_transform * Vector3((i * 2 - 1) * 2.6, 2.4, -1.2), Vector3.ZERO, clampf((v3 - 40) / 60, 0, .8))
	_dash_fx -= dt
	if hot and _dash_fx <= 0 and not first: _dash_fx = .055 if dash_t > 0 else .13; fx.ghost(rig, Color(1, .52, .22) * (.6 if dash_t > 0 else .2), .28)
	if not hot: return
	var d := vel.normalized(); var g := fx.gnd(position.x, position.z); var alt := position.y - g
	if randf() < dt * 40: var q := B.cam.global_position + d * randf_range(26, 60) + Fx.rnd(16); q.y = maxf(q.y, g + 1); fx.p(q, d * -34, .05, .05, .3, Color(1, .97, .92) * .8, Fx.SPARK, true, 2.6)
	if rushing:
		if randf() < dt * 26: fx.p(center() - d * 3 + Fx.rnd(1), -d * 14, 1.5, 3.4, .22, Color(1, .8, .6), Fx.FIRE, false, 0, 3)
		if randf() < dt * 30: fx.sparks(center() - d * 3, 1, Color(1, .7, .36), 26, -d * 2)
		if B.t - floorf(B.t / .5) * .5 < dt: fx.cone(center() + d * 4, d, 8, .3)
	if alt < 9:  # 貼地時掀起船尾般的塵浪
		var sd := d.cross(Vector3.UP).normalized()
		for s in [-1.0, 1.0]:
			if randf() < dt * 46: fx.p(Vector3(position.x, g + .5, position.z) + sd * s * 1.5, sd * s * randf_range(9, 16) - d * 9 + Vector3(0, randf_range(2, 7), 0), 1.8, randf_range(6, 10), randf_range(.6, 1.2), fx.dust_col, Fx.SMOKE if randf() < .5 else Fx.WISP, false, 0, 2.2, 4, .5 * (1 - alt / 11))
		if grounded and randf() < dt * 40: fx.sparks(position + Fx.rnd(1), 1, Color(1, .74, .4), 24, -d * 2 + Vector3(0, .6, 0))
func P_boost() -> bool: return rig.pose.boost > .3
## 刀鋒軌跡：取自刀身兩端的真實位置
func _blade(_dt: float) -> void:
	if melee.is_empty() or not rig.wL or int(left.w.get("combo", 1)) == 1: return
	var u: float = melee.t
	if u < .22 or u > .74: return
	if not _bl or not _bl.used: _bl = B.fx.trail(2, Fx.tone(DB.hex(left.w.color)), 1, .008)
	if not _bl: return
	_bl.fall = 7.0; var x := rig.wL.global_transform; var x0 := _bx if _bl.on or _bt == Engine.get_process_frames() - 1 or not _bl.a.is_empty() and u > .26 else x; _bt = Engine.get_process_frames(); _bx = x
	var st_ := clampi(ceili(x0.basis.get_rotation_quaternion().angle_to(x.basis.get_rotation_quaternion()) / .14), 1, 8)
	for q in st_: var y := x0.interpolate_with(x, (q + 1) / float(st_)); _bl.push(y * Vector3(0, rig.blade * .3, 0), y * Vector3(0, rig.blade * 1.06, 0))


## 受擊：機身依來襲方向晃動
func on_hit(from: Vector3, n: float) -> void:
	var d := (center() - from); d.y = 0; d = d.normalized().rotated(Vector3.UP, -yaw); rig.jolt(d, n)
	if player: B.jolt(Vector3(-d.x, -.3, -d.z) * n * 5)


## 部位破壞：血量每跌破一段就掉一個部位，掉的東西會真的失去功能。breakable 關掉就只剩外觀不變的一般受傷
const PART := {"left": "左臂", "pods": "肩部武裝", "head": "頭部感測器", "pack": "背部裝甲"}
var breakable := true; var broken := []; var _br := 0
func wear(from: Vector3) -> void:
	if player or not breakable: return
	var lim := [.74, .48, .24]
	if _br >= 3 or hp / max_hp > lim[_br]: return
	_br += 1; var push := (center() - from).normalized() * 16; var l := PART.keys().filter(func(k: String) -> bool: return k not in broken); l.shuffle()
	for k: String in l:
		broken.append(k)
		if not rig.snap(k, B.fx, push): continue
		match k:
			"left": if not left.is_empty(): left = {}; guard_on = false; melee = {}
			"pods": shoulder = {}
			"head": st.aim *= .55
			"pack": mods = mods.duplicate(); mods.taken = mods.get("taken", 1.0) * 1.15
		Au.play("metalbig", position); Au.play("boom", position, .6); B.part_broken(self, k); return
func die() -> void:
	super(); var out := (center() - (B.player.center() if B.player else center())).normalized() * 12
	if player: return
	for k: String in ["head", "left", "right", "pods", "pack"]: rig.snap(k, B.fx, out)


func reload(a: Dictionary) -> void:
	if a.rel <= 0 and a.ammo < a.w.mag:
		a.rel = a.w.reload
		if player and a.w.kind != "melee": Au.play("reload", null, .6)
func _use_left(a: Dictionary, dt: float) -> void:
	var k: String = a.w.kind
	if k == "shield":
		var on: bool = ctl.left and not dry
		if on and not guard_on: guard_t = 0; Au.play("shield", position)
		guard_on = on
		if on: guard_t += dt; use(a.w.en * dt)
	elif k != "melee":
		if ctl.left: fire(a, "left", dt)
		else: a.chg = 0.0
	elif ctl.left:
		if melee:
			if melee.t > .3: melee.queued = true
		elif a.ammo > 0 and a.rel <= 0 and melee_wait <= 0: start_melee(0)


func _foe() -> Unit: return B.melee_target() if player else (target if target and target.alive else null)
func start_melee(stage: int, lunge := .42) -> void:
	var a := left; a.ammo -= 1
	if a.ammo <= 0: a.rel = a.w.reload
	var t := _foe()
	if t: var q := t.center() - position; yaw = atan2(q.x, q.z)
	melee = {"stage": stage, "t": 0.0, "hit": false, "lunge": lunge if t else .16, "queued": false, "last": stage == int(a.w.get("combo", 1)) - 1}
func _do_melee(dt: float) -> void:
	var m := melee; var w: Dictionary = left.w; var t := _foe(); var dist := 99.0; var c := center(); var tc := t.center() if t else c; var combo := int(w.get("combo", 1))
	if t:
		dist = Vector2(tc.x - c.x, tc.z - c.z).length() - t.r - r
		if not m.hit: yaw = lerp_angle(yaw, atan2(tc.x - c.x, tc.z - c.z), 1 - exp(-16 * dt))
	var reach: float = w.range * .55 * sc; m.lunge -= dt; var f := forward()
	if m.lunge > 0 and dist > reach * .55 and dist < 46: var s := 84 * (1.0 if player else .85) * sp_mul(); vel = Vector3(f.x * s, clampf((tc.y - c.y) * 5, -40, 40), f.z * s); m.t = minf(m.t, .2)
	else: vel *= exp(-9 * dt)
	m.t += dt * w.rate * mods.rate * (1.25 if od_t > 0 else 1.0)
	if not m.hit and m.t > .36:
		m.hit = true; var ov: bool = m.stage % 4 == 2 or (m.last and m.stage % 4 != 1); c = center() + f * 2.2 * sc; var col := DB.hex(w.color); Au.play(w.sfx, position); Au.play("slash3", position, .4)
		if combo == 1: B.fx.beam(c, c + f * w.range * sc, col, .9, .2); B.fx.muzzle(c, f, col, 2.4); B.fx.explode(c + f * 5, .7)
		else: _swing(c, f, ov); B.fx.slash(c, yaw, 1.45 if ov else .32 if m.stage % 2 else PI - .32, w.range * .82 * sc, col)
		var dm: float = w.dmg * dmg_mul() * mods.melee * (1.5 if m.last and combo != 1 else 1.0) * (mods.eng if w.type == "eng" else 1.0); var n := 0
		for e: Unit in B.foes(team):
			var ec := e.center(); var ds := Vector2(ec.x - position.x, ec.z - position.z).length() - e.r
			if ds > w.range * sc or absf(ec.y - c.y) - e.h * .5 > 7 * sc or (absf(wrapf(atan2(ec.x - position.x, ec.z - position.z) - yaw, -PI, PI)) > 1.25 and ds > 2): continue
			n += 1; ec.y = clampf(c.y, e.position.y + 1, e.position.y + e.h); var cd := (f * .25 + (Vector3.DOWN if ov else Vector3(cos(yaw), .12, -sin(yaw)) * (-1.0 if m.stage % 2 else 1.0))).normalized(); B.fx.cut(ec, cd, col, 1.5 if m.last or combo == 1 else 1.05); B.damage(e, dm * (2.0 if combo == 1 and e.stag_t > 0 else 1.0), w.impact * mods.impact, w.type, self, ec, true, true); e.vel += f * (2.0 if e.boss else 16.0)
		if n:
			Au.play("metalhit", position, .8)
			if player:
				B.stop = maxf(B.stop, .17 if combo == 1 or m.last else .1); B.shake(.8 if combo == 1 or m.last else .45); B.fov_kick -= 7.0 if m.last else 4.0; B.rumble(.8, 1.0, .16); B.jolt(Vector3(0, -8, 4) if ov else Vector3(7.0 if m.stage % 2 else -7.0, 0, 4)); B.vibrate(34)
				if m.last or combo == 1: B.sk.dome(c + f * 3, 13, .3, .08); Au.play("bassboom", null, .6, 1.3)
				B.add_od(5); B.stat("melee", n)
		if w.model == "greatsword" or (w.model == "katana" and m.last): B.slash_wave(self, c, f, dm * .5, w)
	if m.t >= 1:
		var nx: int = m.stage + 1
		if m.queued and nx < combo and left.ammo > 0: start_melee(nx)
		else: melee = {}; melee_wait = .22


## 揮刀帶起的氣流：劈砍會在地上犁出火花與塵浪
func _swing(c: Vector3, f: Vector3, ov: bool) -> void:
	var g := B.fx.gnd(position.x, position.z)
	if position.y - g > 5: return
	var q := Vector3(c.x, g + .4, c.z); var sd := f.cross(Vector3.UP).normalized()
	if ov:
		B.fx.sparks(q + f * 3, 18, Color(1, .72, .38), 34, f * 1.4 + Vector3(0, .6, 0)); B.fx.scorch(q.x + f.x * 5, q.z + f.z * 5, 4.5 * sc)
		for i in B.fx.n(7): B.fx.late = i * .022; B.fx.dirt(q + f * (2 + i * 2.2), .6 * sc)
		B.fx.late = 0
	for i in B.fx.n(8): var a := randf_range(-1.2, 1.2); var d := (f * cos(a) + sd * sin(a)); B.fx.p(q + d * 3, d * randf_range(14, 24), 1.6, randf_range(5, 7.5) * sc, randf_range(.5, .9), B.fx.dust_col, Fx.WISP if i % 2 else Fx.SMOKE, false, 0, 3, 0, .42)


func fire(a: Dictionary, slot: String, dt: float) -> void:
	var w: Dictionary = a.w
	if slot == "right": aim_r = .6
	if slot == "left": aim_l = .6
	if a.rel > 0: return
	if a.ammo <= 0: reload(a); return
	if a.cd > 0: return
	if w.get("charge", 0.0) > 0:
		if a.chg <= 0:
			if not use(w.en): return
			Au.play("charge", position)
		a.chg += dt; var q := muzzle(slot); var k := clampf(a.chg / w.charge, 0, 1); B.fx.p(q, Vector3.ZERO, .8 + k * 1.8, .3, .06, Color(.74, .83, 1) * (2 + k * 3), Fx.FLARE)
		if randf() < .6: var o := Fx.dirr() * 4; B.fx.p(q + o, -o * 5, .5, .2, .2, Color(.74, .83, 1) * 4, Fx.SPARK, true, .6)
		if not player and w.kind == "rail": B.fx.sight(q, aim, k)
		if a.chg < w.charge: return
		a.chg = 0.0
	elif w.en > 0 and not use(w.en): return
	if w.model == "gatling":
		a.spin = minf(1, a.spin + dt * 2.4)
		if a.spin < .45: return
	a.ammo -= 1; a.cd = 1 / (w.rate * mods.rate)
	if a.ammo <= 0:
		if slot == "shoulder" or w.kind in ["missile", "funnel"]: a.rel = w.reload
		else: reload(a)
	var mul: float = dmg_mul() * (mods.eng if w.type == "eng" else 1.0)
	if slot != "shoulder": rig.kick(slot == "right", w.recoil)
	if player: B.recoil(w.recoil)
	Au.play(w.sfx, position, 1.0 if player else .85)
	if w.kind == "missile": B.missiles(self, w, mul); return
	if w.kind == "funnel": launch_bits(w); return
	var spread: float = w.spread / maxf(.5, st.aim) * (1.25 if player and not grounded else 1.0); var f := forward(); var col := DB.hex(w.color)
	for i in int(w.count):
		var q := muzzle(slot, i); var v := aim - q
		if v.dot(f) < .5: v = f
		v = (v.normalized() + Fx.rnd(spread)).normalized()
		if i < 2: B.fx.muzzle(q, v, col, {"cannon": 2.0, "rail": 2.6, "shotgun": 1.9}.get(w.kind, 1.7 if player else .9) * minf(1.8, sc))
		if w.kind == "rail": B.hitscan(self, q, v, w, mul)
		else: B.shoot({"k": "orb" if w.splash > 0 else "beam" if w.kind == "beam" else "bullet", "p": q, "v": v * w.speed, "life": w.range / w.speed, "dmg": w.dmg * mul, "imp": w.impact * mods.impact, "type": w.type, "own": self, "team": team, "splash": w.splash, "col": col, "w": (.7 if player else .55) if w.kind == "beam" else 1.3 if w.splash > 0 else .46 if player else .24, "len": (15.0 if player else 11.0) if w.kind == "beam" else 2.6 if w.splash > 0 else 15.0 if player else 5.0})
		if w.kind in ["gun", "shotgun"] and i == 0 and w.type == "kin": B.fx.chunk(q - f * 2.5, Vector3(-cos(yaw), 1.4, sin(yaw)) * 7 + Fx.rnd(2), Vector3(.12, .12, .4), 1.0, Color(.7, .5, .2))
	if w.recoil > 1 and not boss: vel -= f * w.recoil * 7
	if player and slot == "shoulder": B.fov_kick += 6; B.jolt(Vector3(0, -3, 9)); B.shake(.45); B.rumble(.9, 1.0, .2); B.vibrate(30); Au.play("bassboom", null, .7, 1.2)


func launch_bits(w: Dictionary) -> void:
	bit_t = 8
	if bits.size(): return
	bit_w = w; Au.play("powerup", position, .6)
	for i in int(w.count): var m := Gfx.prop("funnel"); m.scale = Vector3.ONE * 1.3; B.add_child(m); m.position = center() + Vector3(0, 4, 0); bits.append({"m": m, "cd": randf_range(.5, 1), "i": i})
func _tick_bits(dt: float) -> void:
	if bits.is_empty(): return
	bit_t -= dt
	if bit_t <= 0 or not alive: clear_bits(); return
	var t: Unit = B.lock if player else target; var on := t != null and t.alive; var c := t.center() if on else center(); var R := 15 + t.r * 1.6 if on else 6.0
	for b: Dictionary in bits:
		var an: float = spawn_t * 1.3 + float(b.i) / bits.size() * TAU; var m: Node3D = b.m; m.position = m.position.lerp(c + Vector3(cos(an) * R, 4 + sin(an * 2.3 + b.i) * 4, sin(an) * R), 1 - exp(-3.6 * dt))
		if m.position.distance_to(c) > .5: m.look_at(c, Vector3.UP, true)
		b.cd -= dt
		if on and b.cd <= 0 and m.position.distance_to(c) < 46: b.cd = randf_range(.75, 1.25) * bits.size() / bit_w.rate * .45; B.fx.beam(m.position, c, DB.hex(bit_w.color), .2, .14); B.damage(t, bit_w.dmg * dmg_mul() * mods.eng, bit_w.impact, "eng", self, c); Au.play("funnel", m.position)
func clear_bits() -> void:
	for b: Dictionary in bits: b.m.queue_free()
	bits = []
func _exit_tree() -> void:
	clear_bits()
	for t: Trail in _tl: if t: t.used = false; t.keep = false
	if _bl: _bl.used = false
	_tl = []; _bl = null
