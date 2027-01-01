class_name Hangar extends Node3D
## 整備場：白天的停機坪，展示目前的機體；介面會指定鏡頭看哪個部位、讓出哪一側畫面

## 每個檢視的鏡頭：機體朝向、距離、注視高度、鏡頭高度、視角
const VIEW := {"title": [.42, 14.5, 7.2, 1.6, 44], "hub": [.5, 23, 5.6, 4.6, 36], "full": [.32, 24, 5.4, 5.5, 36], "head": [.45, 11, 8.6, 9.0, 32], "core": [.28, 14, 7.2, 8.0, 34], "arms": [-.95, 16, 6.4, 7.0, 34], "legs": [.4, 16, 3.0, 4.6, 34], "booster": [2.65, 16, 7.0, 9.0, 34], "generator": [2.5, 14, 6.4, 8.0, 34], "right": [.95, 17, 5.2, 6.4, 36], "left": [-.85, 17, 5.2, 6.4, 36], "shoulder": [.7, 14, 8.4, 10.6, 34], "armR": [.95, 16, 6.4, 7.0, 34], "hip": [-.8, 17, 4.6, 5.6, 34]}
var cam := Camera3D.new(); var rig: Rig; var view := "title"; var off := Vector2.ZERO; var _o := Vector2.ZERO; var _c := [.42, 14.5, 7.2, 1.6, 44.0]; var _spin := 0.0; var _key := ""; var flash := 0.0; var t := 0.0; var env := Environment.new(); var sun := DirectionalLight3D.new(); var table := Node3D.new(); var _idle := 0.0; var zoom := 1.0; var act := ""; var _at := 0.0


func _init() -> void:
	var we := WorldEnvironment.new(); we.environment = env; add_child(we); var sk := Sky.new(); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader"); sm.set_shader_parameter("pano", load("res://assets/sky/city.webp")); sm.set_shader_parameter("energy", .85); sm.set_shader_parameter("haze", Color(.7, .75, .8)); sk.sky_material = sm; sk.radiance_size = Sky.RADIANCE_SIZE_128; sk.process_mode = Sky.PROCESS_MODE_INCREMENTAL; env.background_mode = Environment.BG_SKY; env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = .62; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = .74; env.tonemap_white = 5.0; env.fog_enabled = true; env.fog_light_color = Color(.7, .75, .8); env.fog_density = .0024; env.fog_sky_affect = 0.0; env.adjustment_enabled = true; env.adjustment_saturation = .88; env.adjustment_contrast = 1.05; env.glow_enabled = true; env.glow_intensity = .4; env.glow_hdr_threshold = 1.15
	sun.rotation_degrees = Vector3(-34, 56, 0); sun.light_energy = 1.75; sun.light_color = Color(1, .93, .83); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 90; sun.shadow_blur = 1.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_split_1 = .2; sun.directional_shadow_split_2 = .36; sun.directional_shadow_split_3 = .6; sun.directional_shadow_blend_splits = true; add_child(sun); add_child(cam); cam.far = 900
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(900, 900); g.mesh = pm; var m := StandardMaterial3D.new(); m.albedo_texture = load("res://assets/tex/paving.webp"); m.albedo_color = Color(.62, .62, .62); m.roughness_texture = load("res://assets/tex/paving_n.webp"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.roughness = .8; m.normal_enabled = true; m.normal_texture = load("res://assets/tex/paving_n.webp"); m.normal_scale = 1.1; m.uv1_scale = Vector3(90, 90, 1); m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(g)
	for x: Array in [["hangar", -46, -62, .25, 1.0], ["hangar", 44, -84, -.3, 1.1], ["tanks", 0, -92, 0, 1.2], ["silo", 27, -40, .4, .8], ["entry", -25, -30, .9, 1.1], ["barrier", 15, -21, .2, 1.0], ["barrier", -13, -24, -.15, 1.0], ["jersey", -17, -9, .5, 1.0], ["jersey", 18, -8, -.5, 1.0], ["bunker", -88, -30, 1.2, 1.0], ["lamp", -19, -18, 0, 1.0], ["lamp", 21, -30, 0, 1.0], ["b_tower", -140, -260, 0, 1.4], ["b_twin", 60, -300, 0, 1.4], ["b_office", 170, -230, 0, 1.5], ["b_flats", -30, -320, 0, 1.4], ["vtol", 60, -36, -.9, 1.0]]:
		var own := Gfx.new_mat("prop", x[0]); own.set_shader_parameter("bright", .95 if x[0] == "hangar" else .42 if x[0] in ["b_tower", "b_twin", "b_office", "b_flats"] else .72); var n := Gfx.prop(x[0], "body", own); var h := Node3D.new(); h.add_child(n); h.position = Vector3(x[1], 0, x[2]); h.rotation.y = x[3]; h.scale = Vector3.ONE * x[4]; add_child(h)
	var dk := StandardMaterial3D.new(); dk.albedo_color = Color(.95, .98, 1.0); dk.albedo_texture = load("res://assets/tex/metal.webp"); dk.normal_enabled = true; dk.normal_texture = load("res://assets/tex/metal_n.webp"); dk.roughness_texture = dk.normal_texture; dk.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; dk.roughness = .9; dk.uv1_triplanar = true; dk.uv1_scale = Vector3.ONE * .28; dk.metallic = .65; var st := StandardMaterial3D.new(); st.albedo_color = Color(.75, .55, .16); st.roughness = .7
	for q: Array in [[7.2, .5, dk], [6.6, .56, st], [6.35, .6, dk]]:
		var d := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = q[0]; c.bottom_radius = q[0]; c.height = q[1]; c.radial_segments = 48; d.mesh = c; d.material_override = q[2]; d.position.y = q[1] / 2 - .35; add_child(d)
	table.position.y = .25; add_child(table)
	add_child(Lens.new().setup(sun, {"lift": Color(.0, .004, .01), "gain": Color(1.02, 1.0, .97)}, .3))
	var pr := ReflectionProbe.new(); pr.size = Vector3(160, 60, 160); pr.position = Vector3(0, 12, 0); pr.origin_offset = Vector3(0, -4, 6); pr.update_mode = ReflectionProbe.UPDATE_ONCE; pr.cull_mask = 1; pr.ambient_mode = ReflectionProbe.AMBIENT_DISABLED; pr.max_distance = 500; pr.visible = Gfx.quality > 0; add_child(pr)


func enter() -> void: cam.make_current()
## 依目前存檔重組機體；內容沒變就不動
func fit(fx := false) -> void:
	if not Gfx.can_build(Sv.s): return
	var s := Sv.spec(); var k := JSON.stringify(s)
	if k != _key:
		if rig: rig.queue_free()
		rig = Rig.new().setup(s); table.add_child(rig); _key = k; rig.on_step = func(_x: float) -> void: pass
	if fx: flash = 1.0
func repaint() -> void:
	if not rig: return
	rig.relook(Sv.s.look.duplicate(true)); _key = JSON.stringify(Sv.spec())
func look(v: String) -> void: view = v; _spin = 0.0; zoom = 1.0
func zoom_by(k: float) -> void: zoom = clampf(zoom * k, .5, 1.5)
func turn(dx: float) -> void: _spin += dx * .008; _idle = 0.0


func _process(dt: float) -> void:
	t += dt; _idle += dt; var V: Array = VIEW[view]; var k := 1 - exp(-6 * dt); _c[0] = lerp_angle(_c[0], V[0] + _spin, k)
	for i in range(1, 5): _c[i] = lerpf(_c[i], V[i] * (zoom if i == 1 else 1.0), k)
	_o = _o.lerp(off, k); table.rotation.y = _c[0]; cam.fov = _c[4]; cam.position = Vector3(0, _c[3], _c[1]); cam.look_at(Vector3(0, _c[2], 0)); var hh: float = tan(deg_to_rad(_c[4] / 2)) * _c[1]; var sz := get_viewport().get_visible_rect().size
	if sz.y > sz.x: cam.position.z *= 1.25
	cam.h_offset = -_o.x * hh * 2 * sz.x / sz.y; cam.v_offset = -_o.y * hh * 2
	if rig: _act(dt); rig.pose.yaw = sin(t * .4) * .12; rig.update(dt); flash = lerpf(flash, 0, 1 - exp(-4 * dt)); rig.set_all("flash", flash * .6)
## 展示動作：待機、瞄準、揮刀、衝刺、升空
func _act(dt: float) -> void:
	var p := rig.pose; _at += dt; p.aim_r = .25 + .1 * sin(t * .5); p.aim_l = 0; p.boost = 0; p.fwd = 0; p.vy = 0; p.grounded = true; p.melee_stage = -1; p.pitch = 0; rig.position.y = lerpf(rig.position.y, 1.6 if act == "fly" else 0.0, 1 - exp(-4 * dt))
	match act:
		"aim": p.aim_r = 1; p.aim_l = 1; p.pitch = .12 + sin(t * .7) * .06
		"slash": var c := fposmod(_at, 3.6); p.melee_stage = int(c / .75) if c < 2.25 else -1; p.melee_t = fposmod(c, .75) / .75; p.melee_last = p.melee_stage == 2
		"dash": p.fwd = 42; p.boost = 1; p.aim_r = 1
		"fly": p.grounded = false; p.vy = 9; p.boost = .8; p.fwd = 12; p.aim_r = 1
