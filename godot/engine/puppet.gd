class_name Puppet extends Mech
## 線上對手的機體：位置與姿態跟著網路狀態走，開火與近戰以累計次數重播，因此掉包也不會漏掉

const SLOTS := ["right", "left", "shoulder"]
var net_pos := Vector3.ZERO; var net_vel := Vector3.ZERO; var net_t := 0.0; var view := 0.0; var fl := 0; var cnt := [0, 0, 0, 0, 0]; var had := [0, 0, 0, 0, 0]; var ready_ := false; var stage := 0; var ov := [-9, 0.0]; var chg := [0.0, 0.0, 0.0]
enum {BOOST = 1, JUMP = 2, INV = 4, GUARD = 8, HOLD = 16, WARD = 32, FIRE_R = 64, FIRE_L = 128, LAST = 256, MELEE = 512, DEAD = 1024, RUSH = 2048}


## 自己這台的狀態，壓成一個數字陣列
static func pack(m: Mech, round_: int, cy: float) -> Array:
	var c := m.ctl; var f := (BOOST if c.boost else 0) | (JUMP if c.jump else 0) | (INV if m.inv > .03 else 0) | (GUARD if m.guard_on else 0) | (HOLD if m.hold > 0 else 0) | (WARD if m.ward > 0 else 0) | (FIRE_R if c.right else 0) | (FIRE_L if c.left else 0) | (LAST if m.melee.get("last", false) else 0) | (MELEE if m.melee else 0) | (0 if m.alive else DEAD) | (RUSH if m.rushing else 0)
	var r := func(v: float) -> float: return snappedf(v, .01)
	var ch := func(a: Dictionary) -> float: return r.call(a.chg / a.w.charge) if a and a.w.get("charge", 0.0) > 0 else 0.0
	var ct: Array = m.get_meta("cnt", [0, 0, 0, 0, 0]); var o := {} if m.melee else m.over
	return [round_, f, r.call(m.position.x), r.call(m.position.y), r.call(m.position.z), r.call(m.vel.x), r.call(m.vel.y), r.call(m.vel.z), r.call(m.yaw), r.call(c.face), r.call(c.pitch), r.call(cy), r.call(m.aim.x), r.call(m.aim.y), r.call(m.aim.z), roundi(m.hp), roundi(m.stag), r.call(m.stag_t), r.call(m.od_t), r.call(m.ult), m.melee.get("stage", 0), o.get("stage", -9), r.call(o.get("t", 0.0)), ch.call(m.right), ch.call(m.left), ch.call(m.shoulder)] + ct
const LEN := 31


func feed(s: Array, age: float, round_: int) -> void:
	if s.size() != LEN or int(s[0]) != round_: return
	for x: Variant in s:
		if not (x is float) or not is_finite(x): return
	fl = int(s[1]); net_pos = Vector3(s[2], s[3], s[4]).limit_length(400); net_vel = Vector3(s[5], s[6], s[7]).limit_length(260); net_t = age; ctl.face = s[9]; ctl.pitch = clampf(s[10], -1.5, 1.5); view = s[11]; aim = Vector3(s[12], s[13], s[14]).limit_length(900); hp = clampf(s[15], 0, max_hp); stage = int(s[20]); ov = [int(s[21]), s[22]]; chg = [s[23], s[24], s[25]]
	stag = clampf(s[16], 0, stag_max)
	if s[17] > 0 and stag_t <= 0: B.stagger_fx(self)
	stag_t = s[17]
	if s[18] > 0 and od_t <= 0 and alive: Au.play("powerup", position); B.fx.wave(position, 30, .7); B.fx.dust(position, 14, 2, 26)
	od_t = s[18]
	if s[19] > ult + .3: Au.play("charge", position, 1, .8)
	ult = s[19]; ward = maxf(ward, .12) if fl & WARD else 0.0; inv = .08 if fl & INV else 0.0; hold = .1 if fl & HOLD else 0.0
	for i in 5: cnt[i] = int(s[26 + i])
	if not ready_: ready_ = true; had = cnt.duplicate(); position = net_pos; yaw = s[8]


func tick(dt: float) -> void:
	if not alive:
		super.tick(dt)
		if gone: gone = false; visible = false  # 留到下一局重建，戰鬥流程還會讀它的狀態
		return
	net_t += dt; energy = st.enCap; dry = false; en_wait = 0; vel = net_vel; var v2 := Vector2(vel.x, vel.z); var k := v2.limit_length(1) if v2.length() > 2 else Vector2.ZERO
	ctl.x = k.x; ctl.z = k.y; ctl.boost = fl & BOOST != 0; ctl.jump = fl & JUMP != 0 and not grounded; ctl.dash = false; ctl.right = false; ctl.shoulder = false; ctl.left = left and left.w.kind == "shield" and fl & GUARD != 0
	_rushing(dt)
	if fl & FIRE_R: aim_r = .3
	if fl & FIRE_L and left and left.w.kind not in ["melee", "shield"]: aim_l = .3
	if cnt[3] != had[3]: had[3] = cnt[3]; ctl.dash = true; dash_cd = 0.0
	if cnt[4] != had[4] and left and left.w.kind == "melee": had[4] = cnt[4]; left.ammo = 9; left.rel = 0.0; melee_wait = 0.0; start_melee(clampi(stage, 0, 7)); melee.last = fl & LAST != 0
	if not melee: over = {"stage": ov[0], "t": ov[1]} if ov[0] > -9 else {}
	if left and left.w.kind == "melee": left.rel = 0.0
	super.tick(dt)
	if stag_t <= 0:
		for i in 3: _guns(i, dt)
	# 以速度外推到現在，再平滑靠過去；差太遠代表瞬移或重生，直接對齊
	var want := net_pos + net_vel * minf(net_t, .22); want.y = maxf(want.y, B.arena.hy(want.x, want.z)); var d := want - position
	position = want if d.length() > 28 else position + d * (1 - exp(-13 * dt)); vel = net_vel
## 突進飛行的姿態與噴焰
func _rushing(dt: float) -> void:
	var on := fl & RUSH != 0
	if vel.length() > 1: rush_d = vel.normalized()
	if on and not rushing: B.fx.cone(center() + rush_d * 3, rush_d, 15 * sc, .5); _flare(2.0); Au.play("dash", position, 1.0, .8); Au.play("thunder", position, .35, 1.6)
	rushing = on; rush_k = move_toward(rush_k, 1.0 if on else 0.0, dt * 5)
	if not on: return
	if randf() < dt * 40: B.fx.p(center() - rush_d * 3 + Fx.rnd(1), -rush_d * 14, 2.2, 4.6, .26, Color(1, .8, .6), Fx.FIRE, false, 0, 3)
	if randf() < dt * 26: B.fx.smoke(center() - rush_d * 4, Vector3.ZERO, 2.4, 6, .8, Color(.85, .84, .82), .22)
func _guns(i: int, dt: float) -> void:
	var a: Dictionary = [right, left, shoulder][i]
	if a.is_empty() or a.w.kind in ["melee", "shield"]: return
	a.rel = 0.0; a.ammo = maxi(2, a.w.mag); var n: int = cnt[i] - had[i]
	if n < 0 or n > 6: had[i] = cnt[i] - 1; n = 1
	if chg[i] > 0 and n == 0:
		var q := muzzle(SLOTS[i]); B.fx.p(q, Vector3.ZERO, .8 + chg[i] * 1.8, .3, .06, Color(.74, .83, 1) * (2 + chg[i] * 3), Fx.FLARE)
		if a.w.kind == "rail": B.fx.sight(q, aim, chg[i])
	if n > 0 and (a.cd <= dt or n > 1): had[i] += 1; a.cd = 0.0; a.spin = 1.0; a.chg = a.w.get("charge", 0.0); fire(a, SLOTS[i], dt); a.chg = 0.0
