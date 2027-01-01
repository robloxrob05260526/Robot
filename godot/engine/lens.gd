class_name Lens extends Node3D
## 引擎後製：air（環境遮蔽、接觸陰影、陽光散射）與 final（銳化、調色、速度感）。畫質越高取樣越多，流暢畫質全部關閉
var air := ShaderMaterial.new(); var fin := ShaderMaterial.new(); var quad := MeshInstance3D.new(); var layer := CanvasLayer.new(); var sun: DirectionalLight3D; var _k := 0.0; var _q := -1; var _rays := .5
func setup(s: DirectionalLight3D, grade := {}, rays := .5) -> Lens:
	sun = s; air.shader = preload("res://shaders/air.gdshader"); air.render_priority = -120; var m := QuadMesh.new(); m.size = Vector2(1, 1); quad.mesh = m; quad.material_override = air; quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; quad.layers = 1 << 10; quad.custom_aabb = AABB(Vector3.ONE * -4000, Vector3.ONE * 8000); add_child(quad)
	air.set_shader_parameter("sun_c", s.light_color); fin.shader = preload("res://shaders/final.gdshader"); var r := ColorRect.new(); r.material = fin; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; layer.layer = -5; add_child(layer); layer.add_child(r); r.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k: String in grade: fin.set_shader_parameter(k, grade[k])
	_rays = rays; tune(); return self
## 依畫質開關與調整取樣數；設定中途改變時也會套用
func tune() -> void:
	_q = Gfx.quality; quad.visible = _q > 0; layer.visible = _q > 0; air.set_shader_parameter("taps", [0, 8, 16][_q]); air.set_shader_parameter("ray", _rays if _q > 0 else 0.0); fin.set_shader_parameter("sharp", [.0, .7, .55][_q])
func _process(dt: float) -> void:
	if _q != Gfx.quality: tune()
	air.set_shader_parameter("sun", sun.global_basis.z); _k = lerpf(_k, 0.0, 1 - exp(-6 * dt)); fin.set_shader_parameter("speed", _k)
func rush(k: float) -> void: _k = maxf(_k, k)
