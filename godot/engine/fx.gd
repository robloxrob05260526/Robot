class_name Fx extends Node3D
## 特效系統：GPU 粒子、曳光彈、光束、衝擊波、刀光、預警圈、焦痕、破片與閃光燈

enum { BOOM = 0, SMOKE = 36, STAR = 52, JET = 56, GLOW = 60, SPARK = 61, DIRT = 62, FLARE = 63 }
const N := 1400; const CH := 220
static var _jm: Mesh; static var _jmat: ShaderMaterial
var mm := MultiMesh.new(); var pm := ShaderMaterial.new(); var i := 0; var cm := MultiMesh.new(); var chm := ShaderMaterial.new(); var ci := 0; var now := 0.0; var dens := 1.0
var _pool := {}; var _live: Array = []; var _lights: Array = []; var sh := {}; var trace := {}; var dust_col := Color(.6, .55, .48)


static func jet_mesh() -> Mesh:
	if not _jm:
		var c := CylinderMesh.new(); c.top_radius = .32; c.bottom_radius = .06; c.height = 1.6; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 12; c.rings = 1; var a := c.get_mesh_arrays(); var v: PackedVector3Array = a[0]
		for q in v.size(): v[q].y -= .8
		a[0] = v; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _jm = m
	return _jm
static func jet_mat() -> ShaderMaterial:
	if not _jmat: _jmat = ShaderMaterial.new(); _jmat.shader = preload("res://shaders/jet.gdshader")
	return _jmat


func _init(q := 1) -> void:
	dens = [.5, .85, 1.0][q]; var quad := QuadMesh.new(); pm.shader = preload("res://shaders/fx.gdshader"); pm.set_shader_parameter("atlas", load("res://assets/tex/fx.webp")); pm.render_priority = 2
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = quad; mm.instance_count = N; _mmi(mm, pm)
	chm.shader = preload("res://shaders/chunk.gdshader"); cm.transform_format = MultiMesh.TRANSFORM_3D; cm.use_colors = true; cm.use_custom_data = true; cm.mesh = BoxMesh.new(); cm.instance_count = CH; _mmi(cm, chm)
	for x in 4: var l := OmniLight3D.new(); l.omni_attenuation = 1.4; l.visible = false; add_child(l); _lights.append({"l": l, "t": 0.0, "life": 1.0, "e": 0.0})
	for x in ["beam", "wave", "slash", "tele", "scorch"]: sh[x] = load("res://shaders/%s.gdshader" % x)
	for k in ["bullet", "beam", "orb", "missile"]:  # 每類彈體一個 MultiMesh，由戰鬥每幀寫入
		var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_colors = true; var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.vertex_color_use_as_albedo = true
		if k == "missile": var c := CylinderMesh.new(); c.top_radius = .16; c.bottom_radius = .2; c.height = 1.9; c.radial_segments = 8; c.rings = 1; m.mesh = c; mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL; mat.metallic = .4; mat.roughness = .5
		else: var s := SphereMesh.new(); s.radius = .5; s.height = 1.0; s.radial_segments = 8; s.rings = 4; m.mesh = s; mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		m.instance_count = 420 if k == "bullet" else 90; m.visible_instance_count = 0; _mmi(m, mat); trace[k] = m


func _mmi(m: MultiMesh, mat: Material) -> void:
	var x := MultiMeshInstance3D.new(); x.multimesh = m; x.material_override = mat; x.custom_aabb = AABB(Vector3(-900, -200, -900), Vector3(1800, 800, 1800)); x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(x)


## 發射一顆粒子
func p(pos: Vector3, vel: Vector3, s0: float, s1: float, life: float, col: Color, kind := GLOW, add := true, stretch := 0.0, drag := 0.0, grav := 0.0, a := 1.0) -> void:
	if kind == SMOKE: kind += randi() % 16
	elif kind == STAR or kind == JET: kind += randi() % 4
	mm.set_instance_transform(i, Transform3D(Basis(vel, Vector3(now, life, drag), Vector3(s0, s1, grav)), pos)); mm.set_instance_color(i, Color(col.r, col.g, col.b, a)); mm.set_instance_custom_data(i, Color(kind, 1.0 if add else 0.0, stretch, randf() * TAU if stretch == 0 else 0.0)); i = (i + 1) % N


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
func smoke(at: Vector3, v: Vector3, s0: float, s1: float, life: float, col: Color, a := .35) -> void: p(at, v, s0, s1, life, col, SMOKE, false, 0, 1.6, -1.0, a)
func dust(at: Vector3, c: int, s := 1.0, sp := 9.0) -> void:
	for q in n(c): var a := randf() * TAU; p(at + Vector3(cos(a), .3, sin(a)) * s, Vector3(cos(a) * sp, randf_range(.6, 2.6) * s, sin(a) * sp) * randf_range(.4, 1.1), 2.0 * s, randf_range(4, 7.5) * s, randf_range(.6, 1.3), dust_col, SMOKE, false, 0, 2.6, 0, .34)
func dirt(at: Vector3, s := 1.0) -> void: p(at + Vector3(0, s * 2.6, 0), Vector3(0, 7 * s, 0), s * 4, s * 8, .8, dust_col * .7, DIRT, false, 0, 2.5, 8, .85)


func explode(at: Vector3, s := 1.0, col := Color(1, .6, .3)) -> void:
	p(at, Vector3(0, 2.5, 0), 5 * s, 11.5 * s, .95 + s * .28, Color(.42, .4, .38), BOOM, false, 0, 1)
	for q in n(1 + s * 1.5): p(at + rnd(2.2 * s), dirr() * 5 * s + Vector3(0, 3, 0), 3.2 * s, 7.5 * s, randf_range(.7, 1.2) + s * .2, Color(.4, .38, .36), BOOM, false, 0, 2)
	for q in n(2 * s): smoke(at + rnd(2 * s), dirr() * 6 * s + Vector3(0, 5, 0), 4 * s, 11 * s, randf_range(1.2, 2.4), Color(.2, .19, .18), .4)
	p(at, Vector3.ZERO, 12 * s, 4 * s, .13, Color(1, .82, .55) * 4, GLOW); p(at, Vector3.ZERO, 9 * s, 14 * s, .09, Color(1, .9, .7) * 5, FLARE); sparks(at, int(9 * s), Color(1, .66, .3), 34 * sqrt(s)); light(at + Vector3(0, 1, 0), Color(1, .68, .36), 7 * s, 26 * s, .32)
	if at.y < 4 * s: scorch(at.x, at.z, 5.5 * s); dust(Vector3(at.x, .3, at.z), int(4 * s), 1.4 * s, 16 * s); dirt(Vector3(at.x, 0, at.z), s * .9)
func wreck(at: Vector3, c: int, s := 1.0, col := Color(.2, .2, .2)) -> void:
	for q in n(c): var v := dirr() * randf_range(10, 30) * sqrt(s); v.y = absf(v.y) + 8; chunk(at + rnd(s), v, Vector3(randf_range(.2, .9), randf_range(.1, .5), randf_range(.2, 1.1)) * s, randf_range(2.2, 4), col * randf_range(.6, 1.4), 1.0)
func muzzle(at: Vector3, d: Vector3, col: Color, s := 1.0) -> void:
	var c := tone(col); p(at + d * s * .8, d * 3, 1.5 * s, 2.6 * s, .06, c * 4.5, STAR); p(at + d * s, d * 8, .9 * s, 2.0 * s, .07, c * 4, JET, true, 1.4); light(at, c, 2.4 * s, 13 * s, .06)
	if s > .8 or randf() < .3: smoke(at + d, d * 7 * s, .7 * s, 2.8 * s, .5, Color(.6, .58, .55), .22)
func hit(at: Vector3, col: Color, s := 1.0) -> void:
	p(at, Vector3.ZERO, 1.9 * s, .7 * s, .09, col * 4, STAR); sparks(at, int(3 + s * 3), col, 20 * sqrt(s)); smoke(at, dirr() * 3, .7 * s, 2.4 * s, .45, Color(.35, .33, .31), .3)
	if randf() < .3 * s: chunk(at, dirr() * 12 + Vector3(0, 8, 0), Vector3(.2, .08, .25) * s, 1.4, Color(.25, .25, .25), .8)


func _grab(k: String, mesh: Callable) -> Dictionary:
	var l: Array = _pool.get_or_add(k, [])
	if l.size(): var o: Dictionary = l.pop_back(); o.m.visible = true; return o
	var m := MeshInstance3D.new(); m.mesh = mesh.call(); var mt := ShaderMaterial.new(); mt.shader = sh[k]; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); return {"m": m, "mt": mt, "k": k}
func _on(o: Dictionary, life: float) -> void: o.t = 0.0; o.life = life; _live.append(o)
static func _plane() -> Mesh: var q := PlaneMesh.new(); q.size = Vector2(2, 2); return q


func beam(a: Vector3, b: Vector3, col: Color, w := .5, life := .15) -> void:
	var o := _grab("beam", func() -> Mesh: var c := CylinderMesh.new(); c.top_radius = 1; c.bottom_radius = 1; c.height = 1; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 14; c.rings = 0; return c); var d := b - a; var L := maxf(d.length(), .01)
	o.m.global_transform = Transform3D(Basis(Rig.arc(Vector3.UP, d)) * Basis.from_scale(Vector3(w, L, w)), (a + b) / 2); o.mt.set_shader_parameter("col", tone(col)); o.w = w; _on(o, life)
func sight(a: Vector3, b: Vector3, k: float) -> void: beam(a, b, Color(1, .15, .08), .05 + k * .07, .034)
func wave(at: Vector3, r: float, life: float, col := Color(-1, 0, 0), a := .9) -> void:
	var o := _grab("wave", _plane); o.m.position = at + Vector3(0, .25, 0); o.r = r; o.mt.set_shader_parameter("col", dust_col * 1.1 if col.r < 0 else col); o.mt.set_shader_parameter("a", a); o.m.scale = Vector3.ONE * .1; _on(o, life)
func slash(at: Vector3, yaw: float, roll: float, r: float, col: Color, life := .24) -> void:
	var o := _grab("slash", _plane); o.m.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, roll) * Basis.from_scale(Vector3.ONE * r), at); o.mt.set_shader_parameter("col", tone(col)); _on(o, life)
func telegraph(x: float, z: float, r: float, life: float, y := .12) -> void: var o := _grab("tele", _plane); o.m.position = Vector3(x, y, z); o.m.scale = Vector3.ONE * r; _on(o, life)
func scorch(x: float, z: float, r: float) -> void: var o := _grab("scorch", _plane); o.m.position = Vector3(x, randf_range(.05, .1), z); o.m.scale = Vector3.ONE * r; _on(o, 22)


func update(dt: float) -> void:
	now += dt; pm.set_shader_parameter("now", now); chm.set_shader_parameter("now", now)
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
