class_name Main extends Node
## 遊戲外殼：整備場、選單、戰鬥與介面之間的切換

var hangar: Hangar; var menu: Menu; var hud: Hud; var pad: Pad; var battle: Battle; var cur := {}; var loading := false; var over := false; var ui := CanvasLayer.new(); var _last := Vector2i.ZERO


func _ready() -> void:
	get_tree().auto_accept_quit = false; get_tree().quit_on_go_back = false; get_tree().root.size_changed.connect(_fit); _fit(); Gfx.apply(); hangar = Hangar.new(); add_child(hangar); hangar.fit(); hangar.enter(); pad = Pad.new(); add_child(pad); add_child(ui); hud = Hud.new(pad); ui.add_child(hud); menu = Menu.new(hangar); ui.add_child(menu); menu.go("title"); Au.music("hangar"); Pad.rebind()
	if OS.has_feature("windows") or OS.has_feature("linuxbsd") and not OS.has_feature("editor"):  # 電腦版：第一次啟動用全螢幕與最高畫質
		if not Sv.s.set.pc: Sv.s.set.pc = true; Sv.s.set.q = 2; Gfx.quality = 2; Gfx.apply(); Sv.store()
		if Sv.s.set.get("full", true) and not OS.has_environment("SF_DENS"): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif Gfx.vulkan() and not Sv.s.set.hd: Sv.s.set.hd = true; Sv.s.set.q = 2; Gfx.quality = 2; Gfx.apply(); Sv.store()  # 手機換成 Vulkan 渲染後，第一次啟動直接用最高畫質；跑不動時流暢度調節會自動降
	menu.sortie.connect(start); menu.keys.connect(func(done: Callable) -> void: hud.edit_keys(done)); menu.resume.connect(resume); menu.restart.connect(func() -> void: start(cur)); menu.retreat.connect(func() -> void: battle.quit()); menu.home.connect(home); pad.pause.connect(pause); menu.resized.connect(func() -> void: hud.ins = menu.ins; hud.resize())
	Sv.changed.connect(func() -> void: if menu.visible and not battle: hangar.fit())
	Gfx.filled.connect(func() -> void: if not battle: hangar.fit())
	if OS.has_feature("web"): JavaScriptBridge.eval("window.sfReady&&window.sfReady()")
## 螢幕密度（實際像素對獨立像素），小螢幕手機會放大介面
static func dens() -> float:
	var e := OS.get_environment("SF_DENS"); var k := float(e) if e else DisplayServer.screen_get_scale(); return k if k > 0 else 2.0
## 直式畫面改用直式的基準尺寸，字才不會縮得太小
func _fit() -> void:
	var s := DisplayServer.window_get_size(); var r := get_tree().root; var p := s.y > s.x; var b := clampf(minf(s.x, s.y) / dens() / .58, 610, 720); r.content_scale_size = Vector2i(int(b), int(b * 1.64)) if p else Vector2i(int(b * 1.64), int(b))
	if s != _last: _last = s; Gfx.apply()
func _notification(w: int) -> void:
	match w:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED: if battle: pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if battle and not battle.paused: pause()
			elif menu and not menu.back(): Sv.store(); get_tree().quit()
		NOTIFICATION_WM_CLOSE_REQUEST: Sv.store(); get_tree().quit()


## 全螢幕：F11、Alt+Enter 或設定頁
static func full() -> void:
	var on := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]; DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if on else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if not OS.has_feature("web"): Sv.s.set.full = not on; Sv.store()
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_F11 or e.keycode == KEY_ENTER and e.alt_pressed): full(); get_viewport().set_input_as_handled()


func pause() -> void:
	if not battle or battle.paused or battle.state in ["end", "done"] or over or loading: return
	if battle is Duel:  # 連線對戰不能停，只疊上選單
		if not menu.visible: pad.active = false; pad.release(); pad.reset(); menu.visible = true; menu.vs.pause()
		return
	battle.paused = true; pad.active = false; pad.release(); pad.reset(); Au.quiet(); menu.visible = true; menu.pause(cur.kind == "endless")
func resume() -> void:
	menu.visible = false
	if battle: battle.paused = false; pad.reset(); pad.active = true; pad.grab()
func drop() -> void:
	if battle: battle.queue_free(); battle = null
	hud.stop(); pad.active = false; pad.release(); Au.quiet()
func home() -> void:
	drop(); hangar.visible = true; hangar.process_mode = PROCESS_MODE_INHERIT
	if not hangar.is_inside_tree(): add_child(hangar)
	hangar.fit(); hangar.enter(); menu.go("hub"); Au.music("hangar")


var _theme := ""
func start(o: Dictionary) -> void:
	if loading: return
	loading = true; over = false; cur = o; menu.close_all(); var cfg := Duel.make(o.rule) if o.kind == "pvp" else Sv.make_cfg(o); var im := "m1"
	if o.kind == "mission": im = "m" + (o.id as String).substr(1)
	else: im = {"city": "m1", "desert": "m5", "snow": "m9", "orbit": "m10"}[cfg.theme]
	menu.page.visible = false; menu.visible = true; var br := menu.briefing(cfg.title, cfg.goal, cfg.get("brief", ""), im); Au.music(""); Au.play("scan"); var t0 := Time.get_ticks_msec()
	await get_tree().create_timer(.15).timeout
	drop(); await get_tree().process_frame
	if hangar.is_inside_tree(): remove_child(hangar)
	if cfg.theme != _theme: _theme = cfg.theme; Gfx.clear()  # 換戰場就放掉上一個戰場的貼圖與模型，記憶體不會越玩越多
	await _need(o); battle = Duel.new() if o.kind == "pvp" else Battle.new(); add_child(battle); move_child(battle, 0); battle.setup(cfg); battle.paused = true; battle.ended.connect(_ended); battle.buff_pick.connect(_buff); await get_tree().process_frame; await battle.warm(); await hud.warm(battle)
	while Time.get_ticks_msec() - t0 < 1400: await get_tree().process_frame
	br.queue_free(); menu.page.visible = true; menu.hide_all(); battle.paused = false; hud.start(battle); pad.reset(); pad.active = true; pad.grab(); loading = false
## 網頁版第一章只需要第一包素材；其他戰場等第二包下載完再進場
func _need(o: Dictionary) -> void:
	if Gfx.full or (o.kind == "mission" and o.id in ["m1", "m2", "m3"] and Gfx.can_build(Sv.s)): return
	var l := K.text("", 26, K.AMB, true); menu.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); l.grow_horizontal = Control.GROW_DIRECTION_BEGIN; l.offset_top = 24; l.offset_right = -28; await Gfx.wait_full(func(p: int) -> void: l.text = "戰場素材下載中 %d%%" % p); l.queue_free()
func _buff() -> void:
	battle.paused = true; pad.active = false; pad.release(); menu.visible = true; menu.buff(func(id: String) -> void: battle.apply_buff(id); resume())
func _ended(r: Dictionary) -> void:
	if over: return
	over = true; pad.active = false; pad.release(); hud.stop()
	if cur.kind == "pvp": menu.vs.result(r); Au.music("hangar"); return
	var w := Sv.settle(cur, r); menu.result(cur, r, w); Au.music("hangar")
func _process(dt: float) -> void:
	if not battle or loading or battle.paused: _dt = 1 / 60.0; return
	# 瀏覽器回報的影格間隔會抖動：小幅抖動取平均、真的掉格才照實推進，鏡頭與移動才會滑順
	_dt = lerpf(_dt, dt, .12 if absf(dt - _dt) < _dt * .45 else 1.0); battle.update(minf(_dt, .1), pad.read(_dt)); _ease(dt)
## 流暢度調節：以一秒平均的影格時間自動調整 3D 解析度，介面維持原解析度；降到底仍跑不動才降一級畫質
var _dt := 1 / 60.0; var _sum := 0.0; var _cnt := 0; var _good := 0.0; var _bad := 0
func _ease(dt: float) -> void:
	if not Sv.s.set.get("dyn", true): return
	_sum += minf(dt, .1); _cnt += 1
	if _sum < 1.0: return
	var avg := _sum / _cnt; _sum = 0.0; _cnt = 0
	if avg > 1 / 50.0:
		_good = 0; _bad += 1
		if _bad < 2 and avg < 1 / 38.0: return
		_bad = 0
		if Gfx.dyn > .62: Gfx.dyn = maxf(.6, Gfx.dyn * (.72 if avg > 1 / 34.0 else .86)); Gfx.rescale()
		elif avg > 1 / 32.0 and Gfx.quality > 0 and not Sv.s.set.get("qset", false): Sv.s.set.q = Gfx.quality - 1; Gfx.dyn = .85; Gfx.apply(); Sv.store(); hud.toast_ = "裝置較吃力，已自動調低畫質"; hud.toast_t = 3.0
	elif avg < 1 / 57.0:
		_bad = 0; _good += 1
		if _good > 12 and Gfx.dyn < 1: _good = 0; Gfx.dyn = minf(1, Gfx.dyn * 1.12); Gfx.rescale()
	else: _good = 0
