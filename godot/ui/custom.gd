class_name Custom extends RefCounted
## 機甲自訂畫面：塗裝、標誌、外型、武器、方案，以及收起面板的展示模式

const TABS := [["paint", "塗裝"], ["mark", "標誌"], ["body", "外型"], ["gun", "武器"], ["save", "方案"]]
const CH := {"pri": "主色", "sec": "副色", "pat": "迷彩色", "glow": "光學"}
const ACTS := [["", "待機"], ["aim", "瞄準"], ["slash", "揮刀"], ["dash", "衝刺"], ["fly", "升空"]]
static var tab := "paint"; static var reg := "all"; static var ch := "pri"; static var pos := "armR"; static var slot := "head"; static var gun := "right"; static var fresh := []; static var act := ""
static var _icm := {}


static func lk() -> Dictionary: return Sv.s.look
## 鏡頭看哪裡
static func view() -> String:
	match tab:
		"paint": return {"all": "full", "gun": "right"}.get(reg, reg)
		"mark": return {"armR": "arms", "armL": "armL", "chest": "core", "back": "booster", "legR": "legs", "legL": "legs"}[pos]
		"body": return {"back": "booster", "arm": "arms", "hip": "hip", "ant": "booster"}.get(slot, slot)
		"gun": return gun
	return "full"
## 有沒有還沒看過的新解鎖；第一次開啟時不提示
static func has_new() -> bool:
	var u := Look.unlocked(); var s: Dictionary = Sv.s; keep(u)
	if s.look_seen.is_empty(): s.look_seen = u; return false
	return u.any(func(k: String) -> bool: return k not in s.look_seen)
static func keep(u: Array) -> void:
	for k: String in u: if (k.begins_with("part:") or k.begins_with("gun:")) and k not in Sv.s.look_got: Sv.s.look_got.append(k)
static func seen() -> void:
	var u := Look.unlocked(); keep(u); var n := u.filter(func(k: String) -> bool: return k not in Sv.s.look_seen)
	if n: fresh = n; Sv.s.look_seen.append_array(n); Sv.store()


static func page(m: Menu) -> void:
	seen(); var body: Control = {"paint": _paint, "mark": _mark, "body": _body, "gun": _gun, "save": _save}[tab].call(m)
	m.panel("機甲自訂", body, m.tabs(TABS, tab, func(k: String) -> void: tab = k; m.go("paint")))
	var b := K.btn("展示機體", func() -> void: m.go("photo"), "dark", false, 21); m.page.add_child(b); b.position = Vector2(16 + m.ins.x, 16 + m.ins.y)
static func _go(m: Menu, rebuild := false) -> void:
	if rebuild: m.hangar.fit(true)
	else: m.hangar.repaint()
	m.re()


# ── 共用元件 ──
static func _sw(c: Color, w := 34.0, h := 34.0) -> ColorRect: var r := ColorRect.new(); r.color = c; r.custom_minimum_size = Vector2(w, h); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; return r
static func _thumb(p: Dictionary, h := 56.0) -> ColorRect:
	var r := _sw(Color.WHITE, 60, h); var m := ShaderMaterial.new(); m.shader = preload("res://shaders/look_thumb.gdshader"); r.material = m
	for c in ["pri", "sec", "pat"]: m.set_shader_parameter(c, DB.hex(p[c]))
	m.set_shader_parameter("kind", p.k); m.set_shader_parameter("size", p.ks); return r
static func _icon(id: int, s := 48.0, c := K.INK) -> Control:
	var t := TextureRect.new(); var a := AtlasTexture.new(); a.atlas = Gfx.tex("tex/mark.webp"); a.region = Rect2(id % 8 * 128, id / 8 * 128, 128, 128); t.texture = a; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.custom_minimum_size = Vector2(s, s); t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not _icm.has(c): var m := ShaderMaterial.new(); m.shader = preload("res://shaders/mark_ic.gdshader"); m.set_shader_parameter("tint", c); _icm[c] = m
	t.material = _icm[c]; return t
static func _cell(v: int) -> int: return 36 + v - 100 if v < 200 else 48 + v - 200
## 目前標誌內容的小圖
static func _mk(v: int, s := 48.0) -> Control:
	if v < 0: var l := K.text("無", 20, K.DIM); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size = Vector2(s, s); return l
	if v > 0: return _icon(_cell(v), s)
	var d := K.digits(lk().num if lk().num else "—", int(s * .72)); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; d.custom_minimum_size = Vector2(s, s); return d
## 圖加名稱的選項；why 不為空時代表未解鎖，點了會說明條件
static func _opt(m: Menu, im: Control, t: String, on: bool, why: String, key: String, fn: Callable, sub := "") -> Control:
	var l := K.text(t, 19, K.INK, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.clip_text = true; var st := Control.new(); st.mouse_filter = Control.MOUSE_FILTER_IGNORE; st.custom_minimum_size = im.custom_minimum_size; st.add_child(K.full(im)); var c := K.col([st, l], 5)
	if why:
		im.modulate = Color(.42, .44, .46); var k := K.ic("lock", 22); st.add_child(k); k.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); k.offset_left = -26; k.offset_right = -4; k.offset_top = 4; k.offset_bottom = 26; l.add_theme_color_override("font_color", K.DIM)
	elif key in fresh: var q := K.text("新", 17, Color.WHITE, true); q.add_theme_stylebox_override("normal", K.box(K.RED, Color.TRANSPARENT, 0, 3, 3)); st.add_child(q)
	if sub or why: var z := K.text(why if why else sub, 16, K.DIM, false, true); z.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.add_child(z)
	var b := K.Tap.new(c, "on" if on else "dark", 7, 7); K.grow(b); b.custom_minimum_size.x = 90; b.pressed.connect((func() -> void: m.toast(why, true)) if why else fn, Object.CONNECT_DEFERRED); return b
static func _slide(t: String, v: float, a: float, b: float, fn: Callable) -> Control: var l := K.text(t, 20, K.DIM); l.custom_minimum_size.x = 88; return K.row([l, K.grow(Menu.Slide.make(v, a, b, func(x: float, end: bool) -> void: fn.call(x); if end: Sv.store()))], 8)
static func _palette(cur: int, fn: Callable) -> Control:
	var g := K.grid([], 12, 5)
	for c: int in Look.PAL: var b := K.Tap.new(_sw(DB.hex(c), 30, 32), "on" if c == cur else "dark", 3, 3); K.grow(b); b.pressed.connect(fn.bind(c), Object.CONNECT_DEFERRED); g.add_child(b)
	return g


# ── 塗裝 ──
static func _own(k: String) -> bool: return lk().reg.has(k)
static func _p() -> Dictionary: var r: Dictionary = lk().reg; return r[reg] if r.has(reg) and not r[reg].get("off", false) else r.all
static func _paint(m: Menu) -> Control:
	var L := lk(); var rr := K.grid([], 6, 6)
	for k: String in Look.REG: var b := K.btn(Look.REG[k], func() -> void: reg = k; m.go("paint"), "on" if k == reg else "", false, 20); b.box_.add_theme_constant_override("margin_left", 6); b.box_.add_theme_constant_override("margin_right", 6); rr.add_child(K.grow(b))
	var c := K.col([rr], 14); var mode := K.row([], 8); c.add_child(mode); var st: String = "own"
	if reg == "all": st = "own" if L.on else "off"
	elif not L.on: st = "off"
	else: st = "follow" if not _own(reg) else "off" if L.reg[reg].get("off", false) else "own"
	var opts := [["off", "原廠塗裝"], ["own", "自訂塗裝"]] if reg == "all" else [["follow", "跟隨全機"], ["own", "獨立塗裝"], ["off", "原廠塗裝"]]
	for x: Array in opts: mode.add_child(K.grow(K.btn(x[1], _mode.bind(m, x[0]), "on" if x[0] == st else "", false, 21)))
	if st != "own":
		c.add_child(m.note("使用機體出廠時的顏色。選一個方案或「自訂塗裝」就能開始上色。" if st == "off" else "這個部位和全機使用相同塗裝。選「獨立塗裝」可單獨調整。"))
		if st == "follow": return c
	c.add_child(m.h2("現成方案")); var g := K.grid([], 4, 8); c.add_child(g)
	for i in Look.SCHEME.size():
		var p := Look.scheme(i); var x: Array = Look.SCHEME[i]; var lv := maxi(Look.PAT[p.k][1], Look.FIN[p.fin][1]); var on := st == "own" and ["pri", "sec", "pat", "k", "fin"].all(func(q: String) -> bool: return int(_p()[q]) == int(p[q])); g.add_child(_opt(m, _thumb(p, 52), x[0], on, "" if Sv.s.lv >= lv else "等級 %d 開放" % lv, "", func() -> void: L.on = true; L.reg[reg] = p; _go(m)))
	if st == "off": return c
	var P := _p(); var cr := K.grid([], 4, 8)
	for k: String in CH: var b := K.Tap.new(K.row([_sw(DB.hex(P[k]), 34, 34), K.text(CH[k], 21, K.INK, true)], 10), "on" if k == ch else "dark", 9, 7); K.grow(b); b.pressed.connect(func() -> void: ch = k; m.go("paint"), Object.CONNECT_DEFERRED); cr.add_child(b)
	var big: ColorRect = cr.get_child(CH.keys().find(ch)).box_.get_child(0).get_child(0); var hc := DB.hex(P[ch]); var v := [hc.h, hc.s, hc.v]; var hsv := K.row([], 12)
	for q in 3: hsv.add_child(K.grow(K.col([K.text(["色相", "飽和", "明度"][q], 18, K.DIM), Menu.Slide.make(v[q], 0, 1, func(z: float, end: bool) -> void: v[q] = z; var nc := Color.from_hsv(v[0], v[1], v[2]); big.color = nc; P[ch] = nc.to_rgba32() >> 8; m.hangar.repaint(); if end: Sv.store())], 0)))
	c.add_child(m.h2("配色")); c.add_child(cr); c.add_child(_palette(P[ch], func(n: int) -> void: P[ch] = n; _go(m))); c.add_child(hsv)
	c.add_child(m.h2("迷彩")); var pg := K.grid([], 5, 8); c.add_child(pg)
	for i in Look.PAT.size(): var q := P.duplicate(); q.k = i; var x: Array = Look.PAT[i]; pg.add_child(_opt(m, _thumb(q, 50), x[0], P.k == i, "" if Sv.s.lv >= x[1] else "等級 %d 開放" % x[1], "pat:%d" % i, func() -> void: P.k = i; _go(m)))
	if P.k > 0: c.add_child(_slide("圖樣大小", P.ks, .4, 2.5, func(z: float) -> void: P.ks = z; m.hangar.repaint()))
	c.add_child(m.h2("漆面")); var fg := K.grid([], 3, 8); c.add_child(fg)
	for i in Look.FIN.size():
		var x: Array = Look.FIN[i]; var lockd: bool = Sv.s.lv < x[1]; var t: Control = K.row([K.ic("lock", 18, K.DIM), K.text("%s　等級 %d" % [x[0], x[1]], 19, K.DIM)], 8) if lockd else K.text(x[0], 21, K.INK, true)
		if t is Label: t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var b := K.Tap.new(t, "on" if P.fin == i else "dark", 10, 9); K.grow(b); fg.add_child(b)
		b.pressed.connect((func() -> void: m.toast("等級 %d 開放" % x[1], true)) if lockd else (func() -> void: P.fin = i; _go(m)), Object.CONNECT_DEFERRED)
	c.add_child(_slide("掉漆", P.wear, 0, 1, func(z: float) -> void: P.wear = z; m.hangar.repaint())); c.add_child(_slide("油污", P.dirt, 0, 1, func(z: float) -> void: P.dirt = z; m.hangar.repaint())); return c
static func _mode(m: Menu, k: String) -> void:
	var L := lk()
	if reg == "all": L.on = k == "own"
	else:
		if k != "off" and not L.on: L.on = true
		match k:
			"follow": L.reg.erase(reg)
			"off": if L.on: L.reg[reg] = {"off": true}
			"own": L.reg[reg] = L.reg.all.duplicate()
	_go(m)


# ── 標誌 ──
static func _mark(m: Menu) -> Control:
	var L := lk(); var nr := K.row([K.text("機體編號", 22, K.INK, true)], 8)
	for i in 3: var t := (L.num as String).substr(i, 1); var d := K.digits(t if t else "＋", 40, K.INK if t else K.DIM); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; d.custom_minimum_size = Vector2(44, 46); nr.add_child(K.btn(d, _char.bind(m, i), "dark", i > (L.num as String).length()))
	nr.add_child(K.grow(m.note("最多三個字。點一格來更換。"))); var pg := K.grid([], 6 if not m.port else 3, 8)
	for k: String in Look.POS: pg.add_child(_opt(m, _mk(L.mark.get(k, -1), 58), Look.POS[k], k == pos, "", "", func() -> void: pos = k; m.go("paint")))
	var cur: int = L.mark.get(pos, -1); var pick := func(v: int) -> void:
		if v < 0: L.mark.erase(pos)
		else: L.mark[pos] = v
		m.hangar.repaint(); m.re()
	var a := K.grid([], 2, 8); a.add_child(_opt(m, _mk(-1, 46), "不貼", cur < 0, "", "", pick.bind(-1))); a.add_child(_opt(m, _mk(0, 46), "編號", cur == 0, "", "", pick.bind(0)))
	var e := K.grid([], 8 if not m.port else 6, 7); for i in Look.EMB.size(): var x: Array = Look.EMB[i]; e.add_child(_opt(m, _icon(48 + i, 52), x[0], cur == 200 + i, "" if Sv.s.lv >= x[1] else "等級 %d" % x[1], "emb:%d" % i, pick.bind(200 + i)))
	var kg := K.grid([], 8 if not m.port else 6, 7)
	for i in Look.KAN.length(): var b := K.Tap.new(_icon(36 + i, 52), "on" if cur == 100 + i else "dark", 6, 5); K.grow(b); b.pressed.connect(pick.bind(100 + i), Object.CONNECT_DEFERRED); kg.add_child(b)
	return K.col([nr, m.h2("位置"), pg, m.h2(Look.POS[pos] + "要貼什麼"), a, K.text("徽記", 20, K.DIM), e, K.text("漢字", 20, K.DIM), kg, m.h2("標誌顏色"), _palette(L.mcol, func(n: int) -> void: L.mcol = n; m.hangar.repaint(); m.re())], 12)
static func _char(m: Menu, i: int) -> void:
	var g := K.grid([], 9, 6); var close := [Callable()]; var L := lk(); var put := func(ch_: String) -> void:
		var n: String = L.num; L.num = n.substr(0, i) + ch_ + (n.substr(i + 1) if ch_ else ""); close[0].call()
		if not L.mark.values().has(0): L.mark[pos] = 0
		m.hangar.repaint(); m.re()
	for c in Look.CHARS: var d := K.digits(c, 32); d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; g.add_child(K.grow(K.btn(d, put.bind(c), "dark")))
	close[0] = m.modal("第 %d 個字" % (i + 1), [g, K.btn("清除這格之後的字", put.bind(""))])


# ── 外型 ──
static func _body(m: Menu) -> Control:
	var L := lk(); var sl := K.grid([], 4, 7); var names := {"head": "頭部", "core": "軀幹", "arms": "手臂", "legs": "腿部"}; names.merge(Look.SLOT)
	for k: String in names: sl.add_child(K.grow(K.btn(names[k], func() -> void: slot = k; m.go("paint"), "on" if k == slot else "", false, 21)))
	var g := K.grid([], 4 if not m.port else 3, 8); var c := K.col([sl], 12)
	if slot in Look.PARTS:
		var it := Sv.worn(slot); c.add_child(m.note("只換外觀，數值仍以「裝備」中的%s為準：%s。" % [names[slot], DB.parts[it.id].name])); var cur: String = L.part.get(slot, "")
		var set_ := func(v: String) -> void:
			if v: L.part[slot] = v
			else: L.part.erase(slot)
			Au.play("equip"); _go(m, true)
		g.add_child(_opt(m, K.pic("p_" + str(it.id), 90, 104, false), "跟隨裝備", cur == "", "", "", set_.bind("")))
		for k: String in Look.BODY:
			var x: Array = Look.BODY[k]
			if slot not in x[1]: continue
			var im := "x_%s_%s" % [k, slot]
			for s: String in DB.KIT: if DB.KIT[s] == k: im = "p_%s_%s" % [slot.left(1), {"vanguard": "van", "azure": "azu", "bastion": "bas", "yaksha": "yak", "seraph": "ser"}[s]]
			g.add_child(_opt(m, K.pic(im, 90, 104, false), x[0], cur == k, "" if Look.open(x[2]) else Look.why(x[2]), "body:" + k, set_.bind(k)))
	else:
		c.add_child(m.note("外掛裝備只改變外觀，不增加重量。")); var cur: String = L.add.get(slot, ""); var set_ := func(v: String) -> void:
			if v: L.add[slot] = v
			else: L.add.erase(slot)
			Au.play("equip"); _go(m, true)
		g.add_child(_opt(m, _mk(-1, 104), "不裝", cur == "", "", "", set_.bind("")))
		for k: String in Look.ADD: var x: Array = Look.ADD[k]; if x[1] == slot: g.add_child(_opt(m, K.pic("x_" + k, 90, 104, false), x[0], cur == k, "" if Look.open(x[2]) else Look.why(x[2]), "add:" + k, set_.bind(k)))
	c.add_child(g); return c


# ── 武器 ──
static func _gun(m: Menu) -> Control:
	var L := lk(); var r := K.row([], 8); var N := {"right": "右手", "left": "左手", "shoulder": "肩部"}
	for k: String in N: r.add_child(K.grow(K.btn(N[k], func() -> void: gun = k; m.go("paint"), "on" if k == gun else "", false, 21)))
	var it := Sv.worn(gun); var w: Dictionary = DB.parts[it.id].weapon; var l := Look.skins(gun, w); var c := K.col([r, m.note("目前裝備：%s。威力、射速與操作不變，只換外觀。" % DB.parts[it.id].name)], 12); var cur: String = L.part.get(gun, "")
	if cur not in l: cur = ""
	if l.is_empty(): c.add_child(m.note("這件武器有專屬動作，不能更換外觀，但可以在「塗裝」中上色。"))
	else:
		var g := K.grid([], 4 if not m.port else 3, 8); c.add_child(g); var set_ := func(v: String) -> void:
			if v: L.part[gun] = v
			else: L.part.erase(gun)
			Au.play("equip"); _go(m, true)
		g.add_child(_opt(m, K.pic("p_" + str(it.id), 90, 96, false), "跟隨裝備", cur == "", "", "", set_.bind("")))
		for k: String in l:
			var p := Look.gun_part(k); var nm: String = p.name if p else "修羅太刀"; g.add_child(_opt(m, K.pic("p_" + str(p.id) if p else "x_tachi", 90, 96, false), nm, cur == k, "" if Look.gun_open(k) else "取得「%s」後開放" % nm.replace("「", "").replace("」", "") if p else Look.why("a:8"), "gun:" + k, set_.bind(k)))
	c.add_child(m.h2("彈道光色")); c.add_child(m.note("套用到全部槍砲與刀光。")); var bg := K.grid([], 7 if not m.port else 4, 8); c.add_child(bg)
	for x: Array in Look.BEAM: bg.add_child(_opt(m, _sw(DB.hex(x[1] if x[1] >= 0 else int(w.get("color", 0xffc46b))), 40, 26), x[0], L.beam == x[1], "", "", func() -> void: L.beam = x[1]; m.re()))
	c.add_child(K.row([K.btn("替武器上色", func() -> void: tab = "paint"; reg = "gun"; m.go("paint"))])); return c


# ── 方案 ──
static func _save(m: Menu) -> Control:
	var s: Dictionary = Sv.s; var c := K.col([m.note("把整套外觀存起來，隨時切換。外觀與「配裝組」分開儲存。")], 10)
	for i in 4:
		var x: Variant = s.looks[i]; var im: Control = _thumb(x.reg.all if x and x.on else Look.scheme(0), 58) if x else _sw(Color(1, 1, 1, .05), 60, 58); im.custom_minimum_size.x = 130; var t: String = "外觀 %d" % (i + 1); var d := "空"
		if x: d = "%s・編號 %s・%d 個外型部位" % [Look.PAT[x.reg.all.k][0] + "迷彩" if x.on and x.reg.all.k else "素色" if x.on else "原廠塗裝", x.num if x.num else "無", x.part.size() + x.add.size()]
		c.add_child(K.panel(K.row([im, K.grow(K.col([K.text(t, 24, K.INK, true), K.text(d, 19, K.DIM)], 2)), K.btn("儲存", func() -> void: s.looks[i] = lk().duplicate(true); Au.play("latch"); m.toast("已存入外觀 %d" % (i + 1)); m.re()) if not x else K.sure("覆蓋", "再點一次", func() -> void: s.looks[i] = lk().duplicate(true); Au.play("latch"); m.re()), K.btn("套用", func() -> void: s.look = x.duplicate(true); Au.play("equip"); _go(m, true), "pri", x == null)], 12), K.box(Color(.09, .105, .115, .85), K.LINE, 1, 10)))
	c.add_child(K.flow([K.btn("隨機塗裝", func() -> void: lk().on = true; lk().reg.all = _rand(); Au.play("scan"); _go(m)), K.sure("全部恢復原廠", "再點一次清除外觀", func() -> void: s.look = Look.blank(); _go(m, true))], 8)); return c
## 隨機配色只用已解鎖的圖樣與漆面，並讓三個顏色保持協調
static func _rand() -> Dictionary:
	var a: int = Look.PAL.pick_random(); var h := DB.hex(a); var near := Color.from_hsv(h.h, h.s * randf_range(.6, 1.1), clampf(h.v * randf_range(.45, .75), .08, 1)); var dark := Color.from_hsv(h.h, h.s * .35, randf_range(.12, .28)); var ks := range(Look.PAT.size()).filter(func(i: int) -> bool: return Sv.s.lv >= Look.PAT[i][1]); var fs := range(Look.FIN.size()).filter(func(i: int) -> bool: return Sv.s.lv >= Look.FIN[i][1])
	return {"pri": a, "sec": dark.to_rgba32() >> 8, "pat": near.to_rgba32() >> 8 if randf() < .75 else Look.PAL.pick_random(), "glow": [0xffb060, 0x9fd8ff, 0xff7050, 0xffd890].pick_random(), "k": ks.pick_random(), "ks": snappedf(randf_range(.7, 1.5), .1), "fin": fs.pick_random(), "wear": snappedf(randf_range(.05, .5), .05), "dirt": snappedf(randf_range(.05, .4), .05)}


# ── 展示 ──
static func photo(m: Menu) -> void:
	var r := K.flow([], 8)
	for x: Array in ACTS: r.add_child(K.btn(x[1], func() -> void: act = x[0]; m.hangar.act = act; m.go("photo"), "on" if x[0] == act else "dark", false, 21))
	r.add_child(K.btn("返回", func() -> void: act = ""; m.hangar.act = ""; m.go("paint"), "pri", false, 21)); r.alignment = FlowContainer.ALIGNMENT_CENTER; m.page.add_child(r); r.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); r.grow_vertical = Control.GROW_DIRECTION_BEGIN; r.offset_left = 16 + m.ins.x; r.offset_right = -16 - m.ins.z; r.offset_bottom = -16 - m.ins.w
