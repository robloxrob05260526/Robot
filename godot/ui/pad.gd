class_name Pad extends Node
## 統一鍵鼠、觸控、手把輸入。觸控由單一表面分派：手指落下時找最近的按鈕，判定範圍比看到的圓大，按住任何按鈕拖曳都能轉視角

signal pressed(b: String)
signal pause
## 按鈕圓心到右下角的距離與直徑（dp）。以射擊鍵為軸心，常用鍵排在拇指自然畫過的弧線上，技能鍵沿外圈排列
const LAY := {"right": [88, 84, 98], "dash": [194, 60, 72], "left": [178, 140, 68], "shoulder": [112, 192, 66], "jump": [38, 184, 62], "sk1": [272, 54, 66], "sk2": [254, 134, 66], "sk3": [202, 208, 66], "od": [122, 264, 62], "lock": [44, 262, 48]}
const NAME := {"right": "射擊", "left": "左手", "shoulder": "肩砲", "dash": "瞬衝", "jump": "升空", "od": "覺醒", "lock": "換目標", "sk1": "技能 1", "sk2": "技能 2", "sk3": "技能 3"}
## 電腦預設按鍵：正數為鍵盤實體鍵，負數為滑鼠鍵。玩家改過的存在設定的 keys
const BIND := {"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "lt": [KEY_A, KEY_LEFT], "rt": [KEY_D, KEY_RIGHT], "right": [-MOUSE_BUTTON_LEFT], "left": [-MOUSE_BUTTON_RIGHT, KEY_E], "shoulder": [KEY_Q, -MOUSE_BUTTON_XBUTTON1], "dash": [KEY_SHIFT, -MOUSE_BUTTON_XBUTTON2], "jump": [KEY_SPACE], "sk1": [KEY_1], "sk2": [KEY_2], "sk3": [KEY_3], "od": [KEY_F], "lock": [KEY_TAB, -MOUSE_BUTTON_MIDDLE], "reload": [KEY_R], "walk": [KEY_C], "view": [KEY_V]}
const ACT := {"fwd": "前進", "back": "後退", "lt": "左移", "rt": "右移", "right": "右手武器", "left": "左手武器", "shoulder": "肩部武器", "dash": "瞬衝", "jump": "升空", "sk1": "技能 1", "sk2": "技能 2", "sk3": "技能 3", "od": "覺醒／必殺", "lock": "換目標", "reload": "裝填", "walk": "步行／推進切換", "view": "駕駛艙視角"}
static var map := {}
static func bind_of(a: String) -> Array: var k: Dictionary = Sv.s.set.get("keys", {}); return [int(k[a])] if k.has(a) else BIND[a]
static func rebind() -> void:
	map = {}
	for a: String in BIND:
		for c: int in bind_of(a):
			if not map.has(c) or (Sv.s.set.get("keys", {}) as Dictionary).has(a): map[c] = a
static func key_name(c: int) -> String:
	if c < 0: return {1: "滑鼠左鍵", 2: "滑鼠右鍵", 3: "滑鼠中鍵", 8: "滑鼠側鍵 1", 9: "滑鼠側鍵 2"}.get(-c, "滑鼠 %d" % -c)
	return {KEY_SPACE: "空白鍵", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→"}.get(c, OS.get_keycode_string(c))
static func key_of(a: String) -> String: return key_name(bind_of(a)[0])
const JOY := {JOY_BUTTON_RIGHT_SHOULDER: "shoulder", JOY_BUTTON_LEFT_SHOULDER: "dash", JOY_BUTTON_B: "dash", JOY_BUTTON_A: "jump", JOY_BUTTON_Y: "od", JOY_BUTTON_X: "lock", JOY_BUTTON_RIGHT_STICK: "lock", JOY_BUTTON_DPAD_LEFT: "sk1", JOY_BUTTON_DPAD_UP: "sk2", JOY_BUTTON_DPAD_RIGHT: "sk3", JOY_BUTTON_DPAD_DOWN: "reload", JOY_BUTTON_BACK: "view", JOY_BUTTON_LEFT_STICK: "walk"}
## 點按後保留的秒數：冷卻快結束或低幀率時，提早按的一下也算數
const KEEP := {"dash": .2, "left": .15, "shoulder": .17, "right": .07, "jump": .07}
var active := false; var mode := "touch" if DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_environment("SF_DENS")) else "key"; var held := {}; var edge := {}; var keep := {}; var look := Vector2.ZERO; var stick := Vector2.ZERO; var fingers := {}; var pads := {}; var U := 2.0; var base := Vector2.ZERO; var knob := Vector2.ZERO; var stick_on := false; var W := 1280.0; var H := 720.0; var hide := {}; var pop := {}; var _cap := false; var pause_r := Rect2(); var view_r := Rect2()


func place(w: float, h: float, ins: Vector4) -> void:
	W = w; H = h; var S: Dictionary = Sv.s.set; var win := Vector2(DisplayServer.window_get_size()); U = clampf(w / maxf(win.x, 1) * Main.dens(), 1.0, minf(w, h) / (420 if h > w else 440)); var k: float = U * S.btn
	for b: String in LAY:
		var d: Array = LAY[b]; var c: Variant = S.pos.get(b); var x: float = c.x if c else d[0]; var y: float = c.y if c else d[1]; var s: float = d[2] * (clampf(c.s, .6, 1.8) if c else 1.0); pads[b] = {"p": Vector2(ins.x + x * k if S.lefty else w - ins.z - x * k, h - ins.w - y * k), "r": maxf(20 * U, s * k / 2)}
func grab() -> void:
	if mode == "key" and active and not free_mouse: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _cap = false
func release() -> void: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _cap = false
## 有些內嵌網頁不允許鎖定滑鼠：連續要求兩次都沒成功，就改用游標移動加上靠邊持續轉向
var _ask := 0; var _ask_t := 0; var free_mouse := false
func _capture() -> bool:
	var now := Time.get_ticks_msec()
	if _ask > 0 and now - _ask_t > 250: _ask += 1
	_ask = maxi(_ask, 1); _ask_t = now
	if _ask >= 3: free_mouse = true; return false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; return true
func reset() -> void: rebind(); held = {}; edge = {}; keep = {}; fingers = {}; look = Vector2.ZERO; stick = Vector2.ZERO; stick_on = false
func down(b: String) -> void:
	held[b] = true; edge[b] = true; pop[b] = 1.0
	if KEEP.has(b): keep[b] = Time.get_ticks_msec() / 1000.0 + KEEP[b]
	pressed.emit(b)


func _input(e: InputEvent) -> void:
	if not active: return
	if e is InputEventScreenTouch:
		mode = "touch"
		if e.pressed: _begin(e.index, e.position)
		else: _lift(e.index)
	elif e is InputEventScreenDrag: _move(e.index, e.position)
	elif e is InputEventKey and not e.echo:
		var k: int = e.physical_keycode if e.physical_keycode else e.keycode
		if e.pressed and k in [KEY_ESCAPE, KEY_P]: pause.emit(); return
		if e.pressed: mode = "key"
		if map.has(k):
			if e.pressed: down(map[k])
			else: held.erase(map[k])
			get_viewport().set_input_as_handled()
	elif e.device == InputEvent.DEVICE_ID_EMULATION: return
	elif e is InputEventMouseButton:
		if e.pressed and pause_r.has_point(e.position) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: pause.emit(); return
		if e.pressed and not free_mouse and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: mode = "key"; if _capture(): return  # 第一下只用來取回滑鼠，不會誤開火
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed: down("lock"); held.erase("lock")
			return
		var b: String = map.get(-e.button_index, "")
		if b and e.pressed: down(b)
		elif b: held.erase(b)
	elif e is InputEventMouseMotion and mode == "key" and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask or free_mouse): _ask = 0 if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else _ask; look += e.screen_relative * .0021
	elif e is InputEventJoypadButton and JOY.has(e.button_index):
		mode = "pad"
		if e.pressed: down(JOY[e.button_index])
		else: held.erase(JOY[e.button_index])
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START: pause.emit()


func _begin(i: int, p: Vector2) -> void:
	if pause_r.grow(10 * U).has_point(p): pause.emit(); return
	if view_r.grow(8 * U).has_point(p): down("view"); held.erase("view"); return
	var best := 1.0; var hit := ""
	for b: String in pads:
		if hide.has(b): continue
		var k: float = p.distance_to(pads[b].p) / (pads[b].r + 13 * U)
		if k < best: best = k; hit = b
	var f := {"k": "btn" if hit else "look", "b": hit, "p": p, "o": p, "t": Time.get_ticks_msec(), "free": hit == ""}
	if hit: down(hit)
	elif (p.x > W * .56 if Sv.s.set.lefty else p.x < W * .44) and p.y > H * .26 and not stick_on: f.k = "stick"; stick_on = true; base = p; knob = p
	fingers[i] = f
func _move(i: int, p: Vector2) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]
	if f.k == "stick":  # 浮動搖桿：推過邊界時底座跟著手指走，回拉立即反應
		var R := 54 * U; var d := p - base
		if d.length() > R * 1.18: base += d * (1 - R * 1.18 / d.length()); d = p - base
		knob = base + d.limit_length(R); var m := minf(1, d.length() / R); stick = d.normalized() * maxf(0, (m - .1) / .9); return
	if not f.free:
		if p.distance_to(f.o) < 7 * U: return
		f.free = true; f.p = p; f.t = Time.get_ticks_msec(); return  # 點按時手指的微動不會帶偏準星
	var d: Vector2 = (p - f.p) / U; var now := Time.get_ticks_msec(); var g: float = .78 + minf(1.05, d.length() / maxf(4, now - f.t) * .55); look += Vector2(d.x * .0062, d.y * .0052) * g; f.p = p; f.t = now  # 慢移精準、快甩轉得遠
func _lift(i: int) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]; fingers.erase(i)
	if f.k == "stick": stick_on = false; stick = Vector2.ZERO
	if f.b and not fingers.values().any(func(q: Dictionary) -> bool: return q.b == f.b): held.erase(f.b)


func read(dt: float) -> Dictionary:
	var S: Dictionary = Sv.s.set; var ax := func(a: String) -> float: return 1.0 if held.has(a) else 0.0
	var m := stick + Vector2(ax.call("rt") - ax.call("lt"), ax.call("back") - ax.call("fwd")); var lk := look; look = Vector2.ZERO; var trig := {}
	if Input.get_connected_joypads().size():
		var j: int = Input.get_connected_joypads()[0]; var dz := func(v: float) -> float: return 0.0 if absf(v) < .16 else (v - signf(v) * .16) / .84
		var a := Vector2(dz.call(Input.get_joy_axis(j, JOY_AXIS_LEFT_X)), dz.call(Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))); var r := Vector2(dz.call(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X)), dz.call(Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y)))
		if a or r: mode = "pad"
		m += a; lk += Vector2(r.x * absf(r.x) * 3.4, r.y * absf(r.y) * 2.2) * dt
		if Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > .4: trig.right = true; mode = "pad"
		if Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) > .4: trig.left = true; mode = "pad"
	if free_mouse and mode == "key":
		var q := (get_viewport().get_mouse_position() / Vector2(W, H) - Vector2(.5, .5)) * 2; lk += Vector2(signf(q.x) * smoothstep(.72, 1.0, absf(q.x)) * 2.6, signf(q.y) * smoothstep(.8, 1.0, absf(q.y)) * 1.3) * dt
	if mode == "key" and active:  # 瀏覽器按 Esc 會先放開滑鼠，等同暫停
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: _cap = true
		elif _cap and not free_mouse: _cap = false; pause.emit()
	m = m.limit_length(1); lk *= S.sens; var now := Time.get_ticks_msec() / 1000.0; var h := func(b: String) -> bool: return held.has(b) or trig.has(b) or edge.has(b) or keep.get(b, 0.0) > now
	var cast := -1
	if edge.has("walk"): S.walk = not S.get("walk", false); Au.play("mech1", null, .4)
	for i in 3:
		if edge.has("sk%d" % (i + 1)): cast = i
	var o := {"mx": m.x, "mz": -m.y, "lx": lk.x, "ly": lk.y if S.invert else -lk.y, "boost": m.length() > .7 and not (mode == "key" and S.get("walk", false)), "view": edge.has("view"), "dash": edge.has("dash") or keep.get("dash", 0.0) > now, "rush": held.has("dash"), "jump": h.call("jump"), "right": h.call("right"), "left": h.call("left"), "shoulder": h.call("shoulder"), "cast": cast, "od": edge.has("od"), "lock": edge.has("lock"), "reload": edge.has("reload")}
	edge = {}; return o
