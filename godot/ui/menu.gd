class_name Menu extends Control
## 所有選單畫面。每次操作後整頁重建，資料一律以 Sv.s 為準；橫式面板在右側，直式在下方

signal sortie(o: Dictionary)
signal keys(done: Callable)
signal resume
signal restart
signal retreat
signal home
const THEME := {"city": "晴空舊都", "desert": "赤砂遺跡", "snow": "極凍基地", "orbit": "軌道要塞"}
const KIND := {"gun": "速射", "shotgun": "散射", "beam": "光束", "rail": "蓄力貫穿", "cannon": "榴彈", "missile": "追蹤飛彈", "melee": "近戰", "funnel": "浮游砲", "shield": "護盾"}
const TIPS := ["紅色地面標記代表即將落下的攻擊，離開範圍或跳起來。", "姿態條打滿會讓敵機失衡，此時傷害提高 60%。", "瞬衝的瞬間無敵，掐準時機能觸發極限閃避。", "能量武器對重裝機特別有效，實彈則適合輕裝機。", "覺醒中再按一次覺醒，可施放必殺「天穹崩落」。", "超重會明顯拖慢機體，記得看承重。", "集滿同系列 2 件與 4 件零件會啟動套裝效果。", "光盾在受擊前一刻舉起，可完美格擋並反擊。", "技能消耗電能，衝刺太多會放不出來，記得留電。", "覺醒中施放技能不消耗電能，只看冷卻。", "重力奇點先把敵機聚在一起，再接大範圍技能。"]
var vs := Versus.new(self); var hangar: Hangar; var screen := "title"; var W := 1280.0; var H := 720.0; var port := false; var ins := Vector4.ZERO; var modals := Control.new(); var page := Control.new(); var _toast: PanelContainer; var _tt := 0.0; var _sc := {}
var tab := "mission"; var mis := 0; var diff := 0; var theme_ := "city"; var slot := "core"; var sel := 0; var shop_tab := "daily"; var shop_slot := "right"; var sk_tab := "load"; var sk_frame := ""; var sk_slot := 0; var sk_sel := ""; var _view_seen := ""


func _init(h: Hangar) -> void: hangar = h
func _ready() -> void:
	theme = K.theme(); K.full(self); mouse_filter = MOUSE_FILTER_IGNORE
	for c: Control in [page, modals]: K.full(c); c.mouse_filter = MOUSE_FILTER_IGNORE; add_child(c)
	add_child(vs); resized.connect(_layout); _layout()
func _layout() -> void:
	W = size.x; H = size.y; port = H > W; var a := DisplayServer.get_display_safe_area(); var w := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("mobile") and w.x > 0: var k := W / w.x; ins = Vector4(maxf(0, a.position.x * k), maxf(0, a.position.y * k), maxf(0, (w.x - a.end.x) * k), maxf(0, (w.y - a.end.y) * k))
	if visible and page.get_child_count(): go(screen)
func _process(dt: float) -> void:
	if _tt > 0:
		_tt -= dt
		if _tt <= 0 and _toast: _toast.queue_free(); _toast = null
func toast(t: String, bad := false) -> void:
	if _toast: _toast.queue_free()
	_toast = K.panel(K.text(t, 23, K.INK, true), K.box(Color(.1, .115, .125, .97), K.RED if bad else K.AMB, 2, 16)); add_child(_toast); _toast.set_anchors_and_offsets_preset(PRESET_CENTER_TOP); _toast.grow_horizontal = GROW_DIRECTION_BOTH; _toast.position.y = 22 + ins.y; _toast.mouse_filter = MOUSE_FILTER_IGNORE; _tt = 2.2
	if bad: Au.play("denied")


func go(s: String) -> void:
	if s == "gear" and not Gfx.full:
		var l := K.text("", 26, K.AMB, true); var on := [true]; var close := modal("裝備素材下載中", [K.text("其餘機體的模型正在下載，完成後會自動開啟。", 22, K.INK, false, true), l]); l.tree_exited.connect(func() -> void: on[0] = false); await Gfx.wait_full(func(p: int) -> void: if on[0]: l.text = "%d%%" % p)
		if not on[0]: return
		close.call()
	for sc in _all(page, "ScrollContainer"): _sc[screen + "/" + sc.name] = sc.scroll_vertical
	var same := s == screen; screen = s; visible = true
	for c in page.get_children(): page.remove_child(c); c.queue_free()
	call("p_" + s)
	for sc in _all(page, "ScrollContainer"):
		if same: _restore(sc, _sc.get(s + "/" + sc.name, 0))
	var v := {"title": "title", "hub": "hub", "gear": slot}.get(s, "full") as String
	if v != _view_seen: hangar.look(v); _view_seen = v
	hangar.off = Vector2(0, .1) if port else Vector2(.17, 0) if s == "title" else Vector2(-.16, 0) if s == "hub" else Vector2(-.3, 0)
	if port and s not in ["title", "hub"]: hangar.off.y = .29
	if not same: page.modulate.a = 0; create_tween().tween_property(page, "modulate:a", 1.0, .16)
func _restore(sc: ScrollContainer, v: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(sc): sc.scroll_vertical = v
func _all(n: Node, t: String) -> Array: return n.find_children("*", t, true, false)
func hide_all() -> void:
	visible = false
	for c in page.get_children(): c.queue_free()
	close_all()
func re() -> void: Sv.store(); go(screen)
func _unhandled_input(e: InputEvent) -> void:
	if not visible: return
	vs.key(e)
	if e is InputEventMouseMotion and e.button_mask & 1: hangar.turn(e.relative.x)
	if e.is_action_pressed("ui_cancel"): back()
func back() -> bool:
	if modals.get_child_count():
		var m := modals.get_child(-1)
		if not m.get_meta("keep", false): m.queue_free()
		return true
	if visible and screen not in ["title", "hub"]: go("hub"); return true
	return false


# ── 共用 ──
func wallet() -> Control: return K.row([K.ic("credits", 24), K.digits(K.fmt(Sv.s.credits), 28), K.gap(8), K.ic("alloy", 24), K.digits(K.fmt(Sv.s.alloy), 28), K.gap(8), K.ic("chips", 22), K.digits(K.fmt(Sv.s.chips), 28)], 6)
func panel(t: String, body: Control, head: Control = null) -> void:
	var w := W if port else maxf(W * .6, minf(W - 20, 760)) + ins.z; var p := PanelContainer.new(); var st := StyleBoxTexture.new(); st.texture = K.plate; st.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE; st.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE; st.modulate_color = Color(.95, 1, 1.04, .94); p.add_theme_stylebox_override("panel", st); page.add_child(p)
	if port: p.set_anchors_and_offsets_preset(PRESET_FULL_RECT); p.offset_top = H * .33
	else: p.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE); p.offset_left = -w
	var edge := ColorRect.new(); edge.color = K.AMB; edge.mouse_filter = MOUSE_FILTER_IGNORE
	var h := K.row([K.btn(K.ic("back", 28), func() -> void: go("hub"), "flat"), K.text(t, 32, K.INK, true), K.grow(K.gap()), wallet()], 10); var c := K.col([h, head, K.scroll(K.pad(body, 0, 4, 10, 30))] if head else [h, K.scroll(K.pad(body, 0, 4, 10, 30))], 10); p.add_child(K.pad(c, 18, 10, 14 + ins.z, 0)); (c.get_child(-1) as Control).name = "body"; page.add_child(edge)
	if port: edge.set_anchors_and_offsets_preset(PRESET_TOP_WIDE); edge.offset_top = H * .33 - 3; edge.offset_bottom = H * .33
	else: edge.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE); edge.offset_left = -w - 3; edge.offset_right = -w
func tabs(l: Array, cur: String, fn: Callable) -> Control:
	var r := K.row([], 8)
	for x: Array in l: r.add_child(K.grow(K.btn(x[1], fn.bind(x[0]), "on" if x[0] == cur else "", false, 22)))
	return r
func modal(t: String, body: Array, keep := false, wide := 720.0) -> Callable:
	var m := Control.new(); K.full(m); m.set_meta("keep", keep); modals.add_child(m); var bg := ColorRect.new(); bg.color = Color(.02, .03, .035, .74); K.full(bg); m.add_child(bg); var close := func() -> void: if is_instance_valid(m): modals.remove_child(m); m.queue_free()
	bg.gui_input.connect(func(e: InputEvent) -> void: if not keep and e is InputEventMouseButton and e.pressed: close.call())
	var w := minf(wide, W - 24); var c := K.col(body, 14); var sc := K.scroll(K.pad(c, 0, 2, 10, 6)); var h := K.row([K.grow(K.text(t, 30, K.INK, true))], 10)
	if not keep: h.add_child(K.btn(K.ic("x", 24), close, "flat"))
	var p := K.panel(K.col([h, sc], 12), K.box(Color(.085, .1, .11, .985), Color(.7, .76, .8, .4), 1, 20, 6)); m.add_child(p); var fit := func() -> void: if is_instance_valid(p) and is_instance_valid(c): var hh := minf(c.get_combined_minimum_size().y + 110, H - 24); p.size = Vector2(w, hh); p.position = Vector2((W - w) / 2, (H - hh) / 2)
	fit.call(); c.minimum_size_changed.connect(fit); _refit(fit); return close
func _refit(f: Callable) -> void:
	for i in 3: await get_tree().process_frame; f.call()
func close_all() -> void:
	for c in modals.get_children(): modals.remove_child(c); c.queue_free()
func stat(n: String, v: String, c := K.INK) -> Control: return K.col([K.text(n, 18, K.DIM), K.digits(v, 32, c)], 0)
func strip(l: Array) -> Control: return K.panel(K.flow(l, 30), K.box(Color(0, 0, 0, .28), Color.TRANSPARENT, 0, 12))
func h2(t: String) -> Label: return K.text(t, 26, K.INK, true)
func note(t: String) -> Label: return K.text(t, 20, K.DIM, false, true)
func stars(n: int, s := 24.0) -> Control: return K.row([K.ic("star" if n > 0 else "star0", s), K.ic("star" if n > 1 else "star0", s), K.ic("star" if n > 2 else "star0", s)], 3)


# ── 標題、機庫 ──
func p_title() -> void:
	var c := K.col([K.text("鋼穹", 150 if not port else 130, Color.WHITE, true), K.row([K.text("零號協議", 40, K.INK, true), K.digits("STEEL FIRMAMENT", 30, K.DIM)], 18), K.gap(0, 26), K.row([K.btn("進入機庫" if Sv.s.at else "啟動零號機", func() -> void: Au.play("latch"); go("hub"), "pri", false, 32)])], 0)
	for i in 2:
		var l: Label = c.get_child(0) if i == 0 else c.get_child(1).get_child(0); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .45)); l.add_theme_constant_override("shadow_offset_y", 4); l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_outline_size", 14)
	(c.get_child(1).get_child(1) as Label).add_theme_color_override("font_color", Color.WHITE); page.add_child(c); c.position = Vector2(40, H * .1 + ins.y) if port else Vector2(70 + ins.x, H * .26)
func p_hub() -> void:
	var s: Dictionary = Sv.s; var f := Sv.frame(); var nx := Sv.next_mission(); var dk := K.box(Color(.075, .09, .098, .84), K.LINE, 1, 14)
	var pilot := K.panel(K.row([stat("等級", str(s.lv), K.AMB), K.col([K.row([K.text("機體戰力", 18, K.DIM), K.digits(K.fmt(f.power), 32)], 12), K.bar(float(s.exp) / Sv.exp_need(s.lv), K.AMB, 5)], 6)], 20), dk); (pilot.get_child(0).get_child(1) as Control).custom_minimum_size.x = 210
	var ready: bool = s.daily != Sv.today() or DB.achs.any(Sv.can_claim); var fresh: bool = s.items.any(func(i: Dictionary) -> bool: return i.get("isNew", false)); var top: Control
	if not port: top = K.row([pilot, K.grow(K.gap()), K.panel(wallet(), dk), K.btn(K.ic("full", 28), full, "dark"), K.btn(K.ic("gear", 28), func() -> void: go("set"), "dark")], 10)
	else: top = K.col([K.row([K.panel(wallet(), dk), K.grow(K.gap()), K.btn(K.ic("full", 28), full, "dark"), K.btn(K.ic("gear", 28), func() -> void: go("set"), "dark")], 10), K.row([pilot])], 10)
	page.add_child(top); top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE); top.offset_left = 18 + ins.x; top.offset_right = -18 - ins.z; top.offset_top = 14 + ins.y
	var tw := (W - 36 - 20) / 3 if port else 178.0; var g := K.grid([], 3, 10)
	for x: Array in [["gear", "裝備", "p_" + str(Sv.worn("core").id), fresh], ["skill", "技能", "s_salvo", s.sk.tix > 0], ["shop", "商店", "p_" + str(Sv.worn("right").id), false], ["talent", "天賦", "p_" + str(Sv.worn("head").id), s.tp > 0], ["paint", "塗裝", "p_" + str(Sv.worn("arms").id), false], ["ach", "成就", "a8", ready]]: g.add_child(_tile(x[1], x[2], x[3], tw, go.bind(x[0])))
	var gw := tw * 3 + 20; var img := K.pic("m%d" % (maxi(0, nx) + 1), gw - 6, 178 if not port else 230); var hb := K.col([K.text((DB.chapters[int(DB.missions[nx].ch)].name as String).replace("　", "・") if nx >= 0 else "全劇情完成", 19, Color(1, 1, 1, .8)), K.text(DB.missions[nx].title if nx >= 0 else "挑戰更高難度", 34, Color.WHITE, true)], 0)
	var shade := TextureRect.new(); var gr := GradientTexture2D.new(); gr.gradient = Gradient.new(); gr.gradient.set_color(0, Color(0, 0, 0, 0)); gr.gradient.set_color(1, Color(0, 0, 0, .82)); gr.fill_from = Vector2(0, .25); gr.fill_to = Vector2(0, 1); shade.texture = gr; shade.stretch_mode = TextureRect.STRETCH_SCALE; shade.mouse_filter = MOUSE_FILTER_IGNORE
	var st := Control.new(); st.custom_minimum_size = img.custom_minimum_size; st.mouse_filter = MOUSE_FILTER_IGNORE; st.clip_contents = true
	for c: Control in [img, shade]: st.add_child(K.full(c))
	var low := K.row([K.grow(hb), K.panel(K.text("出擊", 32, Color("1c1408"), true), K.box(Color("d9922e"), Color("f7c877"), 1, 14))], 10); st.add_child(low); low.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); low.offset_left = 16; low.offset_right = -14; low.offset_top = -84; low.offset_bottom = -12; low.grow_vertical = GROW_DIRECTION_BEGIN
	var go_ := K.Tap.new(st, "dark", 3, 3); go_.snd = "latch"; go_.pressed.connect(func() -> void: tab = "mission"; mis = maxi(0, nx); diff = 0; go("sortie"), CONNECT_DEFERRED)
	var c := K.col([go_, g], 10); page.add_child(c); c.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT); c.grow_horizontal = GROW_DIRECTION_BEGIN; c.grow_vertical = GROW_DIRECTION_BEGIN; c.offset_right = -18 - ins.z; c.offset_bottom = -16 - ins.w
	if f.over > 1: var w := K.panel(K.text("機體超重，移動變慢", 21, K.RED, true), dk); page.add_child(w); w.position = Vector2(18 + ins.x, 116 + ins.y + (70 if port else 0))
func _tile(t: String, im: String, dot: bool, w: float, fn: Callable) -> Control:
	var st := Control.new(); st.custom_minimum_size = Vector2(w - 4, 112 if not port else 140); st.mouse_filter = MOUSE_FILTER_IGNORE; st.clip_contents = true; var p := K.pic(im, 0, 0, not im.begins_with("p_")); st.add_child(K.full(p)); p.offset_bottom = -34 if im.begins_with("p_") else 0; var l := K.text(t, 23, Color.WHITE, true); var bg := K.panel(l, K.box(Color(.05, .06, .066, .86), Color.TRANSPARENT, 0, 4, 0)); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; st.add_child(bg); bg.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); bg.offset_top = -38
	if dot: var d := K.panel(K.gap(), K.box(K.RED, Color(0, 0, 0, .5), 2, 7, 9)); st.add_child(d); d.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT); d.grow_horizontal = GROW_DIRECTION_BEGIN; d.offset_right = -6; d.offset_top = 6
	var b := K.Tap.new(st, "dark", 2, 2); b.pressed.connect(fn, CONNECT_DEFERRED); return b
func full() -> void:
	var m := DisplayServer.window_get_mode(); DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if m == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN); DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)


# ── 出擊 ──
func p_sortie() -> void:
	var t := tabs([["mission", "劇情戰役"], ["arena", "王牌競技場"], ["endless", "無盡戰線"], ["versus", "線上對戰"]], tab, func(v: String) -> void: tab = v; go("sortie")); var pw: int = Sv.frame().power
	match tab:
		"mission": _missions(t, pw)
		"versus": panel("出擊", vs.page(), t)
		"arena":
			var c := K.col([], 10)
			for i: int in range(mini(Sv.s.arena, 8), 8) + range(mini(Sv.s.arena, 8)):
				var a: Dictionary = DB.arena[i]; var e: Dictionary = DB.enemies[a.id]; var open: bool = i <= Sv.s.arena; var done: bool = i < Sv.s.arena; var im := K.pic("a%d" % (i + 1), 170, 116); im.modulate = Color.WHITE if open else Color(.12, .13, .14); var tx := K.col([K.text(e.name if open else "？？？", 27, K.INK, true), K.text("「%s」" % e.get("quote", "……") if open else "擊敗前一位王牌後開放", 19, K.DIM, false, true), K.row([K.text("建議戰力", 18, K.DIM), K.digits(K.fmt(Sv.rec_power(a.power * 1.1, 0)), 24)], 8)], 2)
				c.add_child(K.panel(K.row([K.digits(str(8 - i), 48, K.AMB if i == Sv.s.arena else K.DIM), im, K.grow(tx), K.btn("再戰" if done else "挑戰", func() -> void: sortie.emit({"kind": "arena", "i": i}), "" if done else "pri", not open)], 14), K.box(Color(.09, .105, .115, .85), K.AMB if i == Sv.s.arena else K.LINE, 2 if i == Sv.s.arena else 1, 10)))
			panel("出擊", c, t)
		"endless":
			var op := Sv.stars("m3") > 0; var g := K.grid([], 2, 10)
			for x: String in THEME: g.add_child(K.grow(_shot(THEME[x], {"city": "m1", "desert": "m5", "snow": "m9", "orbit": "m10"}[x], x == theme_, func() -> void: theme_ = x; go("sortie"), 150)))
			panel("出擊", K.col([strip([stat("最高紀錄", "%d 波" % Sv.s.endless, K.AMB)]), note("敵機一波比一波強，每五波出現首領。每撐過三波，可從三項戰場強化中選一項。中途撤退也能帶走已獲得的獎勵。"), h2("戰場"), g, K.btn("開始防衛" if op else "通關 1-3 後開放", func() -> void: sortie.emit({"kind": "endless", "theme": theme_}), "pri", not op, 28)], 14), t)
func _shot(t: String, im: String, on: bool, fn: Callable, h := 120.0, extra: Control = null, off := false) -> Control:
	var st := Control.new(); st.custom_minimum_size = Vector2(120, h); st.clip_contents = true; st.mouse_filter = MOUSE_FILTER_IGNORE; var p := K.pic(im, 0, 0); st.add_child(K.full(p))
	if off: p.modulate = Color(.3, .32, .34)
	var l := K.panel(K.row([K.grow(K.text(t, 21, Color.WHITE, true)), extra] if extra else [K.text(t, 21, Color.WHITE, true)], 6), K.box(Color(.05, .06, .066, .82), Color.TRANSPARENT, 0, 6, 0)); st.add_child(l); l.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); l.grow_vertical = GROW_DIRECTION_BEGIN; l.offset_bottom = 0; l.offset_top = -40; var b := K.Tap.new(st, "on" if on else "dark", 3, 3); b.disabled = off; b.pressed.connect(fn, CONNECT_DEFERRED); return b
func _missions(t: Control, pw: int) -> void:
	var m: Dictionary = DB.missions[mis]
	if diff > 0 and Sv.stars(m.id, diff - 1) == 0: diff = 0
	var D: Dictionary = DB.diffs[diff]; var first := Sv.stars(m.id, diff) == 0; var k: float = D.rew * (1.5 if first else .75); var boss := ""
	for w: Dictionary in m.waves:
		for e: String in w:
			if DB.enemies[e].get("boss", false): boss = DB.enemies[e].name
	var dl := K.row([], 8)
	for d in 3: dl.add_child(K.grow(K.btn(DB.diffs[d].name, func() -> void: diff = d; go("sortie"), "on" if d == diff else "", d > 0 and Sv.stars(m.id, d - 1) == 0, 21)))
	var rp := Sv.rec_power(m.power, diff); var pc := K.GRN if pw >= rp else K.AMB if pw >= rp * .8 else K.RED; var info := K.col([K.row([h2(m.title), K.text("%s・%s" % [THEME[m.theme], m.goal], 19, K.DIM)], 12), note(m.brief)], 6)
	if boss: info.add_child(K.text("首領機：" + boss, 20, K.RED, true))
	var det := K.panel(K.col([info, dl, K.flow([K.col([K.text("建議戰力", 18, K.DIM), K.row([K.digits(K.fmt(rp), 32, pc), K.text("目前 " + K.fmt(pw), 18, K.DIM)], 10)], 0), K.col([K.text("首次通關獎勵" if first else "重複通關獎勵", 18, K.DIM), K.money({"credits": m.credits * k, "alloy": m.alloy * k, "chips": m.chips * k, "tix": (3 if first else 1) + (1 if m.obj == "boss" else 0) + diff}, 22)], 4)], 30), K.btn("出擊", func() -> void: sortie.emit({"kind": "mission", "id": m.id, "diff": diff}), "pri", false, 30)], 12), K.box(Color(0, 0, 0, .34), K.LINE, 1, 14))
	var l := K.col([det], 12)
	for ch in 4:
		l.add_child(h2(DB.chapters[ch].name)); var g := K.grid([], 3, 10); l.add_child(g)
		for j in DB.missions.size():
			var x: Dictionary = DB.missions[j]
			if int(x.ch) == ch: var op := Sv.mission_open(j); g.add_child(K.grow(_shot("%d-%d %s" % [ch + 1, x.n, x.title] if op else "未解鎖", "m%d" % (j + 1), j == mis, func() -> void: mis = j; _sc["sortie/body"] = 0; go("sortie"), 128, stars(Sv.stars(x.id, diff), 18) if op else K.ic("lock", 20), not op)))
	panel("出擊", l, t)


# ── 裝備 ──
func nm(i: Dictionary) -> String: return DB.parts[i.id].name
func card(i: Dictionary, fn: Callable, on := false, extra: Control = null, off := false) -> Control:
	var p: Dictionary = DB.parts[i.id]; var c: Color = K.RC[i.rar]; var im := Control.new(); im.custom_minimum_size = Vector2(0, 104); im.mouse_filter = MOUSE_FILTER_IGNORE; im.add_child(K.full(K.pic("p_" + i.id, 0, 0, false))); var r := K.digits(DB.rarity[i.rar].name, 24, c); im.add_child(r); r.position = Vector2(2, -4)
	if i.lv > 0: var q := K.digits("+%d" % i.lv, 26, K.AMB); im.add_child(q); q.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT); q.grow_horizontal = GROW_DIRECTION_BEGIN; q.offset_top = -4
	if i.get("lock", false): var q := K.ic("lock", 20, K.DIM); im.add_child(q); q.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT); q.offset_left = -20; q.offset_top = -20
	if i.get("isNew", false): var q := K.text("新", 18, Color.WHITE, true); q.add_theme_stylebox_override("normal", K.box(K.RED, Color.TRANSPARENT, 0, 3, 3)); im.add_child(q); q.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT); q.offset_top = -28
	var n := K.text(p.name, 19, K.INK, true); n.clip_text = true; n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; var line := ColorRect.new(); line.color = c; line.custom_minimum_size.y = 3; line.mouse_filter = MOUSE_FILTER_IGNORE; var b := K.Tap.new(K.col([im, line, n, extra if extra else K.text("使用中", 18, K.GRN) if Sv.is_worn(i.uid) else K.text(DB.series[p.series].name, 18, K.DIM)], 4), "on" if on else "dark", 9, 7); b.disabled = off; b.pressed.connect(fn, CONNECT_DEFERRED); K.grow(b); b.custom_minimum_size.x = 120; return b
func wrows(w: Dictionary) -> Array:
	if w.kind == "shield": return [["減傷 %", 80, false, 0]]
	var o := [["單發傷害", w.dmg, false, 0], ["衝擊力", w.impact, false, 1], ["每秒發射", w.rate, false, 1], ["彈匣", w.mag, false, 0], ["裝填秒數", w.reload, true, 1]]
	if w.count > 1: o.append(["同時發射", w.count, false, 0])
	o.append(["射程", w.range, false, 0]); return o
func rows(i: Dictionary, ref: Dictionary) -> Control:
	var a := Sv.stats(i); var b := Sv.stats(ref) if ref else {}; var g := K.grid([], 1 if port else 2, 4); g.add_theme_constant_override("h_separation", 26)
	var add := func(n: String, v: float, o: Variant, low: bool, d: int) -> void:
		var df: float = 0.0 if o == null else v - o; var sh := "" if absf(df) < .05 else "%s%s" % ["+" if df > 0 else "-", ("%.1f" if d or absf(df) < 3 else "%.0f") % absf(df)]; g.add_child(K.grow(K.row([K.grow(K.text(n, 20, K.DIM)), K.digits(("%.*f" % [d, v]) if d else K.fmt(v), 25), K.digits(sh, 22, K.GRN if (df > 0) != low else K.RED)], 8)))
	var wa := Sv.weapon(i)
	if wa:
		var wb := wrows(Sv.weapon(ref)) if ref else []
		for x: Array in wrows(wa): var o := wb.filter(func(y: Array) -> bool: return y[0] == x[0]); add.call(x[0], x[1], o[0][1] if o.size() else null, x[2], x[3])
	var ks := a.keys()
	for k: String in b:
		if not ks.has(k): ks.append(k)
	for k: String in ks: add.call(DB.stat_name[k], a.get(k, 0), b.get(k, 0) if ref else null, DB.lower_better.has(k), 2 if k in ["aim", "lockSpd"] else 0)
	return g
func aff(i: Dictionary) -> Control:
	var f := K.flow([], 8); f.visible = i.aff.size() > 0
	for q: Array in i.aff: f.add_child(K.panel(K.text("%s +%d%%" % [DB.affix[q[0]].name, q[1]], 20, K.RC[i.rar]), K.box(Color(0, 0, 0, .35), (K.RC[i.rar] as Color) * Color(1, 1, 1, .5), 1, 7)))
	return f
func tags(p: Dictionary) -> Control:
	var t := "%s系列" % DB.series[p.series].name
	if p.has("weapon"): t += "・" + KIND[p.weapon.kind] + ("" if p.weapon.kind == "shield" else "・" + DB.DMG_NAME[p.weapon.type])
	return K.text(t, 20, K.AMB)
func slot_bar(cur: String, fn: Callable) -> Control:
	var g := K.grid([], 9, 5)
	for x: Dictionary in DB.slots:
		var fresh: bool = Sv.s.items.any(func(i: Dictionary) -> bool: return i.get("isNew", false) and DB.parts[i.id].slot == x.id); var l := K.text((x.name as String).replace("武器", ""), 18, K.RED if fresh and screen == "gear" else K.INK); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.clip_text = true; var b := K.Tap.new(K.col([K.pic("p_" + str(Sv.worn(x.id).id), 40, 50, false), l], 0), "on" if x.id == cur else "dark", 2, 4); b.pressed.connect(fn.bind(x.id), CONNECT_DEFERRED); g.add_child(K.grow(b))
	return g
func p_gear() -> void:
	var s: Dictionary = Sv.s; var list: Array = s.items.filter(func(i: Dictionary) -> bool: return DB.parts[i.id].slot == slot); list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rar > b.rar if a.rar != b.rar else a.lv > b.lv if a.lv != b.lv else a.uid < b.uid); var cur := Sv.worn(slot); var it := cur
	for i: Dictionary in list:
		if i.uid == sel: it = i
	sel = it.uid; it.isNew = false; var p: Dictionary = DB.parts[it.id]; var f := Sv.frame(); var eq: bool = it.uid == cur.uid; var c: Color = K.RC[it.rar]
	var d := K.col([K.row([K.pic("p_" + it.id, 150, 116, false), K.grow(K.col([K.row([K.text(p.name, 27, K.INK, true), K.digits("+%d" % it.lv if it.lv else "", 30, K.AMB)], 8), K.row([K.digits(DB.rarity[it.rar].name, 24, c), tags(p)], 10), note(p.desc)], 2)), K.btn(K.ic("lock", 24, K.AMB if it.get("lock", false) else K.DIM), func() -> void: it.lock = not it.get("lock", false); re(), "flat")], 12)], 10)
	if not eq: var t := s.duplicate(); t.eq = (s.eq as Dictionary).duplicate(); t.eq[slot] = it.uid; var nf := Sv.frame(t); var df: int = nf.power - f.power; d.add_child(K.row([K.text("換裝後戰力", 20, K.DIM), K.digits(K.fmt(nf.power), 30), K.digits("%s%s" % ["+" if df >= 0 else "-", K.fmt(absi(df))], 26, K.GRN if df >= 0 else K.RED), K.text("會超重" if nf.over > 1 else "", 20, K.RED)], 10))
	d.add_child(rows(it, {} if eq else cur)); d.add_child(aff(it)); var act := K.flow([], 8); var uc := Sv.up_cost(it)
	if not eq: act.add_child(K.btn("裝備", func() -> void: s.eq[slot] = it.uid; Au.play("equip"); hangar.fit(true); re(), "pri"))
	if it.lv < DB.max_lv: act.add_child(K.btn(K.row([K.text("強化至 +%d" % (it.lv + 1), 23, K.INK, true), K.money(uc, 20, true)], 12), _upgrade.bind(it), "on" if eq else ""))
	else: act.add_child(K.text("已強化至上限", 21, K.AMB, true))
	if it.rar > 0: var rc := Sv.reroll_cost(it); act.add_child(K.btn(K.row([K.text("重鑄詞條", 23, K.INK, true), K.money(rc, 20, true)], 12), _reroll.bind(it)))
	if Sv.can_scrap(it): var v := Sv.scrap_value(it); act.add_child(K.sure("拆解", "取回 %s 資金、%d 合金，再點一次" % [K.fmt(v.credits), v.alloy], func() -> void: Sv.scrap(it); Au.play("metalbig", null, .5); sel = 0; re()))
	d.add_child(act); var g := K.grid([], 4 if W > 1500 or port else 3, 8)
	for i: Dictionary in list: g.add_child(card(i, func() -> void: sel = i.uid; go("gear"), i.uid == sel))
	panel("裝備與強化", K.col([K.panel(d, K.box(Color(0, 0, 0, .34), K.LINE, 1, 14)), g], 12), slot_bar(slot, func(k: String) -> void: slot = k; sel = 0; go("gear"))); var over: bool = f.over > 1
	var sm := K.panel(K.col([K.flow([stat("戰力", K.fmt(f.power), K.AMB), stat("AP", K.fmt(f.ap)), stat("承重", "%d/%d" % [f.weight, f.load], K.RED if over else K.INK), stat("推進", K.fmt(f.boost)), stat("電能回充", K.fmt(f.enRegen))], 22), K.flow([K.btn("最佳配置", _best, "", false, 21), K.btn("配裝與套裝", _presets, "", false, 21), K.btn("批次拆解", _bulk, "", false, 21)], 8)], 10), K.box(Color(.075, .09, .098, .84), K.LINE, 1, 14)); page.add_child(sm)
	if port: sm.position = Vector2(14, 14 + ins.y); sm.size.x = W - 28
	else: sm.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT); sm.grow_vertical = GROW_DIRECTION_BEGIN; sm.offset_left = 16 + ins.x; sm.offset_right = W - maxf(W * .6, 760) - ins.z - 18; sm.offset_bottom = -16 - ins.w
func _upgrade(it: Dictionary) -> void:
	if not Sv.upgrade(it): toast("資源不足", true); return
	Au.play("upgrade"); toast("%s 強化至 +%d" % [nm(it), it.lv]); hangar.fit(true); re()
func _reroll(it: Dictionary) -> void:
	if not Sv.pay(Sv.reroll_cost(it)): toast("資源不足", true); return
	it.aff = Sv.roll_affixes(it.rar); Au.play("scan"); re()
func _best() -> void:
	var s: Dictionary = Sv.s; var t := s.duplicate(); t.eq = (s.eq as Dictionary).duplicate(); var val := func() -> float: var f := Sv.frame(t); return f.power * (1 / (1 + (f.over - 1) * 4) if f.over > 1 else 1.0)
	var was: int = Sv.frame().power; var best: float = val.call()
	for n in 2:
		for i: Dictionary in s.items:
			var k: String = DB.parts[i.id].slot; var o: int = t.eq[k]; t.eq[k] = i.uid; var v: float = val.call()
			if v > best: best = v
			else: t.eq[k] = o
	s.eq = t.eq; var now: int = Sv.frame().power; toast("目前已是最佳配置" if now == was else "戰力 %s 變為 %s" % [K.fmt(was), K.fmt(now)]); Au.play("equip"); sel = 0; hangar.fit(true); re()
func set_text(x: Dictionary) -> String: var q: Dictionary = DB.series[x.series]; return "%s %d 件：%s%s" % [q.name, x.n, q.two, "、" + q.four if x.n >= 4 else ""]
func _presets() -> void:
	var s: Dictionary = Sv.s; var f := Sv.frame(); var b := [h2("啟動中的套裝")]; var close := [Callable()]
	for x: Dictionary in f.sets: b.append(K.text(set_text(x), 21, K.GRN))
	if f.sets.is_empty(): b.append(note("尚未啟動。裝上 2 件同系列零件即可獲得效果。"))
	b.append(h2("配裝組"))
	for i in 3:
		var p: Variant = s.presets[i]; var t := s.duplicate()
		if p: t.eq = p
		b.append(K.row([K.grow(K.text("配裝 %d　%s" % [i + 1, "戰力 " + K.fmt(Sv.frame(t).power) if p else "空"], 22)), K.btn("儲存", func() -> void: s.presets[i] = (s.eq as Dictionary).duplicate(); close[0].call(); toast("已存入配裝 %d" % (i + 1)); re()), K.btn("套用", func() -> void: s.eq = (p as Dictionary).duplicate(); close[0].call(); sel = 0; hangar.fit(true); re(), "", p == null)], 8))
	b.append(h2("全部套裝效果"))
	for k: String in DB.series: var q: Dictionary = DB.series[k]; b.append(note("%s　2 件：%s　4 件：%s" % [q.name, q.two, q.four]))
	close[0] = modal("配裝與套裝", b)
func _bulk() -> void:
	var b := [note("拆解未使用、未鎖定且未強化的零件，換取資金與合金。")]; var close := [Callable()]
	for r in 3:
		var l: Array = Sv.s.items.filter(func(i: Dictionary) -> bool: return i.rar <= r and i.lv == 0 and Sv.can_scrap(i) and not Sv.s.presets.any(func(p: Variant) -> bool: return p and (p as Dictionary).values().any(func(u: Variant) -> bool: return int(u) == i.uid))); var v := {"credits": 0, "alloy": 0, "chips": 0}
		for i: Dictionary in l:
			var x := Sv.scrap_value(i)
			for k in v: v[k] += x[k]
		var kill := func() -> void:
			for i: Dictionary in l: Sv.scrap(i)
			Au.play("metalbig", null, .6); close[0].call(); sel = 0; re()
		b.append(K.row([K.grow(K.text("%s%s　%d 件" % [DB.rarity[r].name, " 以下" if r else "", l.size()], 22)), K.money(v), K.sure("拆解", "再點一次", kill) if l.size() else K.btn("拆解", kill, "", true)], 12))
	close[0] = modal("批次拆解", b)


# ── 商店 ──
func _buy(i: Dictionary, price: int, done: Callable) -> void:
	var p: Dictionary = DB.parts[i.id]; var cur := Sv.worn(p.slot); var close := [Callable()]
	close[0] = modal(p.name, [K.row([K.pic("p_" + i.id, 190, 150, false), K.grow(K.col([K.row([K.digits(DB.rarity[i.rar].name, 26, K.RC[i.rar]), tags(p)], 10), note(p.desc)], 6))], 14), note("數值差異為與使用中的「%s」比較" % nm(cur)), rows(i, cur), aff(i), K.btn(K.row([K.text("購買", 26, Color("1c1408"), true), K.money({"credits": price}, 24)], 14, BoxContainer.ALIGNMENT_CENTER), func() -> void:
		if not Sv.pay({"credits": price}): toast("資金不足", true); return
		done.call(); Au.play("equip"); close[0].call(); toast("已購入 " + nm(i)); re(), "pri", Sv.s.credits < price)])
func p_shop() -> void:
	Sv.refresh_shop(); var s: Dictionary = Sv.s; var t := tabs([["daily", "今日特賣"], ["all", "制式零件"]], shop_tab, func(v: String) -> void: shop_tab = v; go("shop")); var g := K.grid([], 4 if W > 1500 else 3, 10)
	if shop_tab == "daily":
		for i: Dictionary in s.shop.items: var pr := Sv.buy_price(i); var sold: bool = s.shop.sold.has(i.uid); g.add_child(card(i, func() -> void: _buy(i, pr, func() -> void: var n := i.duplicate(true); n.isNew = true; s.items.append(n); s.shop.sold.append(i.uid)), false, K.text("已售出", 19, K.DIM) if sold else K.money({"credits": pr}, 19, true), sold))
		panel("補給商店", K.col([note("每天更換六件附詞條的零件，通關章節會提升貨架等級。"), g], 12), t); return
	var tier := Sv.tier_of()
	for p: Dictionary in DB.parts_list.filter(func(q: Dictionary) -> bool: return q.slot == shop_slot and q.price > 0):
		var open: bool = p.tier <= tier; var own: int = s.items.filter(func(x: Dictionary) -> bool: return x.id == p.id).size(); var i := {"uid": -1, "id": p.id, "lv": 0, "rar": p.rarity, "aff": []}; var ex: Control = K.row([K.money({"credits": p.price}, 19, true), K.text("已有 %d" % own if own else "", 17, K.DIM)], 8) if open else K.text("通關第%s章開放" % ["一", "一", "二", "三"][p.tier - 1], 18, K.DIM); g.add_child(card(i, func() -> void: _buy(i, int(p.price), func() -> void: s.items.append({"uid": s.next, "id": p.id, "lv": 0, "rar": p.rarity, "aff": [], "isNew": true}); s.next += 1), false, ex, not open))
	panel("補給商店", g, K.col([t, slot_bar(shop_slot, func(k: String) -> void: shop_slot = k; go("shop"))], 8))


# ── 技能 ──
func sk_val(d: Dictionary, lv: int) -> String: var v := Sv.sk_power(d, lv); return "%d%%" % roundi(v * 100) if d.id == "repair" else "%.1f 秒" % v if d.id in ["shield", "chrono"] else K.fmt(v * Sv.frame().power)
func p_skill() -> void:
	var t := tabs([["load", "技能配裝"], ["draw", "技能抽獎"]], sk_tab, func(v: String) -> void: sk_tab = v; go("skill"))
	if sk_tab == "draw": panel("技能", _draw_page(), t); return
	var s: Dictionary = Sv.s; var cur := Sv.frame_of()
	if sk_frame == "": sk_frame = cur
	var l: Array = s.sk.load[sk_frame]; var own: Dictionary = s.sk.own; var list: Array = DB.skill_list.duplicate(); list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return own.has(a.id) and not own.has(b.id) if own.has(a.id) != own.has(b.id) else a.rar > b.rar); var id: String = sk_sel if sk_sel else l[sk_slot] if l[sk_slot] else list[0].id; var d: Dictionary = DB.skills[id]; var lv: int = int(own.get(id, 0)); var at := l.find(id)
	var fr := K.row([], 6)
	for x: String in DB.frames: fr.add_child(K.grow(K.btn(DB.series[x].name + ("・使用中" if x == cur else ""), func() -> void: sk_frame = x; sk_sel = ""; sk_slot = 0; go("skill"), "on" if x == sk_frame else "", false, 19)))
	var sl := K.row([], 8)
	for i in 3: var q: Variant = l[i]; sl.add_child(K.grow(_shot("%d　%s" % [i + 1, DB.skills[q].name if q else "空格"], "s_" + str(q) if q else "", i == sk_slot, func() -> void: sk_slot = i; sk_sel = q if q else sk_sel; go("skill"), 104, K.digits(str(int(DB.skills[q].cost)), 22, K.AMB) if q else null)))
	var act := K.flow([], 8)
	if lv == 0: act.add_child(K.btn("前往抽獎", func() -> void: sk_tab = "draw"; go("skill"), "pri"))
	else:
		if at != sk_slot: act.add_child(K.btn("%s第 %d 格" % ["換到" if at >= 0 else "裝到", sk_slot + 1], func() -> void: Sv.equip_skill(sk_frame, sk_slot, id); Au.play("equip"); toast("%s已裝入%s" % [DB.series[sk_frame].name, d.name]); var e: int = l.find(null); sk_slot = e if e >= 0 else sk_slot; go("skill"), "pri"))
		if at >= 0: act.add_child(K.btn("卸下", func() -> void: l[at] = null; Au.play("latch"); sk_slot = at; sk_sel = id; re()))
	var L := maxi(1, lv); var tx := K.col([K.row([K.text(d.name, 28, K.INK, true), K.digits(DB.rarity[d.rar].name, 26, K.RC[d.rar]), K.text("Lv.%d%s・%s" % [lv, "（滿級）" if lv >= 5 else "", d.kind] if lv else d.kind, 19, K.DIM)], 10), note(d.desc), K.flow([stat("消耗電能", str(int(d.cost))), stat("冷卻", "%.1f 秒" % Sv.sk_cd(d, L)), stat(d.stat, sk_val(d, L), K.AMB)], 26)], 6)
	if lv > 0 and lv < 5: tx.add_child(note("再抽到一次升為 Lv.%d：%s %s" % [lv + 1, d.stat, sk_val(d, lv + 1)]))
	tx.add_child(act); var g := K.grid([], 4 if W > 1500 else 3, 8)
	for x: Dictionary in list:
		var n: int = int(own.get(x.id, 0)); var w := l.find(x.id); g.add_child(K.grow(_shot(x.name, "s_" + x.id, x.id == id, func() -> void: sk_sel = x.id; go("skill"), 122, K.digits("Lv.%d%s" % [n, " · %d" % (w + 1) if w >= 0 else ""] if n else DB.rarity[x.rar].name, 21, K.GRN if w >= 0 else K.RC[x.rar]))))
		if n == 0: g.get_child(-1).modulate = Color(.55, .55, .58)
	var hero := K.pic("s_" + id, 300, 190); var det: Control = K.col([hero, tx], 10) if port else K.row([hero, K.grow(tx)], 16); hero.size_flags_vertical = SIZE_SHRINK_BEGIN; panel("技能", K.col([note("每種機型各裝 3 個技能，機型由核心部位決定。施放會消耗電能並進入冷卻；覺醒中不耗電能。"), fr, sl, K.panel(det, K.box(Color(0, 0, 0, .34), K.LINE, 1, 14)), g], 12), t)
func tix_cost(n: int) -> Control: return K.money(Sv.draw_cost(n), 23, false)
func _draw_page() -> Control:
	var k: Dictionary = Sv.s.sk; var ur := K.row([], 8)
	for d: Dictionary in DB.skill_list:
		if d.rar == 3: ur.add_child(K.grow(_shot(d.name, "s_" + d.id, false, func() -> void: _rates(), 170 if not port else 150)))
	var one := func(n: int, kind: String) -> Control: var pri := kind == "pri"; return K.grow(K.btn(K.row([K.text("抽 %d 次" % n, 27, Color("1c1408") if pri else K.INK, true), tix_cost(n)], 14, BoxContainer.ALIGNMENT_CENTER), pull.bind(n), kind, Sv.s.credits < Sv.draw_cost(n).credits))
	return K.col([ur, strip([stat("抽獎券", str(int(k.tix)), K.AMB), stat("距離 UR 保底", "%d 抽" % (DB.gacha.PITY_UR - k.ur)), stat("已收藏", "%d/%d" % [k.own.size(), DB.skill_list.size()])]), K.row([one.call(1, ""), one.call(10, "pri")], 10), note("抽獎券可從任務、競技場、無盡戰線與每日補給取得，不足時以每張 %s 資金補足。每 %d 抽必有 SR 以上，最多 %d 抽必得 UR。抽到重複技能會升級，滿級後改發晶片。" % [K.fmt(DB.gacha.TICKET_PRICE), DB.gacha.PITY_SR, DB.gacha.PITY_UR]), K.btn("機率與技能一覽", _rates)], 14)
func pull(n: int) -> void:
	var r := Sv.draw(n)
	if r.is_empty(): toast("抽獎券與資金不足", true); return
	var v := Reveal.new(); v.menu = self; v.res = r; modals.add_child(v)
func _rates() -> void:
	var b := []
	for r in [3, 2, 1, 0]:
		var l: Array = DB.skill_list.filter(func(d: Dictionary) -> bool: return d.rar == r); var rt: float = DB.gacha.RATE[str(r)]; b.append(K.row([K.digits(DB.rarity[r].name, 32, K.RC[r]), K.digits("%s%%" % String.num(rt, 1), 28), K.text("每種 %s%%，滿級後重複得 %d 晶片" % [String.num(rt / l.size(), 3), DB.gacha.REFUND[str(r)]], 19, K.DIM)], 12))
		for d: Dictionary in l: b.append(K.row([K.pic("s_" + d.id, 150, 84), K.grow(K.col([K.row([K.text(d.name, 22, K.INK, true), K.text("電能 %d・冷卻 %d 秒" % [d.cost, d.cd], 18, K.DIM)], 10), note(d.desc)], 2))], 12))
	modal("機率與技能一覽", b, false, 820)


# ── 塗裝、天賦、成就 ──
func p_paint() -> void:
	var s: Dictionary = Sv.s; var g := K.grid([], 4, 10)
	var none := K.btn("原廠塗裝", func() -> void: s.custom = false; hangar.fit(true); re(), "" if s.custom else "on")
	for p: Dictionary in DB.paints:
		var sw := K.row([], 0)
		for k in ["pri", "sec", "glow"]: var c := ColorRect.new(); c.color = DB.hex(p.paint[k]); c.custom_minimum_size = Vector2(30, 46); c.mouse_filter = MOUSE_FILTER_IGNORE; sw.add_child(K.grow(c))
		var l := K.text(p.name, 20, K.INK, true); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; var on: bool = s.custom and ["pri", "sec", "glow"].all(func(k: String) -> bool: return int(s.paint[k]) == int(p.paint[k])); var b := K.Tap.new(K.col([sw, l], 6), "on" if on else "dark", 8, 8); b.pressed.connect(func() -> void: s.paint = (p.paint as Dictionary).duplicate(); s.custom = true; hangar.fit(true); re(), CONNECT_DEFERRED); g.add_child(K.grow(b))
	var cu := K.col([], 16)
	for x: Array in [["pri", "主裝甲"], ["sec", "副裝甲"], ["glow", "光學發光"]]:
		var c := DB.hex(s.paint[x[0]]); var sw := ColorRect.new(); sw.color = c; sw.custom_minimum_size = Vector2(54, 54); var v := [c.h, c.s, c.v]; var bars := K.row([], 14)
		for q in 3: bars.add_child(K.grow(K.col([K.text(["色相", "飽和", "明度"][q], 18, K.DIM), Slide.make(v[q], 0, 1, func(z: float, end: bool) -> void: v[q] = z; var nc := Color.from_hsv(v[0], v[1], v[2]); sw.color = nc; s.paint[x[0]] = nc.to_rgba32() >> 8; s.custom = true; hangar.repaint(); if end: Sv.store())], 0)))
		cu.add_child(K.row([sw, K.text(x[1], 22, K.INK, true), K.grow(bars)], 14))
	panel("塗裝", K.col([none, h2("預設方案"), g, h2("自訂配色"), cu], 14))
func p_talent() -> void:
	var s: Dictionary = Sv.s; var used := 0
	for k in s.talents: used += int(s.talents[k])
	var cols: Control = K.grid([], 1 if port else 3, 12); var hd := K.row([stat("可用點數", str(int(s.tp)), K.AMB), note("每升一級獲得 1 點。同一分支的前一項投入 2 點後，才會開放下一項。")], 18)
	if used: hd.add_child(K.sure("重置天賦", "再點一次確認", func() -> void: s.tp += used; s.talents = {}; re()))
	for b in 3:
		var c := K.col([h2(DB.branches[b])], 8); cols.add_child(K.grow(c))
		for t: Dictionary in DB.talents:
			if int(t.branch) != b: continue
			var n: int = int(s.talents.get(t.id, 0)); var op := Sv.talent_open(t); var pct := "%" if "%" in t.desc else " 秒"; var ds := "%s%s%s%s" % [(t.desc as String).replace("%", "").replace("秒", "").strip_edges(), String.num(maxi(1, n) * t.per, 1), pct, "" if n else "（1 點）"] if op else "尚未開放"; var tb := K.Tap.new(K.col([K.row([K.grow(K.text(t.name, 22, K.INK, true)), K.digits("%d/%d" % [n, t.max], 24, K.AMB if n else K.DIM)]), K.text(ds, 19, K.DIM), K.bar(n / float(t.max), K.AMB, 4)], 4), "on" if n else "dark", 12, 8); tb.disabled = not op or n >= int(t.max) or s.tp < 1; tb.snd = "upgrade"; tb.pressed.connect(func() -> void: s.talents[t.id] = n + 1; s.tp -= 1; re(), CONNECT_DEFERRED); c.add_child(tb)
	panel("駕駛員天賦", K.col([hd, cols], 14))
func p_ach() -> void:
	var s: Dictionary = Sv.s; var got: bool = s.daily == Sv.today(); var l: Array = DB.achs.duplicate(); l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Sv.can_claim(a) and not Sv.can_claim(b) if Sv.can_claim(a) != Sv.can_claim(b) else not s.ach.has(a.id) and s.ach.has(b.id))
	var c := K.col([K.panel(K.row([K.grow(K.col([h2("每日補給"), note("今天已領取，明天再來。" if got else "每天可領一次，章節進度越高越豐富。")], 2)), K.btn("已領取" if got else "領取", func() -> void: var g := Sv.claim_daily(); Au.play("equip"); toast("獲得 %s 資金、%d 合金、%d 晶片、%d 抽獎券" % [K.fmt(g.credits), g.alloy, g.chips, g.tix]); go("ach"), "pri", got)], 12), K.box(Color(.2, .17, .11, .8), K.AMB, 1, 14))], 8)
	for a: Dictionary in l:
		var n := mini(int(a.goal), Sv.ach_now(a.id)); var d: bool = s.ach.has(a.id); var r := K.row([K.grow(K.col([K.row([K.text(a.name, 22, K.INK, true), K.text(a.desc, 19, K.DIM)], 10), K.bar(n / float(a.goal), K.GRN if d else K.AMB, 4)], 5)), K.digits("%s/%s" % [K.fmt(n), K.fmt(a.goal)], 23, K.DIM), K.money({"credits": a.credits, "chips": a.chips}, 19), K.ic("check", 28, K.GRN) if d else K.btn("領取", func() -> void: Sv.claim(a); Au.play("equip"); go("ach"), "pri", not Sv.can_claim(a), 21)], 12); c.add_child(K.panel(r, K.box(Color(.09, .105, .115, .8), K.LINE, 1, 10)))
	panel("成就與補給", c)


# ── 設定 ──
func set_rows(in_battle := false) -> Array:
	var S: Dictionary = Sv.s.set; var rng := func(t: String, k: String, a: float, b: float) -> Control: var o := K.digits("%d%%" % roundi(S[k] * 100), 24); o.custom_minimum_size.x = 74; o.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; var l := K.text(t, 22); l.custom_minimum_size.x = 170; return K.row([l, K.grow(Slide.make(S[k], a, b, func(v: float, end: bool) -> void: S[k] = snappedf(v, .05); o.text = "%d%%" % roundi(S[k] * 100); if end: Sv.store())), o], 12)
	var tg := func(t: String, k: String, d := "") -> Control:
		var b := K.btn("開" if S[k] else "關", func() -> void: pass, "on" if S[k] else "", false, 21); b.custom_minimum_size.x = 84; b.pressed.connect(func() -> void: S[k] = not S[k]; (b.box_.get_child(0) as Label).text = "開" if S[k] else "關"; K.skin(b, "on" if S[k] else ""); Sv.store()); return K.row([K.grow(K.col([K.text(t, 22), K.text(d, 18, K.DIM)] if d else [K.text(t, 22)], 0)), b], 12)
	var q := K.row([], 8); var qs := []
	for i in 3: var b := K.btn(["流暢", "平衡", "極致"][i], func() -> void: pass, "on" if int(S.q) == i else "", false, 22); qs.append(b); q.add_child(K.grow(b)); b.pressed.connect(func() -> void: S.q = i; S.qset = true; Gfx.quality = i; Sv.store(); Gfx.apply(); for j in 3: K.skin(qs[j], "on" if j == i else ""))
	return [h2("畫質"), q, note("畫面不順時選「流暢」。陰影、粒子密度與解析度會一起調整%s。" % ("，部分項目下一場戰鬥才生效" if in_battle else "")), h2("聲音"), rng.call("音樂", "music", 0, 1), rng.call("音效", "sfx", 0, 1), h2("操作"), rng.call("視角靈敏度", "sens", .3, 2.5), rng.call("鏡頭震動", "shake", 0, 1.5), tg.call("自動瞄準鎖定", "autoLock", "準星靠近敵機時自動追蹤"), tg.call("自動射擊", "autoFire", "鎖定完成後右手武器自動開火"), tg.call("上下反轉", "invert"), tg.call("傷害數字", "numbers"), _cockpit(S), h2("電腦與手把"), K.flow([K.btn("鍵盤滑鼠設定", key_page), K.btn("手把對照", pad_page), K.btn("全螢幕切換", Main.full)], 8), h2("觸控按鍵"), K.row([K.btn("調整按鍵位置", func() -> void: var was := visible; visible = false; modals.visible = false; keys.emit(func() -> void: visible = was; modals.visible = true), "pri")]), rng.call("整體大小", "btn", .8, 1.3), rng.call("不透明度", "op", .4, 1), tg.call("左右手互換", "lefty", "搖桿與攻擊鍵對調"), tg.call("震動回饋", "vibrate", "按下技能鍵時輕震")]
func _cockpit(S: Dictionary) -> Control:
	var b := K.btn("駕駛艙" if int(S.view) == 1 else "機體後方", func() -> void: pass, "", false, 21); b.pressed.connect(func() -> void: S.view = 1 - int(S.view); (b.box_.get_child(0) as Label).text = "駕駛艙" if S.view == 1 else "機體後方"; Sv.store()); return K.row([K.grow(K.col([K.text("視角", 22), K.text("戰鬥中也能隨時切換", 18, K.DIM)], 0)), b], 12)
## 鍵盤滑鼠設定：點一格後按下新的鍵；與其他動作重複時兩邊互換
var _wait := ""; var _wb: K.Tap
func key_page() -> void:
	var g := K.grid([], 1 if port else 2, 8); g.add_theme_constant_override("h_separation", 26); var bs := {}; var show_ := func() -> void:
		for a: String in bs: (bs[a].box_.get_child(0) as Label).text = Pad.key_of(a); K.skin(bs[a], "")
	for a: String in Pad.ACT:
		var b := K.btn(Pad.key_of(a), func() -> void: pass, "", false, 21); b.custom_minimum_size.x = 160; bs[a] = b; b.pressed.connect(func() -> void: show_.call(); _wait = a; _wb = b; (b.box_.get_child(0) as Label).text = "按下新的鍵"; K.skin(b, "on"), CONNECT_DEFERRED); g.add_child(K.grow(K.row([K.grow(K.text(Pad.ACT[a], 21)), b], 8)))
	_shown = show_; var sl: Dictionary = Sv.s.set; modal("鍵盤滑鼠設定", [note("點一下動作再按想要的鍵或滑鼠鍵。滾輪可換目標，Esc 暫停，F11 全螢幕。"), g, K.flow([K.btn("還原預設", func() -> void: sl.keys = {}; Pad.rebind(); Sv.store(); show_.call())], 8)], false, 900)
var _shown: Callable
func _input(e: InputEvent) -> void:
	if _wait == "" or not is_instance_valid(_wb) or not _wb.is_visible_in_tree(): _wait = ""; return
	var c := 0
	if e is InputEventKey and e.pressed and not e.echo: c = e.physical_keycode if e.physical_keycode else e.keycode
	elif e is InputEventMouseButton and e.pressed and e.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.device != InputEvent.DEVICE_ID_EMULATION: c = -e.button_index
	if c == 0: return
	get_viewport().set_input_as_handled(); var a := _wait; _wait = ""
	if c not in [KEY_ESCAPE, KEY_F11, KEY_P]:
		var k: Dictionary = Sv.s.set.get_or_add("keys", {}); var old: int = Pad.bind_of(a)[0]
		for x: String in Pad.BIND:
			if x != a and c in Pad.bind_of(x): k[x] = old
		k[a] = c; Pad.rebind(); Sv.store()
	_shown.call()
func pad_page() -> void:
	var g := K.grid([], 1 if port else 2, 6); g.add_theme_constant_override("h_separation", 30)
	for x: Array in [["左搖桿", "移動（輕推為步行）"], ["右搖桿", "視角"], ["RT", "右手武器"], ["LT", "左手武器"], ["RB", "肩部武器"], ["LB / B", "瞬衝"], ["A", "升空"], ["X / 右搖桿按下", "換目標"], ["Y", "覺醒／必殺"], ["十字鍵 ← ↑ →", "技能 1 2 3"], ["十字鍵 ↓", "裝填"], ["View", "駕駛艙視角"], ["Menu", "暫停"]]: g.add_child(K.grow(K.row([K.grow(K.text(x[0], 21, K.AMB, true)), K.text(x[1], 21)])))
	modal("手把對照", [note("支援 Xbox、PlayStation 等標準手把，會隨腳步、開火與受擊震動。"), g], false, 860)
func p_set() -> void:
	var ed := LineEdit.new(); ed.placeholder_text = "貼上存檔代碼"; ed.custom_minimum_size.y = 56
	panel("設定", K.col(set_rows() + [h2("存檔"), note("進度會自動儲存在這台裝置。換裝置時用存檔代碼搬移，舊版網頁遊戲的代碼也能讀取。"), ed, K.flow([K.btn("產生代碼", func() -> void: ed.text = Sv.encode(); DisplayServer.clipboard_set(ed.text); ed.select_all(); toast("存檔代碼已複製")), K.btn("貼上", func() -> void: ed.text = DisplayServer.clipboard_get()), K.sure("讀取代碼", "會覆蓋目前進度，再點一次", func() -> void:
		var n := Sv.decode(ed.text)
		if n.is_empty(): toast("代碼無效，請確認完整貼上", true); return
		Sv.s = n; Sv.store(); hangar.fit(true); go("hub"); toast("已讀取存檔")), K.sure("重新開始", "會清除全部進度，再點一次", func() -> void: var n := Sv.blank(); n.set = Sv.s.set; Sv.s = n; Sv.store(); hangar.fit(true); go("title")), K.btn("素材與授權", _credits)], 8)], 12))
func _credits() -> void: modal("素材與授權", [note(FileAccess.get_file_as_string("res://data/credits.txt"))], false, 900)


# ── 戰鬥中的彈窗 ──
func pause(endless: bool) -> void:
	var c := [Callable()]
	c[0] = modal("暫停", [K.btn("繼續戰鬥", func() -> void: c[0].call(); resume.emit(), "pri", false, 28), K.btn("設定", func() -> void: modal("設定", set_rows(true), false, 820)), K.sure("重新開始", "目前進度會歸零，再點一次", func() -> void: c[0].call(); restart.emit()), K.sure("撤退", "結算後返回機庫，再點一次" if endless else "放棄本次任務，再點一次", func() -> void: c[0].call(); retreat.emit())], true, 460)
func buff(done: Callable) -> void:
	var l: Array = DB.buffs.duplicate(); l.shuffle(); var g := K.grid([], 1 if port else 3, 12); var c := [Callable()]
	for b: Dictionary in l.slice(0, 3): var t := K.Tap.new(K.col([K.text(b.name, 28, K.AMB, true), K.text(b.desc, 22, K.INK, false, true)], 10), "", 18, 22); t.custom_minimum_size = Vector2(230, 170); t.pressed.connect(func() -> void: c[0].call(); done.call(b.id), CONNECT_DEFERRED); g.add_child(K.grow(t))
	c[0] = modal("選擇戰場強化", [g], true, 860)
func briefing(t: String, goal: String, tx: String, im: String) -> Control:
	var b := ColorRect.new(); b.color = Color("0b0e10"); K.full(b); add_child(b); var p := K.pic(im, 0, 0); b.add_child(K.full(p)); p.modulate = Color(.62, .64, .67); var c := K.col([K.text(t, 60, Color.WHITE, true), K.text(goal, 28, K.AMB, true), K.text(tx, 23, K.INK, false, true), K.gap(0, 10), K.text(TIPS.pick_random(), 21, Color(1, 1, 1, .75), false, true)], 8); var g := K.panel(c, K.box(Color(.04, .05, .055, .8), Color.TRANSPARENT, 0, 30, 0)); b.add_child(g); g.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); g.grow_vertical = GROW_DIRECTION_BEGIN; return b
func result(o: Dictionary, r: Dictionary, w: Dictionary) -> void:
	visible = true; var end: bool = o.kind == "endless"; var b := []; var again := func(x: Dictionary) -> void: close_all(); sortie.emit(x)
	if o.kind == "mission" and r.win: b.append(K.row([stars(r.stars, 48), K.text("通關／剩餘 AP 過半／%s" % ("守住目標" if o.id == "m5" else "限時內完成"), 20, K.DIM)], 18))
	if end: b.append(K.row([K.text("完成 %d 波" % maxi(0, r.wave - 1), 34, K.AMB, true), K.text("刷新個人紀錄" if w.best else "", 22, K.GRN)], 14))
	if not r.win and not end: b.append(note("強化零件、更換武器類型或先挑戰其他任務，再回來試一次。"))
	b.append(strip([stat("時間", K.time(r.time)), stat("擊破", str(r.kills)), stat("總傷害", K.fmt(r.dmg)), stat("最高連擊", str(r.combo)), stat("評分", K.fmt(r.score))])); b.append(K.flow([K.money(w, 26), K.text("經驗 +%d" % w.exp, 22, K.DIM), K.text("升至 %d 級，天賦點 +%d" % [Sv.s.lv, w.up] if w.up else "", 22, K.GRN, true)], 18))
	if w.items.size():
		var g := K.grid([], 4, 8); b.append(h2("獲得零件")); b.append(g)
		for i: Dictionary in w.items: g.add_child(card(i, func() -> void: pass))
	var act := K.flow([], 10)
	if o.kind == "mission" and r.win:
		var j := 0
		for i in DB.missions.size():
			if DB.missions[i].id == o.id: j = i + 1
		if j < DB.missions.size(): act.add_child(K.btn("下一關：" + DB.missions[j].title, func() -> void: mis = j; diff = 0; again.call({"kind": "mission", "id": DB.missions[j].id, "diff": 0}), "pri"))
	act.add_child(K.btn("再打一次" if r.win else "重新挑戰", func() -> void: again.call(o), "" if r.win else "pri")); act.add_child(K.btn("返回機庫", func() -> void: close_all(); home.emit())); b.append(act); modal("防衛結束" if end else "任務完成" if r.win else "任務失敗", b, true, 860)


## 觸控友善的滑桿
class Slide extends Control:
	var v := 0.0; var a := 0.0; var b := 1.0; var fn: Callable; var _d := false
	static func make(v_: float, a_: float, b_: float, f: Callable) -> Control: var s := Slide.new(); s.v = v_; s.a = a_; s.b = b_; s.fn = f; s.custom_minimum_size = Vector2(110, 48); s.size_flags_horizontal = SIZE_EXPAND_FILL; return s
	func _draw() -> void: var k := (v - a) / (b - a); var y := size.y / 2; var x := 14 + (size.x - 28) * k; draw_rect(Rect2(14, y - 3, size.x - 28, 6), Color(1, 1, 1, .16)); draw_rect(Rect2(14, y - 3, x - 14, 6), K.AMB); draw_circle(Vector2(x, y), 14, Color("d8dbd6"), true, -1, true); draw_circle(Vector2(x, y), 6, Color("5a6166"), true, -1, true)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == 1:
			_d = e.pressed
			if e.pressed: _to(e.position.x, false)
			else: fn.call(v, true)
			accept_event()
		elif e is InputEventMouseMotion and _d: _to(e.position.x, false); accept_event()
	func _to(x: float, end: bool) -> void: v = lerpf(a, b, clampf((x - 14) / (size.x - 28), 0, 1)); queue_redraw(); fn.call(v, end)
