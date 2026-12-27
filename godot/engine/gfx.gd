extends Node
## 圖形資源：模型與貼圖快取、材質工廠、畫質設定

const MECH := preload("res://shaders/mech.gdshader")
var _mesh := {}; var _mat := {}; var _tex := {}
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


## 每台機體各自一份材質，才能獨立控制焦損、閃白與塗裝
func new_mat(kind: String, name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = MECH; var k := kind + "/" + name_
	m.set_shader_parameter("ta", tex(k + "_a.webp")); m.set_shader_parameter("to_", tex(k + "_o.webp")); m.set_shader_parameter("tn", tex(k + "_n.webp")); return m


func prop_mat(name_: String) -> ShaderMaterial:
	if not _mat.has(name_): _mat[name_] = new_mat("prop", name_)
	return _mat[name_]


func prop(name_: String, node := "body", own: ShaderMaterial = null) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = meshes("prop", name_)[node].mesh; m.material_override = own if own else prop_mat(name_); m.position = meshes("prop", name_)[node].pos; return m


func clear() -> void: _mesh.clear(); _mat.clear(); _tex.clear()


## 依畫質套用解析度、抗鋸齒與陰影貼圖大小
func apply() -> void:
	quality = int(Sv.s.set.q); var v := get_tree().root; var px := DisplayServer.window_get_size(); var short := minf(px.x, px.y); var lim: float = [560.0, 760.0, 1200.0][quality]; v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; v.scaling_3d_scale = clampf(lim / maxf(short, 1), .4, 1.0); v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][quality]; RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 3072][quality], true)
