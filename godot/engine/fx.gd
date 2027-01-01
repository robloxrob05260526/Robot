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
	for x in (4 if q < 2 else 7): var l := OmniLight3D.new(); l.omni_attenuation = 1.4; l.visible = false; add_child(l); _lights.append({"l": l, "t": 0.0, "life": 1.0, "e": 0.0})
	for x in ["beam", "wave", "slash", "tele", "scorch", "cone"]: sh[x] = load("res://shaders/%s.gdshader" % x)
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


func chunk(pos: Vector3, vel: Vector3, s: Vector3, life: float, col: Color, hot := 0.0, floor_ := 1e9) -> void:
	if floor_ > 1e8: floor_ = gnd(pos.x + vel.x * .7, pos.z + vel.z * .7)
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
	var big := s >= 1.15; var W := Color(.95, .93, .9); var g0 := gnd(at.x, at.z); var low := at.y - g0 < 4.5 * s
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
		scorch(at.x, at.z, 7 * s); dirt(Vector3(at.x, g0, at.z), s * .9); var g := Vector3(at.x, g0 + .4, at.z)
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
	var c := tone(col); var en := c.b > c.r; var sd := d.cross(Vector3.UP).normalized()
	p(at, d, 2.3 * s, 3.6 * s, .08, c * 5.5, MUZ, true, -2.1); p(at + d * s * .4, d * 3, 4.4 * s, 2.0 * s, .07, c * 3, GLOW); p(at + d * s * .3, Vector3.ZERO, 2.4 * s, 3.4 * s, .06, c * 4, STAR); light(at, c, 4.2 * s, 19 * s, .08)
	if not en:  # 制退器兩側噴火
		for q: float in [-1.0, 1.0]: p(at - d * s * .2, (sd * q + d * .35 + Vector3(0, .15, 0)).normalized(), 1.2 * s, 1.9 * s, .07, c * 4.5, MUZ, true, -1.7)
	if s > 1.4: p(at + d * s, Vector3.ZERO, 5.5 * s, 9 * s, .08, c * 3.6, BURST); p(at + d, d * 16, 2.4 * s, 5.5 * s, .55, Color(.95, .93, .9), EXB, false, 0, 3, 0, .9); cone(at + d * 2 * s, d, 3.4 * s, .26); _backwash(at, d, s)
	if en: p(at + d * s * .5, Vector3.ZERO, 2.6 * s, 4.4 * s, .11, c * 3.2, ARC)
	else: sparks(at, int(2 + s * 3), c, 30 * sqrt(s), d * 2.4)
	if s > .8 or randf() < .45: p(at + d, d * 13 * s + Vector3(0, 1, 0), .9 * s, 4.2 * s, .8, Color(.62, .6, .57), WISP, false, 0, 3.2, -1, .55)
## 重砲開火時把腳邊的塵土整圈吹開
func _backwash(at: Vector3, d: Vector3, s: float) -> void:
	var g := gnd(at.x, at.z)
	if at.y - g > 14: return
	for q in n(7 * s): var a := randf() * TAU; var o := Vector3(cos(a), 0, sin(a)); p(Vector3(at.x, g + .5, at.z) + o * 2 + d * 2, o * randf_range(12, 22) + d * 8, 2.2, randf_range(5, 8), randf_range(.6, 1.1), dust_col, WISP if q % 2 else SMOKE, false, 0, 3, 0, .5)
## 命中：d 為彈體來向，火花往回噴、裝甲碎片往旁邊飛
func hit(at: Vector3, col: Color, s := 1.0, d := Vector3.ZERO) -> void:
	var c := tone(col); var en := c.b > c.r; var b := -d * 1.5 + Vector3(0, .5, 0); p(at, Vector3.ZERO, 2.8 * s, 5.2 * s, .09, c * 4.5, BURST); p(at, Vector3.ZERO, 3.6 * s, 1.0 * s, .11, c * 2.8, GLOW); sparks(at, int(5 + s * 6), c, 30 * sqrt(s), b)
	if en: p(at, Vector3.ZERO, 3.0 * s, 5.0 * s, .15, c * 3.2, ARC)
	p(at, dirr() * 3 + Vector3(0, 1.5, 0), .9 * s, 3.4 * s, .6, Color(.32, .3, .29), WISP, false, 0, 1.5, -1, .55)
	if s > 1.4: p(at, Vector3.ZERO, 7 * s, 2 * s, .1, c * 4, STAR); chips(at, int(2 + s * 2), b, s)
	elif randf() < .5 * s: chips(at, 1, b, s)
## 剝落的裝甲片：帶著餘熱翻滾落地
func chips(at: Vector3, c: int, d: Vector3, s := 1.0, col := Color(.27, .265, .26)) -> void:
	for q in n(c): var v := (dirr() + d).normalized() * randf_range(8, 22) * sqrt(s); v.y = absf(v.y) * .8 + 6; var z := randf_range(.6, 1.5) * s; chunk(at + rnd(.5), v, Vector3(.42 * z, .07 * z, .3 * z), randf_range(1.3, 2.6), col * randf_range(.6, 1.5), 1.1)
## 刀斬命中：貫穿目標的亮痕、沿刀路噴出的火花瀑布與熔渣
func cut(at: Vector3, d: Vector3, col: Color, s := 1.0) -> void:
	var c := tone(col); p(at, d * 60, .55 * s, .1, .16, Color.WHITE * 6, SPARK, true, 2.6 * s); p(at, d * 60, 1.5 * s, .2, .2, c * 4, SPARK, true, 2.0 * s); p(at, Vector3.ZERO, 9 * s, 3 * s, .13, c * 4.5, STAR); p(at, Vector3.ZERO, 4 * s, 10 * s, .12, c * 3.4, BURST); light(at, c, 9 * s, 30, .2)
	sparks(at, int(22 * s), Color(1, .72, .36), 46, d * 1.7 + Vector3(0, .3, 0)); sparks(at, int(9 * s), Color(1, .85, .6), 26); chips(at, int(5 * s), d * 1.4, 1.3 * s); embers(at, int(5 * s), s); cone(at, d, 7 * s, .28)
	for q in n(4 * s): p(at + rnd(1), d * randf_range(8, 22) + Vector3(0, 3, 0), 2, 6 * s, randf_range(.4, .8), Color(.34, .32, .3), WISP, false, 0, 2.4, -1, .6)


func _grab(k: String, mesh: Callable) -> Dictionary:
	var l: Array = _pool.get_or_add(k, [])
	if l.size(): var o: Dictionary = l.pop_back(); o.m.visible = true; return o
	var m := MeshInstance3D.new(); m.mesh = mesh.call(); var mt := ShaderMaterial.new(); mt.shader = sh[k]; mt.set_shader_parameter("arc", load("res://assets/tex/fx_arc.webp")); mt.set_shader_parameter("sp", load("res://assets/tex/fx_sp.webp")); m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.extra_cull_margin = 30; add_child(m); _rel(mt); return {"m": m, "mt": mt, "k": k}
func _on(o: Dictionary, life: float) -> void: o.t = 0.0; o.life = life; _live.append(o)
static var _pl: PlaneMesh
static func _plane() -> Mesh:
	if not _pl: _pl = PlaneMesh.new(); _pl.size = Vector2(2, 2); _pl.subdivide_width = 13; _pl.subdivide_depth = 13
	return _pl
var _hm: Texture2D
## 接上戰場高度圖：貼地特效會順著地形起伏
func relief(ar: Arena) -> void:
	ground = ar.hy
	if ar.theme != "orbit": _hm = ar.htex; _rel(pm)
func _rel(mt: ShaderMaterial) -> void:
	if _hm: mt.set_shader_parameter("hmap", _hm); mt.set_shader_parameter("relief", 1.0)


func beam(a: Vector3, b: Vector3, col: Color, w := .5, life := .15) -> void: _ribbon(a, b, tone(col), w * 2.4, life, -1.0)
## 閃電：row 0–2 為三種電弧貼圖
func arc(a: Vector3, b: Vector3, col: Color, w: float, life: float, row := -1) -> void: _ribbon(a, b, col, w, life, float(row if row >= 0 else 1 + randi() % 2))
func _ribbon(a: Vector3, b: Vector3, col: Color, w: float, life: float, row: float) -> void:
	var o := _grab("beam", func() -> Mesh: return QuadMesh.new()); var d := b - a; var L := maxf(d.length(), .01); var m: ShaderMaterial = o.mt
	o.m.global_transform = Transform3D(Basis(Rig.arc(Vector3.UP, d)) * Basis.from_scale(Vector3(1, L, 1)), (a + b) / 2); o.m.extra_cull_margin = L + w
	m.set_shader_parameter("col", col); m.set_shader_parameter("len", L); m.set_shader_parameter("wid", w); m.set_shader_parameter("row", row); m.set_shader_parameter("seed", randf() * 9); m.set_shader_parameter("k", 1.0); _on(o, life)
func sight(a: Vector3, b: Vector3, k: float) -> void: _ribbon(a, b, Color(1, .15, .08), .14 + k * .18, .034, -1.0)
func wave(at: Vector3, r: float, life: float, col := Color(-1, 0, 0), a := .9) -> void:
	var o := _grab("wave", _plane); o.m.position = Vector3(at.x, maxf(0, at.y - gnd(at.x, at.z)) + .25, at.z); o.r = r; o.mt.set_shader_parameter("col", dust_col * 1.1 if col.r < 0 else col); o.mt.set_shader_parameter("a", a); o.m.scale = Vector3.ONE * .1; _on(o, life)
func slash(at: Vector3, yaw: float, roll: float, r: float, col: Color, life := .24) -> void:
	var o := _grab("slash", _plane); o.m.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis.from_scale(Vector3.ONE * r), at); o.mt.set_shader_parameter("col", tone(col)); _on(o, life)
func telegraph(x: float, z: float, r: float, life: float, y := .12) -> void: var o := _grab("tele", _plane); o.m.position = Vector3(x, y, z); o.m.scale = Vector3.ONE * r; _on(o, life)
func scorch(x: float, z: float, r: float) -> void: var o := _grab("scorch", _plane); o.m.position = Vector3(x, randf_range(.05, .12), z); o.m.scale = Vector3.ONE * r; _on(o, 22)


# ── 軌跡、音爆、殘影、實體殘骸 ──
var _trails := []
## 借一條軌跡；閒置超過一秒的會被回收再利用
func trail(mode: int, col: Color, w: float, gap := .02) -> Trail:
	for t: Trail in _trails:
		if not t.used and t.a.is_empty(): t.used = true; return t.set_look(mode, col, w, gap)
	if _trails.size() >= 44: return null
	var t := Trail.new(self); t.used = true; _trails.append(t); return t.set_look(mode, col, w, gap)
static func _cone_mesh() -> Mesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array(); var nn := PackedVector3Array()
	for i in 29:
		for y in 4:
			u.append(Vector2(i / 28.0, y / 3.0)); v.append(Vector3(sin(i / 28.0 * TAU), y / 3.0 * .55, cos(i / 28.0 * TAU))); nn.append(Vector3.UP)
			if i and y: var q := i * 4 + y; ix.append_array([q - 5, q - 4, q - 1, q - 4, q, q - 1])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = nn; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m
## 音爆雲：d 為前進方向，氣錐往後張開
func cone(at: Vector3, d: Vector3, r: float, life := .35) -> void: var o := _grab("cone", _cone_mesh); o.m.global_transform = Transform3D(Basis(Rig.arc(Vector3.UP, -d)), at); o.r = r; o.m.scale = Vector3.ONE * .1; _on(o, life)
var _gm := []; var _gl := []
## 機體殘影：複製當下姿勢的輪廓。只給玩家用，流暢畫質不畫
func ghost(rig: Node3D, col := Color(1, .55, .25), life := .3) -> void:
	if dens < .6: return
	var mt: ShaderMaterial
	if _gm.size(): mt = _gm.pop_back()
	else: mt = ShaderMaterial.new(); mt.shader = preload("res://shaders/ghost.gdshader")
	mt.set_shader_parameter("col", col); mt.set_shader_parameter("k", 0.0); var l := []
	for m: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.mesh is QuadMesh or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var g: MeshInstance3D = _pool.get_or_add("ghost", []).pop_back() if _pool.get_or_add("ghost", []).size() else null
		if not g: g = MeshInstance3D.new(); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g)
		g.mesh = m.mesh; g.material_override = mt; g.global_transform = m.global_transform; g.visible = true; l.append(g)
	_gl.append({"mt": mt, "l": l, "t": 0.0, "life": life})
## 被打斷的部件：真的模型飛出去、翻滾、落地彈跳、冒煙，過幾秒才消失
var _deb := []
func debris(mesh: Mesh, mat: Material, xf: Transform3D, vel: Vector3, life := 7.0, smoke_ := true) -> void:
	if _deb.size() >= int(26 * dens): _deb[0].m.queue_free(); _deb.pop_front()
	var c := mesh.get_aabb().get_center(); var h := Node3D.new(); add_child(h); h.global_transform = xf.translated_local(c); var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = -c; h.add_child(m); var sz := mesh.get_aabb().size
	_deb.append({"m": h, "v": vel, "w": dirr() * randf_range(3, 9), "t": 0.0, "life": life, "r": minf(sz.x, minf(sz.y, sz.z)) * .5 * xf.basis.get_scale().x, "s": smoke_, "f": 0.0, "b": 0})
func _deb_tick(dt: float) -> void:
	for i in range(_deb.size() - 1, -1, -1):
		var d: Dictionary = _deb[i]; var m: Node3D = d.m; d.t += dt; d.f -= dt
		if d.t >= d.life: m.queue_free(); _deb.remove_at(i); continue
		if d.b < 3:
			d.v.y -= 38 * dt; m.position += d.v * dt
			if d.w.length() > .01: m.rotate((d.w as Vector3).normalized(), d.w.length() * dt)
			var g: float = gnd(m.position.x, m.position.z) + d.r
			if m.position.y < g:
				m.position.y = g; d.b += 1; var im: float = absf(d.v.y)
				if im > 9: dust(m.position, 3, .8, 6); sparks(m.position, 4, Color(1, .7, .35), 16, Vector3.UP); Au.play("clang", m.position, .4, .7)
				d.v = Vector3(d.v.x * .55, im * .32, d.v.z * .55); d.w *= .5
		if d.life - d.t < 1: m.position.y -= dt * 1.6
		if d.s and d.f <= 0 and d.t < 4: d.f = .07 / dens if d.b < 1 else .3 / dens; smoke(m.position, Vector3(0, 2, 0), .7, 2.6, 1.0, Color(.16, .15, .145), .4); if d.b < 1: p(m.position, d.v * .2, 1.5, .5, .2, Color(1, .52, .2) * 3, GLOW)
var ground := Callable()
## 地面高度；沒有戰場時為 0
func gnd(x: float, z: float) -> float: return ground.call(x, z) if ground.is_valid() else 0.0


## 每種特效各畫一次：著色器編譯與貼圖上傳都在載入畫面後面完成；燈也要亮著，受光材質才會連打光版本一起編好
func warm(cam: Camera3D) -> void:
	var o := cam.global_transform * Vector3(0, 0, -30); var x := cam.global_basis.x
	for k in [HD, EXA, EXB, FLAME, FIRE, SMOKE, WISP, MUZ, ARC, BURST, STAR, FLARE, DIRT, RING, GLOW, SPARK]: p(o + rnd(3), Vector3.ZERO, 1, 1, 1, Color.WHITE, k, k > 8)
	chunk(o, Vector3.ZERO, Vector3.ONE, 1, Color.GRAY, 1.0, -99)
	for i in 14: beam(o, o + x * 4, Color.WHITE); scorch(o.x, o.z, 2)
	for i in 6: telegraph(o.x, o.z, 2, .2); slash(o, 0, 0, 2, Color.WHITE)
	for i in 3: wave(o, 3, .2); cone(o, x, 2)
	var tl := [trail(0, Color.WHITE, .2), trail(1, Color.WHITE, .2), trail(2, Color.WHITE, .2)]
	for t: Trail in tl: t.add(o, o + x); t.add(o + x * 3, o + x * 3 + Vector3.UP); t.tick(.02); t.used = false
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
			"cone": o.m.scale = Vector3.ONE * maxf(.1, o.r * (1.0 - pow(1.0 - k, 2.4))); o.mt.set_shader_parameter("k", k)
			"scorch": o.mt.set_shader_parameter("heat", exp(-o.t * 2.2)); o.mt.set_shader_parameter("fade", smoothstep(1.0, .75, k))
			_: o.mt.set_shader_parameter("k", k)
	for t: Trail in _trails: t.tick(dt)
	_deb_tick(dt)
	for q in range(_gl.size() - 1, -1, -1):
		var g: Dictionary = _gl[q]; g.t += dt; g.mt.set_shader_parameter("k", minf(1, g.t / g.life))
		if g.t >= g.life:
			for m: MeshInstance3D in g.l: m.visible = false; _pool.ghost.append(m)
			_gm.append(g.mt); _gl.remove_at(q)
	for l: Dictionary in _lights:
		if l.t > 0:
			l.t -= dt; l.l.light_energy = l.e * maxf(0, l.t / l.life)
			if l.t <= 0: l.l.visible = false
