class_name Versus extends Node
## 線上對戰的大廳：開房、輸入房間碼、雙方準備、賽後結算。頁面內容放在「出擊」的分頁裡

const CALL := ["赤狼", "夜鷹", "鐵砧", "白鯨", "雷霆", "孤星", "灰熊", "獵隼", "黑曜", "北風", "石虎", "長弓"]
var m: Menu; var net: Net; var rule := {"theme": "city", "seed": 1, "fair": true, "need": 2}; var mode := ""; var typed := ""; var side := "open"; var mine := false; var theirs := false; var playing := false; var _web := ""; var _poll := 0.0; var _dots: Label


func _init(menu: Menu) -> void: m = menu
func here() -> bool: return m.visible and m.screen == "sortie" and m.tab == "versus" and not playing
func redraw() -> void: if here(): m.go("sortie")
func _process(dt: float) -> void:
	_poll -= dt
	if _poll > 0 or not here(): return
	_poll = .5; var w := web_state()
	if w != _web: redraw()
	if is_instance_valid(_dots): _dots.text = "等待朋友加入" + "・".repeat(1 + int(Time.get_ticks_msec() / 500.0) % 3)
func web_state() -> String: return str(JavaScriptBridge.eval("window.sfNet?window.sfNet.ready():'no'")) if OS.has_feature("web") else "yes"
## 大廳開著時可以直接用鍵盤輸入房間碼
func key(e: InputEvent) -> void:
	if not here() or net or side != "enter" or not (e is InputEventKey) or not e.pressed or m.modals.get_child_count(): return
	if e.keycode == KEY_BACKSPACE: typed = typed.left(-1); redraw(); return
	if e.keycode in [KEY_ENTER, KEY_KP_ENTER] and typed.length() == 5 and not e.alt_pressed: enter(); return
	var c := OS.get_keycode_string(e.keycode).to_upper()
	if c.length() == 1 and c in Net.ABC and typed.length() < 5: typed += c; redraw()


# ── 畫面 ──
func page() -> Control:
	_web = web_state(); var ms := Net.modes()
	if not ms.any(func(x: Array) -> bool: return x[0] == mode): mode = ms[0][0]
	if net and net.on: return _lobby()
	if net: return _waiting()
	return _entry(ms)
func _entry(ms: Array) -> Control:
	var c := K.col([_name()], 14)
	if ms.size() > 1: c.add_child(m.tabs(ms, mode, func(v: String) -> void: mode = v; m.go("sortie")))
	if _web != "yes":
		c.add_child(_box(K.col([m.h2("正在確認連線" if _web == "wait" else "這個頁面目前不能連線"), m.note("稍等幾秒就好。" if _web == "wait" else "請先登入 Claude 再重新整理。如果是朋友分享的連結，請對方在分享設定裡直接邀請你的帳號，只有公開連結不能對戰。")], 6))); return c
	c.add_child(m.note({"web": "兩人都打開這個遊戲頁面，一人開房，另一人輸入房間碼。", "relay": "不同網路也能對戰。一人開房，另一人輸入房間碼。", "lan": "兩台裝置要連到同一個 Wi-Fi，或其中一台開手機熱點給另一台。"}[mode]))
	c.add_child(m.tabs([["open", "我來開房"], ["enter", "輸入房間碼"]], side, func(v: String) -> void: side = v; m.go("sortie")))
	if side == "open": c.add_child(_box(K.col([_rules(), K.btn("開房間", open, "pri", false, 28)], 12))); return c
	var box := K.row([], 8)
	for i in 5: var l := K.digits(typed[i] if i < typed.length() else "", 44, K.AMB); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.custom_minimum_size = Vector2(56, 60); box.add_child(K.panel(l, K.box(Color(0, 0, 0, .45), K.AMB if i == typed.length() else K.LINE, 1, 2)))
	var g := K.grid([], 8, 6)
	for ch in Net.ABC: var b := K.btn(ch, func() -> void: if typed.length() < 5: typed += ch; m.go("sortie"), "dark", false, 24); g.add_child(K.grow(b))
	var join := K.col([K.row([box, K.btn("刪除", func() -> void: typed = typed.left(-1); m.go("sortie"), "", typed == ""), K.btn("加入", enter, "pri", typed.length() < 5, 26)], 10), g], 12)
	c.add_child(_box(join)); return c
func _name() -> Control:
	var s: Dictionary = Sv.s.set
	if str(s.get("nick", "")) == "": s.nick = CALL.pick_random()
	var ed := LineEdit.new(); ed.text = s.nick; ed.max_length = 10; ed.custom_minimum_size = Vector2(220, 52); var keep := func(_t := "") -> void: s.nick = Duel.clean(ed.text); Sv.store(); _tell()
	ed.text_submitted.connect(keep); ed.focus_exited.connect(keep)
	return K.flow([K.text("駕駛員代號", 22, K.DIM), ed, K.btn("換一個", func() -> void: s.nick = CALL.filter(func(x: String) -> bool: return x != s.nick).pick_random(); Sv.store(); _tell(); m.go("sortie")), K.text("戰績 %d 勝 %d 敗" % [Sv.s.stats.get("vw", 0), Sv.s.stats.get("vl", 0)], 22, K.DIM)], 12)
func _box(k: Control) -> Control: return K.panel(k, K.box(Color(0, 0, 0, .34), K.LINE, 1, 14))
func _rules() -> Control:
	var g := K.grid([], 4, 8); var im := {"city": "m1", "desert": "m5", "snow": "m9", "orbit": "m10"}
	for x: String in Menu.THEME: g.add_child(K.grow(m._shot(Menu.THEME[x], im[x], x == rule.theme, func() -> void: _rule("theme", x), 104)))
	return K.col([g, K.flow([K.btn("先取 1 局", _rule.bind("need", 1), "on" if rule.need == 1 else "", false, 21), K.btn("先取 2 局", _rule.bind("need", 2), "on" if rule.need == 2 else "", false, 21), K.btn("先取 3 局", _rule.bind("need", 3), "on" if rule.need == 3 else "", false, 21)], 8), K.flow([K.btn("公平對戰", _rule.bind("fair", true), "on" if rule.fair else "", false, 21), K.btn("用各自的養成", _rule.bind("fair", false), "" if rule.fair else "on", false, 21)], 8), m.note("公平對戰：零件與技能照自己的選擇，但強化、詞條、天賦與等級都拉成一樣。" if rule.fair else "完全照各自的裝備數值，戰力差很多時會打得懸殊。")], 10)
func _rule(k: String, v: Variant) -> void:
	rule[k] = v; _unready()
	if net and net.on: net.send("l_rule", rule)
	m.go("sortie")
func _waiting() -> Control:
	var out := K.btn("取消", leave, "", false, 24)
	if not net.host: return K.col([_box(K.col([m.h2("正在加入 " + net.code), m.note("找到房間後會自動進入。"), K.row([out])], 12))], 12)
	var code := K.digits(" ".join(net.code.split("")), 92, K.AMB); _dots = K.text("等待朋友加入・", 24, K.INK, true); var b := [K.text("把房間碼告訴朋友", 22, K.DIM), code, _dots]
	if net.alt.size(): b.append(m.note("朋友連不上的話，試試這組：" + "　".join(net.alt)))
	if OS.has_feature("windows") and mode == "lan": b.append(m.note("Windows 第一次會詢問防火牆，請選「允許」。"))
	b.append(K.flow([K.btn("複製房間碼", func() -> void: DisplayServer.clipboard_set(net.code); m.toast("已複製房間碼")), out], 10)); return K.col([_box(K.col(b, 10)), _box(K.col([m.h2("規則"), _rules()], 10))], 12)
func _lobby() -> Control:
	var foe := Duel.clean(str(net.peer.get("name", ""))); var pw: Variant = net.peer.get("power", 0); var cardof := func(n: String, p: int, r: bool) -> Control: return K.grow(_box(K.col([K.text(n, 34, K.INK, true), K.row([K.text("戰力", 19, K.DIM), K.digits(K.fmt(p), 28)], 8), K.text("已準備" if r else "尚未準備", 22, K.GRN if r else K.DIM, true)], 4)))
	var vs := K.digits("VS", 46, K.AMB); var top := K.row([cardof.call(Duel.nick(), Sv.frame().power, mine), vs, cardof.call(foe, clampi(int(pw), 0, 99999999) if pw is float or pw is int else 0, theirs)], 14)
	var info := _rules() if net.host else K.col([K.text("%s　先取 %d 局　%s" % [Menu.THEME[rule.theme], rule.need, "公平對戰" if rule.fair else "用各自的養成"], 24, K.INK, true), m.note("規則由房主決定。")], 4)
	return K.col([top, K.row([K.grow(K.btn("取消準備" if mine else "準備", ready_, "" if mine else "pri", false, 30)), K.btn("離開房間", leave)], 10), _box(K.col([m.h2("規則"), info], 10)), m.note("準備前可以先回機庫換裝備，房間會保留。")], 14)


# ── 動作 ──
func _tell() -> void:
	if net: net.send("l_card", Duel.card())
func _bind() -> void: net.joined.connect(_joined); net.got.connect(_got); net.closed.connect(_closed)
func open() -> void: leave(false); net = Net.new(); add_child(net); _bind(); _check(net.open(mode, Duel.card()))
func enter() -> void: var c := typed; leave(false); net = Net.new(); add_child(net); _bind(); _check(net.enter(mode, c, Duel.card()))
func _check(e: String) -> void:
	if e: _drop(); m.toast(e, true)
	m.go("sortie")
func leave(show := true) -> void:
	_drop()
	if show: m.go("sortie")
func _drop() -> void:
	mine = false; theirs = false
	if net: net.close(); net.queue_free(); net = null
func _joined(_i: Dictionary) -> void:
	typed = ""; Au.play("equip"); m.toast("%s 加入了房間" % Duel.clean(str(net.peer.get("name", ""))) if net.host else "已進入房間")
	if net.host: net.send("l_rule", rule)
	redraw()
func _unready() -> void: mine = false; theirs = false
func ready_() -> void:
	mine = not mine; net.send("l_card", Duel.card()); net.send("l_ready", mine); _try(); redraw()
func _got(k: String, d: Variant) -> void:
	match k:
		"l_rule":
			if net.host or not (d is Dictionary): return
			rule = {"theme": d.theme if d.get("theme") is String and d.theme in Duel.PLACE else "city", "seed": int(d.seed) if d.get("seed") is float else 1, "fair": d.get("fair") != false, "need": clampi(int(d.need), 1, 3) if d.get("need") is float else 2}; _unready(); redraw()
		"l_card": if d is Dictionary: net.peer = d; redraw()
		"l_ready": theirs = d == true; _try(); redraw()
		"l_start": if not net.host and d is Dictionary: _got("l_rule", d); _start()
func _try() -> void:
	if net.host and mine and theirs and not playing: rule.seed = randi() % 999 + 1; net.send("l_start", rule); _start()
func _start() -> void: playing = true; net.patience = 60.0; _unready(); m.sortie.emit({"kind": "pvp", "rule": rule.duplicate()})
func _closed(why: String) -> void:
	if playing: return  # 戰鬥會自己判定並結算
	_drop(); m.toast(why, true); redraw()


# ── 戰鬥中與賽後 ──
func pause() -> void:
	var c := [Callable()]; c[0] = m.modal("線上對戰", [m.note("連線對戰不會暫停，機體仍留在戰場上。"), K.btn("回到戰鬥", func() -> void: c[0].call(); m.resume.emit(), "pri", false, 28), K.btn("設定", func() -> void: m.modal("設定", m.set_rows(true), false, 820)), K.sure("認輸離開", "會算落敗，再點一次", func() -> void: c[0].call(); m.retreat.emit())], true, 460)
## 對戰獎勵固定且不多，不影響單機進度的節奏；太快結束的不給
func settle(r: Dictionary) -> Dictionary:
	var s: Dictionary = Sv.s; var w := {"credits": 0, "alloy": 0, "exp": 0, "up": 0}
	if not r.draw: s.stats["vw" if r.win else "vl"] = int(s.stats.get("vw" if r.win else "vl", 0)) + 1
	if r.time > 25: w = {"credits": 2400 if r.win else 1200, "alloy": 12 if r.win else 6, "exp": 160 if r.win else 90}; s.credits += w.credits; s.alloy += w.alloy; w.up = Sv.add_exp(w.exp)
	Sv.store(); return w
func result(r: Dictionary) -> void:
	playing = false; var w := settle(r); m.close_all(); m.visible = true
	if net and net.ended: _drop()
	var b := [K.row([K.digits("%d：%d" % [r.wins, r.loss], 84, K.AMB if r.win else K.INK), K.col([K.text("對手　" + str(r.foe), 26, K.INK, true), K.text(r.gone, 21, K.DIM)], 2)], 24), m.strip([m.stat("時間", K.time(r.time)), m.stat("造成傷害", K.fmt(r.dmg)), m.stat("最高連擊", str(r.combo)), m.stat("失衡次數", str(r.stats.get("staggers", 0)))])]
	b.append(K.flow([K.money(w, 26), K.text("經驗 +%d" % w.exp, 22, K.DIM), K.text("升至 %d 級，天賦點 +%d" % [Sv.s.lv, w.up] if w.up else "", 22, K.GRN, true)], 18) if w.exp else m.note("這場太快結束，沒有獎勵。"))
	b.append(K.flow([K.btn("回到房間再戰" if net else "回到對戰大廳", func() -> void: m.close_all(); m.home.emit(); m.tab = "versus"; m.go("sortie"), "pri"), K.btn("返回機庫", func() -> void: _drop(); m.close_all(); m.home.emit())], 10)); m.modal("平手" if r.draw else "勝利" if r.win else "落敗", b, true, 860)
