class_name K extends RefCounted
## 介面元件庫：深色鋼板風格的面板、按鈕、文字、圖片與小圖示

const INK := Color("e8eae5"); const DIM := Color("9ba4a8"); const AMB := Color("e6a444"); const RED := Color("e8604c"); const GRN := Color("8cc79a"); const LINE := Color(.62, .68, .72, .26); const STEEL := Color("171b1e")
const RC := [Color("aab5bc"), Color("62abe0"), Color("e6ad4a"), Color("ea5f55")]
static var bold: Font = _bold(); static var num: Font = _num(); static var _img := {}; static var plate: Texture2D = load("res://assets/ui/plate.webp")


static func _bold() -> Font: var f: FontFile = load("res://assets/font/tc900.ttf"); f.fallbacks = [load("res://assets/font/tc500.ttf")]; return f  # 玩家自訂的名字可能用到粗體沒收的字
static func _num() -> Font: var f: FontFile = load("res://assets/font/barlow.ttf"); f.fallbacks = [bold]; return f
static func box(bg: Color, line := Color.TRANSPARENT, bw := 0, pad := 0.0, r := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = line; s.set_border_width_all(bw); s.set_corner_radius_all(r); s.set_content_margin_all(pad); s.anti_aliasing_size = .7; return s
static func theme() -> Theme:
	var t := Theme.new(); t.default_font_size = 22; t.set_color("font_color", "Label", INK); var sb := box(Color(1, 1, 1, .2), Color.TRANSPARENT, 0, 0, 3); sb.content_margin_left = 6; sb.content_margin_right = 0
	for n in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(n, "VScrollBar", sb)
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new()); t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, .4), LINE, 1, 12)); t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, .4), AMB, 2, 12)); return t


# ── 排版 ──
static func fill(b: Control, kids: Array) -> Control:
	for c: Variant in kids:
		if c is Control: b.add_child(c)
		elif c is String: b.add_child(text(c))
	return b
static func row(kids: Array, sep := 12, al := BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer: var b := HBoxContainer.new(); b.add_theme_constant_override("separation", sep); b.alignment = al; b.mouse_filter = Control.MOUSE_FILTER_IGNORE; fill(b, kids); return b
static func col(kids: Array, sep := 10, al := BoxContainer.ALIGNMENT_BEGIN) -> VBoxContainer: var b := VBoxContainer.new(); b.add_theme_constant_override("separation", sep); b.alignment = al; b.mouse_filter = Control.MOUSE_FILTER_IGNORE; fill(b, kids); return b
static func flow(kids: Array, sep := 10) -> HFlowContainer: var b := HFlowContainer.new(); b.add_theme_constant_override("h_separation", sep); b.add_theme_constant_override("v_separation", sep); b.mouse_filter = Control.MOUSE_FILTER_IGNORE; fill(b, kids); return b
static func grid(kids: Array, n: int, sep := 10) -> GridContainer: var b := GridContainer.new(); b.columns = n; b.add_theme_constant_override("h_separation", sep); b.add_theme_constant_override("v_separation", sep); b.mouse_filter = Control.MOUSE_FILTER_IGNORE; fill(b, kids); return b
static func pad(c: Control, l := 14.0, t := 10.0, r := -1.0, b := -1.0) -> MarginContainer:
	var m := MarginContainer.new(); m.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.add_theme_constant_override("margin_left", int(l)); m.add_theme_constant_override("margin_top", int(t)); m.add_theme_constant_override("margin_right", int(l if r < 0 else r)); m.add_theme_constant_override("margin_bottom", int(t if b < 0 else b)); m.add_child(c); return m
static func grow(c: Control, v := false) -> Control:
	if v: c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else: c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c
static func gap(w := 0.0, h := 0.0) -> Control: var c := Control.new(); c.custom_minimum_size = Vector2(w, h); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
static func panel(kids: Control, st: StyleBox = null) -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", st if st else box(Color(.09, .105, .115, .78), LINE, 1, 14)); p.add_child(kids); return p
static func full(c: Control) -> Control: c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); return c


# ── 內容 ──
static func text(t: String, size := 22, c := INK, heavy := false, wrap := false) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", c); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if heavy: l.add_theme_font_override("font", bold)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
static func digits(t: String, size := 28, c := INK) -> Label: var l := text(t, size, c); l.add_theme_font_override("font", num); return l
static func fmt(n: Variant) -> String:
	var s := str(absi(roundi(n))); var o := ""
	while s.length() > 3: o = "," + s.right(3) + o; s = s.left(-3)
	return ("-" if n < 0 else "") + s + o
static func time(t: float) -> String: return "%d:%02d" % [int(t) / 60, int(t) % 60]
static func img(n: String) -> Texture2D:
	if not _img.has(n): var p := "res://assets/ui/%s.webp" % n; _img[n] = load(p) if ResourceLoader.exists(p) else null
	return _img[n]
static func pic(n: String, w: float, h: float, cover := true) -> TextureRect: var t := TextureRect.new(); t.texture = img(n); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.custom_minimum_size = Vector2(w, h); t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.clip_contents = true; return t
static func ic(k: String, s := 22.0, c := INK) -> Control: var i := Ic.new(); i.k = k; i.c = c; i.custom_minimum_size = Vector2(s, s); i.size_flags_vertical = Control.SIZE_SHRINK_CENTER; i.mouse_filter = Control.MOUSE_FILTER_IGNORE; return i
static func bar(v: float, c := AMB, h := 6.0) -> Control: var b := Bar.new(); b.v = clampf(v, 0, 1); b.c = c; b.custom_minimum_size = Vector2(0, h); b.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return b
## 資源數量：credits 資金、alloy 合金、chips 晶片、tix 抽獎券、exp 經驗
static func money(g: Dictionary, size := 21, lack := false) -> HBoxContainer:
	var o := row([], 14)
	for k: String in ["tix", "credits", "alloy", "chips"]:
		if roundi(g.get(k, 0)) > 0: o.add_child(row([ic(k, size * .95), digits(fmt(g[k]), size + 3, RED if lack and int(Sv.s.sk.tix if k == "tix" else Sv.s[k]) < g[k] else INK)], 5))
	return o


## 小圖示：全部以幾何繪製，不依賴字型
class Ic extends Control:
	var k := ""; var c := K.INK
	func _draw() -> void:
		var s := minf(size.x, size.y); var o := (size - Vector2(s, s)) / 2; var P := func(a: Array) -> PackedVector2Array:
			var q := PackedVector2Array()
			for i in range(0, a.size(), 2): q.append(o + Vector2(a[i], a[i + 1]) * s)
			return q
		var L := func(a: Array, w := .1, cc := c) -> void: draw_polyline(P.call(a), cc, w * s, true)
		match k:
			"credits": draw_colored_polygon(P.call([.5, .04, .9, .27, .9, .73, .5, .96, .1, .73, .1, .27]), Color("d9a13f")); draw_colored_polygon(P.call([.5, .24, .73, .37, .73, .63, .5, .76, .27, .63, .27, .37]), Color("7a5a1f"))
			"alloy": draw_colored_polygon(P.call([.24, .26, .76, .26, .97, .78, .03, .78]), Color("a8b6bf")); draw_colored_polygon(P.call([.24, .26, .76, .26, .7, .44, .3, .44]), Color("dce4e8"))
			"chips": draw_rect(Rect2(o + Vector2(.16, .16) * s, Vector2(.68, .68) * s), Color("6fae86")); draw_rect(Rect2(o + Vector2(.34, .34) * s, Vector2(.32, .32) * s), Color("22382b"))
			"tix": draw_colored_polygon(P.call([.02, .26, .98, .26, .98, .42, .9, .5, .98, .58, .98, .74, .02, .74, .02, .58, .1, .5, .02, .42]), Color("d8694f")); L.call([.64, .3, .64, .7], .05, Color("4a1d14"))
			"back": L.call([.62, .16, .28, .5, .62, .84], .12)
			"x": L.call([.2, .2, .8, .8]); L.call([.8, .2, .2, .8])
			"check": L.call([.14, .52, .4, .78, .88, .24], .13)
			"lock": draw_rect(Rect2(o + Vector2(.18, .44) * s, Vector2(.64, .48) * s), c); draw_arc(o + Vector2(.5, .44) * s, .22 * s, PI, TAU, 16, c, .1 * s, true)
			"full": L.call([.12, .36, .12, .12, .36, .12]); L.call([.64, .12, .88, .12, .88, .36]); L.call([.88, .64, .88, .88, .64, .88]); L.call([.36, .88, .12, .88, .12, .64])
			"gear":
				for i in 8: var d := Vector2.from_angle(i * PI / 4); draw_line(o + (Vector2(.5, .5) + d * .28) * s, o + (Vector2(.5, .5) + d * .46) * s, c, .16 * s, true)
				draw_arc(o + Vector2(.5, .5) * s, .25 * s, 0, TAU, 24, c, .14 * s, true)
			"pause": draw_rect(Rect2(o + Vector2(.24, .18) * s, Vector2(.17, .64) * s), c); draw_rect(Rect2(o + Vector2(.59, .18) * s, Vector2(.17, .64) * s), c)
			"star", "star0":
				var q := PackedVector2Array()
				for i in 10: q.append(o + (Vector2(.5, .53) + Vector2.from_angle(-PI / 2 + i * PI / 5) * (.48 if i % 2 == 0 else .2)) * s)
				draw_colored_polygon(q, K.AMB if k == "star" else Color(1, 1, 1, .16))
class Bar extends Control:
	var v := 0.0; var c := K.AMB
	func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, .13)); draw_rect(Rect2(0, 0, size.x * v, size.y), c)


## 可放任意內容的按鈕；在捲動區內拖曳不會誤觸
## 按鈕裡的面板與文字不攔截點擊，整張卡片（包含上面畫的「出擊」）都按得到
static func through(n: Node) -> void:
	if n is Control and not n is BaseButton: n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if n is BaseButton: return
	for c in n.get_children(): through(c)
class Tap extends Button:
	var box_: MarginContainer; var snd := "click"
	func _init(c: Control, kind := "", l := 18.0, t := 10.0) -> void:
		box_ = K.pad(c, l, t); add_child(box_); K.through(box_); K.full(box_); mouse_filter = Control.MOUSE_FILTER_PASS; focus_mode = Control.FOCUS_NONE; K.skin(self, kind); box_.minimum_size_changed.connect(_fit); _fit(); pressed.connect(func() -> void: Au.play(snd))
	func _fit() -> void: custom_minimum_size = box_.get_combined_minimum_size().max(Vector2(44, 44))
	func _notification(w: int) -> void:
		if w == NOTIFICATION_ENTER_TREE: _fit.call_deferred()
		if w == NOTIFICATION_DRAW: box_.modulate.a = .55 if disabled else 1.0; var d := 1.5 if get_draw_mode() == DRAW_PRESSED else -1.0; box_.offset_left = 0; box_.offset_right = 0; box_.offset_top = d; box_.offset_bottom = d
static func skin(b: Button, kind: String) -> void:
	var bg := Color(.17, .195, .21, .95); var ln := Color(.7, .76, .8, .3); var bw := 1
	match kind:
		"pri": bg = Color("d9922e"); ln = Color("f7c877")
		"on": bg = Color(.29, .25, .18, .97); ln = AMB; bw = 2
		"flat": bg = Color(0, 0, 0, 0); ln = Color(0, 0, 0, 0)
		"warn": bg = Color("8c3226"); ln = Color("e8705c")
		"dark": bg = Color(.075, .088, .096, .86)
	var n := box(bg, ln, bw); n.border_width_bottom = bw if kind in ["flat", "on"] else 3
	if kind not in ["flat"]: n.border_color = ln
	b.add_theme_stylebox_override("normal", n); var h := n.duplicate(); h.bg_color = bg.lightened(.07) if bg.a > 0 else Color(1, 1, 1, .06); b.add_theme_stylebox_override("hover", h); var p := n.duplicate(); p.bg_color = bg.darkened(.22) if bg.a > 0 else Color(1, 1, 1, .12); b.add_theme_stylebox_override("pressed", p); var d := n.duplicate(); d.bg_color = Color(.13, .145, .155, .7); d.border_color = Color(1, 1, 1, .1); b.add_theme_stylebox_override("disabled", d if kind != "flat" else n); b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
static func btn(c: Variant, fn: Callable, kind := "", off := false, size := 23) -> Tap:
	var k: Control = c if c is Control else text(c, size, Color("1c1408") if kind == "pri" and not off else INK, true)
	if c is String: k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var b := Tap.new(k, kind, 22, 11); b.disabled = off; b.pressed.connect(fn, CONNECT_DEFERRED); return b
## 需要點兩次才執行的破壞性動作
static func sure(label: String, ask: String, fn: Callable, kind := "") -> Tap:
	var l := text(label, 22, INK, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var b := Tap.new(l, kind, 20, 11); var st := [0.0]
	b.pressed.connect(func() -> void:
		var now := Time.get_ticks_msec() / 1000.0
		if now < st[0]: fn.call_deferred(); return
		st[0] = now + 2.8; l.text = ask; skin(b, "warn"); await b.get_tree().create_timer(2.8).timeout
		if is_instance_valid(b): l.text = label; skin(b, kind))
	return b
static func scroll(c: Control) -> ScrollContainer: var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; grow(s, true); grow(s); grow(c); s.add_child(c); s.scroll_deadzone = 10; return s
