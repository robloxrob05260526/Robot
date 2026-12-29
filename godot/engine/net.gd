class_name Net extends Node
## 一對一連線。三種線路（網頁房間、同一個 Wi-Fi、中繼伺服器）共用同一套封包：
## 每個封包都帶「最新狀態」與「尚未確認的事件」，因此線路可以掉包、亂序或只保留最後一筆

signal joined(info: Dictionary)
signal got(kind: String, data: Variant)
signal closed(why: String)
const PROTO := 1; const PORT := 24817; const ABC := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"; const RATE := .034; const PART := 700
static var cur: Net

var port := PORT; var mode := ""; var code := ""; var host := false; var info := {}; var peer := {}; var on := false; var state := []; var inbox := []; var in_t := 0.0; var rtt := 0.0; var alt: Array[String] = []; var ended := false; var lag := 0.0; var drop := 0.0  # lag、drop 供測試模擬延遲（秒）與掉包率
var _id := ""; var _pid := ""; var _n := 0; var _pn := -1; var _out := []; var _oid := 0; var _ack := 0; var _part := ""; var _send := 0.0; var _seen := 0.0; var _t := 0.0; var _pt := 0; var _pat := 0; var _udp: PacketPeerUDP; var _ws: WebSocketPeer; var _held := []; var _to := false; var _bye := false; var patience := 9.0  # 多久沒收到對方就算斷線；載入戰場時會放寬
var sink := Callable(); var _early := []  # 大廳事件（l_ 開頭）走 got；戰鬥事件交給 sink，還沒進場前先留著


# ── 可用線路 ──
static func web_ok() -> bool: return OS.has_feature("web") and str(JavaScriptBridge.eval("window.sfNet?window.sfNet.ready():''")) == "yes"
static func relay_url() -> String:
	var r: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json")); return str(r.get("relay", "")) if r is Dictionary else ""
static func modes() -> Array:
	if OS.has_feature("web"): return [["web", "網路對戰"]]
	return ([["relay", "網路對戰"]] if relay_url() else []) + [["lan", "同一個 Wi-Fi"]]


# ── 房間碼 ──
static func enc(n: int) -> String:
	var s := ""
	for i in 5: s = ABC[n & 31] + s; n >>= 5
	return s
static func dec(s: String) -> int:
	var n := 0
	for c in s:
		var i := ABC.find(c)
		if i < 0: return -1
		n = n << 5 | i
	return n
## 區域網路的房間碼就是主機位址，不需要伺服器查詢；三個私有網段合計不到 2^25
static func ip_code(ip: String) -> String:
	var p := ip.split(".")
	if p.size() != 4: return ""
	var a := int(p[0]); var b := int(p[1]); var c := int(p[2]); var d := int(p[3])
	if a == 192 and b == 168: return enc(c << 8 | d)
	if a == 172 and b >= 16 and b < 32: return enc(65536 + ((b - 16) << 16 | c << 8 | d))
	if a == 10: return enc(65536 + 1048576 + (b << 16 | c << 8 | d))
	return ""
static func code_ip(s: String) -> String:
	var n := dec(s)
	if s.length() != 5 or n < 0: return ""
	if n < 65536: return "192.168.%d.%d" % [n >> 8, n & 255]
	n -= 65536
	if n < 1048576: return "172.%d.%d.%d" % [16 + (n >> 16), n >> 8 & 255, n & 255]
	n -= 1048576
	return "10.%d.%d.%d" % [n >> 16, n >> 8 & 255, n & 255] if n < 16777216 else ""
static func lan_codes() -> Array[String]:
	var o: Array[String] = []; var l := Array(IP.get_local_addresses()); l.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
	for ip: String in l:
		var c := ip_code(ip)
		if c and not o.has(c): o.append(c)
	return o
static func _rank(ip: String) -> int: return 0 if ip.begins_with("192.168.") and not ip.ends_with(".1") else 1 if ip.begins_with("10.") else 2 if ip.begins_with("192.168.") else 3


# ── 開房與加入 ──
func _init() -> void: _id = "%08x%04x" % [randi(), randi() & 65535]
## me：開房或加入時交給對方的資料。成功回傳空字串，否則為給玩家看的原因
func open(m: String, me: Dictionary, fixed := "") -> String:
	host = true; info = me; mode = m; code = fixed if fixed else enc(randi() & 0x1ffffff)
	if m == "lan":
		if fixed == "":
			var l := lan_codes()
			if l.is_empty(): ended = true; return "找不到區域網路，請先連上 Wi-Fi 或開啟熱點"
			code = l[0]; alt = l.slice(1, 3)
		_udp = PacketPeerUDP.new()
		if _udp.bind(port, "0.0.0.0") != OK: ended = true; return "連接埠被占用，請關閉其他正在執行的遊戲"
	return _start()
func enter(m: String, c: String, me: Dictionary, ip := "") -> String:
	host = false; info = me; mode = m; code = c
	if m == "lan":
		if ip == "": ip = code_ip(c)
		if ip == "": ended = true; return "房間碼不正確"
		_udp = PacketPeerUDP.new()
		if _udp.bind(0, "0.0.0.0") != OK or _udp.set_dest_address(ip, port) != OK: ended = true; return "無法建立連線"
		_to = true
	return _start()
func _start() -> String:
	if mode == "web":
		if not web_ok(): ended = true; return "這個頁面目前不能連線，請確認已登入 Claude"
		JavaScriptBridge.eval("window.sfNet.join('%s')" % code)
	elif mode == "relay":
		_ws = WebSocketPeer.new(); _ws.inbound_buffer_size = 1 << 18
		if _ws.connect_to_url("%s/%s?r=%d&v=%d" % [relay_url(), code, 0 if host else 1, PROTO]) != OK: ended = true; return "無法連上中繼伺服器"
	cur = self; send("hello", info); return ""
func close(tell := true) -> void:
	if ended: return
	if tell and on:
		_bye = true
		for i in 3: _flush()
	ended = true; on = false
	if mode == "web": JavaScriptBridge.eval("window.sfNet&&window.sfNet.leave()")
	if _ws: _ws.close()
	if _udp: _udp.close()
	if cur == self: cur = null
func _exit_tree() -> void: close()
func _fail(why: String) -> void:
	if ended: return
	close(false); closed.emit(why)


# ── 事件：保證依序送達一次；太長就切段 ──
func send(kind: String, data: Variant) -> void:
	if ended: return
	var s := JSON.stringify([kind, data])
	while s.length() > PART: _oid += 1; _out.append([_oid, 0, s.left(PART)]); s = s.substr(PART)
	_oid += 1; _out.append([_oid, 1, s])


func _process(dt: float) -> void:
	if ended: return
	_t += dt; _send -= dt; _recv()
	if ended: return
	if _send <= 0: _send = maxf(_send + RATE, 0) if on else .25; _flush()
	if on and _t - _seen > patience: _fail("對手的連線中斷了")
	elif not on and not host and _t > 14: _fail("找不到這個房間，請確認房間碼" + ("，並確定兩台裝置在同一個 Wi-Fi" if mode == "lan" else ""))
	if _held.size():  # 測試用的模擬延遲
		var now := Time.get_ticks_msec()
		while _held.size() and _held[0][0] <= now: _put(_held.pop_front()[1])
func _flush() -> void:
	_n += 1; var q := []; var z := 0
	for e: Array in _out:
		z += (e[2] as String).length() + 20
		if q.size() and z > (1000 if mode == "lan" else 1900): break
		q.append(e)
	var now := Time.get_ticks_msec(); var s := JSON.stringify({"v": PROTO, "c": code, "r": 0 if host else 1, "i": _id, "to": _pid, "n": _n, "a": _ack, "q": q, "s": state, "t": now, "e": [_pt, now - _pat] if _pat else [], "b": _bye})
	if randf() < drop: return
	if lag > 0: _held.append([now + int(lag * 1000), s])
	else: _put(s)
func _put(s: String) -> void:
	match mode:
		"web": JavaScriptBridge.eval("window.sfNet.send(%s)" % JSON.stringify(s))
		"lan":
			if _to: _udp.put_packet(s.to_utf8_buffer())
		"relay":
			if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN: _ws.send_text(s)
func _recv() -> void:
	match mode:
		"web":
			var r: Variant = JSON.parse_string(str(JavaScriptBridge.eval("window.sfNet.poll()")))
			if not (r is Dictionary): return
			if r.get("err", ""): _fail(str(r.err)); return
			for x: Variant in r.get("m", []): _take(x)
		"lan":
			while _udp.get_available_packet_count() > 0:
				var b := _udp.get_packet(); var ip := _udp.get_packet_ip(); var po := _udp.get_packet_port()
				if b.size() < 6000 and _take(JSON.parse_string(b.get_string_from_utf8())) and host: _to = true; _udp.set_dest_address(ip, po)
				if ended: return
		"relay":
			_ws.poll(); var st := _ws.get_ready_state()
			while _ws.get_available_packet_count() > 0:
				_take(JSON.parse_string(_ws.get_packet().get_string_from_utf8()))
				if ended: return
			if st == WebSocketPeer.STATE_CLOSED: _fail({4001: "這個房間已經有兩個人了", 4004: "找不到這個房間，請確認房間碼"}.get(_ws.get_close_code(), "與中繼伺服器的連線中斷了"))
## 對方送來的一律當成不可信資料：格式不符就整包丟掉
func _take(p: Variant) -> bool:
	if not (p is Dictionary) or str(p.get("c", "")) != code or not (p.get("q") is Array) or not (p.get("s") is Array): return false
	for k in ["v", "r", "n", "a", "t"]:
		if not (p.get(k) is float): return false
	if int(p.r) == (0 if host else 1) or str(p.get("i", "")) == _id: return false
	if int(p.v) != PROTO: _fail("兩邊的遊戲版本不同，請都更新到最新版"); return false
	var i := str(p.get("i", "")).left(16); var to := str(p.get("to", ""))
	if to != "" and to != _id:
		if not host and _pid == "": _fail("這個房間已經有兩個人了")
		return false
	if _pid == "": _pid = i
	if i != _pid or int(p.n) <= _pn: return i == _pid
	_pn = int(p.n); _seen = _t; _pt = int(p.t); _pat = Time.get_ticks_msec(); var e: Variant = p.get("e")
	if e is Array and e.size() == 2 and e[0] is float and e[1] is float: var r := clampf((_pat - e[0] - e[1]) / 1000.0, 0, 3); rtt = r if rtt == 0 else lerpf(rtt, r, .08)
	while _out.size() and _out[0][0] <= int(p.a): _out.pop_front()
	inbox = p.s; in_t = _t
	for x: Variant in p.q:
		if not (x is Array) or x.size() != 3 or not (x[0] is float) or not (x[2] is String) or int(x[0]) != _ack + 1: continue
		_ack += 1; _part += x[2]
		if _part.length() > 60000: _fail("收到不正確的資料"); return false
		if int(x[1]) == 1:
			var m: Variant = JSON.parse_string(_part); _part = ""
			if m is Array and m.size() == 2 and m[0] is String: _event(m[0], m[1])
		if ended: return false
	if p.get("b") == true: _fail("對手離開了"); return false
	return true
func _event(k: String, d: Variant) -> void:
	match k:
		"hello":
			if d is Dictionary and not on: peer = d; on = true; joined.emit(d)
		_:
			if k.begins_with("l_"): got.emit(k, d)
			elif sink.is_valid(): sink.call(k, d)
			elif _early.size() < 200: _early.append([k, d])
func drain(to: Callable) -> void:
	sink = to; var l := _early; _early = []
	for e: Array in l: to.call(e[0], e[1])
## 距離收到最新狀態的秒數
func age() -> float: return _t - in_t
