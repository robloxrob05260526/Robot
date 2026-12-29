class_name Look extends RefCounted
## 機甲自訂：部位塗裝、標誌、外型、外掛與武器外觀。只影響外觀，不影響任何數值。
## 資料是純 JSON（可存檔、可在連線時傳送），任何外來資料都先經過 clean()。

const SH := preload("res://shaders/look.gdshader")
const PARTS := ["head", "core", "arms", "legs"]; const GUNS := ["right", "left", "shoulder"]
const REG := {"all": "全機", "head": "頭部", "core": "軀幹", "arms": "手臂", "legs": "腿部", "gun": "武器"}
## 迷彩與漆面：名稱、解鎖等級
const PAT := [["素色", 1], ["斑塊", 1], ["數位", 3], ["撕裂", 5], ["虎紋", 7], ["雪斑", 9], ["斜紋", 11], ["識別帶", 13], ["漸層", 15], ["六角網", 18]]
const FIN := [["霧面", 1, Vector4(.8, 0, .35, 0)], ["半光", 1, Vector4(.5, 0, .5, 0)], ["亮面", 4, Vector4(.2, 0, .6, 0)], ["金屬漆", 8, Vector4(.36, .72, .5, 0)], ["電鍍", 14, Vector4(.12, 1, .5, 0)], ["變色漆", 20, Vector4(.24, .45, .6, 1)]]
## 標誌：0 為編號，100 起為漢字，200 起為徽記
const KAN := "零鋼鬼龍隼武影雷狼炎王誅"; const CHARS := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const EMB := [["灰狼", 1], ["帝鷹", 1], ["獵隼", 2], ["巨龍", 6], ["般若", 8], ["武者", 10], ["斯巴達", 4], ["骷髏", 3], ["雙刀", 2], ["鯊口", 5], ["毒蠍", 7], ["戰熊", 9], ["蠻牛", 11], ["雷擊", 3], ["三叉戟", 12], ["骸王", 16]]
const POS := {"armR": "右肩", "armL": "左肩", "chest": "胸口", "back": "背部", "legR": "右腿", "legL": "左腿"}
## 部位外型：名稱、可用部位、解鎖條件
const BODY := {"titan": ["先鋒", PARTS, "part:van"], "walker": ["蒼隼", PARTS, "part:azu"], "kaino": ["玄武", PARTS, "part:bas"], "samurai": ["夜叉", PARTS, "part:yak"], "alien": ["熾天", PARTS, "part:ser"],
	"raider": ["鬣狗", PARTS, "m:m2"], "grunt": ["獵犬", ["core", "legs"], "m:m1"], "missiler": ["箭豬", ["core", "legs"], "a:2"], "sniper": ["白鴞", ["core", "legs"], "a:4"], "heavy": ["巨象", ["core", "legs"], "a:7"],
	"elite": ["聖騎", ["core", "legs"], "a:6"], "titanx": ["泰坦", ["core", "legs"], "m:m9"], "shogun": ["修羅", PARTS, "a:8"]}
## 武器外觀：同一欄內可互換的模型；名稱取自對應裝備
const GUN := {"right": ["rifle", "gatling", "shotgun", "beamrifle", "smg", "bazooka", "railgun", "plasma"], "melee": ["blade", "katana", "greatsword", "tachi"], "shoulder": ["pod", "vls", "twincannon", "laser"]}
const BODYGUN := ["pod", "vls", "twincannon", "laser", "funnel", "shield"]  ## 裝在機身上的武器跟著軀幹塗裝
## 外掛裝備：名稱、欄位、解鎖條件
const ADD := {"backblade": ["背負斬艦刀", "back", "lv:3"], "backgreat": ["背負聖劍", "back", "a:5"], "backtwin": ["交叉雙刀", "back", "lv:10"], "backgun": ["背負步槍", "back", "lv:2"], "backrail": ["背負磁軌砲", "back", "m:m7"], "backpods": ["外掛飛彈箱", "back", "a:2"],
	"shields": ["肩盾", "arm", "m:m5"], "plates": ["武者大袖", "arm", "a:5"], "shogplates": ["修羅肩甲", "arm", "a:8"], "drones": ["肩載浮游砲", "arm", "lv:8"],
	"hipsmg": ["腰掛衝鋒槍", "hip", "lv:4"], "hipblade": ["腰掛太刀", "hip", "m:m6"], "hipshot": ["腰掛霰彈砲", "hip", "lv:6"],
	"whip": ["鞭狀天線", "ant", "lv:1"], "whip2": ["雙天線", "ant", "lv:5"], "mast": ["通訊桅杆", "ant", "m:m4"]}
const SLOT := {"back": "背部", "arm": "肩甲", "hip": "腰側", "ant": "天線"}
## 彈道光色：-1 為武器原色
const BEAM := [["原色", -1], ["白熱", 0xffe9cf], ["琥珀", 0xffb14a], ["赤紅", 0xff5a3c], ["冰藍", 0x8fd0ff], ["青綠", 0x7ff0c8], ["紫電", 0xb99aff]]
const PAL := [0xd9dcd8, 0xb9bcb8, 0x8b9094, 0x5d6469, 0x3a3f44, 0x1b1d20, 0x5f6b45, 0x47523a, 0x2f3a2c, 0x7d8a72, 0xb59d73, 0x937a55, 0x6b5238, 0x403024, 0xc9b48a, 0xa8452f, 0x7c1f1d, 0xc76a25, 0xd8a12e, 0x2f5570, 0x1f3550, 0x5b7f96, 0x4a3f5e, 0x2f6b62]
## 預設方案：主、副、迷彩、光學、圖樣、比例、漆面、磨損、油污
const SCHEME := [["零號灰", 0xb9bcb8, 0x3a4148, 0x7c1f1d, 0x9fd8ff, 0, 1.0, 1, .25, .15], ["溫帶叢林", 0x5f6b45, 0x2f3226, 0x403024, 0xffb060, 1, 1.0, 0, .3, .35], ["沙漠風暴", 0xb59d73, 0x6b5238, 0x937a55, 0xffc070, 2, 1.0, 0, .45, .4], ["極地", 0xd9dcd8, 0x5d6469, 0x9aa7ae, 0x9fd8ff, 3, 1.1, 0, .25, .15], ["都市數位", 0x8b9094, 0x3a3f44, 0x5d6469, 0xff7050, 2, .8, 0, .3, .25], ["夜戰", 0x23272b, 0x3a3f44, 0x15171a, 0xff5a40, 3, 1.0, 0, .2, .1],
	["深海", 0x2f5570, 0x1f2a36, 0x1f3550, 0x8fe0ff, 1, 1.3, 1, .25, .2], ["猛虎", 0xc07a30, 0x2a2623, 0x211c19, 0xffd070, 4, 1.0, 1, .35, .3], ["近衛紅", 0x7c1f1d, 0x25272a, 0xb59550, 0xffc060, 7, 1.0, 2, .15, .1], ["試驗機", 0xd8d6cf, 0x3a3f44, 0xc76a25, 0xffa050, 6, 1.4, 2, .2, .15], ["裸鋼", 0x9a9c9d, 0x55595c, 0x6b6e70, 0xffb060, 0, 1.0, 3, .5, .35], ["暗金", 0x8c6d34, 0x26241f, 0x403020, 0xffd890, 8, 1.2, 3, .2, .2]]
static var _db := {}; static var _aabb := {}


static func scheme(i: int) -> Dictionary: var x: Array = SCHEME[i]; return {"pri": x[1], "sec": x[2], "pat": x[3], "glow": x[4], "k": x[5], "ks": x[6], "fin": x[7], "wear": x[8], "dirt": x[9]}
static func blank() -> Dictionary: return {"on": false, "reg": {"all": scheme(0), "gun": {"off": true}}, "num": "00", "mcol": 0xd9dcd8, "mark": {}, "part": {}, "add": {}, "beam": -1}
## 驗證外來資料；缺漏或不合法的欄位一律用預設值
static func clean(r: Variant) -> Dictionary:
	var o := blank()
	if not (r is Dictionary): return o
	var num := func(v: Variant, d: float, a: float, b: float) -> float: return clampf(float(v), a, b) if (v is float or v is int) and is_finite(v) else d
	o.on = bool(r.get("on", false)) if r.get("on", false) is bool else false
	var rg: Variant = r.get("reg")
	if rg is Dictionary:
		for k: String in REG:
			var x: Variant = rg.get(k)
			if not (x is Dictionary):
				if k == "gun": o.reg.erase(k)
				continue
			if k != "all" and x.get("off", false) is bool and x.get("off", false): o.reg[k] = {"off": true}; continue
			var d := scheme(0); var p := {}
			for c in ["pri", "sec", "pat", "glow"]: p[c] = int(num.call(x.get(c), d[c], 0, 0xffffff))
			p.k = int(num.call(x.get("k"), 0, 0, PAT.size() - 1)); p.fin = int(num.call(x.get("fin"), 1, 0, FIN.size() - 1)); p.ks = num.call(x.get("ks"), 1, .4, 2.5); p.wear = num.call(x.get("wear"), .2, 0, 1); p.dirt = num.call(x.get("dirt"), .1, 0, 1); o.reg[k] = p
	o.num = _num(str(r.get("num", "00"))); o.mcol = int(num.call(r.get("mcol"), o.mcol, 0, 0xffffff)); o.beam = int(num.call(r.get("beam"), -1, -1, 0xffffff))
	if not BEAM.any(func(b: Array) -> bool: return b[1] == o.beam): o.beam = -1
	for k: String in POS:
		var m: Variant = r.get("mark"); var v := int(num.call(m.get(k), -1, -1, 999)) if m is Dictionary else -1
		if v == 0 or (v >= 100 and v < 100 + KAN.length()) or (v >= 200 and v < 200 + EMB.size()): o.mark[k] = v
	for k: String in PARTS + GUNS:
		var p: Variant = r.get("part")
		if p is Dictionary and p.get(k) is String and fits(k, p[k]): o.part[k] = p[k]
	for k: String in SLOT:
		var a: Variant = r.get("add")
		if a is Dictionary and a.get(k) is String and ADD.has(a[k]) and ADD[a[k]][1] == k: o.add[k] = a[k]
	return o
static func _num(t: String) -> String:
	var o := ""
	for c in t.to_upper(): if CHARS.contains(c) and o.length() < 3: o += c
	return o
static func fits(slot: String, m: String) -> bool: return BODY.has(m) and slot in BODY[m][1] if slot in PARTS else m in GUN.right if slot == "right" else m in GUN.right or m in GUN.melee if slot == "left" else m in GUN.shoulder
## 該武器可換成哪些外觀；浮游砲、打樁機、光盾有專屬動作，維持原樣
static func skins(slot: String, w: Dictionary) -> Array:
	if slot == "shoulder": return [] if w.model == "funnel" else GUN.shoulder
	return GUN.melee if w.kind == "melee" and w.model != "pile" else [] if w.kind in ["shield", "melee"] else GUN.right
## 把外型選擇套到裝備決定的模型上
static func dress(sp: Dictionary, lk: Dictionary, wr: Dictionary, wl: Dictionary, ws: Dictionary) -> void:
	for k: String in PARTS: sp[k] = lk.part.get(k, sp[k])
	var w := {"right": wr, "left": wl, "shoulder": ws}
	for k: String in GUNS: if lk.part.get(k, "") in skins(k, w[k]): sp[k] = lk.part[k]
	sp.look = lk


# ── 解鎖 ──
static func open(req: String) -> bool:
	var a := req.split(":")
	match a[0]:
		"part": return Sv.s.items.any(func(i: Dictionary) -> bool: return (i.id as String).ends_with("_" + a[1])) or req in Sv.s.look_got
		"m": return Sv.stars(a[1]) > 0
		"a": return Sv.s.arena >= int(a[1])
		"lv": return Sv.s.lv >= int(a[1])
	return true
static func why(req: String) -> String:
	var a := req.split(":")
	match a[0]:
		"part": return "取得任一件%s系列零件後開放" % {"van": "先鋒", "azu": "蒼隼", "bas": "玄武", "yak": "夜叉", "ser": "熾天"}[a[1]]
		"m":
			for m: Dictionary in DB.missions: if m.id == a[1]: return "通關 %d-%d「%s」後開放" % [m.ch + 1, m.n, m.title]
		"a": return "競技場擊敗%s後開放" % DB.enemies[DB.arena[int(a[1]) - 1].id].name
		"lv": return "等級 %s 開放" % a[1]
	return ""
## 武器外觀需要曾取得同款武器；太刀由修羅解鎖
static func gun_req(m: String) -> String: return "a:8" if m == "tachi" else "gun:" + m
static func gun_open(m: String) -> bool:
	if m == "tachi": return open("a:8")
	return Sv.s.items.any(func(i: Dictionary) -> bool: return DB.parts[i.id].get("weapon", {}).get("model", "") == m) or "gun:" + m in Sv.s.look_got
static func gun_part(m: String) -> Dictionary:
	for p: Dictionary in DB.parts_list: if p.get("weapon", {}).get("model", "") == m: return p
	return {}
## 目前已解鎖的全部項目，用來標示新解鎖；取得過的零件外型永久保留
static func unlocked() -> Array:
	var o := []
	for i in PAT.size(): if Sv.s.lv >= PAT[i][1]: o.append("pat:%d" % i)
	for i in FIN.size(): if Sv.s.lv >= FIN[i][1]: o.append("fin:%d" % i)
	for i in EMB.size(): if Sv.s.lv >= EMB[i][1]: o.append("emb:%d" % i)
	for k: String in BODY: if open(BODY[k][2]): o.append("body:" + k)
	for k: String in ADD: if open(ADD[k][2]): o.append("add:" + k)
	for k: String in GUN.right + GUN.melee + GUN.shoulder: if gun_open(k): o.append("gun:" + k)
	for k: String in ["van", "azu", "bas", "yak", "ser"]: if open("part:" + k): o.append("part:" + k)
	return o


# ── 材質 ──
static func db() -> Dictionary:
	if _db.is_empty(): _db = JSON.parse_string(FileAccess.get_file_as_string("res://data/marks.json"))
	return _db
static func region(n: String) -> String: return "head" if n == "head" else "core" if n in ["torso", "launcher"] else "gun" if n.begins_with("w_") else "arms" if n.left(4) in ["uarm", "farm", "gun_"] else "legs"
static func paint(lk: Dictionary, reg: String) -> Dictionary:
	if not lk.on: return {"off": true}
	return lk.reg.get(reg, lk.reg.all)
## kind/name 為貼圖來源，part 為部位節點名（外掛與武器留空）
static func tint(m: ShaderMaterial, src: String, reg: String, lk: Dictionary, body := "", part := "") -> void:
	var p := paint(lk, reg); var ds := []
	if body != "":
		for k: String in lk.mark:
			var s: Dictionary = db().spot.get(body, {}).get(k, {})
			if s and s.p == part and ((k in ["armR", "armL"]) == (reg == "arms")) and ((k in ["legR", "legL"]) == (reg == "legs")): ds.append([s, lk.mark[k]])
	if p.get("off", false) and ds.is_empty(): m.shader = Gfx.MECH; m.set_shader_parameter("paint_k", 0.0); m.set_shader_parameter("sec_k", 0.0); m.set_shader_parameter("glow_tint", 0.0); m.set_shader_parameter("emit", 2.2); return
	m.shader = SH; var L: Array = db().lum.get(src, [.1, .1, 1]); m.set_shader_parameter("lum", Vector3(maxf(L[0], .01), maxf(L[1], .01), L[2])); m.set_shader_parameter("tm", Gfx.tex("tex/mark.webp")); m.set_shader_parameter("stock", 1.0 if p.get("off", false) else 0.0)
	if not p.get("off", false):
		for c in ["pri", "sec", "pat", "glow"]: m.set_shader_parameter(c, DB.hex(p[c]))
		m.set_shader_parameter("kind", p.k); m.set_shader_parameter("size", p.ks); m.set_shader_parameter("fin", FIN[p.fin][2]); m.set_shader_parameter("wear", p.wear); m.set_shader_parameter("dirt", p.dirt); m.set_shader_parameter("glow_tint", .75); m.set_shader_parameter("emit", 1.5)
	else: m.set_shader_parameter("emit", 2.2); m.set_shader_parameter("wear", 0.0); m.set_shader_parameter("dirt", 0.0); m.set_shader_parameter("glow_tint", 0.0)
	var o := PackedVector4Array(); var r := PackedVector3Array(); var u := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedVector3Array()
	for i in 2:
		if i >= ds.size(): o.append(Vector4.ZERO); r.append(Vector3.ZERO); u.append(Vector3.ZERO); n.append(Vector3.ZERO); c.append(Vector3.ZERO); continue
		var s: Dictionary = ds[i][0]; var v: int = ds[i][1]; var id := []; var sz: float = clampf(s.s * 1.1, .75, 1.7)
		if v == 0: for ch in lk.num as String: id.append(CHARS.find(ch))
		else: id = [36 + v - 100] if v < 200 else [48 + v - 200]
		if id.is_empty(): id = [-1]
		var w: float = sz if id.size() < 3 else sz * 1.15; var h: float = sz if id.size() == 1 else w / id.size() / .72; var q := DB.v3(s.o); o.append(Vector4(q.x, q.y, q.z, id.size())); r.append(DB.v3(s.r) / w); u.append(DB.v3(s.u) / h); n.append(DB.v3(s.n)); id.resize(3); c.append(Vector3(id[0], id[1] if id[1] != null else -1, id[2] if id[2] != null else -1))
	for x: Array in [["mo", o], ["mr", r], ["mu", u], ["mn", n], ["mc", c]]: m.set_shader_parameter(x[0], x[1])
	m.set_shader_parameter("mcol", DB.hex(lk.mcol))


# ── 外掛裝備 ──
static func box(b: String, n: String) -> AABB:
	var k := b + "/" + n
	if not _aabb.has(k): var d := Gfx.meshes("mech", b); _aabb[k] = d[n].mesh.get_aabb() if d.has(n) else AABB(Vector3(-1, 0, -1), Vector3(2, 3, 2))
	return _aabb[k]
static func mount(rig: Rig, lk: Dictionary) -> void:
	for k: String in lk.add: _add(rig, lk.add[k])
static func _add(g: Rig, id: String) -> void:
	var t := box(g.spec.core, "torso"); var bz := t.position.z; var top := t.end.y; var mid := t.position.y + t.size.y * .55; var put := func(n: String, to: Node3D, p: Vector3, r: Vector3, s := 1.0) -> Node3D: var h := Node3D.new(); to.add_child(h); h.position = p; h.basis = Basis(Vector3.BACK, deg_to_rad(r.z)) * Basis(Vector3.UP, deg_to_rad(r.y)) * Basis(Vector3.RIGHT, deg_to_rad(r.x)); h.scale = Vector3.ONE * s; g._prop(n, h); return h
	match id:
		"backblade": put.call("katana", g.chest, Vector3(1.0, mid + 2.0, bz - .25), Vector3(0, 90, 148), .92)
		"backgreat": put.call("greatsword", g.chest, Vector3(.9, mid + 2.2, bz - .35), Vector3(0, 90, 150), .9)
		"backtwin": for x in [-1.0, 1.0]: put.call("katana", g.chest, Vector3(1.15 * x, mid + 1.9, bz - .25 - .12 * x), Vector3(0, 90 * x, 146 * x), .85)
		"backgun": put.call("rifle", g.chest, Vector3(-.3, mid, bz - .3), Vector3(-62, 90, 0), .9)
		"backrail": put.call("railgun", g.chest, Vector3(-.4, mid - .1, bz - .35), Vector3(-60, 90, 0), .85)
		"backpods": for x in [-1.0, 1.0]: put.call("pod", g.chest, Vector3(.85 * x, mid - .4, bz - .5), Vector3(-90, 0, 0), .62)
		"shields", "drones", "plates", "shogplates":
			for i in 2:
				var a: Dictionary = g.arms[i]; var x: float = a.x; var b := box(g.spec.arms, "uarm_R" if i == 0 else "uarm_L"); var S: Node3D = a.s; var v := (a.a as Vector3).normalized(); var out := Vector3(x, 0, 0) - v * v.x * x; out = out.normalized() if out.length() > .3 else Vector3.UP
				var ext := 0.0
				for q in 8: ext = maxf(ext, (b.get_endpoint(q) as Vector3).dot(out))
				var bs := Basis((-v).cross(out), -v, out); var h := Node3D.new(); S.add_child(h); h.basis = bs; h.position = out * ext * .92 + v * .55
				match id:
					"shields": put.call("shield", h, Vector3(0, 0, .12), Vector3(0, 0, 0), .52)
					"drones": put.call("funnel", h, Vector3(0, .9, .1), Vector3(-90, 0, 0), .8)
					_:
						var sr := "samurai" if id == "plates" else "shogun"; h.position = Vector3.ZERO; h.basis = Basis.IDENTITY; var pt := "uarm_R" if i == 0 else "uarm_L"; var m := g._part(sr, pt, h); m.quaternion = Rig.arc(DB.joint(sr, "elb_" + pt.right(1)) - DB.joint(sr, "sho_" + pt.right(1)), v); m.scale = Vector3.ONE * 1.06
		"hipsmg", "hipshot", "hipblade":
			var hb := box(g.spec.legs, "thigh_R"); var ln: float = (g.legs[0].a as Vector3).length()
			for i in (2 if id != "hipblade" else 1):
				var j := 1 - i; var L: Dictionary = g.legs[j]; var x := signf((L.H as Vector3).x); var w := box(g.spec.legs, "thigh_L" if j else "thigh_R"); var ex := maxf(absf(w.position.x), absf(w.end.x))
				if id == "hipblade": put.call("tachi", g.body, Vector3(x * (absf(L.H.x) + ex + .05), L.H.y + .5, .9), Vector3(-112, 0, 0), .8)
				else: put.call("smg" if id == "hipsmg" else "shotgun", L.h, Vector3(x * (ex + .08), -.35 * minf(ln, 3), 0), Vector3(82, 0, 0), .72 if id == "hipsmg" else .66)
		"whip": _whip(g, Vector3(t.end.x * .55, top - .25, bz * .55), 4.2, .1)
		"whip2": for x in [-1.0, 1.0]: _whip(g, Vector3(t.end.x * .6 * x, top - .25, bz * .5), 3.6 - x * .5, .12 * x)
		"mast": _mast(g, Vector3(t.position.x * .5, top - .3, bz * .6))
static func _steel() -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = Color(.11, .115, .12); m.metallic = .5; m.roughness = .5; return m
static func _rod(to: Node3D, p: Vector3, l: float, r0: float, r1: float, m: Material) -> MeshInstance3D: var c := CylinderMesh.new(); c.bottom_radius = r0; c.top_radius = r1; c.height = l; c.radial_segments = 8; c.rings = 1; var i := MeshInstance3D.new(); i.mesh = c; i.material_override = m; to.add_child(i); i.position = p + Vector3(0, l / 2, 0); return i
static func _whip(g: Rig, p: Vector3, l: float, tilt: float) -> void: var h := Node3D.new(); g.chest.add_child(h); h.position = p; h.rotation = Vector3(-.14, 0, -tilt); h.set_meta("whip", l); var m := _steel(); _rod(h, Vector3.ZERO, .45, .11, .085, m); _rod(h, Vector3(0, .45, 0), .3, .055, .055, m); _rod(h, Vector3(0, .7, 0), l, .032, .012, m); g.whips.append(h)
static func _mast(g: Rig, p: Vector3) -> void:
	var h := Node3D.new(); g.chest.add_child(h); h.position = p; var m := _steel(); _rod(h, Vector3.ZERO, 1.9, .1, .07, m)
	for i in 3: var a := _rod(h, Vector3(0, .95 + i * .36, 0), 1.0 - i * .22, .03, .03, m); a.rotation.z = PI / 2; a.position = Vector3(0, .95 + i * .36, 0)
	var b := _rod(h, Vector3(0, 1.9, 0), .3, .13, .13, m); b.position.y = 2.0; _rod(h, Vector3(.2, .9, 0), 2.6, .022, .01, m)
