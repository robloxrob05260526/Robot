class_name Cockpit extends Node3D
## 駕駛艙：儀表板模型加上座艙框架與側面操縱台，螢幕上的讀數即時更新

var scr := {}; var _t := 0.0; var glow: OmniLight3D


func setup() -> Cockpit:
	var d := Gfx.prop("dash"); d.scale = Vector3.ONE * 1.5; d.position = Vector3(0, -1.0, -1.22); d.rotation.x = -.16; add_child(d)
	var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.42, .43, .44); mt.roughness = .62; mt.metallic = .45; mt.albedo_texture = load("res://assets/tex/metal.webp"); mt.uv1_triplanar = true; mt.uv1_scale = Vector3.ONE * 1.4; var pad := mt.duplicate(); pad.albedo_color = Color(.2, .2, .205); pad.metallic = 0.0; pad.roughness = .9
	for s in [-1.0, 1.0]:
		_bar(Vector3(s * 1.62, -1.1, -1.35), Vector3(s * 1.02, 1.02, -1.0), .13, .1, mt); _bar(Vector3(s * 1.02, 1.02, -1.0), Vector3(s * .9, 1.15, .4), .13, .1, mt); _bar(Vector3(s * .74, -.78, -1.25), Vector3(s * 1.75, -.66, -.9), .1, .34, pad); _bar(Vector3(s * 1.42, -.72, -1.1), Vector3(s * 1.5, -.8, .5), .5, .2, mt); _bar(Vector3(s * 1.2, -.62, -1.0), Vector3(s * 1.26, -.68, .4), .06, .06, pad)
	_bar(Vector3(-1.08, 1.02, -1.0), Vector3(1.08, 1.02, -1.0), .16, .12, mt); _bar(Vector3(-.5, .93, -.98), Vector3(.5, .93, -.98), .05, .1, pad)
	glow = OmniLight3D.new(); glow.light_color = Color(.75, .95, .8); glow.light_energy = .5; glow.omni_range = 3.2; glow.omni_attenuation = .6; glow.position = Vector3(0, .1, -.1); add_child(glow)
	return self
func _bar(a: Vector3, b: Vector3, w: float, h: float, mt: Material) -> void:
	var m := MeshInstance3D.new(); var x := BoxMesh.new(); x.size = Vector3(w, h, a.distance_to(b) + w * .6); m.mesh = x; m.material_override = mt; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); m.position = (a + b) / 2; var d := (b - a).normalized(); m.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < .9 else Vector3.BACK)
func tick(B: Battle) -> void:
	var p := B.player; var lo := p.hp < p.max_hp * .3; glow.light_color = Color(1, .25, .15) if lo and fmod(B.t, .8) < .4 else Color(.75, .95, .8); glow.light_energy = 1.6 if lo else .8 + B.white * 4
