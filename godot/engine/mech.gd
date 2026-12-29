class_name Mech extends Unit
## 人型機：移動、瞬衝、跳躍、武器、近戰連段、覺醒。玩家與 AI 都只透過 ctl 操作

var rig: Rig; var st: Dictionary; var mods: Dictionary; var sc := 1.0
var ctl := {"x": 0.0, "z": 0.0, "boost": false, "dash": false, "jump": false, "right": false, "left": false, "shoulder": false, "face": 0.0, "pitch": 0.0}
var right: Dictionary; var left: Dictionary; var shoulder: Dictionary; var energy := 100.0; var en_wait := 0.0; var dry := false; var grounded := true; var dash_t := 0.0; var dash_cd := 0.0; var dash_d := Vector3.ZERO; var jump_t := 0.0
var melee := {}; var melee_wait := 0.0; var guard_on := false; var guard_t := 0.0; var aim := Vector3.ZERO; var aim_r := 0.0; var aim_l := 0.0; var od := 0.0; var skid := 0.0; var was_b := false; var stepn := 0.0; var od_t := 0.0; var ult := 0.0; var fly := false; var hover := 0.0; var player := false; var hold := 0.0; var over := {}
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
		energy = minf(st.enCap, energy + st.enRegen * (1.0 if grounded else .4) * dt)
		if energy > st.enCap * .35: dry = false
	# 水平移動
	var len := Vector2(c.x, c.z).length(); var dx: float = c.x / len if len > .05 else 0.0; var dz: float = c.z / len if len > .05 else 0.0; var want: float = 0.0 if down else minf(1, len) * (st.boost if c.boost or not grounded else st.speed) * sp_mul() * (.55 if guard_on else 1.0) * (.55 if right and right.chg > 0 else 1.0)
	dash_cd -= dt
	if c.dash and not down and dash_cd <= 0 and not dry and use(st.dashEn * mods.dashCost):
		dash_d = Vector3(dx, 0, dz) if len > .05 else -forward(); dash_t = .24; dash_cd = .38; inv = maxf(inv, .24); melee = {}; Au.play("dash", p, 1.0 if player else .7); var q := center()
		for i in 5: B.fx.smoke(q + Fx.rnd(1.2), -dash_d * randf_range(10, 34), randf_range(2, 3.5) * sc, randf_range(5, 8) * sc, randf_range(.4, .9), Color(.77, .76, .75), .2)
		if grounded: B.fx.dust(p, 8, 1.4, 13)
		if player: B.fov_kick += 9; B.shake(.22); B.rumble(.7, .6, .16); B.jolt(Vector3(dash_d.x * cos(yaw) - dash_d.z * sin(yaw), 0, dash_d.x * sin(yaw) + dash_d.z * cos(yaw)) * 9); Au.play("bassboom", null, .35, 1.5); was_b = true
	c.dash = false
	if dash_t > 0: dash_t -= dt; var k: float = st.dash * sp_mul() * ((.6 + .55 * clampf(dash_t / .24, 0, 1)) if player else (.55 + .45 * clampf(dash_t / .24, 0, 1))); vel.x = dash_d.x * k; vel.z = dash_d.z * k
	elif not melee and player: _drive(dt, Vector2(dx, dz), want, c.boost)
	elif not melee: var k := 1 - exp(-(4.6 if c.boost else 8.0) * dt) if grounded else 1 - exp(-2.8 * dt); vel.x += (dx * want - vel.x) * k; vel.z += (dz * want - vel.z) * k
	# 垂直移動
	jump_t -= dt
	if c.jump and not down and not melee:
		if grounded and jump_t <= 0: vel.y = 15 + st.lift * .35; jump_t = .3; grounded = false; B.fx.dust(p, 9, 1.5, 14); Au.play("dash", p, .6, .8); rig.land(.35)
		elif not dry and use(17 * dt): vel.y = lerpf(vel.y, st.lift, 1 - exp(-4 * dt))
	if fly and not stun: vel.y = lerpf(vel.y, clampf((B.arena.floor_at(p.x, p.z, p.y) + hover - p.y) * 2, -24, 24), 1 - exp(-3 * dt))
	else: vel.y -= (6.0 if melee or (c.jump and not dry and not down) else 26.0 if vel.y < 0 and c.boost and not dry else 44.0) * dt
	vel.y = maxf(vel.y, -62)
	if melee: _do_melee(dt)
	p = position + vel * dt
	if p.y > 95: p.y = 95; vel.y = minf(0, vel.y)
	p = B.arena.push(p, r); var fl := B.arena.floor_at(p.x, p.z, p.y - vel.y * dt)
	if p.y <= fl:
		if not grounded and vel.y < -24:
			B.fx.dust(Vector3(p.x, fl, p.z), 10, 1.7 * sc, 15); Au.play("step", p, 1.3, .75); rig.land(-vel.y * .02)
			if player: var hv := clampf(-vel.y / 40, .5, 1.5); B.shake(.2 * hv); B.jolt(Vector3(0, -9 * hv, 0)); B.rumble(.6 * hv, .5, .2); Au.play("stomp", null, 1.2 * hv, .7); vel.x *= .72; vel.z *= .72
		p.y = fl; vel.y = 0; grounded = true
	elif p.y > fl + .35: grounded = false
	position = p
	if not stun and not melee: var df := wrapf(c.face - yaw, -PI, PI); var lim := (7.5 if player else 4.4 / maxf(1, sc * .8)) * dt; yaw = wrapf(yaw + clampf(df * (1 - exp(-(18.0 if player else 8.0) * dt)), -lim, lim), -PI, PI)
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
	var cs := cos(yaw); var sn := sin(yaw); var P := rig.pose; var sp := Vector2(vel.x, vel.z).length(); P.fwd = (vel.x * sn + vel.z * cs) / sc; P.side = (vel.x * cs - vel.z * sn) / sc; P.vy = vel.y; P.grounded = grounded; P.boost = 1.0 if dash_t > 0 else .8 if c.boost and sp > st.speed * 1.05 else .5 if fly else 0.0; P.pitch = c.pitch; P.yaw = wrapf(c.face - yaw, -PI, PI); P.aim_r = 1.0 if aim_r > 0 or c.right or ult > 0 else 0.0; P.aim_l = 1.0 if aim_l > 0 else 0.0; P.stagger = 1.0 if stun else 0.0; P.guard = 1.0 if guard_on else 0.0
	var mv: Dictionary = melee if melee else over
	if mv: P.melee_stage = mv.stage; P.melee_t = mv.t; P.melee_last = mv.get("last", false)
	else: P.melee_stage = -1
	rig.update(dt)
	if sp > 28 and grounded and randf() < dt * 22: B.fx.dust(p - vel * .05, 1, 1.0 * sc, 3)
	if od_t > 0: setp("rim", Color(1.2, .16, .08) * (.55 + .25 * sin(spawn_t * 18))); setp("emit", 5.0)
	elif player: setp("emit", 2.2)
	if (od_t > 0 or dash_t > 0) and randf() < dt * 28: B.fx.smoke(center() - vel * .03, Vector3.ZERO, 3.5 * sc, 6 * sc, .5, Color(.3, .28, .27) if od_t > 0 else Color(.77, .76, .75), .18)


## 玩家的推進模型：以加速度推動機體，起步要點火、收油會滑行、急轉急停會打滑
func _drive(dt: float, d: Vector2, want: float, bst: bool) -> void:
	var v := Vector2(vel.x, vel.z); var sp := v.length(); var on: bool = bst and want > st.speed * 1.05; var ag: float = clampf(st.boost / 52.0, .75, 1.35)
	if on and not was_b and sp < want * .7:  # 點火瞬間的推背感
		v += d * 13 * ag; B.fov_kick += 4; B.jolt(Vector3(0, -.6, 5)); B.shake(.14); B.rumble(.35, .25, .14); Au.play("dash", null, .45, .7)
		if grounded: B.fx.dust(position, 9, 1.3, 15)
	was_b = on; var brake := grounded and sp > 24 and (want < 4 or v.normalized().dot(d) < -.15); var ac := (128.0 if on else 62.0) * ag if grounded else 58.0 * ag
	if want < 1: ac = 72.0 if grounded else 16.0
	elif brake: ac *= 1.35
	var t := d * want; v = v.move_toward(t, ac * dt); v = v.lerp(t, 1 - exp(-(1.5 if grounded else .4) * dt)); vel.x = v.x; vel.z = v.y; skid = move_toward(skid, 1.0 if brake else 0.0, dt * (8 if brake else 5))
	if brake:
		B.rumble(.2, .0, .05); var dir := Vector3(v.x, 0, v.y).normalized()
		for s in [-1.0, 1.0]:
			var q: Vector3 = position + Vector3(cos(yaw), 0, -sin(yaw)) * float(s) * 1.7 + dir * 1.2
			if randf() < dt * 45: B.fx.sparks(q + Vector3(0, .2, 0), 2, Color(1, .7, .35), 20, dir * 1.4 + Vector3(0, .5, 0))
			if randf() < dt * 30: B.fx.p(q, dir * sp * .4 + Vector3(0, 2, 0), 1.6, 6, .9, B.arena.look.dust, Fx.WISP, false, 0, 2.6, 0, .55)
## 受擊：機身依來襲方向晃動
func on_hit(from: Vector3, n: float) -> void:
	var d := (center() - from); d.y = 0; d = d.normalized().rotated(Vector3.UP, -yaw); rig.jolt(d, n)
	if player: B.jolt(Vector3(-d.x, -.3, -d.z) * n * 5)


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
		else: B.fx.slash(c, yaw, 1.45 if ov else .32 if m.stage % 2 else PI - .32, w.range * .82 * sc, col)
		var dm: float = w.dmg * dmg_mul() * mods.melee * (1.5 if m.last and combo != 1 else 1.0) * (mods.eng if w.type == "eng" else 1.0); var n := 0
		for e: Unit in B.foes(team):
			var ec := e.center(); var ds := Vector2(ec.x - position.x, ec.z - position.z).length() - e.r
			if ds > w.range * sc or absf(ec.y - c.y) - e.h * .5 > 7 * sc or (absf(wrapf(atan2(ec.x - position.x, ec.z - position.z) - yaw, -PI, PI)) > 1.25 and ds > 2): continue
			n += 1; ec.y = clampf(c.y, e.position.y + 1, e.position.y + e.h); B.damage(e, dm * (2.0 if combo == 1 and e.stag_t > 0 else 1.0), w.impact * mods.impact, w.type, self, ec, true, true); e.vel += f * (2.0 if e.boss else 16.0)
		if n:
			Au.play("metalhit", position, .8)
			if player: B.stop = maxf(B.stop, .13 if combo == 1 else .1 if m.last else .06); B.shake(.7 if combo == 1 else .35); B.add_od(5); B.stat("melee", n)
		if w.model == "greatsword" or (w.model == "katana" and m.last): B.slash_wave(self, c, f, dm * .5, w)
	if m.t >= 1:
		var nx: int = m.stage + 1
		if m.queued and nx < combo and left.ammo > 0: start_melee(nx)
		else: melee = {}; melee_wait = .22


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
		if i < 2: B.fx.muzzle(q, v, col, {"cannon": 2.0, "rail": 2.6, "shotgun": 1.8}.get(w.kind, .9) * minf(1.8, sc))
		if w.kind == "rail": B.hitscan(self, q, v, w, mul)
		else: B.shoot({"k": "orb" if w.splash > 0 else "beam" if w.kind == "beam" else "bullet", "p": q, "v": v * w.speed, "life": w.range / w.speed, "dmg": w.dmg * mul, "imp": w.impact * mods.impact, "type": w.type, "own": self, "team": team, "splash": w.splash, "col": col, "w": .55 if w.kind == "beam" else 1.1 if w.splash > 0 else .24, "len": 11.0 if w.kind == "beam" else 2.0 if w.splash > 0 else 5.0})
		if w.kind in ["gun", "shotgun"] and i == 0 and w.type == "kin": B.fx.chunk(q - f * 2.5, Vector3(-cos(yaw), 1.4, sin(yaw)) * 7 + Fx.rnd(2), Vector3(.12, .12, .4), 1.0, Color(.7, .5, .2))
	if w.recoil > 1 and not boss: vel -= f * w.recoil * 7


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
func _exit_tree() -> void: clear_bits()
