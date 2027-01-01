extends Node
## 圖形資源：模型與貼圖快取、材質工廠、畫質設定

const MECH := preload("res://shaders/mech.gdshader")
var _mesh := {}; var _mat := {}; var _tex := {}
signal filled
const MORE := "res://assets/mech/kaino.glb"
var full := not OS.has_feature("web") or ResourceLoader.exists(MORE)  ## 網頁版分兩包：第二包（其餘機體與戰場）由頁面在背景下載
var _wt := 0.0
var quality := 1  ## 0 流暢、1 平衡、2 極致


## 取得模型檔內所有節點：{名稱: {mesh, pos}}
func meshes(kind: String, name_: String) -> Dictionary:
	var k := kind + "/" + name_
	if not _mesh.has(k):
		var r := (load("res://assets/%s.glb" % k) as PackedScene).instantiate(); var d := {}
		for n in r.get_children():
			if n is MeshInstance3D: d[String(n.name)] = {"mesh": n.mesh, "pos": n.position}
		r.free(); _mesh[k] = d
	return _mesh[k]


func tex(path: String) -> Texture2D:
	if not _tex.has(path): _tex[path] = load("res://assets/" + path)
	return _tex[path]


const HARD := ["rifle", "gatling", "shotgun", "beamrifle", "smg", "bazooka", "railgun", "plasma", "blade", "pile", "shield", "pod", "vls", "twincannon", "laser", "funnel", "turret", "sentry", "tank", "drone", "vtol", "spider", "dash", "head_seraph", "tanks", "silo", "hangar", "bunker", "entry", "depot", "car"]
## 原模型沒有貼圖的道具，改用掃描材質投影
const SKIN := {"hangar": {"ska": "corrugated", "skn": "corrugated_n", "sfa": "concrete", "sk": 1.0, "sks": .16, "skc": Color(.66, .7, .72), "skf": Color(.95, .95, .95), "skm": .55}, "vls": {"ska": "metal", "skn": "metal_n", "sfa": "metal", "sk": .8, "sks": .5, "skc": Color(.8, .84, .78), "skf": Color(.8, .84, .78), "skm": .5}, "pile": {"ska": "metal", "skn": "metal_n", "sfa": "metal", "sk": 1.0, "sks": .6, "skc": Color(.95, .98, 1), "skf": Color(.95, .98, 1), "skm": .8}}
## 每台機體各自一份材質，才能獨立控制焦損、閃白與塗裝
func new_mat(kind: String, name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = MECH; var k := kind + "/" + name_
	m.set_shader_parameter("ta", tex(k + "_a.webp")); m.set_shader_parameter("to_", tex(k + "_o.webp")); m.set_shader_parameter("tn", tex(k + "_n.webp")); m.set_shader_parameter("det", tex("tex/det.webp")); m.set_shader_parameter("dk", 0.0 if quality < 1 else 1.0 if kind == "mech" or name_ in HARD else 0.0)
	m.set_shader_parameter("grime", 0.0 if quality < 1 else .8 if kind == "mech" else .45)
	if SKIN.has(name_) and kind == "prop": for p: String in SKIN[name_]: m.set_shader_parameter(p, tex("tex/%s.webp" % SKIN[name_][p]) if SKIN[name_][p] is String else SKIN[name_][p])
	return m


func prop_mat(name_: String) -> ShaderMaterial:
	if not _mat.has(name_): _mat[name_] = new_mat("prop", name_)
	return _mat[name_]


func prop(name_: String, node := "body", own: ShaderMaterial = null) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = meshes("prop", name_)[node].mesh; m.material_override = own if own else prop_mat(name_); m.position = meshes("prop", name_)[node].pos; return m


func clear() -> void: _mesh.clear(); _mat.clear(); _tex.clear()


## 依畫質套用解析度、抗鋸齒與陰影貼圖大小
func apply() -> void:
	quality = int(Sv.s.set.q); var v := get_tree().root; v.mesh_lod_threshold = [5.0, 2.5, 1.0][quality]; rescale(); v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]; RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], true); v.positional_shadow_atlas_size = [0, 1024, 2048][quality]; v.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if quality > 0 and vulkan() else Viewport.SCREEN_SPACE_AA_DISABLED; v.use_debanding = true; v.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_16X][quality]; v.texture_mipmap_bias = [0.0, -.25, -.5][quality]


func vulkan() -> bool: return RenderingServer.get_rendering_device() != null
## 3D 解析度；dyn 為流暢度調節的倍率
var dyn := 1.0
func rescale() -> void: var v := get_tree().root; var px := DisplayServer.window_get_size(); var lim: float = [600.0, 864.0, 1440.0][quality]; v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; v.scaling_3d_scale = clampf(lim * dyn / maxf(minf(px.x, px.y), 1), .3, 1.0)


# ── 網頁版第二素材包 ──
func _process(dt: float) -> void:
	if full: set_process(false); return
	_wt -= dt
	if _wt > 0: return
	_wt = .4
	if int(more()) == 1 and ProjectSettings.load_resource_pack("/more.pck", false): full = true; JavaScriptBridge.eval("window.sfTaken&&window.sfTaken()"); filled.emit()
## 下載進度，0 到 1；全部寫入完成才會是 1
func more() -> float:
	if full: return 1.0
	var v: Variant = JavaScriptBridge.eval("window.sfMore||0"); return float(v) if v != null else 0.0
## 等到第二包就緒；tell 會收到百分比
func wait_full(tell: Callable) -> void:
	while not full: tell.call(int(more() * 100)); await get_tree().create_timer(.2).timeout
## 只靠第一包能不能組出這份裝備
func can_build(sv: Dictionary) -> bool:
	if full: return true
	for sl in ["head", "core", "arms", "legs", "booster", "generator", "right", "left", "shoulder"]:
		var it: Dictionary = Sv.worn(sl, sv)
		if it and DB.parts[it.id].series != "vanguard": return false
	var lk: Dictionary = sv.look  # 自訂外觀用到的模型也要在第一包內
	return lk.part.values().all(func(m: String) -> bool: return m in ["titan", "raider", "grunt"] or DB.props.has(m) or m == "greatsword") and lk.add.values().all(func(a: String) -> bool: return a not in ["backblade", "backtwin", "plates", "shogplates", "hipblade"])
