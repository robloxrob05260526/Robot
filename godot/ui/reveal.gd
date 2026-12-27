class_name Reveal extends Control
## 抽獎演出：補給艙門解鎖，依最高稀有度漏光並炸開，技能卡逐張砸落；SSR 以上先蓋牌再翻開，UR 另有全幅特寫

const GLOW := [Color("becdd6"), Color("60b2f0"), Color("ffba54"), Color("ff5c58")]
var menu: Menu; var res := []; var best := 0; var t := 0.0; var stage := 0; var sparks := []; var shake := 0.0; var idx := 0; var ct := 0.0; var hero := -1; var hero_t := 0.0; var cards := []; var done := false; var T := 1.15; var _snd := {}


func _ready() -> void:
	set_meta("keep", true); K.full(self); best = res.map(func(r: Dictionary) -> int: return r.rar).max(); T = 1.15 + (.42 if best >= 2 else 0.0) + (.38 if best == 3 else 0.0); var b := K.btn("略過", finish); b.name = "skip"; add_child(b); b.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT); b.grow_horizontal = GROW_DIRECTION_BEGIN; b.grow_vertical = GROW_DIRECTION_BEGIN; b.offset_right = -24; b.offset_bottom = -20
func burst(p: Vector2, n: int, sp: float, c: Color, h := 0.0) -> void:
	for i in n: var v := Vector2.from_angle(randf() * TAU) * sp * (.2 + randf()); v.y -= sp * .25; sparks.append({"p": p + Vector2(0, randf_range(-h, h)), "v": v, "t": 0.0, "l": .4 + randf() * .9, "s": 1.5 + randf() * 3, "c": c})
func once(k: String, at: float, f: Callable) -> void:
	if t >= at and not _snd.has(k): _snd[k] = true; f.call()
func slot(i: int) -> Rect2:
	var n := res.size(); var c := mini(n, 5 if size.x > size.y else 2); var rows := ceili(n / float(c)); var w := minf(size.x * .92 / c - 14, 300 if n > 1 else 560); var h := minf(w * .78, (size.y * .8 / rows) - 14); w = minf(w, h / .7); var r := i / c; var o := Vector2(size.x / 2 - (c * (w + 14) - 14) / 2, size.y * .44 - (rows * (h + 14) - 14) / 2); return Rect2(o + Vector2((i % c) * (w + 14), r * (h + 14)), Vector2(w, h))
func _process(dt: float) -> void:
	t += dt; shake = maxf(0, shake - dt * 3); hero_t += dt
	for s: Dictionary in sparks: s.t += dt; s.v.y += 900 * dt; s.v *= 1 - dt; s.p += s.v * dt
	sparks = sparks.filter(func(s: Dictionary) -> bool: return s.t < s.l); var m := size / 2
	if stage == 0:
		once("a", .06, func() -> void: Au.play("latch"); Au.play("scan", null, .8)); once("b", .42, func() -> void: Au.play("charge", null, 1, .8)); once("c", .7, func() -> void: Au.play("reload"); shake = .4)
		if best >= 2: once("d", 1.08, func() -> void: shake = .9; Au.play("siren" if best == 3 else "alert"); burst(m, 40, 420, GLOW[best], size.y * .4))
		if t >= T: stage = 1; ct = -.35; Au.play("metalbig"); Au.play("slam", null, .7); shake = 1.2; burst(m, 110, 760, GLOW[best], size.y * .4); burst(m, 50, 520, Color(1, .89, .75), size.y * .4)
	elif stage == 1 and not done and hero < 0:
		ct += dt
		if ct >= 0 and idx < res.size():
			var r: Dictionary = res[idx]; var c := slot(idx).get_center()
			if cards.size() <= idx: cards.append({"t": 0.0, "f": 0.0 if r.rar >= 2 else 1.0}); Au.play("latch" if r.rar < 2 else "charge", null, 1, .9 + idx * .03 if r.rar < 2 else 1.2); burst(c, 8 + r.rar * 10, 260, GLOW[r.rar]); ct = 0
			var wait := .14 if r.rar < 2 else .5 if r.rar == 2 else .8
			if ct >= wait:
				if r.rar == 3 and not _snd.has("h%d" % idx): _snd["h%d" % idx] = true; hero = idx; hero_t = 0; shake = 1.4; Au.play("bassboom"); Au.play("bigboom"); burst(m, 150, 900, GLOW[3]); burst(m, 60, 600, Color(1, .91, .78)); return
				if r.rar >= 2: cards[idx].f = .01; burst(c, 60, 520, GLOW[r.rar]); Au.play("metalbig", null, .8); shake = .7
				idx += 1; ct = -.3 if r.rar >= 2 else 0.0
		elif idx >= res.size() and ct > .4: finish()
	for c: Dictionary in cards:
		c.t += dt
		if c.f > 0: c.f = minf(1, c.f + dt * 5)
	queue_redraw()
func finish() -> void:
	if done: return
	done = true; stage = 1; hero = -1; idx = res.size()
	while cards.size() < res.size(): cards.append({"t": 1.0, "f": 1.0})
	for c: Dictionary in cards: c.f = maxf(c.f, .01)
	get_node("skip").queue_free(); var n := res.size(); var can: bool = Sv.s.credits >= Sv.draw_cost(n).credits; var b := K.row([K.btn("完成", func() -> void: _close(); menu.go("skill")), K.btn("前往配裝", func() -> void: _close(); menu.sk_tab = "load"; menu.sk_frame = ""; menu.sk_sel = res.reduce(func(a: Dictionary, x: Dictionary) -> Dictionary: return x if x.rar > a.rar else a).id; var e: int = Sv.s.sk.load[Sv.frame_of()].find(null); menu.sk_slot = maxi(0, e); menu.go("skill")), K.btn(K.row([K.text("再抽 %d 次" % n, 24, Color("1c1408"), true), menu.tix_cost(n)], 12), func() -> void: _close(); menu.go("skill"); menu.pull(n), "pri", not can)], 12, BoxContainer.ALIGNMENT_CENTER); add_child(b); b.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); b.grow_vertical = GROW_DIRECTION_BEGIN; b.offset_bottom = -20
func _close() -> void: get_parent().remove_child(self); queue_free()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and hero >= 0 and hero_t > .35: hero = -1; ct = 9
func label(r: Dictionary) -> String: return "滿級，換得 %d 晶片" % r.chips if r.chips else "Lv.%d 升至 Lv.%d" % [r.from, r.lv] if r.from else "新技能"


func _s(p: Vector2, s: String, z: int, c: Color, f: Font = K.bold, al := 0.0) -> void: var w := f.get_string_size(s, 0, -1, z).x; p.x -= w * al; draw_string_outline(f, p, s, 0, -1, z, 6, Color(0, 0, 0, .7 * c.a)); draw_string(f, p, s, 0, -1, z, c)
func _cover(im: Texture2D, r: Rect2, c := Color.WHITE) -> void: var ts := im.get_size(); var k := maxf(r.size.x / ts.x, r.size.y / ts.y); var q := r.size / k; draw_texture_rect_region(im, r, Rect2((ts - q) / 2, q), c)
func _draw() -> void:
	var o := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake * 16; var g: Color = GLOW[best]; draw_rect(Rect2(Vector2.ZERO, size), Color("0a0d0f")); draw_set_transform(o)
	if stage == 0 or t < T + .5:
		var k := smoothstep(0, .42, t - T); var leak := smoothstep(.42, T, t); var w := size.x / 2; draw_rect(Rect2(w - 200 * leak, 0, 400 * leak, size.y), Color(g, .22 * leak)); draw_rect(Rect2(w - 14 * leak - k * w, 0, 28 * leak + k * w * 2, size.y), Color(g.lightened(.5), 1 - k * .8))
		for s in [-1.0, 1.0]:
			var x: float = w + s * k * w * 1.1 - (w + 40 if s < 0 else 0.0) + s * 3 * leak; draw_texture_rect(K.plate, Rect2(x, -20, w + 40, size.y + 40), true, Color(1.5, 1.6, 1.65))
			for i in 4: draw_rect(Rect2(x + 40, size.y * (.12 + i * .21), w - 60, size.y * .15), Color(1, 1, 1, .035)); draw_rect(Rect2(x + 40, size.y * (.12 + i * .21), w - 60, size.y * .15), Color(0, 0, 0, .5), false, 3)
			draw_rect(Rect2(x + (w + 14 if s < 0 else 0.0), -20, 26, size.y + 40), Color(.75, .55, .16))
			for i in 40: draw_line(Vector2(x + (w + 14 if s < 0 else 0.0), i * 36 - 20), Vector2(x + (w + 40 if s < 0 else 26.0), i * 36 - 2), Color(.08, .08, .08), 12)
		if k < .05:
			var c := size / 2; var a := smoothstep(.06, .5, t) * 2.1; draw_circle(c, 104, Color("22292d")); draw_arc(c, 104, 0, TAU, 64, Color("7d888e"), 5); draw_arc(c, 82, 0, TAU * leak, 64, g, 9)
			for i in 3: var d := Vector2.from_angle(a + i * TAU / 3); draw_line(c + d * 24, c + d * 70, Color("aab4b9"), 20)
	if stage == 1:
		draw_circle(size / 2, size.y * .7, Color(g, .05))
		for i in cards.size():
			var c: Dictionary = cards[i]; var r := slot(i); var q: Dictionary = res[i]; var d: Dictionary = DB.skills[q.id]; var z := 1 + (1 - smoothstep(0, .16, c.t)) * .7; var f: float = c.f; var sx := absf(cos(PI * (1 - f))) if q.rar >= 2 else 1.0; var face: bool = f > .5 or q.rar < 2; var R := Rect2(r.get_center() - Vector2(r.size.x * z * sx, r.size.y * z) / 2, Vector2(r.size.x * z * sx, r.size.y * z)); var col: Color = K.RC[q.rar]
			if q.rar >= 2: draw_rect(R.grow(9 + 3 * sin(t * 5)), Color(GLOW[q.rar], .22))
			draw_rect(R.grow(3), col)
			if not face: draw_texture_rect(K.plate, R, false, Color(1.7, 1.75, 1.8)); draw_circle(R.get_center(), R.size.y * .16 * sx, Color(GLOW[q.rar], .9)); continue
			var im := K.img("s_" + str(q.id))
			if im: _cover(im, R)
			if sx < .8: continue
			var fs := clampf(r.size.x * .095, 18, 34); draw_rect(Rect2(R.position.x, R.end.y - fs * 2.5, R.size.x, fs * 2.5), Color(.04, .05, .055, .8)); _s(Vector2(R.position.x + 10, R.end.y - fs * 1.35), d.name, int(fs), Color.WHITE); _s(Vector2(R.position.x + 10, R.end.y - fs * .35), label(q), int(fs * .78), K.GRN if not q.from else K.DIM); _s(R.position + Vector2(9, fs * 1.25), DB.rarity[q.rar].name, int(fs * 1.35), col, K.num)
			if c.t < .2: draw_rect(R, Color(1, 1, 1, .7 * (1 - c.t / .2)))
	if hero >= 0:
		var q: Dictionary = res[hero]; var d: Dictionary = DB.skills[q.id]; var im := K.img("s_" + str(q.id)); var z := 1.12 - .08 * minf(1, hero_t * .4) + (1 - smoothstep(0, .2, hero_t)) * .3; draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
		if im: _cover(im, Rect2(size * (1 - z) / 2, size * z))
		for i in 12: draw_rect(Rect2(0, size.y * (1 - .042 * (12 - i)), size.x, size.y * .042), Color(.02, .025, .03, .075 * i)); draw_rect(Rect2(0, size.y - 250 + i * 21, size.x, 21), Color(0, 0, 0, .06 * i))
		var x := size.x * .07 - (1 - smoothstep(.05, .3, hero_t)) * 200; var y := size.y - 170; _s(Vector2(x, y - 78), "UR", 76, GLOW[3], K.num); _s(Vector2(x + 110, y - 86), label(q), 26, K.GRN); _s(Vector2(x, y), d.name, 72, Color.WHITE); _s(Vector2(x, y + 40), d.en, 32, GLOW[3].lightened(.3), K.num); _s(Vector2(x, y + 82), d.desc, 23 if size.x > 900 else 19, K.INK); _s(Vector2(size.x - 190, y + 130), "點一下繼續", 22, Color(1, 1, 1, .5 + .4 * sin(t * 4)), K.bold, 1.0)
		if hero_t < .25: draw_rect(Rect2(Vector2.ZERO, size), Color(1, .95, .9, 1 - hero_t * 4))
	for s: Dictionary in sparks: var k: float = 1 - s.t / s.l; draw_line(s.p, s.p - s.v * .028, Color(s.c, k), s.s * k + .5)
