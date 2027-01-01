class_name Rig extends Node3D
## 機體骨架：把頭、核心、雙臂、腿部組成一台機甲，並以程序動畫與雙骨 IK 驅動。
## 所有姿態都由 Pose 決定，不需要預錄動作，因此任何部位組合都能走、跑、飛、瞄準與揮砍。

class Pose:
	var fwd := 0.0; var side := 0.0; var vy := 0.0; var grounded := true; var boost := 0.0; var pitch := 0.0; var yaw := 0.0; var walk := 17.0
	var aim_r := 0.0; var aim_l := 0.0; var stagger := 0.0; var guard := 0.0; var melee_stage := -1; var melee_t := 0.0; var melee_last := false; var charge := 0.0; var rush := 0.0

## 手臂本身就是武器、沒有手掌的機體
const GUNARM := ["grunt", "elite", "sentinel", "heavy", "missiler", "sniper", "titanx"]
## 每種核心的掛點：肩部武器（x 左右對稱）、背部噴口
const MOUNT := {
	"titan": {"pod": Vector3(1.55, 3.0, -.9), "jet": [Vector3(.75, 1.4, -1.9)]}, "walker": {"pod": Vector3(1.5, 2.7, -1.2), "jet": [Vector3(.9, 1.6, -3.4), Vector3(1.6, 1.5, -2.6)]},
	"kaino": {"pod": Vector3(1.9, 2.6, -.8), "jet": [Vector3(1.0, 1.1, -1.7)]}, "samurai": {"pod": Vector3(1.4, 3.1, -1.0), "jet": [Vector3(.7, 1.6, -1.7)]},
	"alien": {"pod": Vector3(1.35, 3.2, -1.1), "jet": [Vector3(.8, 2.0, -1.8)]}, "shogun": {"pod": Vector3(1.6, 2.7, -1.2), "jet": [Vector3(.8, 1.6, -1.8)]}}
const SIZE := {"pod": .78, "vls": .85, "head_seraph": 1.15, "twincannon": .85}; const DIM := {"vls": .3, "pile": .5}
const MELEE := ["blade", "katana", "greatsword", "tachi"]
const PAIR := ["pod", "twincannon", "vls"]

var look := {}; var whips := []; var _lk := []  ## 自訂外觀、天線、可重新上色的材質
var spec: Dictionary; var mats: Array[ShaderMaterial] = []; var body := Node3D.new(); var chest := Node3D.new(); var neck: Node3D
var rest := Vector3.ZERO; var legs := []; var arms := []; var pods: Array[Node3D] = []; var jets: Array[MeshInstance3D] = []; var tall := 9.0; var gunarm := false
var torso: MeshInstance3D; var launcher: MeshInstance3D; var blade := 6.0; var wR: Node3D; var wL: Node3D; var muzR := Vector3.ZERO; var muzL := Vector3.ZERO; var phase := 0.0; var pose := Pose.new(); var on_step: Callable
## 慣性：上身與骨盆都掛在彈簧上，起步前傾、煞車後仰、開火後座、受擊晃動都由同一組彈簧產生
var hips := false; var _hw := 0.0; var _turn := false; var _x := Vector3.ZERO; var _xv := Vector3.ZERO; var _cx := Vector3.ZERO; var _cv := Vector3.ZERO; var _pf := 0.0; var _ps := 0.0; var _af := 0.0; var _as := 0.0; var fp := []
var _k := {}; var _kick := [0.0, 0.0]; var _land := 0.0; var _t := 0.0; var _yaw := 0.0; var _pit := 0.0; var _step := -1; var leg_len := 5.0; var stride := 1.0


## spec：head/core/arms/legs 為模型名；right/left/shoulder 為武器模型名（空字串代表沒有）；paint 可省略
func setup(s: Dictionary) -> Rig:
	spec = s; look = s.get("look", {}); var C: String = s.core; var L: String = s.legs; var A: String = s.arms; gunarm = A in GUNARM; var j := func(b: String, n: String) -> Vector3: return DB.joint(b, n)
	add_child(body); rest = j.call(L, "waist"); body.position = rest; body.add_child(chest); _part(L, "hips", body); torso = _part(C, "torso", chest); fp.append(torso)
	if s.get("launcher", true): launcher = _part(C, "launcher", chest); fp.append(launcher)
	neck = Node3D.new(); neck.position = j.call(C, "neck") - j.call(C, "waist"); chest.add_child(neck)
	if s.head == "alien": _prop("head_seraph", neck)
	else: _part(s.head, "head", neck)
	fp.append(neck)
	for sd in ["R", "L"]:
		var h := Node3D.new(); var k := Node3D.new(); var f := Node3D.new(); var hip: Vector3 = j.call(L, "hip_" + sd); var kn: Vector3 = j.call(L, "knee_" + sd); var an: Vector3 = j.call(L, "ankle_" + sd); var w: Vector3 = j.call(L, "waist")
		body.add_child(h); h.position = hip - w; h.add_child(k); k.position = kn - hip; k.add_child(f); f.position = an - kn; _part(L, "thigh_" + sd, h); _part(L, "shin_" + sd, k); _part(L, "foot_" + sd, f)
		legs.append({"h": h, "k": k, "f": f, "H": hip - w, "a": kn - hip, "b": an - kn, "A": an}); leg_len = (kn - hip).length() + (an - kn).length()
		var S := Node3D.new(); var e := Node3D.new(); var hd := Node3D.new(); chest.add_child(S); S.position = j.call(C, "sho_" + sd) - j.call(C, "waist"); S.add_child(e); e.position = j.call(A, "elb_" + sd) - j.call(A, "sho_" + sd); e.add_child(hd); hd.position = j.call(A, "hand_" + sd) - j.call(A, "elb_" + sd)
		_part(A, "uarm_" + sd, S); _part(A, "farm_" + sd, e)
		if gunarm: _part(A, "gun_" + sd, e)
		arms.append({"s": S, "e": e, "S": S.position, "a": e.position, "b": hd.position, "x": -1.0 if sd == "R" else 1.0})
	wR = _weapon(s.get("right", ""), 0); wL = _weapon(s.get("left", ""), 1); blade = _blade_len(); _shoulder(s.get("shoulder", ""), C)
	if gunarm:
		muzR = _gun_tip(A, "R"); muzL = _gun_tip(A, "L")
	tall = float(DB.mechs[L].joints.waist[1]) + float(DB.mechs[C].max[1]) - float(DB.mechs[C].joints.waist[1])
	for p: Vector3 in MOUNT.get(C, {}).get("jet", [Vector3(.8, 1.2, -1.6)]):
		for x in [-1.0, 1.0]:
			var m := MeshInstance3D.new(); m.mesh = Fx.jet_mesh(); m.material_override = Fx.jet_mat(); m.position = Vector3(p.x * x, p.y, p.z); m.rotation.x = -0.5; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visible = false; chest.add_child(m); jets.append(m)
	if look: Look.mount(self, look)
	if s.has("paint") and not look: paint(s.paint, s.get("paint_k", 0.0), s.get("sec_k", 0.0))
	return self


func paint(p: Dictionary, k: float, sk: float) -> void:
	for m in mats:
		m.set_shader_parameter("pri", DB.hex(p.pri)); m.set_shader_parameter("sec", DB.hex(p.sec)); m.set_shader_parameter("glow", DB.hex(p.glow)); m.set_shader_parameter("paint_k", k); m.set_shader_parameter("sec_k", sk); m.set_shader_parameter("glow_tint", 0.55 if k > 0 else 0.0)
func set_all(n: String, v: Variant) -> void:
	for m in mats: m.set_shader_parameter(n, v)


## 依新的自訂資料重新上色，不必重組機體
func relook(l: Dictionary) -> void:
	look = l
	for x: Array in _lk: Look.tint(x[0], x[1], x[2], l, x[3], x[4])
func _mat(kind: String, n: String, reg := "gun", part := "") -> ShaderMaterial:
	if look:
		var own: bool = kind == "mech" and Look.db().spot.get(n, {}).values().any(func(q: Dictionary) -> bool: return q.p == part); var k := kind + n + reg + (part if own else "")
		if not _k.has(k): var m := Gfx.new_mat(kind, n); _k[k] = m; mats.append(m); _lk.append([m, kind + "/" + n, reg, n if own else "", part]); Look.tint(m, kind + "/" + n, reg, look, n if own else "", part)
		return _k[k]
	if not _k.has(kind + n): _k[kind + n] = Gfx.new_mat(kind, n); mats.append(_k[kind + n])
	return _k[kind + n]
func _part(b: String, n: String, to: Node3D) -> MeshInstance3D:
	var d := Gfx.meshes("mech", b)
	if not d.has(n): return null
	var m := MeshInstance3D.new(); m.mesh = d[n].mesh; m.material_override = _mat("mech", b, Look.region(n), n); to.add_child(m); return m
func _prop(n: String, to: Node3D) -> Node3D:
	var m: MeshInstance3D
	if n in ["katana", "greatsword", "tachi"]: m = _part({"katana": "samurai", "greatsword": "titan", "tachi": "shogun"}[n], "w_" + n, to); m.material_override = _steel(m.material_override, n)
	else:
		m = Gfx.prop(n, "body", _mat("prop", n, "head" if n == "head_seraph" else "core" if n in Look.BODYGUN else "gun")); to.add_child(m)
		if n in SIZE: m.scale = Vector3.ONE * SIZE[n]
		if n in DIM: m.material_override.set_shader_parameter("bright", DIM[n])
	return m


## 刀劍取自機體模型，改成鋼色避免與機身撞色
func _steel(m: ShaderMaterial, n: String) -> ShaderMaterial:
	if look and not Look.paint(look, "gun").get("off", false): return m
	var w: ShaderMaterial = m.duplicate(); w.set_shader_parameter("pri", Color(.5, .52, .55)); w.set_shader_parameter("paint_k", 1.0); _k["w" + n] = w; mats.append(w); return w


func _weapon(n: String, i: int) -> Node3D:
	if n == "" or gunarm: return null
	var w := Node3D.new(); chest.add_child(w); _prop(n, w)
	if DB.props.has(n):
		var z := Vector3(0, .25, float(DB.props[n].max[2]))
		if i == 0: muzR = z
		else: muzL = z
	return w


func _blade_len() -> float:
	if not wL or wL.get_child_count() == 0: return 6.0
	var m := wL.get_child(0) as MeshInstance3D; return (m.position.y + m.mesh.get_aabb().end.y) if m else 6.0
func _shoulder(n: String, c: String) -> void:
	var p: Vector3 = MOUNT.get(c, {}).get("pod", Vector3(1.4, 3.0, -1.0)); var xs := [-1.0, 1.0] if n in PAIR else [0.0]
	for x: float in xs:
		var h := Node3D.new(); chest.add_child(h); fp.append(h); h.position = Vector3(p.x * x, p.y + (-.35 if n == "laser" else 0.0), p.z)
		if n == "vls": h.rotation.x = -.55
		if n != "" and n != "funnel" and not gunarm: _prop(n, h)
		var z := Node3D.new(); h.add_child(z); z.position = Vector3(0, .6, float(DB.props[n].max[2]) if DB.props.has(n) else 1.5); pods.append(z)
	if n == "funnel":
		for q in 4:
			var h := Node3D.new(); chest.add_child(h); var x := -1.0 if q % 2 else 1.0; h.position = Vector3(p.x * x * .8, p.y - .4 + (q / 2) * .7, p.z - .5); h.rotation = Vector3(-1.1, 0, -.5 * x); _prop(n, h)


func _gun_tip(b: String, sd: String) -> Vector3:
	var best := Vector3.ZERO; var bz := -99.0; var d := Gfx.meshes("mech", b)
	for n in ["gun_" + sd, "farm_" + sd]:
		if d.has(n):
			var a: AABB = d[n].mesh.get_aabb()
			if a.end.z > bz: bz = a.end.z; best = Vector3(a.get_center().x, a.get_center().y, bz)
	return best
func muzzle(slot: String, i := 0) -> Vector3:
	if slot == "shoulder" and pods.size(): return pods[i % pods.size()].global_position
	var r := slot != "left"
	if gunarm: return arms[0 if r else 1].e.global_transform * (muzR if r else muzL)
	var w := wR if r else wL
	return w.global_transform * (muzR if r else muzL) if w else chest.global_transform * Vector3(0, 2, 2)


## 打斷部位：把節點下的模型變成會飛的殘骸，原位置冒火花。回傳是否真的有東西掉下來
func snap(what: String, fx: Fx, push: Vector3) -> bool:
	var l: Array = {"left": [arms[1].s, wL], "right": [arms[0].s, wR], "head": [neck], "pack": [launcher], "pods": pods.map(func(z: Node3D) -> Node3D: return z.get_parent())}[what]; var ok := false; var own := {}
	for n: Variant in l:
		if not n or not n.visible: continue
		var at := (n as Node3D).global_position; var big := 0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
			if not m.is_visible_in_tree() or m.mesh is QuadMesh: continue
			if not own.has(m.material_override): var c: ShaderMaterial = m.material_override.duplicate(); c.set_shader_parameter("dissolve", 0.0); c.set_shader_parameter("flash", 0.0); c.set_shader_parameter("rim", Color.BLACK); c.set_shader_parameter("burn", .55); own[m.material_override] = c
			fx.debris(m.mesh, own[m.material_override], m.global_transform, push * randf_range(.6, 1.2) + Fx.rnd(7) + Vector3(0, randf_range(10, 20), 0)); ok = true; big += 1
		n.visible = false
		if big: fx.explode(at, .42); fx.sparks(at, 14, Color(1, .75, .4), 34, push.normalized()); fx.chips(at, 5, push.normalized(), 1.4)
	return ok


func kick(right: bool, n: float) -> void: _kick[0 if right else 1] = minf(1.6, _kick[0 if right else 1] + n * .8); _cv += Vector3(-n * .9, (-n if right else n) * .7, 0)
func land(n: float) -> void: _land = minf(1.5, _land + n * .5); _xv.y -= n * 9
## 受擊：d 為機體座標系下的受力方向
func jolt(d: Vector3, n: float) -> void: _cv += Vector3(d.z, 0, -d.x) * n * 5; _xv.y -= n * 1.5
func pelvis(dt: float, sp: float, p: Pose) -> float:
	var gy := global_rotation.y; var rel := wrapf(_hw - gy, -PI, PI)
	if sp > 3 or not p.grounded:
		var a := atan2(p.side, p.fwd) if sp > 3 else 0.0
		if absf(a) > PI * .55: a -= signf(a) * PI
		rel = lerp_angle(rel, clampf(a, -1.0, 1.0) * (.7 if p.boost > .3 else .9), 1 - exp(-7 * dt)); _turn = false
	else:  # 站定轉向：上身先轉，扭到底才由雙腳踏步跟上
		if absf(rel) > .5: _turn = true
		if _turn: rel = move_toward(rel, 0, dt * 2.8)
		if absf(rel) < .04: _turn = false
	rel = clampf(rel, -1.05, 1.05); _hw = gy + rel; return rel


static func arc(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized(); b = b.normalized(); var d := a.dot(b)
	if d > .99999: return Quaternion.IDENTITY
	if d < -.9999: return Quaternion(Vector3.RIGHT if absf(a.x) < .9 else Vector3.UP, PI)
	return Quaternion(a, b)
## 回傳 [上段旋轉, 下段旋轉]（同一座標系）
static func ik(H: Vector3, T: Vector3, a: Vector3, b: Vector3, pole: Vector3) -> Array:
	var la := a.length(); var lb := b.length(); var v := T - H; var d := clampf(v.length(), absf(la - lb) + .02, (la + lb) * .998); var u := v.normalized(); var x := (la * la - lb * lb + d * d) / (2.0 * d); var h := sqrt(maxf(0.0, la * la - x * x))
	var p := (pole - u * pole.dot(u)).normalized(); var K := u * x + p * h; return [arc(a, K), arc(b, u * d - K)]


## 駕駛艙視角時胸口與頭只留影子，手臂與武器仍看得見
func first(on: bool) -> void:
	for n in fp:
		if not n: continue
		for m: MeshInstance3D in (n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else [])): m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for j in jets: j.transparency = 1.0 if on else 0.0


func update(dt: float, p := pose) -> void:
	_t += dt; var sp := Vector2(p.side, p.fwd).length(); var air := _s("air", 0.0 if p.grounded else 1.0, 9, dt); var skate := _s("sk", p.boost if p.grounded else 0.0, 7, dt); var walk := _s("wk", 1.0 if sp > 1.2 and p.boost < .5 and p.grounded else 0.0, 10, dt); var stg := _s("st", p.stagger, 8, dt); var hy := pelvis(dt, sp, p) if hips else 0.0; var h := minf(dt, .033)
	if _turn: walk = maxf(walk, .75); _k.wk = walk
	_af = lerpf(_af, clampf((p.fwd - _pf) / maxf(dt, .001), -160, 160), 1 - exp(-14 * dt)); _as = lerpf(_as, clampf((p.side - _ps) / maxf(dt, .001), -160, 160), 1 - exp(-14 * dt)); _pf = p.fwd; _ps = p.side
	_xv += (Vector3(_af * .0021, 0, -_as * .0019) - _x) * Vector3(95, 130, 95) * h - _xv * Vector3(9, 11, 9) * h; _x += _xv * h; _cv += (Vector3(-_af * .0011, 0, _as * .0009) - _cx) * 150 * h - _cv * 13 * h; _cx = (_cx + _cv * h).clampf(-.45, .45)
	var f := _s("f", clampf(p.fwd / 45.0, -1, 1), 7, dt); var sd := _s("s", clampf(p.side / 45.0, -1, 1), 7, dt); var gd := _s("g", p.guard, 12, dt); var ar := _s("ar", p.aim_r, 12, dt); var al := _s("al", p.aim_l, 12, dt)
	_land = move_toward(_land, 0, dt * 3.2); _kick[0] = lerpf(_kick[0], 0, 1 - exp(-11 * dt)); _kick[1] = lerpf(_kick[1], 0, 1 - exp(-11 * dt)); _yaw = lerp_angle(_yaw, clampf(p.yaw, -1.1, 1.1), 1 - exp(-14 * dt)); _pit = lerpf(_pit, clampf(p.pitch, -.8, .9), 1 - exp(-14 * dt))
	stride = lerpf(1.4, leg_len * .82, clampf(sp / 24.0, 0, 1)); phase = fposmod(phase + dt * (sp / (2.0 * stride) + (1.25 if _turn else 0.0)) * (1.0 if p.fwd > -2 else -1.0), 1.0)
	var st := int(phase * 2.0)
	if st != _step and walk > .6 and on_step.is_valid(): on_step.call(-1.0 if st else 1.0)
	_step = st
	var ru := _s("ru", p.rush, 9, dt)
	# 骨盆
	var br := sin(_t * 1.7) * .05 * (1 - walk); var bob := -absf(sin(phase * TAU)) * .22 * walk + br - skate * leg_len * .13 - _land * .55 - stg * leg_len * .24 + air * .1; var w: Vector3 = DB.joint(spec.legs, "waist")
	body.position = w + Vector3(sin(phase * TAU) * .16 * walk, bob + clampf(_x.y, -.9, .5), 0); var qh := Quaternion(Vector3.UP, hy); body.quaternion = Quaternion.from_euler(Vector3(_x.x + ru * .34 * absf(f) + f * .16 * (1 + skate) + skate * .1 * signf(f + .01) * absf(f) + air * f * .2, 0, _x.z - sd * .2 * (.4 + skate + air) + sin(phase * TAU) * .035 * walk)) * qh
	# 腿
	var inv := body.transform.affine_inverse(); var mv := Vector3(p.side, 0, p.fwd) / maxf(sp, .01)
	for i in 2:
		var g: Dictionary = legs[i]; var ph := fposmod(phase + i * .5, 1.0); var T: Vector3 = g.A; var lift := 0.0; var o := 0.0; var fp := 0.0
		if ph < .5: o = .5 - ph * 2.0  # 著地：相對身體往後推
		else: var q := (ph - .5) * 2.0; o = -.5 + smoothstep(0, 1, q); lift = sin(q * PI) * leg_len * .2; fp = sin(q * TAU) * -.35
		fp *= walk
		var sg := 1.0 if i == 0 else -1.0; T += skate * Vector3(signf(T.x) * .25 + sd * .5 * sg, .06 + maxf(0, sg * f) * .05, sg * leg_len * .13 - absf(f) * leg_len * .1)
		if air > 0: T += air * Vector3(0, body.position.y - w.y + leg_len * (.1 if i == 0 else .2) - clampf(p.vy, -30, 30) * .012, -leg_len * (.12 + f * .22) * (1.0 if i == 0 else 1.5)); fp += air * .5
		T.x += signf(g.A.x) * (_land * .2 + stg * .5); T = qh * T + (mv * o * stride + Vector3(0, lift, 0)) * walk
		var a := inv * T; var rest: Vector3 = g.a + g.b; var pole: Vector3 = (g.a as Vector3) - rest * ((g.a as Vector3).dot(rest) / rest.length_squared())
		if pole.length() < .15: pole = Vector3(0, 0, 1)
		pole.z += .02 * signf(pole.z); var r := ik(g.H, a, g.a, g.b, pole + Vector3(signf(g.A.x) * .12, 0, 0)); g.h.quaternion = r[0]; g.k.quaternion = (r[0] as Quaternion).inverse() * r[1]
		g.f.quaternion = (r[1] as Quaternion).inverse() * body.quaternion.inverse() * qh * Quaternion(Vector3.RIGHT, fp)
	# 上身
	var mw := 0.0; var ang := 0.0; var over := false
	if p.melee_stage >= 0:
		mw = 1.0; var t := p.melee_t; var k := smoothstep(.3, .52, t); ang = lerpf(1.95, -1.25, k) - smoothstep(.52, 1, t) * .25 + (1 - smoothstep(0, .3, t)) * -.5; over = p.melee_stage % 4 == 2 or (p.melee_last and p.melee_stage % 4 != 1)
		if p.melee_stage % 2 == 1 and not over: ang = -ang
	mw = _s("mw", mw, 22, dt); ang = _s("an", ang, 40, dt)
	var twist := mw * ang * (.12 if over else .4)
	chest.quaternion = qh.inverse() * Quaternion.from_euler(_cx + Vector3(stg * .45 - _pit * .3 * maxf(ar, al) + mw * (.18 if over else .06) * (1 - ang * .4) - _kick[0] * .05, _yaw * .75 + sin(phase * TAU) * .09 * walk + twist, sin(_t * 23) * stg * .02)); chest.position.y = br * .4
	neck.rotation = Vector3(-_pit * .5 + stg * .3, _yaw * .25 - twist * .8, 0)
	# 手臂
	var cq := chest.quaternion.inverse() * body.quaternion.inverse(); var aim := cq * Basis.from_euler(Vector3(-_pit, _yaw, 0)).get_rotation_quaternion()
	for i in 2:
		var g: Dictionary = arms[i]; var a_ := ar if i == 0 else al; var x: float = g.x
		if gunarm:
			var q := Quaternion.IDENTITY.slerp(aim, maxf(ar, al) * .9); q = q * Quaternion(Vector3.RIGHT, (1 - maxf(ar, al)) * .12 - _kick[i] * .09 + sin(phase * TAU + i * PI) * .06 * walk + stg * .5); g.s.quaternion = q; g.s.position = (g.S as Vector3) + q * Vector3(0, 0, -_kick[i] * .28); continue
		var R: float = (g.a as Vector3).length() + (g.b as Vector3).length(); var S: Vector3 = g.S; var wp := wR if i == 0 else wL; var melee: bool = i == 1 and spec.get("left", "") in MELEE; var pole := Vector3(x * .6, -.5, -.7)
		var idle := S + Vector3(x * .16 * R, -.66 * R + br * 2, .5 * R - skate * .25 * R + sin(phase * TAU + (PI if i else 0.0)) * .1 * R * walk); var iq := cq * Quaternion(Vector3.RIGHT, .3 - skate * .25)
		var ap := S + aim * Vector3(-x * .22 * R, -.2 * R, .74 * R) - aim * Vector3(0, 0, _kick[i] * .3); var aq := aim * Quaternion(Vector3.RIGHT, -_kick[i] * .1); var T := idle.lerp(ap, a_); var q := iq.slerp(aq, a_)
		if melee:  # 刀尖沿 +Y：待機時斜指前下方，揮砍時沿弧面掃過
			q = cq * Quaternion.from_euler(Vector3(1.95, x * .22, 0)); T = idle
			var tilt := Quaternion(Vector3.BACK, PI * .5) if over else Quaternion(Vector3.BACK, (.42 if p.melee_stage % 2 == 0 else -.3)); var d := tilt * Vector3(sin(ang), 0, cos(ang)); var bd := tilt * Vector3(sin(ang * 1.12), 0, cos(ang * 1.12)); var ed := (tilt * Vector3(-cos(ang), 0, sin(ang)) * (1.0 if over or p.melee_stage % 2 == 0 else -1.0)).normalized(); ed = (ed - bd * ed.dot(bd)).normalized()
			var sb := Basis(bd.cross(ed), bd, ed); T = T.lerp(S + Vector3(-x * .3 * R, .05 * R, .12 * R) + d * R * .86, mw); q = q.slerp(sb.get_rotation_quaternion(), mw)
		elif i == 1 and spec.get("left", "") == "pile": T = T.lerp(S + aim * Vector3(-x * .3 * R, -.1 * R, R * (.35 + .62 * smoothstep(.3, .42, p.melee_t))), mw); q = q.slerp(aim, mw)
		elif i == 1 and spec.get("left", "") == "shield": T = idle.lerp(S + aim * Vector3(-x * .55 * R, -.12 * R, .8 * R), maxf(gd, .25)); q = aim
		if stg > .01: T = T.lerp(S + Vector3(x * .1 * R, -.93 * R, .2 * R), stg * .8)
		var r := ik(S, T, g.a, g.b, pole); g.s.quaternion = r[0]; g.e.quaternion = (r[0] as Quaternion).inverse() * r[1]
		if wp: wp.position = S + (r[0] as Quaternion) * (g.a as Vector3) + (r[1] as Quaternion) * (g.b as Vector3); wp.quaternion = q
	for wh: Node3D in whips: wh.rotation.x = lerpf(wh.rotation.x, clampf(-.14 - _x.x * 1.6 + _xv.x * .1, -.8, .5) + sin(_t * 9) * .02 * walk, 1 - exp(-8 * dt)); wh.rotation.z = lerpf(wh.rotation.z, clampf(_x.z * 1.4, -.4, .4), 1 - exp(-8 * dt))
	# 噴焰
	var jt := maxf(p.boost, clampf(p.vy / 20.0, 0, 1) * air) + air * .25
	for m in jets:
		var v := _s("jet", jt, 12, dt / jets.size()); m.visible = v > .05; m.scale = Vector3(.8 + v * .5 + ru * .7, (.6 + v * 2.6 + ru * 3.0) * randf_range(.85, 1.15), .8 + v * .5 + ru * .7); m.rotation.x = -.5 - f * .8


func _s(k: String, to: float, r: float, dt: float) -> float: _k[k] = lerpf(_k.get(k, 0.0), to, 1 - exp(-r * dt)); return _k[k]
