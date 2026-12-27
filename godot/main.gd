extends Node
## 遊戲外殼：整備場、選單、戰鬥與介面之間的切換

var hangar: Hangar; var menu: Menu; var hud: Hud; var pad: Pad; var battle: Battle; var cur := {}; var loading := false; var over := false; var ui := CanvasLayer.new(); var _last := Vector2i.ZERO


func _ready() -> void:
	get_tree().auto_accept_quit = false; get_tree().quit_on_go_back = false; get_tree().root.size_changed.connect(_fit); _fit(); Gfx.apply(); hangar = Hangar.new(); add_child(hangar); hangar.fit(); hangar.enter(); pad = Pad.new(); add_child(pad); add_child(ui); hud = Hud.new(pad); ui.add_child(hud); menu = Menu.new(hangar); ui.add_child(menu); menu.go("title"); Au.music("hangar")
	menu.sortie.connect(start); menu.keys.connect(func(done: Callable) -> void: hud.edit_keys(done)); menu.resume.connect(resume); menu.restart.connect(func() -> void: start(cur)); menu.retreat.connect(func() -> void: battle.quit()); menu.home.connect(home); pad.pause.connect(pause); menu.resized.connect(func() -> void: hud.ins = menu.ins; hud.resize())
	Sv.changed.connect(func() -> void: if menu.visible and not battle: hangar.fit())
	if OS.has_feature("web"): JavaScriptBridge.eval("window.sfReady&&window.sfReady()")
## 直式畫面改用直式的基準尺寸，字才不會縮得太小
func _fit() -> void:
	var s := DisplayServer.window_get_size(); var r := get_tree().root; var p := s.y > s.x; r.content_scale_size = Vector2i(720, 1180) if p else Vector2i(1180, 720)
	if s != _last: _last = s; Gfx.apply()
func _notification(w: int) -> void:
	match w:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED: if battle: pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if battle and not battle.paused: pause()
			elif menu and not menu.back(): Sv.store(); get_tree().quit()
		NOTIFICATION_WM_CLOSE_REQUEST: Sv.store(); get_tree().quit()


func pause() -> void:
	if not battle or battle.paused or battle.state in ["end", "done"] or over or loading: return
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


func start(o: Dictionary) -> void:
	if loading: return
	loading = true; over = false; cur = o; menu.close_all(); var cfg := Sv.make_cfg(o); var im := "m1"
	if o.kind == "mission": im = "m" + (o.id as String).substr(1)
	else: im = {"city": "m1", "desert": "m5", "snow": "m9", "orbit": "m10"}[cfg.theme]
	menu.page.visible = false; menu.visible = true; var br := menu.briefing(cfg.title, cfg.goal, cfg.get("brief", ""), im); Au.music(""); Au.play("scan"); var t0 := Time.get_ticks_msec()
	await get_tree().create_timer(.15).timeout
	drop(); await get_tree().process_frame
	if hangar.is_inside_tree(): remove_child(hangar)
	await _need(cfg.theme); battle = Battle.new(); add_child(battle); move_child(battle, 0); battle.setup(cfg); battle.paused = true; battle.ended.connect(_ended); battle.buff_pick.connect(_buff); await get_tree().process_frame; battle.fx.warm(battle.cam) if battle.fx.has_method("warm") else null
	while Time.get_ticks_msec() - t0 < 1400: await get_tree().process_frame
	br.queue_free(); menu.page.visible = true; menu.hide_all(); battle.paused = false; hud.start(battle); pad.reset(); pad.active = true; pad.grab(); loading = false
## 網頁版把各戰場的貼圖分包，第一次進場才下載
func _need(_theme: String) -> void: pass
func _buff() -> void:
	battle.paused = true; pad.active = false; pad.release(); menu.visible = true; menu.buff(func(id: String) -> void: battle.apply_buff(id); resume())
func _ended(r: Dictionary) -> void:
	if over: return
	over = true; pad.active = false; pad.release(); hud.stop(); var w := Sv.settle(cur, r); menu.result(cur, r, w); Au.music("hangar")
func _process(dt: float) -> void:
	if battle and not loading and not battle.paused: battle.update(minf(dt, .1), pad.read(dt))
