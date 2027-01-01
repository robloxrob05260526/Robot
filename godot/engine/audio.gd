extends Node
## 音效與音樂：依播放頻率限流、依與鏡頭的距離衰減

const VAR := {"boom": ["boom0", "boom1", "boom2"], "bigboom": ["boom3", "boom4"], "clang": ["clang0", "clang1", "clang2"], "hit": ["hit0", "hit1", "hit2", "hit3"], "step": ["step0", "step1"]}
var _st := {}; var _last := {}; var _pool: Array[AudioStreamPlayer] = []; var _loops := {}; var _mus: AudioStreamPlayer; var _cur := ""; var ear := Vector3.ZERO; var _fade := 0.0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in 18: var a := AudioStreamPlayer.new(); add_child(a); _pool.append(a)
	_mus = AudioStreamPlayer.new(); add_child(_mus)


func _stream(n: String, loop := false) -> AudioStream:
	var k := n + ("*" if loop else "")
	if not _st.has(k):
		var p := "res://assets/sfx/%s.mp3" % n; var x: AudioStreamMP3 = load(p) if ResourceLoader.exists(p) else null
		if x and loop: x = x.duplicate(); x.loop = true
		_st[k] = x
	return _st[k]


func play(n: String, at: Variant = null, v := 1.0, rate := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -999)) < (70 if n in ["hit", "rifle1", "rifle2", "laser1", "clang", "missile", "step"] else 35): return
	_last[n] = now; var g: float = v * Sv.s.set.sfx
	if at is Vector3: g *= clampf(1.15 - ear.distance_to(at) / 170.0, .04, 1)
	if g < .02: return
	var s := _stream(VAR[n].pick_random() if VAR.has(n) else n)
	if not s: return
	for a in _pool:
		if not a.playing: a.stream = s; a.volume_db = linear_to_db(g * .8); a.pitch_scale = rate * randf_range(.95, 1.05); a.play(); return


## 持續音（推進器、風聲）；音量 0 會停止
func loop(n: String, v: float, rate := 1.0) -> void:
	var a: AudioStreamPlayer = _loops.get(n)
	if not a:
		if v <= 0: return
		a = AudioStreamPlayer.new(); a.stream = _stream(n, true); add_child(a); _loops[n] = a
	if v <= .001: a.stop(); return
	a.volume_db = linear_to_db(v * Sv.s.set.sfx * .7); a.pitch_scale = rate
	if not a.playing: a.play()
func quiet() -> void:
	for a: AudioStreamPlayer in _loops.values(): a.stop()


func music(n: String) -> void:
	if n == _cur: return
	_cur = n; _fade = 1.0
	if n == "": return
	var s: AudioStreamMP3 = load("res://assets/music/%s.mp3" % n); s.loop = true; _mus.stream = s; _mus.play()
func _process(dt: float) -> void:
	_fade = move_toward(_fade, 0, dt * 1.2); var g: float = Sv.s.set.music * .55 * (1 - _fade)
	if _cur == "" and _fade <= 0: _mus.stop()
	_mus.volume_db = linear_to_db(maxf(g if _cur != "" else Sv.s.set.music * .55 * _fade, .0001))
