class_name Trail extends RefCounted
## 一條會自己消散的軌跡。每影格 add 一次目前位置；停止後從尾端縮短。點列放在著色器參數，不重建網格
const N := 24
static var _mesh: ArrayMesh
var m := MeshInstance3D.new(); var mt := ShaderMaterial.new(); var a := PackedVector3Array(); var b := PackedVector3Array(); var gap := .02; var _t := 0.0; var on := false; var k := 1.0; var idle := 0.0; var used := false; var keep := false; var fall := 1.5


static func strip() -> ArrayMesh:
	if _mesh: return _mesh
	var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for i in N:
		for y in 2: v.append(Vector3(i, y, 0)); u.append(Vector2(i / float(N - 1), y))
		if i: var q := i * 2; ix.append_array([q - 2, q - 1, q, q - 1, q + 1, q])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = u; ar[Mesh.ARRAY_INDEX] = ix; _mesh = ArrayMesh.new(); _mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return _mesh
func _init(to: Node3D) -> void:
	mt.shader = preload("res://shaders/trail.gdshader"); mt.set_shader_parameter("arc", load("res://assets/tex/fx_arc.webp")); mt.render_priority = 1; m.mesh = strip(); m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = AABB(Vector3(-900, -200, -900), Vector3(1800, 800, 1800)); m.visible = false; to.add_child(m)
func set_look(mode: int, col: Color, w: float, gap_ := .02) -> Trail: mt.set_shader_parameter("mode", mode); mt.set_shader_parameter("col", col); mt.set_shader_parameter("wid", w); gap = gap_; return self
func add(p: Vector3, q := Vector3.ZERO, k_ := 1.0) -> void:
	on = true; k = k_; idle = 0
	if a.is_empty(): a = [p, p]; b = [q, q]; _t = 0; return
	a[0] = p; b[0] = q
## 一次補進中間點，快速揮動時弧線才不會有稜角
func push(p: Vector3, q: Vector3) -> void:
	on = true; idle = 0; k = 1.0; _t = 0
	if a.is_empty(): a = [p, p]; b = [q, q]; return
	a.insert(0, p); b.insert(0, q)
	if a.size() > N: a.resize(N); b.resize(N)
func clear() -> void: a = []; b = []; on = false; m.visible = false
func tick(dt: float) -> void:
	if a.is_empty():
		idle += dt
		if idle > 1.5 and not keep: used = false
		return
	_t += dt; var ch := on
	while _t >= gap:
		_t -= gap; ch = true
		if on and gap > .01:
			a.insert(1, a[0]); b.insert(1, b[0])
			if a.size() > N: a.resize(N); b.resize(N)
		elif not on: a.resize(a.size() - 1); b.resize(b.size() - 1)
		if a.size() < 2: clear(); return
	if not on: k = maxf(0, k - dt * fall)
	on = false; m.visible = true
	if ch: var x := a.duplicate(); var y := b.duplicate(); x.resize(N); y.resize(N); mt.set_shader_parameter("a", x); mt.set_shader_parameter("b", y); mt.set_shader_parameter("n", float(a.size()))
	mt.set_shader_parameter("k", k)
