class_name Pad extends Node
## 統一鍵鼠、觸控、手把輸入。觸控由單一表面分派：手指落下時找最近的按鈕，判定範圍比看到的圓大，按住任何按鈕拖曳都能轉視角

signal pressed(b: String)
signal pause
## 按鈕圓心到右下角的距離與直徑（dp）。以射擊鍵為軸心，常用鍵排在拇指自然畫過的弧線上，技能鍵沿外圈排列
const LAY := {"right": [88, 84, 98], "dash": [194, 60, 72], "left": [178, 140, 68], "shoulder": [112, 192, 66], "jump": [38, 184, 62], "sk1": [272, 54, 66], "sk2": [254, 134, 66], "sk3": [202, 208, 66], "od": [122, 264, 62], "lock": [44, 262, 48]}
const NAME := {"right": "射擊", "left": "左手", "shoulder": "肩砲", "dash": "瞬衝", "jump": "升空", "od": "覺醒", "lock": "換目標", "sk1": "技能 1", "sk2": "技能 2", "sk3": "技能 3"}
const KEYS := {KEY_SHIFT: "dash", KEY_SPACE: "jump", KEY_Q: "shoulder", KEY_E: "left", KEY_F: "od", KEY_R: "lock", KEY_TAB: "lock", KEY_1: "sk1", KEY_2: "sk2", KEY_3: "sk3", KEY_T: "reload"}
const JOY := {JOY_BUTTON_RIGHT_SHOULDER: "shoulder", JOY_BUTTON_LEFT_SHOULDER: "dash", JOY_BUTTON_B: "dash", JOY_BUTTON_A: "jump", JOY_BUTTON_Y: "od", JOY_BUTTON_X: "lock", JOY_BUTTON_RIGHT_STICK: "lock", JOY_BUTTON_DPAD_LEFT: "sk1", JOY_BUTTON_DPAD_UP: "sk2", JOY_BUTTON_DPAD_RIGHT: "sk3"}
## 點按後保留的秒數：冷卻快結束或低幀率時，提早按的一下也算數
const KEEP := {"dash": .2, "left": .15, "shoulder": .17, "right": .07, "jump": .07}
var active := false; var mode := "touch" if DisplayServer.is_touchscreen_available() else "key"; var held := {}; var edge := {}; var keep := {}; var look := Vector2.ZERO; var stick := Vector2.ZERO; var fingers := {}; var pads := {}; var U := 2.0; var base := Vector2.ZERO; var knob := Vector2.ZERO; var stick_on := false; var W := 1280.0; var H := 720.0; var hide := {}; var pop := {}; var _cap := false; var pause_r := Rect2()


func place(w: float, h: float, ins: Vector4) -> void:
	W = w; H = h; var S: Dictionary = Sv.s.set; var win := Vector2(DisplayServer.window_get_size()); var sc := DisplayServer.screen_get_scale(); U = clampf(w / maxf(win.x, 1) * (sc if sc > 0 else 2.0), 1.0, minf(w, h) / 330); var k: float = U * S.btn
	for b: String in LAY:
		var d: Array = LAY[b]; var c: Variant = S.pos.get(b); var x: float = c.x if c else d[0]; var y: float = c.y if c else d[1]; var s: float = d[2] * (clampf(c.s, .6, 1.8) if c else 1.0); pads[b] = {"p": Vector2(ins.x + x * k if S.lefty else w - ins.z - x * k, h - ins.w - y * k), "r": maxf(20 * U, s * k / 2)}
func grab() -> void:
	if mode == "key" and active: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; _cap = false
func release() -> void: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _cap = false
func reset() -> void: held = {}; edge = {}; keep = {}; fingers = {}; look = Vector2.ZERO; stick = Vector2.ZERO; stick_on = false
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
		if KEYS.has(k):
			if e.pressed: down(KEYS[k])
			else: held.erase(KEYS[k])
			get_viewport().set_input_as_handled()
	elif e.device == InputEvent.DEVICE_ID_EMULATION: return
	elif e is InputEventMouseButton:
		if e.pressed and pause_r.has_point(e.position) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED: pause.emit(); return
		if e.pressed: mode = "key"; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var b: String = {MOUSE_BUTTON_LEFT: "right", MOUSE_BUTTON_RIGHT: "left", MOUSE_BUTTON_MIDDLE: "lock"}.get(e.button_index, "")
		if b and e.pressed: down(b)
		elif b: held.erase(b)
	elif e is InputEventMouseMotion and mode == "key" and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask): look += e.screen_relative * .0024
	elif e is InputEventJoypadButton and JOY.has(e.button_index):
		mode = "pad"
		if e.pressed: down(JOY[e.button_index])
		else: held.erase(JOY[e.button_index])
	elif e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START: pause.emit()


func _begin(i: int, p: Vector2) -> void:
	if pause_r.grow(10 * U).has_point(p): pause.emit(); return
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
	var S: Dictionary = Sv.s.set; var K_ := func(a: int, b: int) -> float: return float(Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b))
	var m := stick + Vector2(K_.call(KEY_D, KEY_RIGHT) - K_.call(KEY_A, KEY_LEFT), K_.call(KEY_S, KEY_DOWN) - K_.call(KEY_W, KEY_UP)); var lk := look; look = Vector2.ZERO; var trig := {}
	if Input.get_connected_joypads().size():
		var j: int = Input.get_connected_joypads()[0]; var dz := func(v: float) -> float: return 0.0 if absf(v) < .16 else (v - signf(v) * .16) / .84
		var a := Vector2(dz.call(Input.get_joy_axis(j, JOY_AXIS_LEFT_X)), dz.call(Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))); var r := Vector2(dz.call(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X)), dz.call(Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y)))
		if a or r: mode = "pad"
		m += a; lk += Vector2(r.x * absf(r.x) * 3.4, r.y * absf(r.y) * 2.2) * dt
		if Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > .4: trig.right = true; mode = "pad"
		if Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) > .4: trig.left = true; mode = "pad"
	if mode == "key" and active:  # 瀏覽器按 Esc 會先放開滑鼠，等同暫停
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: _cap = true
		elif _cap: _cap = false; pause.emit()
	m = m.limit_length(1); lk *= S.sens; var now := Time.get_ticks_msec() / 1000.0; var h := func(b: String) -> bool: return held.has(b) or trig.has(b) or edge.has(b) or keep.get(b, 0.0) > now
	var cast := -1
	for i in 3:
		if edge.has("sk%d" % (i + 1)): cast = i
	var o := {"mx": m.x, "mz": -m.y, "lx": lk.x, "ly": lk.y if S.invert else -lk.y, "boost": m.length() > .7, "dash": edge.has("dash") or keep.get("dash", 0.0) > now, "jump": h.call("jump"), "right": h.call("right"), "left": h.call("left"), "shoulder": h.call("shoulder"), "cast": cast, "od": edge.has("od"), "lock": edge.has("lock"), "reload": edge.has("reload")}
	edge = {}; return o
