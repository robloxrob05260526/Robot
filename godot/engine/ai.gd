class_name Ai
## 敵機 AI：走位、點放射擊、閃避、突進斬；首領招式排程與階段轉換

static func _mind(u: Unit) -> Dictionary:
	if u.ai.is_empty(): u.ai = {"side": 1.0 if randf() < .5 else -1.0, "flip": randf_range(1, 3), "fire": 0.0, "rest": randf_range(.6, 2), "think": 0.0, "jump": 0.0, "stuck": 0.0, "next": randf_range(4, 6), "act": {}, "last": ""}
	return u.ai


static func mech(u: Mech, dt: float, B: Battle) -> void:
	if u.d.is_empty(): return  # 對戰對手由網路驅動
	var br: Dictionary = u.d.brain; var m := _mind(u); var c := u.ctl; var t := u.target
	for k in ["dash", "jump", "right", "left", "shoulder"]: c[k] = false
	c.boost = true
	if not t or not t.alive or u.stag_t > 0 or B.state != "play": c.x = 0.0; c.z = 0.0; return
	var dx := t.position.x - u.position.x; var dz := t.position.z - u.position.z; var ds := maxf(1, Vector2(dx, dz).length()); var nx := dx / ds; var nz := dz / ds; var busy := B.boss_busy > 0 and u.boss; var hot: float = 1 + B.cfg.diff * .22 + u.phase * .2; m.flip -= dt
	if m.flip <= 0:
		m.flip = randf_range(1.1, 3.2)
		if randf() < .6: m.side *= -1
	var want: float = br.range * (.8 if t.solid else 1.0) + u.r + t.r; var f := clampf((ds - want) / 13, -1, 1)
	if u.sc > 2 and f < 0: f = 0
	var mx: float = nx * f - nz * m.side * .85; var mz: float = nz * f + nx * m.side * .85; var L := Vector2(u.position.x, u.position.z).length()
	if L > Arena.R - 16:
		mx -= u.position.x / L * 1.4; mz -= u.position.z / L * 1.4
		if randf() < dt * 2: m.side *= -1
	for o: Unit in B.units:
		if o != u and o.alive and o.team == u.team:
			var ex := u.position.x - o.position.x; var ez := u.position.z - o.position.z; var e := Vector2(ex, ez).length()
			if e < 14 and e > .1: mx += ex / e * (1 - e / 14); mz += ez / e * (1 - e / 14)
	var ml := maxf(.01, Vector2(mx, mz).length()); mx /= ml; mz /= ml
	if busy: mx *= .15; mz *= .15
	c.x = mx; c.z = mz
	if Vector2(u.vel.x, u.vel.z).length() < u.st.boost * .35 and ml > .3 and not u.melee and not busy:
		m.stuck += dt
		if m.stuck > .5: m.stuck = 0.0; m.side *= -1; m.jump = 1.0 if u.sc < 2 else 0.0
	else: m.stuck = maxf(0, m.stuck - dt)
	# 預判射擊
	var a := u.muzzle("right"); var w: Dictionary = u.right.w if u.right else {}; var sp: float = 1e5 if w.get("kind") == "rail" else w.get("speed", 200); var b := t.center(); var err: float = (1 - br.acc) * 5.5; b += t.vel * (b.distance_to(a) / sp) * (.4 + br.acc * .6)
	if u.right and u.right.chg > 0 and w.get("charge", 0.0) > 0: u.aim = u.aim.lerp(b, 0.0 if u.right.chg / w.charge > .78 else 1 - exp(-9 * dt))
	else: b += Vector3(sin(u.spawn_t * 1.9 + u.max_hp), sin(u.spawn_t * 2.7) * .4, cos(u.spawn_t * 2.3)) * err; u.aim = u.aim.lerp(b, 1 - exp(-10 * dt))
	c.face = atan2(u.aim.x - u.position.x, u.aim.z - u.position.z); c.pitch = atan2(u.aim.y - a.y, ds); m.think -= dt
	if m.think <= 0: m.think = .25; u.see = B.arena.sees(u.center(), t.center())
	if busy: return
	m.rest -= dt * hot; m.fire -= dt
	if m.fire > 0 or (u.right and u.right.chg > 0): c.right = true
	elif m.rest <= 0 and u.see and ds < 190 and u.right and u.right.rel <= 0 and B.token(u): m.fire = br.burst * randf_range(.7, 1.3); m.rest = br.rest * randf_range(.7, 1.4) + m.fire; c.right = true
	if u.left and not (u.left.w.kind in ["melee", "shield"]) and m.fire > 0: c.left = true
	if u.shoulder and u.shoulder.rel <= 0 and u.see and ds > 18 and randf() < dt * .55 * hot and B.token(u): c.shoulder = true
	if u.left and u.left.w.kind == "melee" and br.melee > 0:
		if u.melee: c.left = true
		elif ds < 34 and u.left.rel <= 0 and randf() < dt * br.melee * 1.25 * hot and B.token(u): c.left = true; B.fx.p(u.position + Vector3(0, u.h * .8, 0), Vector3.ZERO, 5, 2, .32, Color(1, .42, .28) * 4, Fx.FLARE); Au.play("alert", u.position, .7)
	if br.dash > 0 and u.dash_cd <= 0 and u.energy > u.st.dashEn * 1.4:
		if randf() < dt * br.dash * 9 and B.threat(u): c.dash = true; m.side = 1.0 if randf() < .5 else -1.0; c.x = -nz * m.side; c.z = nx * m.side
		elif ds > want * 1.7 and randf() < dt * br.dash: c.dash = true; c.x = nx; c.z = nz
	if not u.fly:
		if m.jump > 0: m.jump -= dt; c.jump = true
		elif randf() < dt * br.jump * .5: m.jump = randf_range(.35, 1.1)


const DUR := {"sweep": [3.9, 1.8], "rain": [3.0, 2.0], "stomp": [2.6, 1.6], "barrage": [1.8, 2.4], "charge": [1.8, 1.2], "spiral": [4.0, 2.0], "summon": [1.0, 4.0], "funnels": [.6, 5.0], "lance": [2.9, 1.6]}
static func boss(u: Unit, dt: float, B: Battle) -> void:
	var m := _mind(u); var ab: Array = u.d.get("abilities", [])
	if ab.is_empty() or not u.alive: B.boss_busy = 0; return
	if u.phase < u.phases - 1 and u.hp < u.max_hp * (1 - float(u.phase + 1) / u.phases): u.phase += 1; m.act = {}; B.boss_busy = 0; m.next = 1.4; u.inv = 1.8; u.stag = 0; u.stag_t = 0; u.dmg *= 1.12; B.phase_shift(u); return
	if u.stag_t > 0: m.act = {}; B.boss_busy = 0; m.next = maxf(m.next, 1); return
	if m.act:
		var A: Dictionary = m.act; A.t += dt; B.boss_busy = maxf(.01, A.dur - A.t); _run(A, u, B, dt)
		if A.t >= A.dur: m.act = {}; B.boss_busy = 0
		return
	m.next -= dt
	if m.next > 0 or not u.target or not u.target.alive or B.state != "play": return
	var pool := ab.filter(func(a: String) -> bool: return a != m.last and not (a == "summon" and B.foes(0).size() > 3)); var a: String = (pool if pool.size() else ab).pick_random(); m.last = a; m.next = (DUR[a][1] + randf_range(.8, 2)) / (1 + u.phase * .35 + B.cfg.diff * .15); m.act = {"k": a, "t": 0.0, "dur": DUR[a][0], "n": 0, "fired": false, "acc": 0.0, "dir": Vector3.ZERO, "w": []}; B.boss_busy = DUR[a][0]
	if a != "funnels": B.fx.p(u.center() + Vector3(0, u.h * .3, 0), Vector3.ZERO, u.h * .8, 2, .45, Color(1, .42, .28) * 4, Fx.FLARE); Au.play("alert", u.position)


static func _run(A: Dictionary, u: Unit, B: Battle, dt: float) -> void:
	var t := u.target; var tt: float = A.t; var k := u.phase; var mz := u.muz(); var tc := t.center()
	match A.k:
		"sweep":
			var w := 2.6 if u.h > 14 else 1.7
			if u is Mech: u.aim_r = .5
			if tt < 1.3: A.dir = (tc - mz).normalized(); B.fx.sight(mz, mz + A.dir * B.arena.ray(mz, A.dir, 300), tt / 1.3); B.fx.p(mz, Vector3.ZERO, 2 + tt * 5, .5, .07, Color(1, .75, .56) * 4, Fx.FLARE); return
			if not A.fired: A.fired = true; Au.play("beam1", u.position, 1, .5); Au.play("bassboom", u.position); B.shake(.7, u.position); A.dir = (A.dir as Vector3).rotated(Vector3.UP, .5 if randf() < .5 else -.5)
			A.dir = (A.dir as Vector3).lerp((tc - mz).normalized(), 1 - exp(-(1.15 + k * .25) * dt)).normalized()
			if u is Mech: u.aim = mz + A.dir * 80
			var e: Vector3 = mz + A.dir * B.arena.ray(mz, A.dir, 320); B.fx.beam(mz, e, Color(1, .6, .3), w * .8, .09); B.fx.sparks(e, 3, Color(1, .7, .4), 30); B.shake(.12, u.position); A.acc += dt
			if randf() < dt * 14 and e.y - B.arena.hy(e.x, e.z) < 1: B.fx.scorch(e.x, e.z, 3); B.fx.explode(e, .5)
			if A.acc > .1: A.acc = 0.0; B.beam_hit(u, mz, e, w, 210 * u.dmg, 34, "eng")
		"stomp":
			if tt < .9:
				if A.n == 0: A.n = 1; B.fx.telegraph(u.position.x, u.position.z, 16 + u.r, .9); Au.play("charge", u.position, 1, .5)
				return
			var q := int((tt - .9) / .5)
			if q < 1 + k and A.w.size() <= q:
				A.w.append([u.r, false]); Au.play("slam", u.position); B.shake(1, u.position); B.fx.wave(Vector3(u.position.x, B.fx.gnd(u.position.x, u.position.z), u.position.z), 85, 1.35); B.fx.dust(u.position, 26, 4, 34)
				if u is Mech: u.rig.land(1.5)
			for w: Array in A.w:
				w[0] += 60 * dt
				for f: Unit in B.foes(u.team):
					if not w[1] and absf(Vector2(f.position.x - u.position.x, f.position.z - u.position.z).length() - w[0]) < 3.4 and f.position.y - B.arena.hy(f.position.x, f.position.z) < 2.4:
						if f == B.player: w[1] = true
						if not f.solid: f.vel.y = 16
						B.damage(f, 760 * u.dmg, 160, "exp", u, f.center(), false, true)
		"rain":
			var cnt := 7 + k * 3
			while A.n < cnt and tt > A.n * .16: var near: bool = A.n % 3 == 0; var r := 3.0 if near else 24.0; var x: float = t.position.x + (t.vel.x * .55 if near else 0.0) + randf_range(-r, r); var z: float = t.position.z + (t.vel.z * .55 if near else 0.0) + randf_range(-r, r); A.w.append([x, z, tt + 1.15]); B.fx.telegraph(x, z, 8.5, 1.15); A.n += 1
			for i in range(A.w.size() - 1, -1, -1):
				if tt >= A.w[i][2]: var p := Vector3(A.w[i][0], B.arena.hy(A.w[i][0], A.w[i][1]) + 1, A.w[i][1]); A.w.remove_at(i); B.fx.beam(p + Vector3(0, 150, 0), p, Color(1, .5, .3), 2.4, .3); B.fx.explode(p, 1.25); Au.play("boom", p); B.blast(p, 9, 640 * u.dmg, 90, "eng", u, u.team)
		"barrage":
			while A.n < 14 + k * 6 and tt > .5 + A.n * .055:
				var s := 1.0 if A.n % 2 else -1.0; var v := Vector3(cos(u.yaw) * s * randf_range(.4, 1), randf_range(1, 1.7), -sin(u.yaw) * s * randf_range(.4, 1)).normalized(); B.missile(u, u.center() + Vector3(0, u.h * .35, 0) + v * 2, v * 52, 230 * u.dmg, 22, t, 72, 1.5 + k * .25, 5.5, .35); A.n += 1
				if A.n % 2: Au.play("missile", u.position)
		"charge":
			if not (u is Mech) or not u.left: return
			if tt < .55: u.flash = .5; return
			if A.n < 2 + k and not u.melee: A.n += 1; u.left.ammo = 9; u.left.rel = 0.0; u.start_melee(A.n % int(u.left.w.get("combo", 1)), .85); Au.play("dash", u.position); u.inv = 0
		"spiral":
			if tt < .7: return
			A.acc += dt; var arms := 3 + k
			while A.acc > .11:
				A.acc -= .11; A.n += 1; var c := u.center(); var y := clampf((tc.y - c.y) / maxf(20, u.position.distance_to(t.position)), -.7, .4)
				for i in arms: var an: float = A.n * .21 + float(i) / arms * TAU; B.shoot({"k": "orb", "p": c, "v": Vector3(sin(an), y, cos(an)) * 48, "life": 4.0, "dmg": 190 * u.dmg, "imp": 26.0, "type": "eng", "own": u, "team": u.team, "splash": 0.0, "col": Color(.8, .7, 1), "w": 1.5, "len": 1.5})
				if A.n % 4 == 0: Au.play("laser1", u.position)
		"summon":
			if not A.fired:
				A.fired = true; B.spawn("drone", 2 + k)
				if u.h > 16: B.spawn("grunt", 1)
		"funnels":
			if not A.fired and u is Mech: A.fired = true; u.launch_bits({"dmg": 85.0, "impact": 9.0, "rate": 2.2, "count": 6, "color": 0xc07aff})
		"lance":
			var q := int(tt / .9); var s := tt - q * .9
			if q > 2: return
			if u is Mech: u.aim_r = .5
			if s < .68:
				if s < .52: A.dir = (tc + t.vel * .12 - mz).normalized()
				B.fx.sight(mz, mz + A.dir * B.arena.ray(mz, A.dir, 320), s / .68)
			elif A.n <= q: A.n = q + 1; var e: Vector3 = mz + A.dir * B.arena.ray(mz, A.dir, 320); B.fx.beam(mz, e, Color(1, .4, .3), 1, .32); Au.play("rail", u.position); B.fx.explode(e, .8); B.beam_hit(u, mz, e, 1.4, 820 * u.dmg, 90, "eng")
