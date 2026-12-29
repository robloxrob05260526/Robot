class_name Hud extends Control
## 戰鬥介面：全部畫在同一層，包含觸控按鍵、準星、敵機標記、傷害數字、雷達與字卡

const SPEAKER := {"芮娜": Color("a9d3ea"), "莉雅": Color("a5dcb6"), "凱因": Color("ff8a6e"), "賽拉芙": Color("d9c2f2"), "奧丁指揮部": Color("f0bd6c")}
const TUT := {1: ["{fwd}{lt}{back}{rt} 駕駛機體，滑鼠控制上身與準星", "左半邊按住拖曳移動，右半邊拖曳視角", "左搖桿移動，右搖桿視角"], 2: ["按 {dash} 瞬衝閃避，按住不放可突進飛行，朝準星方向衝", "點「瞬衝」閃避，按住不放可突進飛行，拖曳轉向", "按 LB 瞬衝，按住不放可突進飛行"], 3: ["按住 {right} 射擊，瞄準框會自動鎖定", "按住「射擊」不放，同一根手指拖曳就能瞄準", "按住 RT 射擊"], 4: ["按 {left} 近戰突進斬", "按「近戰」突進斬擊", "按 LT 近戰"], 5: ["按 {shoulder} 發射肩部武器，{view} 切換駕駛艙視角", "按「肩砲」發射肩部武器，右上角可切換駕駛艙視角", "按 RB 發射肩部武器，View 鍵切換駕駛艙視角"], 6: ["覺醒滿了按 {od}，覺醒中再按一次放必殺", "覺醒滿了按「覺醒」，再按一次放必殺", "覺醒滿了按 Y，再按一次放必殺"]}
var B: Battle; var pad: Pad; var W := 1280.0; var H := 720.0; var ins := Vector4.ZERO; var fr: Font = K.num; var fb: Font = K.bold; var pics := {}; var hp_l := 1.0; var bs_l := 1.0; var bs_u: Unit; var line := {}; var toast_ := ""; var toast_t := 0.0; var ban := {}; var cut := {}; var deny := {}; var fresh := {}; var was := {}; var t := 0.0; var edit := false; var sel := "right"; var fade := 0.0


func _init(p: Pad) -> void: pad = p; mouse_filter = MOUSE_FILTER_IGNORE
func _ready() -> void: K.full(self); pad.pressed.connect(_press); visible = false; theme = K.theme()
func start(b: Battle) -> void:
	B = b; visible = true; hp_l = 1; bs_l = 1; line = {}; ban = {}; cut = {}; toast_t = 0; fade = 1.0; pics = {}
	for k in ["right", "left", "shoulder"]: pics[k] = K.img("p_" + str(Sv.worn(k).id))
	pad.hide = {}
	for i in 3:
		if b.skills[i]: pics["sk%d" % (i + 1)] = K.img("s_" + b.skills[i].id)
		else: pad.hide["sk%d" % (i + 1)] = true
	b.line.connect(func(w: String, x: String) -> void: line = {"w": w, "x": x, "t": 2.4 + x.length() * .09}; Au.play("radio", null, .5)); b.toast.connect(func(x: String) -> void: toast_ = x; toast_t = 1.8); b.banner.connect(func(x: String, s: String, k: String) -> void: ban = {"x": x, "s": s, "k": k, "t": 0.0}); b.skill_cast.connect(func(d: Dictionary) -> void: cut = {"d": d, "t": 0.0, "im": K.img("s_" + str(d.id))}; ban = {}); resize()
func stop() -> void: B = null; visible = false
func resize() -> void: W = size.x; H = size.y; pad.place(W, H, ins); var s := 50.0; pad.pause_r = Rect2(W - ins.z - s - 14, 14 + ins.y, s, s); pad.view_r = Rect2(W - ins.z - s - 14, 22 + ins.y + s, s, s); queue_redraw()
func _press(b: String) -> void:
	if not B: return
	var p := B.player; var a: Dictionary = p.right if b == "right" else p.left if b == "left" else p.shoulder if b == "shoulder" else {}; var no: bool = (a.size() and a.rel > .2) or (b == "od" and p.od < 100 and p.od_t <= 0) or (b == "dash" and p.dry)
	if b.begins_with("sk"): var s: Variant = B.skills[int(b[2]) - 1]; no = s == null or s.cd > 0 or (p.energy < s.def.cost and p.od_t <= 0)
	if no:
		deny[b] = 1.0
		if b != "od": Au.play("denied", null, .6)
	elif b != "right": Au.play("tick", null, .7)
	if Sv.s.set.vibrate and pad.mode == "touch": Input.vibrate_handheld(25 if no else 10 if b == "right" else 16)
func _process(dt: float) -> void:
	if not visible: return
	t += dt; fade = maxf(0, fade - dt * 2.5)
	for q in [deny, fresh, pad.pop]:
		for k in q.keys():
			q[k] -= dt * 4
			if q[k] <= 0: q.erase(k)
	for q in [ban, cut]:
		if q.size(): q.t += dt
	if line.size():
		line.t -= dt
		if line.t < 0: line = {}
	toast_t -= dt; queue_redraw()


# ── 畫圖小工具 ──
func tx(p: Vector2, s: String, sz: float, c := K.INK, al := 0, f: Font = null, ol := 0) -> void:
	var F: Font = f if f else fr; var z := int(sz); var w := F.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x; p.x -= w * al * .5
	if ol: draw_string_outline(F, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, ol, Color(.03, .04, .05, .75 * c.a))
	draw_string(F, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
func bar(r: Rect2, v: float, c: Color, lag := -1.0) -> void:
	draw_rect(r.grow(1.5), Color(.03, .04, .045, .62))
	if lag > v: draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(lag, 0, 1), r.size.y)), Color(1, .93, .85, .75))
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0, 1), r.size.y)), c)
func disc(c: Vector2, r: float, tex: Texture2D, m: Color, fit := false) -> void:
	var P := PackedVector2Array(); var V := PackedVector2Array(); var ts := tex.get_size(); var k := Vector2(minf(1, ts.y / ts.x), minf(1, ts.x / ts.y)) * .5
	if fit: draw_texture_rect(tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2), false, m); return
	for i in 36: var d := Vector2.from_angle(i * TAU / 36); P.append(c + d * r); V.append(Vector2(.5, .5) + d * k)
	draw_colored_polygon(P, m, V, tex)
func pie(c: Vector2, r: float, k: float, col: Color) -> void:
	if k <= .01: return
	var P := PackedVector2Array([c]); var n := maxi(3, int(40 * k))
	for i in n + 1: P.append(c + Vector2.from_angle(-PI / 2 - TAU * k * i / n) * r)
	draw_colored_polygon(P, col)
func pr(v: Vector3) -> Dictionary: var c := B.cam; var back := c.is_position_behind(v); var p := c.unproject_position(v) if not back else Vector2(-999, -999); return {"p": p, "on": not back and Rect2(0, 0, W, H).has_point(p), "back": back}


## 進場前把這一場會用到的字先畫一遍，戰鬥中跳字幕、警告時才不用臨時產生字形
var _pre := []
func warm(b: Battle) -> void:
	var g := get_theme_default_font(); var cf: Dictionary = b.cfg; var add := func(s_: String, z: int, F: Font, ol := 0) -> void: _pre.append([s_, z, F, ol])
	for l: Dictionary in cf.intro + cf.mid + cf.outro: add.call(l.t, 23, g); add.call(l.who, 21, fb)
	for s_: String in ["任務開始目標接近敵方增援抵達第一二三階段敵機限制解除覺醒終結技天穹崩落任務完成失敗敵軍來襲波", cf.title, cf.goal]: add.call(s_, 52, fb, 6); add.call(s_, 23, fb)
	for id: String in b._want: add.call(DB.enemies[id].name, 52, fb, 6); add.call(DB.enemies[id].name, 24, fb, 6)
	add.call("極限閃避敵機失衡！傷害提升電能不足完美格擋回收維修組件，AP 回復覺醒就緒反應爐已摧毀剩餘座部位破壞擊碎", 25, fb, 7); add.call("堅守反應爐第波敵機擊敗殲滅所有存活摧毀0123456789/:", 23, fb, 6)
	for z in [40, 27, 25, 34]: add.call("0123456789,.%m HIT", z, fr, 7 if z != 25 else 5)
	for s_: Variant in b.skills:
		if s_: add.call(s_.def.name, 44, fb, 7); add.call(s_.def.en, 24, fr, 5)
	B = b; visible = true; queue_redraw(); await get_tree().process_frame; await get_tree().process_frame; _pre = []; B = null; visible = false
func _draw() -> void:
	if _pre.size():
		for x: Array in _pre: tx(Vector2(20, 60), x[0], x[1], Color(1, 1, 1, .004), 0, x[2], x[3])
		return
	if edit: _pads(); return
	if not B or not is_instance_valid(B): return
	if B.white > .01: draw_rect(Rect2(0, 0, W, H), Color(1, .98, .94, minf(.8, B.white)))
	if B.hurt > .02: draw_texture_rect(_vig(), Rect2(0, 0, W, H), false, Color(.72, .07, .03, minf(.5, B.hurt * .6)))
	if B.state != "intro": _nums()
	if B.state == "play":
		_marks(); _status(); _radar(); _boss()
		if pad.mode == "touch": _pads()
		else: _tiles()
	_texts()
	if fade > 0: draw_rect(Rect2(0, 0, W, H), Color(.03, .04, .045, fade))


## 受擊時的畫面邊緣紅暈
var _vg: GradientTexture2D
func _vig() -> Texture2D:
	if not _vg: _vg = GradientTexture2D.new(); _vg.fill = GradientTexture2D.FILL_RADIAL; _vg.fill_from = Vector2(.5, .5); _vg.fill_to = Vector2(1.08, .5); _vg.gradient = Gradient.new(); _vg.gradient.offsets = [.45, 1.0]; _vg.gradient.colors = [Color(1, 1, 1, 0), Color.WHITE]
	return _vg
func _nums() -> void:
	if not Sv.s.set.numbers: return
	for n: Dictionary in B.nums:
		var s := pr(n.p)
		if s.back: continue
		var k: float = n.t / .85; var pop: float = 1.5 - n.t * 5.5 if n.t < .09 else 1.0; var c: Color = n.c; c.a = 1 - (k - .6) / .4 if k > .6 else 1.0; draw_set_transform(s.p + Vector2(0, -k * 46 - (8 if n.big else 0)), 0, Vector2.ONE * pop); tx(Vector2.ZERO, "閃避" if n.n < 0 else K.fmt(n.n), 40 if n.big else 27, c, 1, fb if n.n < 0 else fr, 7); draw_set_transform(Vector2.ZERO)
func _marks() -> void:
	var p := B.player; var t_ := B.lock; var hz := H / 720.0
	for u: Unit in B.units:
		if not u.alive or u == p: continue
		var c := K.GRN if u.team == 0 else K.AMB if u.objective else Color("ff5a4a"); var q := u.center(); var s := pr(q); var d := q.distance_to(p.position); var lk := u == t_
		if s.on:
			var top := pr(u.position + Vector3(0, u.h * 1.12, 0)); var y: float = top.p.y - 8 if top.on else s.p.y - 40
			if not lk: draw_colored_polygon(PackedVector2Array([Vector2(s.p.x - 7, y - 10), Vector2(s.p.x + 7, y - 10), Vector2(s.p.x, y)]), c)
			if u.hp < u.max_hp and not u.boss and not u.ace: bar(Rect2(s.p.x - 28, y - 24, 56, 4), u.hp / u.max_hp, c); bar(Rect2(s.p.x - 28, y - 17, 56, 2.5), 1.0 if u.stag_t > 0 else u.stag / u.stag_max, Color.WHITE if u.stag_t > 0 else Color("ffcf3f"))
		else:
			var an := atan2(q.x - p.position.x, q.z - p.position.z) - B.cy; var o := Vector2(W / 2 - sin(an) * minf(W, H) * .38, H / 2 - cos(an) * minf(W, H) * .38); draw_set_transform(o, -an); draw_colored_polygon(PackedVector2Array([Vector2(0, -13), Vector2(10, 7), Vector2(0, 2), Vector2(-10, 7)]), Color(c, 1.0 if lk else clampf(1.1 - d / 170, .3, .85))); draw_set_transform(Vector2.ZERO)
	var am := pr(p.aim); var cc: Vector2 = Vector2(W, H) / 2 if am.back else (am.p as Vector2).clamp(Vector2.ZERO, Vector2(W, H)); var hit := B.hit_t > 0; var kl := B.kill_t > 0; var col := Color("ff4a3a") if kl else Color("ffd25a") if hit else Color("f1eee6"); var sp := 9 + B.kick * 320 + (3 if hit else 0)
	for i in 4: var d := Vector2.from_angle(i * PI / 2 + (PI / 4 if hit or kl else 0.0)); draw_line(cc + d * sp, cc + d * (sp + 11), Color(0, 0, 0, .4), 5); draw_line(cc + d * sp, cc + d * (sp + 11), col, 2.6)
	draw_circle(cc, 2.2, col)
	if t_ and is_instance_valid(t_) and t_.alive:
		var s := pr(t_.center())
		if s.on:
			var d := t_.center().distance_to(p.position); var R := maxf(34, t_.h * .62 * H / (2 * tan(deg_to_rad(B.cam.fov / 2)) * maxf(4, t_.center().distance_to(B.cam.global_position)))); var c := Color("ff6a4c")
			for i in 4: var a := Vector2.from_angle(i * PI / 2 + PI / 4) * R * 1.414; var x := -signf(a.x) * R * .42; var y := -signf(a.y) * R * .42; draw_polyline(PackedVector2Array([s.p + a + Vector2(x, 0), s.p + a, s.p + a + Vector2(0, y)]), c, 2.6)
			tx(s.p + Vector2(R + 9, -R + 14), "%dm" % d, 25, Color("ffb09c"), 0, null, 5); draw_arc(s.p, R * 1.62, -2.3, -.84, 24, Color(.03, .04, .05, .5), 6); draw_arc(s.p, R * 1.62, -2.3, -2.3 + 1.46 * (1.0 if t_.stag_t > 0 else t_.stag / t_.stag_max), 24, Color.WHITE if t_.stag_t > 0 else Color("ffcf3f"), 4)
	for q: Dictionary in B.hurt_dir: var a: float = -(q.a - B.cy) - PI / 2; draw_arc(Vector2(W, H) / 2, minf(W, H) * .3, a - .26, a + .26, 20, Color(1, .23, .16, 1 - q.t), 9)


func _status() -> void:
	var p := B.player; var x := 18 + ins.x; var y := 14 + ins.y; var w := minf(330, W * .3); var hp := p.hp / p.max_hp; hp_l = maxf(hp, hp_l - .006); draw_rect(Rect2(x - 6, y - 4, w + 14, 104), Color(.05, .06, .066, .42)); tx(Vector2(x, y + 30), "AP", 22, K.DIM); tx(Vector2(x + 30, y + 32), K.fmt(maxf(0, p.hp)), 38, K.RED if hp < .3 else K.INK); tx(Vector2(x + w, y + 30), "/ " + K.fmt(p.max_hp), 22, K.DIM, 2)
	bar(Rect2(x, y + 40, w, 11), hp, K.RED if hp < .3 else Color("dfe3dc"), hp_l); bar(Rect2(x, y + 57, w, 7), p.energy / p.st.enCap, K.RED if p.dry else Color("6fb3d8")); bar(Rect2(x, y + 68, w, 3.5), 1.0 if p.stag_t > 0 else p.stag / p.stag_max, Color("ffcf3f")); var od: float = p.od_t / p.mods.odTime if p.od_t > 0 else p.od / 100.0; bar(Rect2(x, y + 77, w, 7), od, K.AMB if od < 1 and p.od_t <= 0 else Color("fff0cc")); tx(Vector2(x, y + 126), B.objective(), 23, K.INK, 0, fb, 6)
	if B.combo > 4: tx(Vector2(x, y + 164), "%d HIT" % B.combo, 34, K.AMB, 0, null, 6)
func _radar() -> void:
	var P := B.player.position; var pz := pad.pause_r; draw_rect(pz, Color(.05, .06, .066, .55))
	for i in 2: draw_rect(Rect2(pz.position + Vector2(15 + i * 13, 13), Vector2(7, 24)), K.INK)
	var vr := pad.view_r; var vc := vr.get_center(); var on := int(Sv.s.set.get("view", 0)) == 1; draw_rect(vr, Color(.05, .06, .066, .55)); draw_polyline(PackedVector2Array([vc + Vector2(-17, 12), vc + Vector2(-11, -11), vc + Vector2(11, -11), vc + Vector2(17, 12), vc + Vector2(-17, 12)]), K.AMB if on else K.INK, 3, true); draw_line(vc + Vector2(-7, 5), vc + Vector2(7, 5), K.AMB if on else K.INK, 3)
	if pad.mode == "key": tx(vr.position + Vector2(47, 48), Pad.key_of("view"), 16, K.DIM, 2)
	var R := 62.0; var c := Vector2(pz.position.x - R - 14, 14 + ins.y + R); var k := R / 150; draw_circle(c, R, Color(.05, .06, .066, .58)); draw_arc(c, R, 0, TAU, 48, Color(1, 1, 1, .55), 1.6); draw_arc(c, R / 2, 0, TAU, 32, Color(1, 1, 1, .18), 1); draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(-PI / 2 - .5) * R, c + Vector2(0, -R), c + Vector2.from_angle(-PI / 2 + .5) * R]), Color(1, 1, 1, .1))
	for u: Unit in B.units:
		if u.alive and u != B.player: var d := u.position - P; var a := atan2(d.x, d.z) - B.cy; draw_circle(c + Vector2(-sin(a), -cos(a)) * minf(150, Vector2(d.x, d.z).length()) * k, 6.0 if u.boss else 3.6, K.GRN if u.team == 0 else K.AMB if u.objective else Color("ff5a4a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(5, 6), c + Vector2(-5, 6)]), Color.WHITE)
func _boss() -> void:
	var u: Unit
	for x: Unit in B.units:
		if (x.boss or x.ace) and x.alive and x.team == 1: u = x; break
	if not u: return
	if u != bs_u: bs_u = u; bs_l = 1
	var r := u.hp / u.max_hp; bs_l = maxf(r, bs_l - .004); var w := minf(W * .36, 520); var x := (W - w) / 2; var y := 18 + ins.y; tx(Vector2(W / 2, y + 20), u.uname, 24, K.INK, 1, fb, 6); bar(Rect2(x, y + 30, w, 11), r, K.RED, bs_l); bar(Rect2(x, y + 46, w, 4), 1.0 if u.stag_t > 0 else u.stag / u.stag_max, Color.WHITE if u.stag_t > 0 else Color("ffcf3f"))


## 觸控按鍵：武器與技能用實景圖，外圈為彈量或能量，遮罩與數字為冷卻，完成時閃一下
func _pads() -> void:
	var p: Mech = B.player if B else null; var op: float = Sv.s.set.op
	if pad.stick_on: draw_circle(pad.base, 54 * pad.U, Color(.05, .06, .066, .38)); draw_arc(pad.base, 54 * pad.U, 0, TAU, 48, Color(1, 1, 1, .4), 2.5); draw_circle(pad.knob, 24 * pad.U, Color(.85, .87, .84, .82))
	elif not edit: var c := Vector2(W - 112 * pad.U - ins.z if Sv.s.set.lefty else 112 * pad.U + ins.x, H - 100 * pad.U - ins.w); draw_arc(c, 54 * pad.U, 0, TAU, 48, Color(1, 1, 1, .2), 2.5); draw_circle(c, 22 * pad.U, Color(1, 1, 1, .12))
	for b: String in pad.pads:
		if pad.hide.has(b) and not edit: continue
		var q: Dictionary = pad.pads[b]; var c: Vector2 = q.p; var dn := pad.held.has(b); var r: float = q.r * (.93 if dn else 1.0 + .05 * pad.pop.get(b, 0.0)); var ring := 0.0; var cool := 0.0; var num := ""; var off := false; var hot := false; var lab: String = Pad.NAME[b]; var rc := Color("e8eae5")
		if deny.has(b): c.x += sin(deny[b] * 26) * 7 * deny[b]
		if p:
			match b:
				"right", "left", "shoulder":
					var a: Dictionary = p.right if b == "right" else p.left if b == "left" else p.shoulder
					if a.is_empty(): continue
					var w: Dictionary = a.w
					if w.kind == "shield": ring = p.energy / p.st.enCap; off = p.dry; lab = "護盾"
					elif a.rel > 0: cool = a.rel / w.reload; num = "%.1f" % a.rel
					else: ring = a.chg / maxf(.01, w.get("charge", 1.0)) if a.chg > 0 else a.ammo / float(w.mag); num = "" if w.kind == "melee" else str(int(a.ammo))
					if w.kind == "melee": lab = "近戰"
				"dash": ring = p.energy / p.st.enCap; cool = p.dash_cd / .32 if p.dash_cd > 0 else 0.0; off = p.dry or p.energy < p.st.dashEn * p.mods.dashCost
				"jump": ring = p.energy / p.st.enCap; off = p.dry and not p.grounded
				"od": var on := p.od_t > 0; ring = p.od_t / p.mods.odTime if on else p.od / 100.0; hot = on or p.od >= 100; num = "" if hot else "%d%%" % p.od; lab = "必殺" if on else "覺醒"; rc = K.AMB
				"sk1", "sk2", "sk3":
					var s: Dictionary = B.skills[int(b[2]) - 1]; var free := p.od_t > 0; cool = s.cd / s.max; off = p.energy < s.def.cost and not free; ring = 1.0 if free else p.energy / s.def.cost; num = ("%.1f" if s.cd < 9.95 else "%.0f") % s.cd if s.cd > 0 else str(int(s.def.cost)); lab = s.def.short; rc = K.RC[s.def.rar]
		if cool <= 0 and was.get(b, 0.0) > 0: fresh[b] = 1.0
		was[b] = cool; var al := op * (.55 if off else 1.0); draw_circle(c + Vector2(0, 3), r + 2, Color(0, 0, 0, .3 * op)); draw_circle(c, r, Color(.1, .118, .128, .86 * op) if not dn else Color(.3, .26, .18, .95 * op)); var im: Texture2D = pics.get(b)
		if im: disc(c - Vector2(0, r * .08 if not b.begins_with("sk") else 0.0), r * (.76 if not b.begins_with("sk") else .93), im, Color(1, 1, 1, al) if cool <= 0 else Color(.45, .46, .48, al), not b.begins_with("sk"))
		else: _glyph(b, c - Vector2(0, r * .1), r * .42, Color(K.INK, al))
		if cool > 0: pie(c, r * .95, cool, Color(.02, .03, .035, .66 * op))
		draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, .2 * op), 4)
		if ring > 0 and cool <= 0: draw_arc(c, r, -PI / 2, -PI / 2 + TAU * minf(1, ring), 48, Color(rc, op * (.45 if off else .95)), 4.5)
		if hot: draw_arc(c, r + 6, 0, TAU, 48, Color(K.AMB, (.55 + .45 * sin(t * 7)) * op), 4)
		if fresh.has(b): draw_arc(c, r + (1 - fresh[b]) * 24, 0, TAU, 48, Color(1, 1, 1, fresh[b] * .8), 4)
		if edit and b == sel: draw_arc(c, r + 7, 0, TAU, 48, K.AMB, 4)
		var z := clampf(r * .3, 16, 26)
		if cool > 0 and num: tx(c + Vector2(0, r * .2), num, r * .62, Color.WHITE, 1, null, 7)
		elif num: tx(c + Vector2(0, -r * .5) if b.begins_with("sk") else c + Vector2(r * .62, -r * .5), num, z * 1.25, Color("ffe0a8") if b.begins_with("sk") else Color.WHITE, 1, null, 6)
		tx(c + Vector2(0, r * .72), lab, z, Color(1, 1, 1, op), 1, fb, 6)
func _glyph(b: String, c: Vector2, s: float, col: Color) -> void:
	var L := func(a: Array, w := 4.5) -> void:
		var q := PackedVector2Array()
		for i in range(0, a.size(), 2): q.append(c + Vector2(a[i], a[i + 1]) * s)
		draw_polyline(q, col, w, true)
	match b:
		"dash":
			for i in 3: L.call([-.8 + i * .55, -.55, -.35 + i * .55, 0, -.8 + i * .55, .55])
		"jump": L.call([-.6, .05, 0, -.65, .6, .05]); L.call([-.6, .65, 0, -.05, .6, .65])
		"lock":
			draw_arc(c, s * .6, 0, TAU, 32, col, 4, true)
			for i in 4: var d := Vector2.from_angle(i * PI / 2); draw_line(c + d * s * .4, c + d * s, col, 4)
		"od": draw_colored_polygon(PackedVector2Array([c + Vector2(.15, -.95) * s, c + Vector2(-.6, .15) * s, c + Vector2(-.05, .15) * s, c + Vector2(-.2, .95) * s, c + Vector2(.6, -.2) * s, c + Vector2(.05, -.2) * s]), Color(K.AMB, col.a))
		_: draw_circle(c, s * .5, col, false, 4)


## 鍵鼠與手把：右下為武器、中下為技能
func _tiles() -> void:
	var p := B.player; var y := H - 20 - ins.w; var i := 0
	for k: String in ["shoulder", "left", "right"]:
		var a: Dictionary = {"right": p.right, "left": p.left, "shoulder": p.shoulder}[k]
		if a.is_empty(): continue
		var r := Rect2(W - 288 - ins.z, y - 62 - i * 68, 270, 60); var w: Dictionary = a.w; draw_rect(r, Color(.05, .06, .066, .62)); draw_texture_rect(_fit(pics[k]), Rect2(r.position + Vector2(4, -4), Vector2(68, 68)), false, Color(1, 1, 1, .45 if a.rel > 0 else 1.0)); tx(r.position + Vector2(78, 26), DB.parts[Sv.worn(k).id].name, 18, K.DIM, 0, fb); var v: float = p.energy / p.st.enCap if w.kind == "shield" else a.chg / maxf(.01, w.get("charge", 1.0)) if a.chg > 0 else 1 - a.rel / w.reload if a.rel > 0 else a.ammo / float(w.mag); bar(Rect2(r.position + Vector2(78, 40), Vector2(120, 6)), v, K.AMB if a.rel > 0 else K.INK); tx(r.position + Vector2(262, 44), "" if w.kind == "shield" else "裝填" if a.rel > 0 else str(int(a.ammo)), 26 if a.rel > 0 else 36, K.INK, 2, fb if a.rel > 0 else fr); i += 1
		if pad.mode == "key": tx(r.position + Vector2(262, 12), Pad.key_of(k), 14, K.AMB, 2, fb)
	if pad.mode == "key": _keys(y)
	var n := 0
	for j in 3:
		var s: Variant = B.skills[j]
		if s == null: continue
		var r := Rect2(W / 2 - 162 + j * 112, y - 78, 100, 76); var no: bool = p.energy < s.def.cost and p.od_t <= 0; draw_rect(r.grow(3), Color(.05, .06, .066, .7)); draw_texture_rect(pics["sk%d" % (j + 1)], Rect2(r.position, Vector2(100, 56)), false, Color(.4, .4, .42) if s.cd > 0 or no else Color.WHITE); draw_rect(Rect2(r.position + Vector2(0, 56 * (1 - s.cd / s.max)), Vector2(100, 56 * s.cd / s.max)), Color(0, 0, 0, .5)); draw_rect(r.grow(3), Color(K.RC[s.def.rar], .7), false, 2); tx(r.position + Vector2(4, 22), Pad.key_of("sk%d" % (j + 1)) if pad.mode == "key" else ["←", "↑", "→"][j], 24, K.AMB, 0, null, 6); tx(r.position + Vector2(50, 73), s.def.short, 17, K.INK, 1, fb); tx(r.position + Vector2(97, 20), str(int(s.def.cost)), 21, Color("9fd2ee"), 2, null, 6)
		if s.cd > 0: tx(r.position + Vector2(50, 42), "%.1f" % s.cd if s.cd < 9.95 else "%.0f" % s.cd, 34, Color.WHITE, 1, null, 7)
		n += 1
## 左下角：速度、姿態與動作鍵提示
func _keys(y: float) -> void:
	var p := B.player; var x := 22 + ins.x; var sp := Vector2(p.vel.x, p.vel.z).length(); draw_rect(Rect2(x - 6, y - 96, 268, 96), Color(.05, .06, .066, .5)); tx(Vector2(x + 4, y - 58), "%d" % (sp * 3.6), 40); tx(Vector2(x + 78, y - 60), "km/h", 18, K.DIM); tx(Vector2(x + 128, y - 60), "高度 %d" % p.position.y, 18, K.DIM, 0, fb)
	var c := Vector2(x + 228, y - 66); var rel: float = wrapf(p.rig._hw - B.cy, -PI, PI); draw_arc(c, 19, 0, TAU, 28, Color(1, 1, 1, .25), 2); draw_line(c, c + Vector2(-sin(rel), -cos(rel)) * 19, K.AMB, 4); draw_line(c, c + Vector2(0, -19), K.INK, 2)
	var q := x + 4
	for a: Array in [["dash", "瞬衝", 1.0 - clampf(p.dash_cd / .32, 0, 1) if not p.dry else .2], ["jump", "升空", 1.0], ["od", "覺醒", 1.0 if p.od >= 100 or p.od_t > 0 else .4], ["walk", "步行" if Sv.s.set.get("walk", false) else "推進", 1.0]]: tx(Vector2(q, y - 28), Pad.key_of(a[0]), 17, Color(K.AMB, a[2])); tx(Vector2(q, y - 9), a[1], 17, Color(K.INK, a[2]), 0, fb); q += 65
func _fit(x: Texture2D) -> Texture2D: return x


## 中文逐字換行，標點不放在行首
var _wc := {}
func _wrap(t_: String, w: float) -> PackedStringArray:
	var key := "%d|%s" % [int(w), t_]
	if not _wc.has(key): _wc = {key: _wrap_(t_, w)}
	return _wc[key]
func _wrap_(t_: String, w: float) -> PackedStringArray:
	var o := PackedStringArray(); var c := ""; var F := get_theme_default_font()
	for ch in t_:
		if c and F.get_string_size(c + ch, 0, -1, 23).x > w and ch not in "，。？！、；：」）…": o.append(c); c = ""
		c += ch
	o.append(c); return o
func _texts() -> void:
	var tch := pad.mode == "touch"
	if line.size(): var por := H > W; var y := (156 if por else 104) + ins.y if tch else H - 176; var w := W - 28 if por else minf(W * .46, 760); var z := 23.0; var a := minf(1, line.t * 3); var c: Color = SPEAKER.get(line.w, Color("ffb35a")); var L := _wrap(line.x, w - 28).size(); draw_rect(Rect2((W - w) / 2, y, w, 42 + L * 30), Color(.04, .05, .055, .66 * a)); draw_rect(Rect2((W - w) / 2, y, 4, 42 + L * 30), Color(c, a)); tx(Vector2((W - w) / 2 + 16, y + 28), line.w, 21, Color(c, a), 0, fb); var rows := _wrap(line.x, w - 28); for n in rows.size(): draw_string(get_theme_default_font(), Vector2((W - w) / 2 + 16, y + 58 + n * 30), rows[n], HORIZONTAL_ALIGNMENT_LEFT, -1, int(z), Color(K.INK, a))
	if toast_t > 0: var a := minf(1, toast_t * 3); tx(Vector2(W / 2, H * .66), toast_, 25, Color(K.INK, a), 1, fb, 7)
	if ban.size() and ban.t < 2.6:
		var k: float = ban.t; var a := minf(1, k * 6) * minf(1, (2.6 - k) * 3); var o := (1 - smoothstep(0, .22, k)) * 60; var boss: bool = ban.k == "boss"; var y := H * .32; draw_rect(Rect2(0, y - 62, W, 116), Color(.12 if boss else .04, .05, .055, .5 * a)); draw_rect(Rect2(0, y - 62, W, 2), Color(K.RED if boss else K.AMB, a)); draw_rect(Rect2(0, y + 52, W, 2), Color(K.RED if boss else K.AMB, a)); tx(Vector2(W / 2 + o, y + 8), ban.x, 52, Color(1, 1, 1, a), 1, fb, 6); tx(Vector2(W / 2 - o, y + 42), ban.s, 23, Color(K.RED.lightened(.3) if boss else K.AMB, a), 1, fb)
	if cut.size() and cut.t < 1.25:  # 施放時的切入字卡；SSR 以上附技能實景
		var k: float = cut.t; var a := minf(1, k * 9) * minf(1, (1.25 - k) * 5); var d: Dictionary = cut.d; var o := (1 - smoothstep(0, .13, k)) * 260 - k * 14; var y := H * .3; var x := ins.x - o; var c: Color = K.RC[d.rar]; var im: Texture2D = cut.im; var hh := 104.0; var P := PackedVector2Array([Vector2(x, y), Vector2(x + 470, y), Vector2(x + 430, y + hh), Vector2(x, y + hh)])
		if d.rar >= 2 and im: draw_colored_polygon(P, Color(.75, .75, .78, a), PackedVector2Array([Vector2(0, .3), Vector2(1, .3), Vector2(.91, .7), Vector2(0, .7)]), im); draw_colored_polygon(PackedVector2Array([P[0], Vector2(x + 300, y), Vector2(x + 260, y + hh), P[3]]), Color(.03, .035, .04, .5 * a))
		else: draw_colored_polygon(P, Color(.05, .06, .066, .78 * a))
		draw_line(P[1], P[2], Color(c, a), 5); tx(Vector2(x + 30, y + 58), d.name, 44, Color(1, 1, 1, a), 0, fb, 7); tx(Vector2(x + 32, y + 88), d.en, 24, Color(c.lightened(.2), a), 0, null, 5)
	if B.state == "play" and B.tut > 0 and TUT.has(B.tut):
		var s: String = TUT[B.tut][{"key": 0, "touch": 1, "pad": 2}[pad.mode]]
		for q: String in Pad.BIND: s = s.replace("{%s}" % q, Pad.key_of(q))
		var w := fb.get_string_size(s, 0, -1, 25).x + 50; var y := H * .7 if not tch else H * .27 if H > W else H * .36; draw_rect(Rect2((W - w) / 2, y - 32, w, 48), Color(.15, .12, .06, .85)); draw_rect(Rect2((W - w) / 2, y - 32, w, 48), K.AMB, false, 2); tx(Vector2(W / 2, y + 1), s, 25, K.INK, 1, fb)


## 自訂按鍵：拖曳移動、滑桿調大小
func edit_keys(done: Callable) -> void:
	var had := visible; edit = true; visible = true; mouse_filter = MOUSE_FILTER_STOP; resize(); var S: Dictionary = Sv.s.set; var nm := K.text(Pad.NAME[sel], 24, K.AMB, true); nm.custom_minimum_size.x = 100; var sl := [null]; var cur := func(b: String) -> Dictionary: return S.pos.get(b, {"x": Pad.LAY[b][0], "y": Pad.LAY[b][1], "s": 1.0})
	var g := [Vector2.ZERO, false]
	sl[0] = Menu.Slide.make(cur.call(sel).s, .6, 1.8, func(v: float, _e: bool) -> void: var c: Dictionary = cur.call(sel); c.s = v; S.pos[sel] = c; resize()); sl[0].custom_minimum_size.x = 200
	var bar_ := K.panel(K.row([nm, K.text("拖曳按鍵可移動　大小", 20, K.DIM), sl[0], K.btn("還原預設", func() -> void: S.pos = {}; sl[0].v = 1.0; sl[0].queue_redraw(); resize()), K.btn("完成", func() -> void: bar_done(done, had), "pri")], 12), K.box(Color(.085, .1, .11, .97), K.LINE, 1, 12)); bar_.name = "bar"; add_child(bar_); bar_.set_anchors_and_offsets_preset(PRESET_CENTER_TOP); bar_.grow_horizontal = GROW_DIRECTION_BOTH; bar_.offset_top = 14 + ins.y
	var on := func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == 1:
			g[1] = false
			if not e.pressed: return
			var best := 1.0
			for b: String in pad.pads:
				var k: float = e.position.distance_to(pad.pads[b].p) / (pad.pads[b].r + 14)
				if k < best: best = k; sel = b; g[0] = pad.pads[b].p - e.position; g[1] = true
			nm.text = Pad.NAME[sel]; sl[0].v = cur.call(sel).s; sl[0].queue_redraw(); Au.play("tick")
		elif e is InputEventMouseMotion and g[1]:
			var r: float = pad.pads[sel].r; var p: Vector2 = (e.position + g[0]).clamp(Vector2(r, r), Vector2(W - r, H - r)); var k: float = pad.U * S.btn; var c: Dictionary = cur.call(sel); c.x = (p.x - ins.x if S.lefty else W - ins.z - p.x) / k; c.y = (H - ins.w - p.y) / k; S.pos[sel] = c; resize()
	gui_input.connect(on); set_meta("on", on)
func bar_done(done: Callable, had: bool) -> void: edit = false; get_node("bar").queue_free(); gui_input.disconnect(get_meta("on")); mouse_filter = MOUSE_FILTER_IGNORE; visible = had; Sv.store(); resize(); done.call()
