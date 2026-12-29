class_name Machine extends Unit
## 非人型單位：無人機、懸浮戰車、砲塔、反應爐、六足要塞

var kind := ""; var body := Node3D.new(); var gun: Node3D; var t := randf() * 10; var cd := randf_range(1, 2.5); var side := 1.0 if randf() < .5 else -1.0; var burst := 0; var hy := randf_range(9, 17); var ty := 0.0; var gp := 0.0; var legs := []; var crouch := 0.0; var _m: ShaderMaterial; var core: MeshInstance3D


func setup(b: Battle, tm: int, e: Dictionary, hp_: float, dm: float) -> Machine:
	B = b; team = tm; d = e; kind = e.kind; hp = hp_; max_hp = hp_; dmg = dm; def = {"kin": e.def[0], "eng": e.def[1], "exp": e.def[2]}; stag_max = e.stag; uname = e.name; score = int(e.score); add_child(body)
	match kind:
		"drone": r = 1.9; h = 2.4; _load("drone", ["body"])
		"tank": r = 3.6; h = 4.8; _load("tank", ["base"]); gun = _gun("tank")
		"turret": r = 2.8; h = 7.0; solid = true; _load("sentry", ["base"]); gun = _gun("sentry")
		"reactor":
			r = 3.6; h = 13; solid = true; objective = true; _reactor()
		"spider": r = 7; h = 15; boss = true; _spider()
	return self
func _load(n: String, nodes: Array) -> void:
	_m = Gfx.new_mat("prop", n); mats.append(_m)
	for x: String in nodes: body.add_child(Gfx.prop(n, x, _m))
func _gun(n: String) -> Node3D: var g := Gfx.prop(n, "gun", _m); body.add_child(g); return g
func _reactor() -> void:
	var c := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 1.5; cy.bottom_radius = 1.5; cy.height = 8; c.mesh = cy; c.position.y = 6; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(.1, .1, .1); gm.emission_enabled = true; gm.emission = Color(1, .42, .16) if team else Color(.3, .75, 1); gm.emission_energy_multiplier = 2.2; c.material_override = gm; body.add_child(c); core = c
	for i in 4: var m := Gfx.prop("sentry", "base", Gfx.prop_mat("sentry")); var a := i * PI / 2; m.position = Vector3(sin(a) * 2.4, 0, cos(a) * 2.4); m.rotation.y = a; m.scale = Vector3(.8, .95, .5); body.add_child(m)
	var tm := StandardMaterial3D.new(); tm.albedo_color = Color(.3, .31, .32); tm.metallic = .6; tm.roughness = .5
	for y in [2.6, 6.0, 9.4]: var o := MeshInstance3D.new(); var tr := TorusMesh.new(); tr.inner_radius = 1.9; tr.outer_radius = 2.7; tr.rings = 24; tr.ring_segments = 8; o.mesh = tr; o.material_override = tm; o.position.y = y; body.add_child(o)
	for i in 4: var o := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = Vector3(.8, 11.5, .9); o.mesh = bx; o.material_override = tm; var a := (i + .5) * PI / 2; o.position = Vector3(sin(a) * 2.8, 5.9, cos(a) * 2.8); o.rotation.y = a; body.add_child(o)
	var cap := MeshInstance3D.new(); var cc := CylinderMesh.new(); cc.top_radius = 1.6; cc.bottom_radius = 3.2; cc.height = 1.6; cap.mesh = cc; cap.material_override = tm; cap.position.y = 12; body.add_child(cap)
func _spider() -> void:
	_load("spider", ["body"]); var ms := Gfx.meshes("prop", "spider")
	for q in ["RF", "LF", "RB", "LB"]: var a := Node3D.new(); var k := Node3D.new(); add_child(a); a.add_child(k); var A: Vector3 = ms["leg_" + q].pos; var K: Vector3 = ms["shin_" + q].pos; var x := Gfx.prop("spider", "leg_" + q, _m); a.add_child(x); x.position = Vector3.ZERO; var y := Gfx.prop("spider", "shin_" + q, _m); k.add_child(y); y.position = Vector3.ZERO; k.position = K - A; var ab: AABB = ms["shin_" + q].mesh.get_aabb(); var f := Vector3(ab.position.x if K.x < 0 else ab.end.x, ab.position.y, ab.position.z if K.z < 0 else ab.end.z) * Vector3(.92, 1, .92); legs.append({"a": a, "k": k, "A": A, "u": K - A, "l": f, "rest": K + f, "foot": Vector3.ZERO, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 1.0, "init": false})


func center() -> Vector3:
	if kind == "drone": return position + Vector3(0, .3, 0)
	if kind == "spider": return position + Vector3(0, 9.4 - crouch * 4, 0)
	return super()
func muz(_i := 0) -> Vector3: return body.global_transform * Vector3(0, 9.2, 5.4) if kind == "spider" else gun.global_transform * Vector3(0, .3, gun.mesh.get_aabb().end.z) if gun else center()
func _shot(from: Vector3, to: Vector3, dm: float, sp: float, spread := .02, splash := 0.0, col := Color(1, .54, .3)) -> void:
	var v := ((to - from).normalized() + Fx.rnd(spread)).normalized(); B.fx.muzzle(from, v, col, 1.6 if splash > 0 else .7); Au.play("cannon" if splash > 0 else "rifle2", position, .6); B.shoot({"k": "orb" if splash > 0 else "bullet", "p": from, "v": v * sp, "life": 260 / sp, "dmg": dm * dmg, "imp": dm * .12, "type": "exp" if splash > 0 else "kin", "own": self, "team": team, "splash": splash, "col": col, "w": 1.0 if splash > 0 else .24, "len": 2.0 if splash > 0 else 4.5})
func _lead(from: Vector3, sp: float, k := .6) -> Vector3: return target.center() + target.vel * (from.distance_to(target.center()) / sp) * k


func die() -> void:
	super(); var l := []
	if gun: l.append(gun)
	for q: Dictionary in legs: if randf() < .6: l.append(q.k.get_child(0))
	if kind == "drone": l.append(body.get_child(0))
	for m: MeshInstance3D in l: var c: ShaderMaterial = _m.duplicate(); c.set_shader_parameter("dissolve", 0.0); c.set_shader_parameter("burn", .7); B.fx.debris(m.mesh, c, m.global_transform, vel * .6 + Fx.rnd(8) + Vector3(0, 17, 0)); m.visible = false


func tick(dt: float) -> void:
	base_tick(dt); jit = lerpf(jit, 0, 1 - exp(-13 * dt)); body.position.x = randf_range(-.4, .4) * jit; body.position.z = randf_range(-.4, .4) * jit; t += dt; var p := position; var stun := stag_t > 0; setp("dissolve", maxf(0, 1 - spawn_t * 1.4) if alive else clampf((dead_t - (1.4 if boss else 0.0)) * 1.2, 0, 1.05))
	if not alive:
		dead_t += dt
		if kind == "drone": vel.y -= 30 * dt; body.rotation.z += dt * 7; position += vel * dt
		if kind == "spider":
			crouch = lerpf(crouch, 1.4, 1 - exp(-3 * dt)); _legs(dt)
			if randf() < dt * 10: B.fx.explode(center() + Fx.rnd(6), 1)
		if core: core.visible = false
		if dead_t > (2.8 if boss else .9): gone = true
		return
	if kind == "reactor":
		core.scale = Vector3.ONE * (1 + .04 * sin(t * 5))
		if randf() < dt * 3: B.fx.p(center() + Fx.rnd(2), Vector3(0, 6, 0), .6, .1, .8, (Color(1, .5, .2) if team else Color(.4, .8, 1)) * 2)
		return
	if not target: return
	var dx := target.position.x - p.x; var dz := target.position.z - p.z; var ds := maxf(1, Vector2(dx, dz).length()); var fc := atan2(dx, dz)
	if randf() < dt * .3: side *= -1
	var mv := func(range_: float, w: float, sm: float, sp: float) -> void: var f := clampf((ds - range_) / w, -1, 1); var k := 1 - exp(-sm * dt); vel.x += ((dx / ds * f - dz / ds * side * .7) * sp - vel.x) * k; vel.z += ((dz / ds * f + dx / ds * side * .7) * sp - vel.z) * k
	match kind:
		"drone":
			mv.call(34, 14, 2.4, 0.0 if stun else d.speed); var fl := B.arena.floor_at(p.x, p.z, p.y + 8); vel.y = lerpf(vel.y, (fl + hy + sin(t * 1.4) * 2 - p.y) * 1.6, 1 - exp(-3 * dt)); yaw = lerp_angle(yaw, fc, 1 - exp(-6 * dt)); p += vel * dt; position = B.arena.push(p, 1.7); body.rotation = Vector3(clampf(-vel.dot(forward()) * -.012, -.3, .3) + .1, 0, clampf((vel.x * cos(yaw) - vel.z * sin(yaw)) * -.018, -.5, .5)); cd -= dt
			if cd <= 0 and not stun and ds < 90 and B.state == "play":
				burst += 1; cd = .13 if burst % 5 else randf_range(1.8, 3); var q := center() + forward() * 2; _shot(q, _lead(q, 170), 42, 170, .03)
		"tank", "turret":
			if kind == "tank":
				mv.call(62, 18, 1.4, 0.0 if stun else d.speed); p += vel * dt; p = B.arena.push(p, 3.4); p.y = lerpf(p.y, B.arena.floor_at(p.x, p.z, p.y + 3) + .5, 1 - exp(-9 * dt)) + sin(t * 2) * .01; position = p; yaw = lerp_angle(yaw, atan2(vel.x, vel.z) if vel.length() > 2 else yaw, 1 - exp(-2 * dt)); body.rotation.x = sin(t * 1.3) * .02
				if randf() < dt * 14: B.fx.dust(p, 1, 1.3, 7)
			ty = wrapf(ty + clampf(wrapf(fc - ty, -PI, PI), -1.6 * dt, 1.6 * dt), -PI, PI); gun.rotation = Vector3(clampf(-atan2(target.center().y - center().y, ds), -.7, .3), ty - yaw, 0); cd -= dt
			if cd <= 0 and not stun and absf(wrapf(fc - ty, -PI, PI)) < .12 and B.state == "play" and ds < 150 and B.arena.sees(center() + Vector3(0, 1, 0), target.center()) and B.token(self):
				var q := muz(); gun.position.z -= .5
				if kind == "tank": cd = randf_range(2.6, 4); _shot(q, _lead(q, 150), 420, 150, .012, 6.0); vel -= forward() * 5
				else: burst += 1; cd = .12 if burst % 8 else randf_range(1.6, 2.6); _shot(q, _lead(q, 220, .8), 60, 220, .02)
			gun.position.z = lerpf(gun.position.z, 0, 1 - exp(-6 * dt))
		"spider":
			var busy := B.boss_busy > 0; mv.call(48, 16, 2, 0.0 if stun or busy else d.speed * (1.35 if phase else 1.0))
			if not stun: yaw = wrapf(yaw + clampf(wrapf(fc - yaw, -PI, PI), -.9 * dt, .9 * dt), -PI, PI)
			cd -= dt
			if not stun and not busy and cd <= 0 and B.state == "play": burst = (burst + 1) % 14; cd = .1 if burst else 1.7; var q := body.global_transform * Vector3(2.6 if burst % 2 else -2.6, 8, 5); _shot(q, _lead(q, 150, .55), 68, 150, .03, 0.0, Color(1, .36, .3))
			p += vel * dt; p.y = lerpf(p.y, B.arena.hy(p.x, p.z), 1 - exp(-5 * dt)); p = B.arena.push(p, 7); var l := Vector2(p.x, p.z).length()
			if l > 134: p.x *= 134 / l; p.z *= 134 / l
			position = p; crouch = lerpf(crouch, 1.0 if stun else 0.0, 1 - exp(-6 * dt)); _legs(dt)
	rotation.y = yaw


func _legs(dt: float) -> void:
	body.position.y = -crouch * 4.4 + sin(t * 1.6) * .25; body.rotation = Vector3(sin(t * 1.3) * .02 + crouch * .12, 0, crouch * .1); var gt := Transform3D(Basis(Vector3.UP, yaw), position); var mvn := legs.filter(func(l: Dictionary) -> bool: return l.t < 1).size()
	for l: Dictionary in legs:
		var want: Vector3 = gt * (l.rest as Vector3); want.y = B.arena.hy(want.x, want.z)
		if not l.init: l.init = true; l.foot = want
		if l.t >= 1 and mvn < 2 and l.foot.distance_to(want) > 3.2: l.t = 0.0; l.from = l.foot; l.to = want + Vector3(vel.x, 0, vel.z) * .22; l.to.y = B.arena.hy(l.to.x, l.to.z); mvn += 1
		if l.t < 1:
			l.t += dt * 3.6; var k: float = minf(1, l.t); l.foot = (l.from as Vector3).lerp(l.to, k) + Vector3(0, sin(k * PI) * 3.2, 0)
			if l.t >= 1: l.foot.y = B.arena.hy(l.foot.x, l.foot.z); B.fx.dust(l.foot, 5, 1.4, 8); Au.play("step", l.foot, 1.3, .6); B.shake(.16, l.foot)
		var A: Vector3 = l.A + Vector3(0, body.position.y, 0); var T: Vector3 = gt.affine_inverse() * (l.foot as Vector3); var pole: Vector3 = Vector3(l.A.x, 0, l.A.z).normalized() * .3 + Vector3.UP; var q := Rig.ik(A, T, l.u, l.l, pole); l.a.position = A; l.a.quaternion = q[0]; l.k.quaternion = (q[0] as Quaternion).inverse() * q[1]
