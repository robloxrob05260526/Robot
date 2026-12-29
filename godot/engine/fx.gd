class_name Fx extends Node3D
## 特效系統：GPU 粒子、曳光彈、光束、衝擊波、刀光、預警圈、焦痕、破片與閃光燈

## 粒子種類：0–4 為模擬序列圖，8 以上為粒子圖；BOOM 會隨機挑一種爆炸
enum { BOOM = -1, HD = 0, EXA = 1, EXB = 2, FLAME = 3, FIRE = 4, SMOKE = 8, WISP = 16, MUZ = 24, ARC = 29, BURST = 47, STAR = 50, FLARE = 57, DIRT = 59, RING = 68, GLOW = 70, SPARK = 71 }
const VARY := {SMOKE: 8, WISP: 8, MUZ: 5, ARC: 4, BURST: 3, STAR: 4, DIRT: 3, RING: 2}
const N := 2200; const CH := 260; const MAX_BURN := 14
static var _jm: Mesh; static var _jmat: ShaderMaterial
var mm := MultiMesh.new(); var pm := ShaderMaterial.new(); var i := 0; var cm := MultiMesh.new(); var chm := ShaderMaterial.new(); var ci := 0; var now := 0.0; var dens := 1.0
var _pool := {}; var _live: Array = []; var _lights: Array = []; var sh := {}; var trace := {}; var dust_col := Color(.6, .55, .48)


static func jet_mesh() -> Mesh:
	if not _jm: var q := QuadMesh.new(); q.custom_aabb = AABB(Vector3(-1, -3, -1), Vector3(2, 4, 2)); _jm = q
	return _jm
static func jet_mat() -> ShaderMaterial:
	if not _jmat: _jmat = ShaderMaterial.new(); _jmat.shader = preload("res://shaders/jet.gdshader"); _jmat.set_shader_parameter("ex", load("res://assets/tex/fx_ex.webp"))
	return _jmat


func _init(q := 1) -> void:
	dens = [.5, .85, 1.0][q]; var quad := QuadMesh.new(); pm.shader = preload("res://shaders/fx.gdshader"); pm.set_shader_parameter("hd", load("res://assets/tex/fx_hd.webp")); pm.set_shader_parameter("ex", load("res://assets/tex/fx_ex.webp")); pm.set_shader_parameter("sp", load("res://assets/tex/fx_sp.webp")); pm.render_priority = 2
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = quad; mm.instance_count = N; _mmi(mm, pm)
	chm.shader = preload("res://shaders/chunk.gdshader"); cm.transform_format = MultiMesh.TRANSFORM_3D; cm.use_colors = true; cm.use_custom_data = true; cm.mesh = BoxMesh.new(); cm.instance_count = CH; _mmi(cm, chm)
	for x in 4: var l := OmniLight3D.new(); l.omni_attenuation = 1.4; l.visible = false; add_child(l); _lights.append({"l": l, "t": 0.0, "life": 1.0, "e": 0.0})
	for x in ["beam", "wave", "slash", "tele", "scorch"]: sh[x] = load("res://shaders/%s.gdshader" % x)
	for k in ["bullet", "beam", "orb", "missile"]:  # 每類彈體一個 MultiMesh，由戰鬥每幀寫入
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; var mat: Material
		if k == "missile": var c := CylinderMesh.new(); c.top_radius = .16; c.bottom_radius = .2; c.height = 1.9; c.radial_segments = 8; c.rings = 1; m.mesh = c; var sm := StandardMaterial3D.new(); sm.vertex_color_use_as_albedo = true; sm.metallic = .4; sm.roughness = .5; mat = sm
		else: m.mesh = QuadMesh.new(); var tm := ShaderMaterial.new(); tm.shader = preload("res://shaders/trace.gdshader"); tm.set_shader_parameter("arc", load("res://assets/tex/fx_arc.webp")); tm.set_shader_parameter("energy", 0.0 if k == "bullet" else 1.0); tm.set_shader_parameter("orb", 1.0 if k == "orb" else 0.0); tm.render_priority = 1; mat = tm
		m.instance_count = 420 if k == "bullet" else 90; m.visible_instance_count = 0; _mmi(m, mat); trace[k] = m


func _mmi(m: MultiMesh, mat: Material) -> void:
	var x := MultiMeshInstance3D.new(); x.multimesh = m; x.material_override = mat; x.custom_aabb = AABB(Vector3(-900, -200, -900), Vector3(1800, 800, 1800)); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(x)


## 發射一顆粒子。stretch > 0 沿速度拉長；< 0 以底部為原點、圖片上端朝速度方向，長寬比為其絕對值。late 為延後出現的秒數
var late := 0.0
func p(pos: Vector3, vel: Vector3, s0: float, s1: float, life: float, col: Color, kind := GLOW, add := true, stretch := 0.0, drag := 0.0, grav := 0.0, a := 1.0) -> void:
	if kind == BOOM: kind = randi() % 3; s0 *= 1.5; s1 *= 1.45
	elif VARY.has(kind): kind += randi() % int(VARY[kind])
	mm.set_instance_transform(i, Transform3D(Basis(vel, Vector3(now + late, life, drag), Vector3(s0, s1, grav)), pos)); mm.set_instance_color(i, Color(col.r, col.g, col.b, a)); mm.set_instance_custom_data(i, Color(kind, 1.0 if add else 0.0, stretch, randf() * TAU)); i = (i + 1) % N


func chunk(pos: Vector3, vel: Vector3, s: Vector3, life: float, col: Color, hot := 0.0, floor_ := 0.0) -> void:
	cm.set_instance_transform(ci, Transform3D(Basis(vel, Vector3(now, life, floor_), s), pos)); cm.set_instance_color(ci, Color(col.r, col.g, col.b, hot)); cm.set_instance_custom_data(ci, Color(randf() - .5, randf() - .5, randf() - .5, randf_range(4, 14))); ci = (ci + 1) % CH


static func rnd(k := 1.0) -> Vector3: return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * k
static func dirr() -> Vector3: return rnd().normalized()
## 識別色轉成真實發光色：火藥為橙黃、能量為淡藍白，避免霓虹感
static func tone(c: Color) -> Color:
	if c.s < .12: return Color(1.0, .9, .78)
	return Color(1.0, .56, .22) if c.h < .17 or c.h > .92 else Color(.62, .78, 1.0)
func n(x: float) -> int: return maxi(1, int(x * dens))


func light(pos: Vector3, col: Color, e: float, r: float, life: float) -> void:
	var b: Dictionary = _lights[0]
	for l: Dictionary in _lights:
		if l.t <= 0: b = l; break
		if l.t < b.t: b = l
	b.t = life; b.life = life; b.e = e; b.l.position = pos; b.l.light_color = col; b.l.omni_range = r; b.l.visible = true


func sparks(at: Vector3, c: int, col := Color(1, .75, .4), sp := 22.0, dir := Vector3.ZERO) -> void:
	for q in n(c): p(at, (dirr() + dir).normalized() * randf_range(.3, 1) * sp, randf_range(.12, .26), .05, randf_range(.2, .55), col * 4.0, SPARK, true, .55, 1.6, 26)
func smoke(at: Vector3, v: Vector3, s0: float, s1: float, life: float, col: Color, a := .35) -> void: p(at, v, s0 * 1.15, s1 * 1.25, life, col, WISP, false, 0, 1.6, -1.0, minf(1, a * 1.5))
func dust(at: Vector3, c: int, s := 1.0, sp := 9.0) -> void:
	for q in n(c): var a := randf() * TAU; p(at + Vector3(cos(a), .3, sin(a)) * s, Vector3(cos(a) * sp, randf_range(.6, 2.6) * s, sin(a) * sp) * randf_range(.4, 1.1), 2.0 * s, randf_range(4.5, 8.5) * s, randf_range(.7, 1.5), dust_col, WISP if q % 3 else SMOKE, false, 0, 2.6, 0, .5)
func dirt(at: Vector3, s := 1.0) -> void:
	for q in n(2): p(at + Vector3(0, s * 1.5, 0), Vector3(randf_range(-3, 3), randf_range(12, 20), randf_range(-3, 3)) * sqrt(s), s * 3, s * 9, randf_range(.7, 1.0), dust_col * .55, DIRT, false, 0, 1.2, 24, .9)
	p(at, Vector3(0, 13 * s, 0), s * 3.5, s * 9, 1.1, dust_col * .85, SMOKE, false, 0, 2.4, 4, .7)


## 爆炸：閃光、高解析火球、延遲的次爆、拖煙破片、貼地塵浪、餘燼與殘煙
func explode(at: Vector3, s := 1.0, col := Color(1, .6, .3)) -> void:
	var big := s >= 1.15; var W := Color(.95, .93, .9); var low := at.y < 4.5 * s
	p(at, Vector3.ZERO, 7 * s, 15 * s, .1, Color(1, .72, .4) * 3, BURST); p(at, Vector3.ZERO, 15 * s, 8 * s, .16, Color(1, .62, .3) * 1.8, GLOW)
	if big: p(at, Vector3.ZERO, 24 * s, 34 * s, .13, Color(1, .82, .6) * 3, FLARE)
	p(at + Vector3(0, s, 0), Vector3(0, 3.5, 0), 11.5 * s, 16.5 * s, 1.15 + s * .38, W, HD if big or randf() < .3 else EXA + randi() % 2, false, 0, 1)
	for q in n(1.2 + s * 1.6):
		late = randf_range(.03, .3) * minf(1.4, s); var o := rnd(3.4 * s); o.y = absf(o.y) if low else o.y; p(at + o, o * 1.6 + Vector3(0, 2, 0), 5.5 * s, 10 * s, randf_range(.75, 1.3) + s * .15, W, EXA + randi() % 2, false, 0, 2)
	late = 0
	for q in n(1.5 * s): late = randf_range(.15, .5); p(at + rnd(2.4 * s) + Vector3(0, 2 * s, 0), Vector3(randf_range(-1, 1), randf_range(3, 7), randf_range(-1, 1)) * sqrt(s), 6 * s, 15 * s, randf_range(1.8, 3.2), Color(.2, .19, .18), WISP, false, 0, .9, -.6, .6)
	late = 0; sparks(at, int(12 * s), Color(1, .62, .26), 40 * sqrt(s)); embers(at, int(5 * s), s); light(at + Vector3(0, 1, 0), Color(1, .66, .34), 9 * s, 30 * s, .4)
	if s > .75: streamers(at, int(1 + s * 2.2), s)
	if low:
		scorch(at.x, at.z, 7 * s); dirt(Vector3(at.x, 0, at.z), s * .9); var g := Vector3(at.x, .4, at.z)
		for q in n(5 * s + 1): var a := randf() * TAU; var d := Vector3(cos(a), .05, sin(a)); p(g + d * 2 * s, d * randf_range(20, 32) * sqrt(s), 3 * s, 8.5 * s, randf_range(.7, 1.4), dust_col * .95, SMOKE, false, 0, 2.7, 0, .55)
## 帶火星與煙尾的破片：軌跡先算好，煙團依時間延遲出現
func streamers(at: Vector3, c: int, s: float) -> void:
	for q in n(c):
		var v := dirr() * randf_range(16, 30) * sqrt(s); v.y = absf(v.y) * .9 + 9; chunk(at, v, Vector3(.35, .25, .5) * sqrt(s), 1.6, Color(.1, .09, .08), 1.5); var m := n(7)
		for x in m: late = x * .62 / m; var u := late; p(at + v * u + Vector3(0, -15.0 * u * u, 0), v * .06, (1.5 - .1 * x) * sqrt(s), 3.4 * sqrt(s), .5 + .45 * (1 - float(x) / m), Color(.24, .22, .21), WISP, false, 0, 1, 0, .8); p(at + v * u + Vector3(0, -15.0 * u * u, 0), v * .3, 1.6 * sqrt(s), .3, .16, Color(1, .55, .2) * 3, GLOW)
	late = 0
func embers(at: Vector3, c: int, s := 1.0) -> void:
	for q in n(c): var v := dirr() * randf_range(5, 15) * sqrt(s); v.y = absf(v.y) + 4; p(at + rnd(s), v, randf_range(.16, .3), .05, randf_range(.9, 2.0), Color(1, .5, .16) * 3.4, SPARK, true, .35, 1.5, 4)
## 持續燃燒的火焰與黑煙
var _burns := []
func burn(at: Vector3, s: float, life: float) -> void:
	if _burns.size() >= MAX_BURN * dens: _burns.pop_front()
	_burns.append({"p": at, "s": s, "t": life, "f": 0.0, "k": 0.0})
func _burn_tick(dt: float) -> void:
	for x in range(_burns.size() - 1, -1, -1):
		var b: Dictionary = _burns[x]; b.t -= dt; b.f -= dt; b.k -= dt; var s: float = b.s
		if b.t <= 0: _burns.remove_at(x); continue
		if b.f <= 0: b.f = .2 / dens; var o := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * s * .45; p(b.p + o, Vector3(randf_range(-.25, .25), 1, randf_range(-.25, .25)) * .5, s * randf_range(1.7, 2.8), s * 2.0, randf_range(.9, 1.4), Color(1, .9, .8), FLAME, false, -1.9)
		if b.k <= 0: b.k = .3 / dens; p(b.p + Vector3(0, s * 2.2, 0), Vector3(randf_range(.5, 2.5), randf_range(5, 8), randf_range(-.6, .6)), s * 1.4, s * 5.5, randf_range(2, 3), Color(.12, .115, .11), WISP, false, 0, .35, 0, .7); embers(b.p, 1, .4)
func wreck(at: Vector3, c: int, s := 1.0, col := Color(.2, .2, .2)) -> void:
	for q in n(c): var v := dirr() * randf_range(10, 30) * sqrt(s); v.y = absf(v.y) + 8; chunk(at + rnd(s), v, Vector3(randf_range(.2, .9), randf_range(.1, .5), randf_range(.2, 1.1)) * s, randf_range(2.2, 4), col * randf_range(.6, 1.4), 1.0)
func muzzle(at: Vector3, d: Vector3, col: Color, s := 1.0) -> void:
	var c := tone(col); var en := c.b > c.r
	p(at, d, 2.1 * s, 3.0 * s, .075, c * 5, MUZ, true, -1.9); p(at + d * s * .4, d * 3, 3.6 * s, 2.0 * s, .06, c * 3, GLOW); light(at, c, 3.2 * s, 16 * s, .07)
	if s > 1.4: p(at + d * s, Vector3.ZERO, 5 * s, 7.5 * s, .07, c * 3.4, BURST); p(at + d, d * 14, 2.2 * s, 4.5 * s, .5, Color(.95, .93, .9), EXB, false, 0, 3, 0, .9)
	if en: p(at + d * s * .5, Vector3.ZERO, 2.4 * s, 3.8 * s, .1, c * 3, ARC)
	else: sparks(at, int(1 + s * 2), c, 26 * sqrt(s), d * 2.4)
	if s > .8 or randf() < .45: p(at + d, d * 11 * s, .9 * s, 3.6 * s, .7, Color(.62, .6, .57), WISP, false, 0, 3.2, -1, .5)
func hit(at: Vector3, col: Color, s := 1.0) -> void:
	var c := tone(col); var en := c.b > c.r; p(at, Vector3.ZERO, 2.4 * s, 4.4 * s, .09, c * 4, BURST); p(at, Vector3.ZERO, 3.0 * s, 1.0 * s, .1, c * 2.6, GLOW); sparks(at, int(4 + s * 4), c, 24 * sqrt(s))
	if en: p(at, Vector3.ZERO, 2.6 * s, 4.2 * s, .14, c * 3, ARC)
	p(at, dirr() * 3 + Vector3(0, 1.5, 0), .9 * s, 3.2 * s, .6, Color(.32, .3, .29), WISP, false, 0, 1.5, -1, .55)
	if randf() < .35 * s: chunk(at, dirr() * 14 + Vector3(0, 9, 0), Vector3(.24, .1, .3) * s, 1.4, Color(.25, .25, .25), .9)


func _grab(k: String, mesh: Callable) -> Dictionary:
	var l: Array = _pool.get_or_add(k, [])
	if l.size(): var o: Dictionary = l.pop_back(); o.m.visible = true; return o
	var m := MeshInstance3D.new(); m.mesh = mesh.call(); var mt := ShaderMaterial.new(); mt.shader = sh[k]; mt.set_shader_parameter("arc", load("res://assets/tex/fx_arc.webp")); mt.set_shader_parameter("sp", load("res://assets/tex/fx_sp.webp")); m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); return {"m": m, "mt": mt, "k": k}
func _on(o: Dictionary, life: float) -> void: o.t = 0.0; o.life = life; _live.append(o)
static func _plane() -> Mesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q


func beam(a: Vector3, b: Vector3, col: Color, w := .5, life := .15) -> void: _ribbon(a, b, tone(col), w * 2.4, life, -1.0)
## 閃電：row 0–2 為三種電弧貼圖
func arc(a: Vector3, b: Vector3, col: Color, w: float, life: float, row := -1) -> void: _ribbon(a, b, col, w, life, float(row if row >= 0 else 1 + randi() % 2))
func _ribbon(a: Vector3, b: Vector3, col: Color, w: float, life: float, row: float) -> void:
	var o := _grab("beam", func() -> Mesh: return QuadMesh.new()); var d := b - a; var L := maxf(d.length(), .01); var m: ShaderMaterial = o.mt
	o.m.global_transform = Transform3D(Basis(Rig.arc(Vector3.UP, d)) * Basis.from_scale(Vector3(1, L, 1)), (a + b) / 2); o.m.extra_cull_margin = L + w
	m.set_shader_parameter("col", col); m.set_shader_parameter("len", L); m.set_shader_parameter("wid", w); m.set_shader_parameter("row", row); m.set_shader_parameter("seed", randf() * 9); m.set_shader_parameter("k", 1.0); _on(o, life)
func sight(a: Vector3, b: Vector3, k: float) -> void: _ribbon(a, b, Color(1, .15, .08), .14 + k * .18, .034, -1.0)
func wave(at: Vector3, r: float, life: float, col := Color(-1, 0, 0), a := .9) -> void:
	var o := _grab("wave", _plane); o.m.position = at + Vector3(0, .25, 0); o.r = r; o.mt.set_shader_parameter("col", dust_col * 1.1 if col.r < 0 else col); o.mt.set_shader_parameter("a", a); o.m.scale = Vector3.ONE * .1; _on(o, life)
func slash(at: Vector3, yaw: float, roll: float, r: float, col: Color, life := .24) -> void:
	var o := _grab("slash", _plane); o.m.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis.from_scale(Vector3.ONE * r), at); o.mt.set_shader_parameter("col", tone(col)); _on(o, life)
func telegraph(x: float, z: float, r: float, life: float, y := .12) -> void: var o := _grab("tele", _plane); o.m.position = Vector3(x, y, z); o.m.scale = Vector3.ONE * r; _on(o, life)
func scorch(x: float, z: float, r: float) -> void: var o := _grab("scorch", _plane); o.m.position = Vector3(x, randf_range(.05, .1), z); o.m.scale = Vector3.ONE * r; _on(o, 22)


## 每種特效各畫一次：著色器編譯與貼圖上傳都在載入畫面後面完成；燈也要亮著，受光材質才會連打光版本一起編好
func warm(cam: Camera3D) -> void:
	var o := cam.global_transform * Vector3(0, 0, -30); var x := cam.global_basis.x
	for k in [HD, EXA, EXB, FLAME, FIRE, SMOKE, WISP, MUZ, ARC, BURST, STAR, FLARE, DIRT, RING, GLOW, SPARK]: p(o + rnd(3), Vector3.ZERO, 1, 1, 1, Color.WHITE, k, k > 8)
	chunk(o, Vector3.ZERO, Vector3.ONE, 1, Color.GRAY, 1.0, -99)
	for i in 14: beam(o, o + x * 4, Color.WHITE); scorch(o.x, o.z, 2)
	for i in 6: telegraph(o.x, o.z, 2, .2); slash(o, 0, 0, 2, Color.WHITE)
	for i in 3: wave(o, 3, .2)
	for l: Dictionary in _lights: light(o + Vector3(0, 3, 0), Color.WHITE, .5, 40, 1)
	for k: String in trace: trace[k].visible_instance_count = 1; trace[k].set_instance_transform(0, Transform3D(Basis(), o)); trace[k].set_instance_color(0, Color.WHITE)
	pm.set_shader_parameter("now", now + .3); chm.set_shader_parameter("now", now + .3)
func cool() -> void:
	for l: Dictionary in _lights: l.t = 0.0; l.l.visible = false
	for o: Dictionary in _live: o.m.visible = false; _pool[o.k].append(o)
	_live.clear(); now += 5
	for k: String in trace: trace[k].visible_instance_count = 0
func update(dt: float) -> void:
	_burn_tick(dt); now += dt; pm.set_shader_parameter("now", now); chm.set_shader_parameter("now", now)
	for q in range(_live.size() - 1, -1, -1):
		var o: Dictionary = _live[q]; o.t += dt; var k: float = o.t / o.life
		if k >= 1: o.m.visible = false; _pool[o.k].append(o); _live[q] = _live[-1]; _live.pop_back(); continue
		match o.k:
			"beam": o.mt.set_shader_parameter("k", 1.0 - k); o.mt.set_shader_parameter("now", now)
			"wave": var e := 1.0 - pow(1.0 - k, 2.0); o.m.scale = Vector3.ONE * maxf(.1, o.r * e); o.mt.set_shader_parameter("k", k)
			"scorch": o.mt.set_shader_parameter("heat", exp(-o.t * 2.2)); o.mt.set_shader_parameter("fade", smoothstep(1.0, .75, k))
			_: o.mt.set_shader_parameter("k", k)
	for l: Dictionary in _lights:
		if l.t > 0:
			l.t -= dt; l.l.light_energy = l.e * maxf(0, l.t / l.life)
			if l.t <= 0: l.l.visible = false
