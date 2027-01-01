class_name SkillRunner extends Node3D
## 十六種技能。每個技能是一個 act：{t, dur, seq:[[秒, Callable]], tick:Callable(dt,t), stop:Callable}，時間隨戰鬥時間走

var B: Battle; var acts := []; var _sh := {}; var _fades := []; const WHITE := Color(1, .96, .9); const HOT := Color(1, .66, .32); const COLD := Color(.7, .84, 1)


func tick(dt: float) -> void:
	for i in range(acts.size() - 1, -1, -1):
		var a: Dictionary = acts[i]; a.t += dt
		while a.seq.size() and a.seq[0][0] <= a.t: a.seq.pop_front()[1].call()
		if a.has("tick"): a.tick.call(dt, a.t)
		if a.t >= a.dur:
			if a.has("stop"): a.stop.call()
			acts.remove_at(i)
	for i in range(_fades.size() - 1, -1, -1):
		var f: Dictionary = _fades[i]; f.t += dt; var k: float = f.t / f.life
		if k >= 1: f.m.queue_free(); _fades.remove_at(i)
		else: f.fn.call(k)


func warm(st: Node3D) -> void:
	var i := 0
	for n in ["dome", "crack"]:
		var m := MeshInstance3D.new(); m.mesh = _sphere(); m.material_override = _mat(n); st.add_child(m); m.position = Vector3(i * 2, 0, -20); i += 1
	for n in ["drone", "vtol", "pod", "funnel"]: var m := Gfx.prop(n); st.add_child(m); m.position = Vector3(i * 3 - 8, 5, -40); i += 1


# ── 共用零件 ──
func _mat(n: String) -> ShaderMaterial:
	if not _sh.has(n): _sh[n] = load("res://shaders/%s.gdshader" % n)
	var m := ShaderMaterial.new(); m.shader = _sh[n]; m.render_priority = -5 if n == "dome" else 0; return m  # 折射層先畫，光束與火焰才不會被蓋掉
func _mesh(ms: Mesh, mat: Material, p: Vector3) -> MeshInstance3D: var m := MeshInstance3D.new(); m.mesh = ms; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.position = p; add_child(m); return m
func _sphere() -> Mesh: var s := SphereMesh.new(); s.radius = 1; s.height = 2; s.radial_segments = 40; s.rings = 20; return s
func _fade(m: Node3D, life: float, fn: Callable) -> void: _fades.append({"m": m, "t": 0.0, "life": life, "fn": fn})
## 折射爆震波
func dome(p: Vector3, r: float, life := .5, bend := .09) -> void:
	var mt := _mat("dome"); var m := _mesh(_sphere(), mt, p); _fade(m, life, func(k: float) -> void: m.scale = Vector3.ONE * maxf(.1, r * (1 - pow(1 - k, 2.2))); mt.set_shader_parameter("bend", bend * (1 - k)); mt.set_shader_parameter("edge", .2 * (1 - k)))
func crack(x: float, z: float, r: float, life := 7.0) -> void:
	var mt := _mat("crack"); mt.set_shader_parameter("seed", randf() * 50); B.fx._rel(mt); var m := _mesh(Fx._plane(), mt, Vector3(x, .14, z)); m.extra_cull_margin = 30; m.scale = Vector3.ONE * r; _fade(m, life, func(k: float) -> void: mt.set_shader_parameter("heat", exp(-k * life * 1.1) * 1.4); mt.set_shader_parameter("fade", smoothstep(1.0, .7, k)))
func bolt(a: Vector3, b: Vector3, w := .22, life := .16, jag := .14) -> void:
	var L := a.distance_to(b); var n := clampi(int(L / 24), 1, 4); var q := a; var c := Color(.62, .8, 1); var W := clampf(L * .13, .5, 7) * (.6 + w * 1.6)
	for i in n:
		var e := b if i == n - 1 else a.lerp(b, float(i + 1) / n) + Fx.rnd(L * jag * .25); B.fx.arc(q, e, c, W, life, 1 + (i + randi()) % 2)
		if w > .2: B.fx.arc(q, e + Fx.rnd(L * .12), c * .7, W * .6, life * .7, 2)
		q = e
	B.fx.p(b, Vector3.ZERO, W * 1.6, W * 2.4, life, c * 3, Fx.ARC)
## 隆起的石塊
func rocks(p: Vector3, r: float, n: int) -> void:
	for i in B.fx.n(n): var a := randf() * TAU; var q := p + Vector3(cos(a), 0, sin(a)) * randf() * r; B.fx.chunk(q + Vector3(0, .5, 0), Vector3(cos(a) * 6, randf_range(12, 30), sin(a) * 6), Vector3(randf_range(.5, 1.8), randf_range(.4, 1.2), randf_range(.5, 1.8)), 2.6, B.arena.look.dust * .55)
func near(p: Vector3, r: float) -> Array: return B.foes(0).filter(func(e: Unit) -> bool: return Vector2(e.position.x - p.x, e.position.z - p.z).length() < r + e.r)
func big_boom(p: Vector3, s: float) -> void: B.fx.explode(p, s); dome(p, 9 * s, .45); Au.play("bigboom", p); B.shake(minf(1, s * .35), p)
func pick(rng := 160.0) -> Unit:
	if B.lock and B.lock.alive: return B.lock
	var b: Unit; var bs := 1e9
	for e: Unit in B.foes(0):
		var d := e.position.distance_to(B.player.position); var a := absf(wrapf(atan2(e.position.x - B.player.position.x, e.position.z - B.player.position.z) - B.cy, -PI, PI))
		if d < rng and d + a * 60 < bs: bs = d + a * 60; b = e
	return b
func _gp(q: Vector3) -> Vector3: return Vector3(q.x, B.arena.hy(q.x, q.z), q.z)
func ground(rng := 160.0, fall := 55.0) -> Array:
	var u := pick(rng); var p := u.position if u else B.player.position + Vector3(sin(B.cy), 0, cos(B.cy)) * fall; p.y = B.arena.hy(p.x, p.z)
	if u: p.y = B.arena.floor_at(u.position.x, u.position.z, u.position.y)
	return [u, p]


func cast(id: String, lv: int) -> String:
	var p := B.player; var fx := B.fx; var K := Sv.sk_power(DB.skills[id], lv); var U: float = B.cfg.frame.power * p.dmg_mul() * K; var a := {"t": 0.0, "dur": 1.0, "seq": []}; var s := {"n": 0, "acc": 0.0}; var F := Vector3(sin(B.cy), 0, cos(B.cy)); var hurt := func(e: Unit, k: float, imp := 40.0, ty := "exp") -> void:
		if is_instance_valid(e) and e.alive: B.damage(e, U * k, imp, ty, p, e.center() + Fx.rnd(e.r * .4), false, true)
	match id:
		"salvo":
			var l := B.foes(0).filter(func(e: Unit) -> bool: return e.position.distance_to(p.position) < 200); l.sort_custom(func(x: Unit, y: Unit) -> bool: return x == B.lock or (y != B.lock and x.position.distance_to(p.position) < y.position.distance_to(p.position)))
			if l.is_empty(): return "附近沒有敵機"
			p.over = {"stage": -1, "t": 0.0}; a.dur = .9; Au.play("latch"); a.stop = func() -> void: p.over = {}
			a.tick = func(_dt: float, t: float) -> void:
				while s.n < 18 and t > s.n * .042: var i: int = s.n; var q := p.muzzle("shoulder", i); var sd := 1.0 if i % 2 else -1.0; var f := p.forward(); var v := (Vector3(f.z * sd, 0, -f.x * sd) * randf_range(.3, 1.1) + Vector3.UP * randf_range(.9, 1.5) + f * .25).normalized(); B.missile(p, q, v * randf_range(46, 64), U / 18, 34, l[i % mini(6, l.size())], 120, 5.2, 6, .22 + randf() * .12); fx.muzzle(q, v, HOT, 1.5); fx.smoke(q - v, -v * 14, 1.5, 5, .9, Color(.85, .84, .82), .4); Au.play("missile", q); B.recoil(.35); s.n += 1
		"napalm":
			var g: Array = ground(70, 34); var c: Vector3 = p.position + F * clampf(p.position.distance_to(g[1]), 22, 60); c.y = B.arena.hy(c.x, c.z); var sd := Vector3(F.z, 0, -F.x); a.dur = 5.8; Au.play("missile"); Au.play("bassboom"); var pts := []
			for i in 13: pts.append(c + sd * (i - 6) * 4.8 + F * sin(i * 1.9) * 1.6)
			a.tick = func(dt: float, t: float) -> void:
				while s.n < 13 and t > absf(s.n - 6) * .0 + s.n * .035: var q: Vector3 = pts[[6, 5, 7, 4, 8, 3, 9, 2, 10, 1, 11, 0, 12][s.n]]; fx.explode(q + Vector3(0, 1.5, 0), .9); fx.scorch(q.x, q.z, 6); Au.play("boom", q, .7); s.n += 1
				var live := pts.slice(0, 13)
				if t < 5.2:
					for k in fx.n(dt * 40 + randf()): var q: Vector3 = live.pick_random() + Vector3(randf_range(-2.8, 2.8), .1, randf_range(-2.8, 2.8)); fx.p(q, Vector3(randf_range(-.4, .4), 1, randf_range(-.4, .4)), randf_range(3.5, 6), randf_range(6, 9), randf_range(.6, 1.1), Color(1, .86, .72), Fx.FLAME, false, -1.7)
					for k in fx.n(dt * 9 + randf()): fx.p(live.pick_random() + Vector3(0, 2.5, 0), Vector3(0, 9, 0), 6, 11, randf_range(.6, .9), Color(1, .8, .6), Fx.FIRE, false, 0, .6)
					if randf() < dt * 13: fx.p(live.pick_random() + Vector3(0, 9, 0), Vector3(randf_range(1, 4), 11, 0), 7, 20, 2.6, Color(.13, .12, .115), Fx.WISP, false, 0, .5, 0, .85)
					if randf() < dt * 20: fx.embers(live.pick_random() + Vector3(0, 3, 0), 2, 1.6)
				s.acc += dt
				if s.acc > .25 and t < 5.3:
					s.acc = 0.0
					for e: Unit in B.foes(0):
						var q := e.position - c
						if absf(q.dot(sd)) < 32 and absf(q.dot(F)) < 6 + e.r and e.position.y < 14: hurt.call(e, .25 / 5.0, 9.0)
		"quake":
			a.dur = 1.5; p.hold = 1.0; p.inv = 1.2; Au.play("dash"); p.vel = F * 14 + Vector3.UP * 34; p.position.y += .5; fx.dust(p.position, 14, 1.6, 18); fx.telegraph(p.position.x + F.x * 8, p.position.z + F.z * 8, 26, .55); p.over = {"stage": 2, "t": .15}
			a.seq = [[.36, func() -> void: p.vel = F * 10 + Vector3.DOWN * 90], [.56, func() -> void:
				p.over = {"stage": 2, "t": .7}; var q := p.position + F * 5; q.y = B.arena.hy(q.x, q.z); crack(q.x, q.z, 27); fx.wave(q, 46, .8); fx.dust(q, 22, 3, 40); rocks(q, 26, 36); big_boom(q + F * 12 + Vector3(0, 1, 0), 1.35); Au.play("slam"); B.shake(1); B.stop = .08
				for i in 10: var an := i * TAU / 10; fx.dirt(q + Vector3(cos(an), 0, sin(an)) * 13, 2.2)
				for e: Unit in near(q, 27):
					hurt.call(e, 1, 260)
					if is_instance_valid(e) and not e.boss and not e.solid: e.vel += (e.position - q).normalized() * 26 + Vector3.UP * 22]]
			a.stop = func() -> void: p.over = {}
		"repair":
			if p.hp >= p.max_hp * .995: return "AP 已滿"
			a.dur = 3.2; var bots := []; Au.play("powerup"); Au.play("scan")
			for i in 4: var b := Gfx.prop("drone"); b.scale = Vector3.ONE * .5; b.position = p.center(); add_child(b); bots.append(b)
			a.tick = func(dt: float, t: float) -> void:
				if p.alive: p.hp = minf(p.max_hp, p.hp + p.max_hp * K * dt / 3.0)
				for i in 4:
					var an := t * 2.2 + i * PI / 2; var b: Node3D = bots[i]; var out := smoothstep(0, .3, t) * (1 - smoothstep(2.9, 3.2, t)); b.position = p.center() + Vector3(cos(an) * 6.2, 1.5 + sin(t * 3 + i * 2) * 3, sin(an) * 6.2) * maxf(out, .05); b.look_at(p.center(), Vector3.UP, true)
					if out > .9 and randf() < dt * 22: var q := p.center() + Fx.rnd(1.6); fx.beam(b.position, q, COLD, .07, .05); fx.sparks(q, 3, Color(.8, .9, 1), 12); fx.p(q, Vector3.ZERO, 1.4, .3, .06, COLD * 4, Fx.FLARE)
				if int(t * 5) != int((t - dt) * 5): Au.play("tick", null, .6, 1.4)
			a.stop = func() -> void:
				for b: Node3D in bots: b.queue_free()
				Au.play("equip")
		"storm":
			a.dur = 2.5; B.zoom = 1.25; B.zoom_t = 2.4; B.cam_yaw = .36; var N := 120; Au.play("reload")
			a.tick = func(_dt: float, t: float) -> void:
				p.aim_r = .3; p.aim_l = .3 if p.left and p.left.w.kind != "melee" else 0.0; var l := B.foes(0).filter(func(e: Unit) -> bool: var q := e.position - p.position; return q.length() < 150 and absf(wrapf(atan2(q.x, q.z) - B.cy, -PI, PI)) < .8)
				while s.n < N and t > s.n * 2.4 / N:
					var i: int = s.n; var q := p.muzzle(["right", "shoulder", "shoulder"][i % 3], i / 3); var e: Unit = l.pick_random() if l.size() else null; var to := e.center() + e.vel * .16 + Fx.rnd(e.r * .7) if e else p.position + F * 90 + Fx.rnd(9); var v := (to - q).normalized(); B.shoot({"k": "bullet", "p": q, "v": v * 330, "life": .7, "dmg": U / N, "imp": 7.0, "type": "kin", "own": p, "team": 0, "splash": 0.0, "col": Color(1, .7, .38), "w": .36, "len": 8.0}); fx.p(q + v, v * 6, 1.9, 3.4, .06, HOT * 4.5, Fx.STAR); fx.beam(q, q.lerp(to, randf_range(.6, 1)), HOT, .13, .07); fx.sparks(to, 2, HOT, 14); s.n += 1
					if i % 3 == 0: fx.chunk(q - v * 2, Vector3(-F.z, 1.6, F.x) * 8 + Fx.rnd(2), Vector3(.14, .14, .5), 1.1, Color(.75, .55, .22)); Au.play("rifle2", null, .9); B.recoil(.16); p.rig.kick(true, .2)
		"rail":
			a.dur = 1.7; p.hold = 1.15; B.zoom = 1.3; B.zoom_t = 1.5; B.cam_yaw = .42; Au.play("charge", null, 1.3, .8); var dir := [F]
			a.tick = func(dt: float, t: float) -> void:
				if t > 1.0: return
				var e := pick(400); var q := p.muzzle("right"); p.aim_r = .4
				if e and t < .85: dir[0] = (e.center() + e.vel * .05 - q).normalized(); p.yaw = lerp_angle(p.yaw, atan2(dir[0].x, dir[0].z), 1 - exp(-12 * dt)); p.aim = e.center()
				fx.sight(q, q + dir[0] * B.arena.ray(q, dir[0], 400), t); fx.p(q, Vector3.ZERO, 1.5 + t * 5, .5, .05, COLD * 5, Fx.FLARE)
				for k in 3: var o := Fx.dirr() * randf_range(5, 10); fx.p(q + o, -o * 5, .5, .15, .2, COLD * 5, Fx.SPARK, true, .7)
				if randf() < t: bolt(q, q + Fx.rnd(4), .06, .06)
			a.seq = [[1.0, func() -> void:
				var q := p.muzzle("right"); var d: Vector3 = dir[0]; var e := q + d * 400; fx.beam(q, e, COLD, 3.2, .5); fx.beam(q, e, WHITE, 1.3, .7); dome(q + d * 4, 16, .4, .14); B.white = .35; B.shake(1); B.stop = .07; Au.play("rail"); Au.play("bassboom"); Au.play("thunder"); p.vel -= d * 40; fx.dust(p.position, 20, 2.4, 30)
				for i in 14: fx.smoke(q + d * i * 9, Fx.rnd(3), 2, 9, 1.4, Color(.85, .87, .9), .35); fx.sparks(q + d * i * 11, 3, COLD, 26)
				for f: Unit in B.foes(0):
					var c := f.center(); var z := Geometry3D.get_closest_point_to_segment(c, q, e)
					if c.distance_to(z) < f.r + 3.4 or (Vector2(c.x - z.x, c.z - z.z).length() < f.r + 2.4 and absf(c.y - z.y) < f.h * .6): fx.explode(c, 1.4); hurt.call(f, 1, 320, "kin")]]
		"emp":
			a.dur = .9; var c := p.center(); dome(c, 47, .7, .16); B.white = .2; B.shake(.8); Au.play("thunder"); Au.play("powerdown", null, 1, 1.4); Au.play("bassboom"); fx.wave(p.position, 46, .7)
			B.shots = B.shots.filter(func(x: Dictionary) -> bool:
				if x.team == p.team: return true
				fx.sparks(x.p, 2, COLD, 10); return false)
			for i in 12: var an := i * TAU / 12 + randf() * .4; var o := Vector3(cos(an), 0, sin(an)); bolt(c, p.position + o * randf_range(18, 34) + Vector3(0, .4, 0), .24, randf_range(.14, .3), .3)
			for i in 9: var o := Fx.dirr() * 6; fx.p(c + o, o * 3, 5, 11, randf_range(.15, .35), COLD * 3, Fx.ARC)
			fx.p(c, Vector3.ZERO, 30, 12, .18, COLD * 2.4, Fx.GLOW); fx.dust(p.position, 18, 2, 34)
			for e: Unit in near(c, 45):
				bolt(c, e.center(), .3, .25); hurt.call(e, 1, 30, "eng")
				if is_instance_valid(e) and e.alive: B.stun(e, .45 if e.boss else 1.0, 3.0)
			a.tick = func(dt: float, t: float) -> void:
				for i in fx.n(dt * 110): var an := randf() * TAU; var q := p.position + Vector3(cos(an), 0, sin(an)) * t * 50; bolt(q + Vector3(0, .3, 0), q + Vector3(cos(an + 1.3) * 16, randf_range(1, 6), sin(an + 1.3) * 16), .2, .14); fx.p(q + Vector3(0, 1, 0), Vector3.ZERO, 4, 7, .14, COLD * 2.6, Fx.ARC)
				for e: Unit in near(p.position, 45):
					if e.stag_t > 0 and randf() < dt * 14: bolt(e.center() + Fx.rnd(e.r), e.center() + Fx.rnd(e.r * 1.4), .07, .09)
		"shield":
			a.dur = K; p.ward = K; Au.play("shield"); Au.play("powerup", null, .6); var mt := _mat("dome"); mt.set_shader_parameter("hex", .35); mt.set_shader_parameter("edge", .7); mt.set_shader_parameter("tint", Color(.55, .75, 1)); var m := _mesh(_sphere(), mt, p.center()); dome(p.center(), 18, .4)
			a.tick = func(_dt: float, t: float) -> void: m.position = p.center(); var k := smoothstep(0, .25, t) * (1 - smoothstep(K - .3, K, t)); m.scale = Vector3.ONE * maxf(.1, 8.4 * k); mt.set_shader_parameter("bend", .03 + .02 * sin(t * 5)); mt.set_shader_parameter("hex", .22 + .5 * exp(-t * 3) + p.flash)
			a.stop = func() -> void: m.queue_free(); Au.play("powerdown", null, .5)
		"blink":
			var l := B.foes(0).filter(func(e: Unit) -> bool: return e.position.distance_to(p.position) < 110 and not e.solid)
			if l.is_empty(): return "附近沒有敵機"
			l.sort_custom(func(x: Unit, y: Unit) -> bool: return x == B.lock or (y != B.lock and x.position.distance_to(p.position) < y.position.distance_to(p.position))); l = l.slice(0, 4); a.dur = 1.9; p.hold = 1.75; p.inv = 1.9; B.zoom = 1.75; B.zoom_t = 1.7; B.white = .1; Au.play("subdrop"); var hits := []
			for i in 7:
				a.seq.append([.12 + i * .15, func() -> void:
					var L := l.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.alive)
					if L.is_empty(): return
					var e: Unit = L[i % L.size()]; var from := p.center(); var an := randf() * TAU; var c := e.center(); var to := c + Vector3(cos(an), 0, sin(an)) * (e.r + 7); to.y = maxf(e.position.y, to.y - 5); p.position = B.arena.push(to, p.r); p.vel = Vector3.ZERO; p.yaw = atan2(c.x - p.position.x, c.z - p.position.z); p.over = {"stage": i % 3, "t": .42}
					fx.beam(from, p.center(), COLD, .5, .28); fx.slash(c, an, randf_range(-1.2, 1.2), 11 + e.r, WHITE, .34); fx.slash(c, an + PI, randf_range(-1.2, 1.2), 9 + e.r, COLD, .3); Au.play(["slash1", "slash2", "slash3"][i % 3], null, 1.2, randf_range(.9, 1.2)); Au.play("dash", null, .7); B.shake(.3); B.fov_kick += 3; fx.sparks(c, 10, WHITE, 34); hits.append([e, c]); hurt.call(e, .07, 30, "kin")])
			a.seq.append([1.35, func() -> void: p.over = {"stage": 1, "t": .9}; B.slow = .35; Au.play("latch", null, 1.5)])
			a.seq.append([1.6, func() -> void:
				B.shake(1); B.white = .22; B.stop = .09; Au.play("bigboom"); Au.play("metalhit"); p.over = {}; var done := {}
				for h: Array in hits:
					if is_instance_valid(h[0]) and h[0].alive:
						var c: Vector3 = h[0].center(); fx.slash(c, randf() * TAU, randf_range(-1.4, 1.4), 13, HOT, .4)
						if not done.has(h[0]): done[h[0]] = 0; fx.explode(c, 1.6); dome(c, 15, .4)
						done[h[0]] += 1
				for e: Variant in done: hurt.call(e, .51 * done[e] / hits.size(), 140, "kin")])
			a.stop = func() -> void: p.over = {}
		"air":
			var g: Array = ground(180, 60); var q := [g[1]]; var yaw := B.cy + PI / 2 + randf_range(-.3, .3); var d := Vector3(sin(yaw), 0, cos(yaw)); var sd := Vector3(d.z, 0, -d.x); var jets := []; var drops := []; var cnt := [0, 0, 0]; a.dur = 4.4; Au.play("radio"); Au.play("siren", null, .5)
			for i in 3: var j := Gfx.prop("vtol"); add_child(j); j.position = Vector3(0, -500, 0); jets.append(j)
			for i in range(-2, 3): fx.telegraph(q[0].x + d.x * i * 13, q[0].z + d.z * i * 13, 9, 1.6)
			a.tick = func(dt: float, t: float) -> void:
				if t < 1.25 and is_instance_valid(g[0]) and g[0].alive: q[0] = _gp(g[0].position)
				if s.n == 0 and t > 1.0: s.n = 1; Au.play("thunder"); Au.play("dash", null, 1.6, .5); B.shake(.5)
				for i in 3:
					var x := (t - 1.35) * 190 - (18.0 if i else 0.0); var side := (float(i) - 1.5) * 34 if i else 0.0; var j: Node3D = jets[i]; var up := pow(maxf(0, t - 1.9), 2) * 22; j.position = q[0] + d * x + sd * side + Vector3(0, 42 + i * 2 + up, 0); j.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -minf(.5, maxf(0, t - 1.9) * .5)) * Basis(Vector3.BACK, [0.0, .16, -.16][i])
					for e in [-1.0, 1.0]: fx.p(j.position - d * 12 + sd * e * 4.5, -d * 3, 4.5, 3, .05, HOT * 4, Fx.GLOW)
					if randf() < dt * 40: fx.smoke(j.position - d * 13, Vector3.ZERO, 3, 9, 1.5, Color(.85, .85, .84), .25)
					while cnt[i] < 7 and x > -64 + cnt[i] * 13: cnt[i] += 1; var m := Gfx.prop("pod"); m.scale = Vector3(.6, .6, 1.4); add_child(m); drops.append({"m": m, "p": j.position + Vector3(0, -3, 0), "v": d * 58 + Vector3(randf_range(-2, 2), -16, randf_range(-2, 2))})
				for i in range(drops.size() - 1, -1, -1):
					var b: Dictionary = drops[i]; b.v.y -= 95 * dt; b.p += b.v * dt; b.m.position = b.p; b.m.look_at(b.p + b.v, Vector3.UP, true); var fl := B.arena.floor_at(b.p.x, b.p.z, b.p.y)
					if b.p.y <= fl + .8:
						b.m.queue_free(); drops.remove_at(i); var c := Vector3(b.p.x, fl + 1, b.p.z); fx.explode(c, randf_range(1.6, 2.1)); dome(c, 13, .35); Au.play("bigboom" if i % 2 else "boom", c); B.shake(.7, c)
						if i % 3 == 0: crack(c.x, c.z, 10)
						for e: Unit in near(c, 12): hurt.call(e, 1 / 6.5, 70)
			a.stop = func() -> void:
				for j: Node3D in jets: j.queue_free()
				for b: Dictionary in drops: b.m.queue_free()
		"tempest":
			a.dur = 5.4; Au.play("thunder"); Au.play("rain", null, .8); var e0 := B.arena.env.tonemap_exposure; var se := B.arena.sun.light_energy; var c0 := p.position
			a.tick = func(dt: float, t: float) -> void:
				var k := smoothstep(0, .6, t) * (1 - smoothstep(4.9, 5.4, t)); B.arena.env.tonemap_exposure = lerpf(e0, e0 * .9, k); B.arena.sun.light_energy = lerpf(se, se * .6, k)
				B.arena.sky_mat.set_shader_parameter("storm", k * .45); B.arena.env.fog_light_color = B.arena.look.haze.lerp(Color(.13, .15, .18), k)
				for i in 2: fx.p(B.cam_pos + Vector3(randf_range(-30, 30), 26, randf_range(-30, 30)), Vector3(-4, -70, 0), .1, .1, .5, Color(.7, .78, .9) * .7, Fx.SPARK, true, .6)
				s.acc += dt
				if t > .5 and t < 5.1 and s.acc > .16:
					s.acc = 0.0; var l := near(p.position, 75); var e: Unit = l.pick_random() if l.size() and randf() < .85 else null; var q := e.center() if e else p.position + Vector3(randf_range(-55, 55), 0, randf_range(-55, 55)); bolt(q + Vector3(randf_range(-14, 14), 60, randf_range(-14, 14)), q, .42, .2, .16); fx.p(q, Vector3.ZERO, 16, 6, .1, COLD * 5, Fx.FLARE); fx.light(q, COLD, 14, 60, .16); fx.sparks(q, 12, COLD, 36); fx.explode(q, .55); Au.play("thunder", q, 1, randf_range(.9, 1.3)); B.shake(.35, q); B.white = maxf(B.white, .05)
					if e: hurt.call(e, 1.0 / 28, 60, "eng")
			a.stop = func() -> void: B.arena.env.tonemap_exposure = e0; B.arena.sun.light_energy = se; B.arena.sky_mat.set_shader_parameter("storm", 0.0); B.arena.env.fog_light_color = B.arena.look.haze
		"vortex":
			var g: Array = ground(150, 48); var c: Vector3 = g[1] + Vector3(0, 11, 0); a.dur = 3.9; Au.play("subdrop"); Au.play("charge", null, 1, .5); var mt := _mat("dome"); mt.set_shader_parameter("hole", 1.0); mt.set_shader_parameter("bend", .16); mt.set_shader_parameter("edge", 0.0); var m := _mesh(_sphere(), mt, c); var pl := PlaneMesh.new(); pl.size = Vector2(2, 2); var dm := _mat("disk"); var disk := _mesh(pl, dm, c); dm.render_priority = 2; disk.basis = Basis(Vector3.UP, B.cy) * Basis(Vector3.RIGHT, -.42) * Basis(Vector3.BACK, .16)
			a.tick = func(dt: float, t: float) -> void:
				var k := smoothstep(0, .5, t) * (1 - smoothstep(3.15, 3.35, t)); m.scale = Vector3.ONE * maxf(.05, 11 * k); disk.scale = Vector3.ONE * maxf(.05, 15 * k); dm.set_shader_parameter("now", t); dm.set_shader_parameter("k", k)
				if t < 3.2:
					B.shake(.06, c)
					for i in 3: var o := Fx.dirr() * randf_range(16, 34); o.y = absf(o.y) * .6 - 6; fx.p(c + o, -o * 1.9 + o.cross(Vector3.UP) * .9, .4, .1, .5, HOT * 3, Fx.SPARK, true, .8)
					if randf() < dt * 12: var an := randf() * TAU; fx.chunk(Vector3(c.x + cos(an) * 16, 1, c.z + sin(an) * 16), Vector3(-cos(an) * 14, 26, -sin(an) * 14), Vector3.ONE * randf_range(.4, 1.1), .8, B.arena.look.dust * .5)
					for e: Unit in near(c, 42):
						if e.solid: continue
						var q := c - e.center(); e.position += q.normalized() * minf(q.length(), (4.0 if e.boss else 26.0) * dt)
						if not e.boss: e.vel = q.normalized() * 6
					s.acc += dt
					if s.acc > .2:
						s.acc = 0.0
						for e: Unit in near(c, 17): hurt.call(e, .4 / 15, 26, "eng")
				elif s.n == 0:
					s.n = 1; big_boom(c, 2.8); dome(c, 60, .8, .2); fx.wave(_gp(c), 60, .9); fx.dust(_gp(c), 30, 3, 44); B.white = .4; B.shake(1); Au.play("bassboom")
					for e: Unit in near(c, 26): hurt.call(e, .6, 260, "eng")
			a.stop = func() -> void: m.queue_free(); disk.queue_free()
		"orbital":
			var g: Array = ground(200, 60); var c := [g[1]]; a.dur = 4.8; Au.play("radio"); Au.play("charge", null, 1.2, .5); fx.telegraph(c[0].x, c[0].z, 15, 1.7)
			a.tick = func(dt: float, t: float) -> void:
				if is_instance_valid(g[0]) and g[0].alive: var q := _gp(g[0].position) - (c[0] as Vector3); c[0] += q if t < 1.4 else q.limit_length(17 * dt)
				var p0: Vector3 = c[0]; p0.y = B.arena.hy(p0.x, p0.z)
				if t < 1.7:
					for i in 6: var an := i * TAU / 6 + t * 1.8; var r := 24 * (1 - smoothstep(.2, 1.65, t)); var q := p0 + Vector3(cos(an) * r, 0, sin(an) * r); fx.beam(q + Vector3(0, 260, 0), q, Color(1, .3, .2), .16 + t * .12, .035); fx.p(q, Vector3.ZERO, 2.5, 1, .05, Color(1, .5, .3) * 4, Fx.FLARE)
					return
				if s.n == 0: s.n = 1; B.white = .55; B.shake(1); Au.play("bigboom"); Au.play("bassboom"); Au.play("beam1", null, 1.4, .4); dome(p0, 60, .9, .2); fx.wave(p0, 75, 1.2); fx.dust(p0, 30, 4, 46); crack(p0.x, p0.z, 24, 9)
				if t < 4.3:
					var w := 6.5 * smoothstep(1.7, 1.85, t) * (1 - smoothstep(3.9, 4.3, t)); fx.beam(p0 + Vector3(0, 300, 0), p0, HOT, w * 1.5, .05); fx.arc(p0 + Vector3(0, 90, 0), p0, HOT, w * 2.4, .05, s.n % 3); s.n += 1; fx.beam(p0 + Vector3(0, 90, 0) + Fx.rnd(1), p0 + Fx.rnd(6), HOT, w * .18, .05); fx.light(p0 + Vector3(0, 6, 0), WHITE, 14, 80, .1); B.shake(.22, p0); fx.sparks(p0 + Vector3(0, 1, 0), 5, HOT, 60, Vector3.UP * .5); fx.p(p0 + Vector3(0, 3, 0), Vector3.ZERO, 34, 22, .06, HOT * 3, Fx.GLOW)
					if randf() < dt * 26: var an := randf() * TAU; fx.explode(p0 + Vector3(cos(an), 0, sin(an)) * randf_range(4, 11), randf_range(.8, 1.4))
					if randf() < dt * 10: rocks(p0, 9, 3); fx.scorch(p0.x, p0.z, 9)
					s.acc += dt
					if s.acc > .15:
						s.acc = 0.0
						for e: Unit in near(p0, 12): hurt.call(e, 1.0 / 16, 60, "eng")
		"nuke":
			var g: Array = ground(200, 90); var c := [g[1]]; a.dur = 7.0; Au.play("siren"); Au.play("missile", null, 1.4, .6); fx.telegraph(c[0].x, c[0].z, 55, 2.3); var ms := MeshInstance3D.new(); var cy_ := CapsuleMesh.new(); cy_.radius = .9; cy_.height = 7; ms.mesh = cy_; ms.rotation.x = PI / 2; var wm := StandardMaterial3D.new(); wm.albedo_color = Color(.55, .56, .55); wm.roughness = .5; ms.material_override = wm; var hd := Node3D.new(); add_child(hd); hd.add_child(ms); var from := p.center() + Vector3(0, 5, 0)
			a.tick = func(dt: float, t: float) -> void:
				if t < 1.4 and is_instance_valid(g[0]) and g[0].alive: c[0] = _gp(g[0].position)
				var p0: Vector3 = c[0]
				if t < 2.3:
					var k := t / 2.3; var ap := (from + p0) / 2 + Vector3(0, 230, 0); var q := from.lerp(ap, k).lerp(ap.lerp(p0, k), k); var k2 := minf(1, k + .01); var q2 := from.lerp(ap, k2).lerp(ap.lerp(p0, k2), k2); hd.position = q
					if q.distance_to(q2) > .01: hd.look_at(q2 + (q2 - q), Vector3(.01, 1, .02), true)
					var bk := (q - q2).normalized(); fx.p(q + bk * 5, bk * 20, 5, 2, .09, HOT * 4.5, Fx.GLOW); fx.smoke(q + bk * 6, bk * 10, 2.5, 8, 2, Color(.88, .87, .85), .5); return
				if s.n == 0:
					s.n = 1; hd.visible = false; B.white = 1.5; B.shake(1.4); B.stop = .1; B.slow = .5; Au.play("bigboom"); Au.play("bassboom"); Au.play("thunder"); Au.play("lowboom"); dome(p0, 130, 1.5, .28); dome(p0, 60, .8, .2); fx.wave(p0, 130, 2.0, Color(-1, 0, 0), 1.0); crack(p0.x, p0.z, 40, 14); rocks(p0, 34, 50); vib()
					for i in 14: var o := Fx.dirr() * 13; o.y = absf(o.y); fx.p(p0 + o + Vector3(0, 6, 0), o * 1.2 + Vector3(0, 12, 0), 24, 46, randf_range(1.8, 2.8), Color(.36, .33, .3), Fx.BOOM, false, 0, 1.2)
					for i in 40: var an := randf() * TAU; fx.p(p0 + Vector3(cos(an) * 12, 2, sin(an) * 12), Vector3(cos(an), .04, sin(an)) * randf_range(60, 95), 10, 26, randf_range(1.4, 2.6), B.arena.look.dust, Fx.SMOKE, false, 0, 1.5, 0, .55)
					for e: Unit in B.foes(0):
						var dd := e.position.distance_to(p0)
						if dd > 55 + e.r: continue
						hurt.call(e, 1 - .5 * maxf(0, dd - 15) / 55, 420)
						if is_instance_valid(e) and not e.boss and not e.solid: e.vel += (e.position - p0).normalized() * 45 + Vector3.UP * 26
					if p.position.distance_to(p0) < 60: p.vel += (p.position - p0).normalized() * 20
				if t < 5.6:  # 蕈狀雲：柱體上升、頂端外翻
					var hh := minf(62, 14 + (t - 2.3) * 26)
					for i in fx.n(dt * 34 + randf()): fx.p(p0 + Vector3(randf_range(-5, 5), randf() * hh * .8, randf_range(-5, 5)), Vector3(0, 20, 0), 12, 20, 1.9, Color(.3, .27, .25), Fx.BOOM if randf() < .3 and t < 4 else Fx.SMOKE + 0, false, 0, .8, 0, .8)
					for i in fx.n(dt * 40 + randf()): var an := randf() * TAU; var o := Vector3(cos(an), 0, sin(an)); fx.p(p0 + o * randf_range(4, 17) + Vector3(0, hh + randf_range(-3, 5), 0), o * 9 + Vector3(0, 7, 0), 16, 30, 2.6, Color(.36, .32, .3), Fx.BOOM if randf() < .35 and t < 4.4 else Fx.SMOKE, false, 0, .7, 0, .85)
			a.stop = func() -> void: hd.queue_free()
		"blades":
			var g: Array = ground(170, 50); var c: Vector3 = g[1]; c.y = B.arena.hy(c.x, c.z); a.dur = 4.2; Au.play("powerup"); Au.play("subdrop"); var sw := []; var ms: Mesh = Gfx.meshes("mech", "titan").w_greatsword.mesh; var mt := Gfx.new_mat("mech", "titan"); mt.set_shader_parameter("pri", Color(.62, .64, .68)); mt.set_shader_parameter("paint_k", 1.0)
			for i in 17: var m := MeshInstance3D.new(); m.mesh = ms; m.material_override = mt; add_child(m); m.visible = false; var last := i == 16; var an := i * TAU * .382 * 2; var r := 0.0 if last else 4 + i * 1.15; sw.append({"m": m, "o": Vector3(cos(an) * r, 0, sin(an) * r), "t0": 2.35 if last else .55 + i * .085, "s": 4.6 if last else randf_range(1.5, 2.0), "hit": false, "last": last, "tilt": 0.0 if last else randf_range(.05, .3), "an": an})
			a.tick = func(_dt: float, t: float) -> void:
				if t < .6 and is_instance_valid(g[0]) and g[0].alive: c = Vector3(g[0].position.x, 0, g[0].position.z)
				for w: Dictionary in sw:
					var m: MeshInstance3D = w.m; var q: Vector3 = c + w.o; var L: float = 8.2 * w.s; m.visible = t > w.t0 - .5; m.basis = Basis(Vector3.UP, -w.an) * Basis(Vector3.BACK, PI + w.tilt) * Basis.from_scale(Vector3.ONE * w.s); var k: float = clampf((t - w.t0) / .16, 0, 1); var top: float = 70 + (1 - clampf((t - w.t0 + .5) / .4, 0, 1)) * 30; m.position = q + Vector3(0, lerpf(top + L, L * .72, k * k), 0)
					if not w.hit and k > 0: fx.beam(m.position + Vector3(0, 30, 0), m.position, COLD, .5 * w.s * .5, .06)
					if not w.hit and k >= 1:
						w.hit = true; Au.play("metalbig" if not w.last else "bigboom", q); Au.play("slam", q, .7); fx.sparks(q + Vector3(0, 1, 0), 14, WHITE, 40, Vector3.UP); fx.dust(q, 7, 1.6, 18); fx.dirt(q, 1.4); crack(q.x, q.z, 8 if not w.last else 30, 6); rocks(q, 3, 4 if not w.last else 30); B.shake(.4 if not w.last else 1.0, q)
						for e: Unit in near(q, 7 if not w.last else 24):
							hurt.call(e, .4 / 7 if not w.last else .25, 60, "kin")
							if is_instance_valid(e) and e.alive: B.stun(e, .2, 1.6)
						if w.last: dome(q, 40, .7, .16); fx.wave(q, 55, .9); B.stop = .08
				if s.n == 0 and t > 3.1:
					s.n = 1; B.white = .4; B.shake(1); Au.play("bassboom"); Au.play("bigboom"); dome(c, 50, .8, .2)
					for w: Dictionary in sw: w.m.visible = false; fx.explode(c + w.o + Vector3(0, 5, 0), 1.4 if not w.last else 3.0); fx.wreck(c + w.o + Vector3(0, 8, 0), 3, 1.4, Color(.6, .62, .66))
					for e: Unit in near(c, 26): hurt.call(e, .35, 240)
				if t > 3.1:
					for w: Dictionary in sw: w.m.visible = false
			a.stop = func() -> void:
				for w: Dictionary in sw: w.m.queue_free()
		"chrono":
			a.dur = K; B.freeze = K; B.white = .35; dome(p.center(), 170, 1.4, .12); Au.play("subdrop"); Au.play("bassboom", null, 1, .7); Au.play("powerdown", null, 1, .6); var env := B.arena.env
			a.tick = func(dt: float, t: float) -> void:
				var k := smoothstep(0, .4, t) * (1 - smoothstep(K - .4, K, t)); env.adjustment_saturation = lerpf(.88, .12, k); env.adjustment_contrast = lerpf(1.05, 1.18, k)
				if int(t * 2) != int((t - dt) * 2): Au.play("tick", null, 1.6, .8 if int(t * 2) % 2 else 1.0)
				if randf() < dt * 30: fx.p(p.center() + Fx.rnd(30), Vector3.ZERO, .25, .25, 1.2, WHITE * 1.6, Fx.GLOW)
			a.stop = func() -> void: env.adjustment_saturation = .88; env.adjustment_contrast = 1.05; Au.play("powerup", null, .8, 1.2); dome(p.center(), 60, .6)
	acts.append(a); return ""


func vib() -> void: B.vibrate(120)
