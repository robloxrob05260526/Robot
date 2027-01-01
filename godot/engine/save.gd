extends Node
## 存檔與養成：格式沿用網頁舊版（v1），舊進度碼可直接匯入。含裝備數值、強化、抽卡、結算、成就

signal changed
const KEY := "steel-firmament-save-v1"; const FILE := "user://save.json"
const SLOTS := ["head", "core", "arms", "legs", "booster", "generator", "right", "left", "shoulder"]
var s := {}; var web := OS.has_feature("web"); var _cloud := false; var _push_t := 0.0


func _ready() -> void: s = _load(); base_power = frame(blank()).power; if_cloud()
func blank() -> Dictionary:
	var ids := ["h_van", "c_van", "a_van", "l_van", "b_van", "g_van", "r_rifle", "w_blade", "s_missile"]; var items := []; var eq := {}
	for i in ids.size(): items.append({"uid": i + 1, "id": ids[i], "lv": 0, "rar": 0, "aff": []}); eq[DB.parts[ids[i]].slot] = i + 1
	var ld := {}
	for f in DB.frames: ld[f] = [null, null, null]
	return {"v": 1, "at": 0, "credits": 6000, "alloy": 20, "chips": 0, "exp": 0, "lv": 1, "tp": 0, "items": items, "next": 10, "eq": eq, "presets": [null, null, null], "paint": (DB.paints[0].paint as Dictionary).duplicate(), "talents": {}, "clear": {}, "arena": 0, "endless": 0, "score": 0, "custom": false, "look": Look.blank(), "looks": [null, null, null, null], "look_got": [], "look_seen": [],
		"stats": {"kills": 0, "bosses": 0, "dodges": 0, "staggers": 0, "melee": 0, "sorties": 0, "wins": 0, "dmg": 0, "upgrades": 0, "time": 0, "ods": 0, "vw": 0, "vl": 0}, "ach": {}, "shop": {"day": "", "items": [], "sold": []}, "daily": "", "tut": false, "sk": {"own": {}, "load": ld, "tix": 10, "sr": 0, "ur": 0, "n": 0},
		"set": {"q": 1, "qset": false, "music": .6, "sfx": .85, "sens": 1.0, "invert": false, "shake": 1.0, "autoLock": true, "autoFire": false, "numbers": true, "vibrate": true, "view": 0, "walk": false, "nick": "", "keys": {}, "full": true, "pc": false, "hd": false, "lefty": false, "btn": 1.0, "op": .9, "pos": {}}}


## 驗證並補齊匯入或舊版存檔；格式不符回傳空字典
func sanitize(r: Variant) -> Dictionary:
	if not (r is Dictionary) or int(r.get("v", 0)) != 1 or not (r.get("items") is Array): return {}
	var n := blank(); var seen := {}
	var num := func(v: Variant, d: float) -> float: return float(v) if (v is float or v is int) and is_finite(v) and v >= 0 else d
	var item := func(i: Variant) -> Variant:
		if not (i is Dictionary) or not DB.parts.has(i.get("id", "")) or seen.has(int(i.get("uid", -1))) or not i.has("uid"): return null
		seen[int(i.uid)] = true; var af := []
		for a in (i.aff if i.get("aff") is Array else []):
			if a is Array and a.size() == 2 and DB.affix.has(a[0]) and af.size() < 4: af.append([a[0], num.call(a[1], 0)])
		return {"uid": int(i.uid), "id": i.id, "lv": mini(DB.max_lv, int(num.call(i.get("lv"), 0))), "rar": mini(3, int(num.call(i.get("rar"), 0))), "aff": af, "lock": bool(i.get("lock", false)), "isNew": bool(i.get("isNew", false))}
	var o := n.duplicate(true); o.items = []
	for i in r.items:
		var x: Variant = item.call(i)
		if x: o.items.append(x)
	for b: Dictionary in n.items:
		if not o.items.any(func(i: Dictionary) -> bool: return i.id == b.id):
			while seen.has(b.uid): b.uid += 1000
			seen[b.uid] = true; o.items.append(b)
	for k: String in SLOTS:
		var u := int(num.call((r.get("eq", {}) as Dictionary).get(k), -1)); var fit: Array = o.items.filter(func(i: Dictionary) -> bool: return DB.parts[i.id].slot == k); o.eq[k] = u if fit.any(func(i: Dictionary) -> bool: return i.uid == u) else fit[0].uid
	for k in ["at", "credits", "alloy", "chips", "exp", "tp", "arena", "endless", "score"]: o[k] = int(num.call(r.get(k), 0))
	o.lv = clampi(int(num.call(r.get("lv"), 1)), 1, 60); o.next = int(num.call(r.get("next"), 10))
	for i: Dictionary in o.items: o.next = maxi(o.next, i.uid + 1)
	for k in ["paint", "talents", "clear", "stats", "ach"]:
		if r.get(k) is Dictionary:
			for q in r[k]:
				if r[k][q] is float or r[k][q] is int: o[k][q] = int(r[k][q])
	for i in 3:
		var p: Variant = r.presets[i] if r.get("presets") is Array and r.presets.size() > i else null
		if p is Dictionary and SLOTS.all(func(k: String) -> bool: return p.has(k) and o.items.any(func(x: Dictionary) -> bool: return x.uid == int(p[k]))): o.presets[i] = p
	if r.get("shop") is Dictionary and r.shop.get("items") is Array:
		o.shop = {"day": str(r.shop.get("day", "")), "items": [], "sold": (r.shop.get("sold", []) as Array).map(func(v: Variant) -> int: return int(v))}
		for i in r.shop.items:
			var x: Variant = item.call(i)
			if x: o.shop.items.append(x)
	o.daily = str(r.get("daily", "")); o.tut = bool(r.get("tut", false)); o.custom = bool(r.get("custom", r.has("paint") and JSON.stringify(o.paint) != JSON.stringify(n.paint)))
	if r.get("look") is Dictionary: o.look = Look.clean(r.look)
	elif o.custom:  # 舊存檔只有三色塗裝
		o.look.on = true
		for k in ["pri", "sec", "glow"]: o.look.reg.all[k] = clampi(int(o.paint[k]), 0, 0xffffff)
	for i in 4: if r.get("looks") is Array and r.looks.size() > i and r.looks[i] is Dictionary: o.looks[i] = Look.clean(r.looks[i])
	for k in ["look_got", "look_seen"]: if r.get(k) is Array: o[k] = r[k].filter(func(v: Variant) -> bool: return v is String).slice(0, 200)
	if r.get("set") is Dictionary:
		for k in o.set:
			if r.set.has(k) and typeof(r.set[k]) == typeof(o.set[k]): o.set[k] = r.set[k]
		o.set.view = clampi(int(num.call(r.set.get("view"), 0)), 0, 1)
		o.set.q = clampi(int(num.call(r.set.get("q"), 1)), 0, 2)
	if r.get("sk") is Dictionary:
		var b: Dictionary = r.sk
		for k in b.get("own", {}):
			if DB.skills.has(k): o.sk.own[k] = clampi(int(num.call(b.own[k], 0)), 1, 5)
		for f in DB.frames:
			var l: Variant = b.get("load", {}).get(f)
			if l is Array:
				for i in mini(3, l.size()):
					if l[i] is String and o.sk.own.has(l[i]) and not o.sk.load[f].has(l[i]): o.sk.load[f][i] = l[i]
		for k in ["tix", "sr", "ur", "n"]: o.sk[k] = int(num.call(b.get(k), 0))
	return o


func _load() -> Dictionary:
	var t: Variant = JavaScriptBridge.eval("try{localStorage.getItem('%s')}catch(e){null}" % KEY) if web else (FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else null)
	var r := sanitize(JSON.parse_string(t)) if t is String and t != "" else {}
	return r if r.size() else blank()
func store() -> void:
	s.at = int(Time.get_unix_time_from_system() * 1000); var t := JSON.stringify(s)
	if web: JavaScriptBridge.eval("try{localStorage.setItem('%s',%s)}catch(e){}" % [KEY, JSON.stringify(t)]); JavaScriptBridge.eval("window.sfPush&&window.sfPush(%d,%s)" % [s.at, JSON.stringify(t)])
	else: var f := FileAccess.open(FILE, FileAccess.WRITE); f.store_string(t); f.close()
	changed.emit()
## 網頁版另以私人資料庫跨裝置備份；頁面腳本取得雲端進度後放在 window.sfCloud
func if_cloud() -> void:
	if not web: return
	for i in 40:
		await get_tree().create_timer(.5).timeout; var t: Variant = JavaScriptBridge.eval("window.sfCloud||''")
		if t is String and t != "":
			JavaScriptBridge.eval("window.sfCloud=''"); var r := sanitize(JSON.parse_string(t))
			if r.size() and r.at > s.at: s = r; changed.emit()
			return
func encode() -> String: return "SF1." + Marshalls.utf8_to_base64(JSON.stringify(s))
func decode(t: String) -> Dictionary:
	t = t.strip_edges()
	return sanitize(JSON.parse_string(Marshalls.base64_to_utf8(t.substr(4)))) if t.begins_with("SF1.") else {}


# ── 裝備數值 ──
func item(uid: int) -> Dictionary:
	for i: Dictionary in s.items:
		if i.uid == uid: return i
	return {}
func worn(k: String, sv := s) -> Dictionary:
	for i: Dictionary in sv.items:
		if i.uid == int(sv.eq[k]): return i
	return {}
func is_worn(uid: int) -> bool: return SLOTS.any(func(k: String) -> bool: return int(s.eq[k]) == uid)
func mul(i: Dictionary) -> float: return (1 + i.lv * .07) * DB.rarity[i.rar].mul / DB.rarity[DB.parts[i.id].rarity].mul
func stats(i: Dictionary) -> Dictionary:
	var m := mul(i); var o := {}; var st: Dictionary = DB.parts[i.id].stats
	for k: String in st: o[k] = st[k] if DB.lower_better.has(k) else st[k] * (1 + (m - 1) * .3 if k in ["speed", "boost", "dash", "lift", "aim", "lockSpd", "lock"] else m)
	return o
func weapon(i: Dictionary) -> Dictionary:
	var w: Dictionary = DB.parts[i.id].get("weapon", {})
	if w.is_empty(): return w
	w = w.duplicate(); w.dmg *= mul(i); w.impact *= 1 + (mul(i) - 1) * .4; return w
func talent(id: String, sv := s) -> float:
	for t: Dictionary in DB.talents:
		if t.id == id: return float(sv.talents.get(id, 0)) * t.per
	return 0.0
func talent_open(t: Dictionary) -> bool:
	var l: Array = DB.talents.filter(func(x: Dictionary) -> bool: return x.branch == t.branch); var i := l.find(t); return i == 0 or int(s.talents.get(l[i - 1].id, 0)) >= 2


## 整機數值；sv 可傳入改過 eq 的副本以預覽換裝
func frame(sv := s) -> Dictionary:
	var st := {"ap": 0.0, "defK": 0.0, "defE": 0.0, "defX": 0.0, "stability": 300.0, "weight": 0.0, "speed": 0.0, "load": 0.0, "boost": 0.0, "dash": 0.0, "dashEn": 0.0, "lift": 0.0, "enCap": 0.0, "enRegen": 0.0, "lock": 0.0, "lockSpd": 0.0, "aim": 0.0}; var a := {}; var cnt := {}
	for k in DB.affix: a[k] = 0.0
	for k: String in SLOTS:
		var i := worn(k, sv); var x := stats(i)
		for q in x: st[q] += x[q]
		for q: Array in i.aff: a[q[0]] += q[1]
		var se: String = DB.parts[i.id].series; cnt[se] = cnt.get(se, 0) + 1
	var t := func(id: String) -> float: return talent(id, sv)
	var two := func(x: String) -> bool: return cnt.get(x, 0) >= 2
	var four := func(x: String) -> bool: return cnt.get(x, 0) >= 4
	var lv: float = 1 + (sv.lv - 1) * .008; st.ap *= (1 + (a.ap + t.call("ap")) / 100 + (.12 if two.call("bastion") else 0.0)) * lv; var df: float = 1 + (a.def + t.call("def")) / 100
	for k in ["defK", "defE", "defX"]: st[k] *= df
	st.stability *= 1 + t.call("stability") / 100; st.enRegen *= 1 + (a.regen + t.call("regen")) / 100 + (.2 if two.call("seraph") else 0.0)
	var over: float = st.weight / st.load; var slow := maxf(.55, 1 - (over - 1) * .9) if over > 1 else 1 + (1 - over) * .12; var sp: float = (1 + (a.speed + t.call("speed")) / 100 + (.08 if two.call("azure") else 0.0)) * slow
	st.speed *= sp; st.boost *= sp; st.dash *= .5 + .5 * sp; st.lift *= .6 + .4 * slow
	var m := {"dmg": (1 + (a.dmg + t.call("dmg")) / 100 + (.1 if four.call("vanguard") else 0.0)) * lv, "rate": 1 + a.rate / 100, "reload": 1 + (a.reload + t.call("reload")) / 100 + (.12 if two.call("vanguard") else 0.0), "crit": .05 + (a.crit + t.call("crit")) / 100 + (.12 if four.call("yaksha") else 0.0), "critDmg": 1.5 + (a.critDmg + t.call("critDmg")) / 100,
		"melee": 1 + (a.melee + t.call("melee")) / 100 + (.2 if two.call("yaksha") else 0.0), "impact": 1 + a.impact / 100, "od": 1 + (a.od + t.call("od")) / 100, "eng": 1.18 if four.call("seraph") else 1.0, "taken": (1 - t.call("taken") / 100) * (.88 if four.call("bastion") else 1.0), "heal": t.call("heal") / 100 + (.05 if four.call("yaksha") else 0.0), "odTime": 8 + t.call("odTime") + (3.0 if four.call("seraph") else 0.0), "speed": 1.0, "dashCost": (1 - t.call("dashCost") / 100) * (.7 if four.call("azure") else 1.0)}
	st.mods = m; st.right = weapon(worn("right", sv)); st.left = weapon(worn("left", sv)); st.shoulder = weapon(worn("shoulder", sv)); st.over = over
	var dps := func(w: Dictionary) -> float: return 220.0 if w.kind == "shield" else w.dmg * w.count * w.mag / (w.mag / maxf(.4, w.rate) + w.reload) * (12 if w.kind == "funnel" else 1)
	var off: float = (dps.call(st.right) + dps.call(st.left) * .8 * (m.melee if st.left.kind == "melee" else 1.0) + dps.call(st.shoulder) * .8) * m.dmg * (1 + m.crit * (m.critDmg - 1)); var ehp: float = st.ap * (1 + (st.defK + st.defE + st.defX) / 300) / m.taken
	st.power = roundi(sqrt(off * ehp) * .62 + st.boost * 6 + st.enRegen * 5); st.sets = []
	for k in cnt:
		if cnt[k] >= 2: st.sets.append({"series": k, "n": cnt[k]})
	return st
func spec(sv := s) -> Dictionary:
	var g := func(k: String) -> String: return DB.KIT[DB.parts[worn(k, sv).id].series]
	var w := func(k: String) -> String: return DB.parts[worn(k, sv).id].weapon.model
	var o := {"head": g.call("head"), "core": g.call("core"), "arms": g.call("arms"), "legs": g.call("legs"), "right": w.call("right"), "left": w.call("left"), "shoulder": w.call("shoulder")}
	Look.dress(o, sv.look.duplicate(true), DB.parts[worn("right", sv).id].weapon, DB.parts[worn("left", sv).id].weapon, DB.parts[worn("shoulder", sv).id].weapon); return o


# ── 養成 ──
func can(c: Dictionary) -> bool: return s.credits >= c.get("credits", 0) and s.alloy >= c.get("alloy", 0) and s.chips >= c.get("chips", 0)
func pay(c: Dictionary) -> bool:
	if not can(c): return false
	s.credits -= int(c.get("credits", 0)); s.alloy -= int(c.get("alloy", 0)); s.chips -= int(c.get("chips", 0)); return true
func exp_need(lv: int) -> int: return roundi(120 + lv * 70 + lv * lv * 9)
func add_exp(n: int) -> int:
	s.exp += n; var up := 0
	while s.lv < 60 and s.exp >= exp_need(s.lv): s.exp -= exp_need(s.lv); s.lv += 1; s.tp += 1; up += 1
	return up
func up_cost(i: Dictionary) -> Dictionary: return {"credits": roundi(420 * (1 + i.rar * .6) * pow(i.lv + 1, 1.45) / 10) * 10, "alloy": roundi((3 + i.lv * 2.2) * (1 + i.rar * .4)), "chips": ceili((i.lv - 4) * (1 + i.rar * .5)) if i.lv >= 5 else 0}
func upgrade(i: Dictionary) -> bool:
	if i.lv >= DB.max_lv or not pay(up_cost(i)): return false
	i.lv += 1; s.stats.upgrades += 1; store(); return true
func scrap_value(i: Dictionary) -> Dictionary: return {"credits": roundi((DB.parts[i.id].price * .18 + 400 + i.lv * 300) / 10) * 10, "alloy": roundi((5 + i.lv * 3) * (1 + i.rar * .9)), "chips": i.rar - 1 if i.rar >= 2 else 0}
func can_scrap(i: Dictionary) -> bool: return not i.get("lock", false) and not is_worn(i.uid) and s.items.filter(func(x: Dictionary) -> bool: return DB.parts[x.id].slot == DB.parts[i.id].slot).size() > 1
func scrap(i: Dictionary) -> bool:
	if not can_scrap(i): return false
	var v := scrap_value(i); s.items.erase(i)
	for q in 3:
		if s.presets[q] and (s.presets[q] as Dictionary).values().any(func(u: Variant) -> bool: return int(u) == i.uid): s.presets[q] = null
	s.credits += v.credits; s.alloy += v.alloy; s.chips += v.chips; store(); return true
func roll_affixes(rar: int) -> Array:
	var k: Array = DB.affix.keys(); var out := []
	for n in rar + (1 if randf() < .35 else 0): var a: String = k.pop_at(randi() % k.size()); var d: Dictionary = DB.affix[a]; out.append([a, roundi(randf_range(d.min, d.max) * (1 + rar * .12))])
	return out
func reroll_cost(i: Dictionary) -> Dictionary: return {"credits": 2500 + i.rar * 2500, "chips": 1 + i.rar}
func roll_item(tier: int, luck: float) -> Dictionary:
	var x := randf() * 100; var ur := .6 + luck * 1.6 + tier * .7; var ssr := 6 + luck * 6 + tier * 2.5; var sr := 30 + luck * 8 + tier * 4; var rar := 3 if x < ur else 2 if x < ur + ssr else 1 if x < ur + ssr + sr else 0
	var pool: Array = DB.parts_list.filter(func(p: Dictionary) -> bool: return p.tier <= mini(3, tier) and p.rarity <= rar); var top := pool.filter(func(p: Dictionary) -> bool: return p.rarity >= rar - 1)
	if top.size(): pool = top
	s.next += 1; return {"uid": s.next - 1, "id": pool.pick_random().id, "lv": 0, "rar": rar, "aff": roll_affixes(rar), "isNew": true}
func buy_price(i: Dictionary) -> int: return roundi(maxf(4800, DB.parts[i.id].price) * DB.rarity[i.rar].mul * (1 + (i.rar - DB.parts[i.id].rarity) * .45) / 100) * 100
func today() -> String: var d := Time.get_date_dict_from_system(); return "%d-%d-%d" % [d.year, d.month, d.day]
func refresh_shop() -> void:
	if s.shop.day == today() and s.shop.items.size(): return
	var items := []
	for g in 60:
		if items.size() >= 6: break
		var i := roll_item(maxi(1, tier_of()), 1)
		if DB.parts[i.id].tier > 0 and not items.any(func(x: Dictionary) -> bool: return x.id == i.id): i.isNew = false; items.append(i)
	s.shop = {"day": today(), "sold": [], "items": items}; store()


# ── 進度 ──
func stars(id: String, d := 0) -> int: return int(s.clear.get("%s:%d" % [id, d], 0))
func mission_open(i: int) -> bool: return i == 0 or stars(DB.missions[i - 1].id) > 0
func next_mission() -> int:
	for i in DB.missions.size():
		if stars(DB.missions[i].id) == 0: return i
	return -1
func tier_of() -> int:
	var t := 1
	for c in 3:
		if DB.missions.all(func(m: Dictionary) -> bool: return int(m.ch) != c or stars(m.id) > 0): t += 1
	return mini(3, t)
var base_power := 0.0
func rec_power(p: float, d: int) -> int: return roundi(base_power * .94 * sqrt(p * (.7 + .3 * p) * DB.diffs[d].hp * DB.diffs[d].dmg) / 10) * 10


## o：{kind: mission/arena/endless, id, diff, i, theme}
func make_cfg(o: Dictionary) -> Dictionary:
	var fr := frame()
	if s.look.beam >= 0: for k in ["right", "left", "shoulder"]: if fr[k].has("color"): fr[k].color = s.look.beam
	var c := {"frame": fr, "spec": spec(), "skills": battle_skills(), "sortie": o, "tutorial": false, "ally": false, "time": 0.0, "mid": [], "outro": [], "intro": [], "diff": 0, "waves": []}
	match o.kind:
		"mission":
			for m: Dictionary in DB.missions:
				if m.id == o.id: c.merge(m, true); c.diff = o.diff; c.obj = m.obj; c.tutorial = m.id == "m1" and not s.tut
		"arena": var a: Dictionary = DB.arena[o.i]; var e: Dictionary = DB.enemies[a.id]; c.merge({"theme": a.theme, "seed": 40 + o.i, "obj": "duel", "power": a.power, "title": "第 %d 位・%s" % [8 - o.i, e.name], "goal": "擊敗" + e.name, "waves": [{a.id: 1}]}, true)
		_: c.merge({"theme": o.theme, "seed": randi() % 999, "obj": "endless", "power": 1.0, "title": "無盡戰線", "goal": "盡可能存活"}, true)
	return c


func settle(o: Dictionary, r: Dictionary) -> Dictionary:
	var out := {"credits": 0.0, "alloy": 0.0, "chips": 0.0, "exp": 0.0, "tix": 0, "items": [], "up": 0, "first": false, "best": false}; var st: Dictionary = s.stats; var tier := tier_of()
	st.kills += r.kills; st.bosses += r.bosses; st.dmg += int(r.dmg); st.time += int(r.time); st.sorties += 1; st.wins += 1 if r.win else 0; s.score = maxi(s.score, r.score)
	for k in ["dodges", "staggers", "melee", "ods"]: st[k] += r.stats.get(k, 0)
	match o.kind:
		"mission":
			var m: Dictionary = DB.missions.filter(func(x: Dictionary) -> bool: return x.id == o.id)[0]; var D: Dictionary = DB.diffs[o.diff]; var key := "%s:%d" % [o.id, o.diff]
			if r.win:
				out.first = not s.clear.has(key); out.best = r.stars > int(s.clear.get(key, 0)); var k: float = D.rew * (1.5 if out.first else .75) * (1 + (r.stars - 1) * .1); var boss: bool = m.obj == "boss"; out.credits = m.credits * k; out.alloy = m.alloy * k; out.chips = m.chips * k; out.exp = m.exp * D.rew; s.clear[key] = maxi(int(s.clear.get(key, 0)), r.stars); out.tix = (3 if out.first else 1) + (1 if boss else 0) + int(o.diff)
				if o.id == "m1": s.tut = true
				for i in (1 if out.first or boss or randf() < .65 else 0) + (1 if boss and out.first else 0): out.items.append(roll_item(clampi(int(m.ch) + (1 if boss else 0), 1, 3), D.luck + (.6 if boss else 0.0)))
			else: var k: float = minf(.3, .06 + r.kills * .03) * D.rew; out.credits = m.credits * k; out.alloy = m.alloy * k; out.exp = m.exp * k
		"arena":
			var a: Dictionary = DB.arena[o.i]
			if r.win:
				out.first = o.i >= s.arena; var k := 1.0 if out.first else .35; out.credits = a.credits * k; out.chips = a.chips * k; out.alloy = (10 + o.i * 6) * k; out.exp = a.exp * k; out.tix = 4 if out.first else 1; s.arena = maxi(s.arena, o.i + 1)
				if out.first: out.items.append(roll_item(mini(3, 1 + int(o.i / 2.5)), 1.2))
			else: out.credits = 500; out.exp = 30
		_:
			var w := maxi(0, r.wave - 1); out.best = w > s.endless; s.endless = maxi(s.endless, w); out.credits = w * (700 + w * 90); out.alloy = w * 3; out.chips = w / 3; out.tix = w / 3; out.exp = w * (45 + w * 4)
			for i in mini(4, w / 5): out.items.append(roll_item(tier, .5 + w * .05))
	out.credits = roundi(out.credits / 10.0) * 10
	for k in ["alloy", "chips", "exp"]: out[k] = roundi(out[k])
	s.credits += out.credits; s.alloy += out.alloy; s.chips += out.chips; s.sk.tix += out.tix; out.up = add_exp(out.exp); s.items.append_array(out.items); store(); return out


func ach_now(id: String) -> int:
	var st: Dictionary = s.stats; var cl := func(d: int) -> int: return DB.missions.filter(func(m: Dictionary) -> bool: return stars(m.id, d) > 0).size()
	match id:
		"k50", "k300", "k1000": return st.kills
		"b1", "b10": return st.bosses
		"dg": return st.dodges
		"sg": return st.staggers
		"od": return st.ods
		"c4", "c12": return cl.call(0)
		"h12": return cl.call(1)
		"n12": return cl.call(2)
		"st": return DB.missions.reduce(func(a: int, m: Dictionary) -> int: return a + stars(m.id), 0)
		"ar": return s.arena
		"en10", "en25": return s.endless
		"up": return st.upgrades
		"mx": return s.items.reduce(func(a: int, i: Dictionary) -> int: return maxi(a, i.lv), 0)
		"ur": return s.items.filter(func(i: Dictionary) -> bool: return i.rar == 3).size()
		"sk6", "sk": return s.sk.own.size()
		"lv": return s.lv
	return 0
func can_claim(a: Dictionary) -> bool: return not s.ach.has(a.id) and ach_now(a.id) >= a.goal
func claim(a: Dictionary) -> void:
	if can_claim(a): s.ach[a.id] = 1; s.credits += int(a.credits); s.chips += int(a.chips); store()
func claim_daily() -> Dictionary:
	if s.daily == today(): return {}
	s.daily = today(); var t := tier_of(); var g := {"credits": 3000 + t * 2500, "alloy": 10 + t * 8, "chips": 1 + t, "tix": 3}; s.credits += g.credits; s.alloy += g.alloy; s.chips += g.chips; s.sk.tix += 3; store(); return g


# ── 技能與抽取 ──
func frame_of() -> String: return DB.parts[worn("core").id].series
func battle_skills() -> Array: return s.sk.load[frame_of()].map(func(id: Variant) -> Variant: return {"id": id, "lv": s.sk.own.get(id, 1)} if id else null)
func sk_power(d: Dictionary, lv: int) -> float: return d.k * (1 + .15 * (lv - 1))
func sk_cd(d: Dictionary, lv: int) -> float: return d.cd * (1 - .04 * (lv - 1))
func equip_skill(f: String, slot: int, id: String) -> void:
	var l: Array = s.sk.load[f]; var at := l.find(id)
	if at >= 0: l[at] = l[slot]
	l[slot] = id; store()
func draw_cost(n: int) -> Dictionary: var t := mini(int(s.sk.tix), n); return {"tix": t, "credits": (n - t) * int(DB.gacha.TICKET_PRICE)}
func draw(n: int) -> Array:
	var c := draw_cost(n); var out := []
	if not pay({"credits": c.credits}): return out
	s.sk.tix -= c.tix
	for q in n:
		var k: Dictionary = s.sk; var x := randf() * 100; var R: Dictionary = DB.gacha.RATE; var rar := 3 if x < R["3"] else 2 if x < R["3"] + R["2"] else 1 if x < R["3"] + R["2"] + R["1"] else 0
		if k.ur + 1 >= DB.gacha.PITY_UR: rar = 3
		elif k.sr + 1 >= DB.gacha.PITY_SR and rar < 1: rar = 1
		k.ur = 0 if rar == 3 else k.ur + 1; k.sr = 0 if rar >= 1 else k.sr + 1; k.n += 1; var d: Dictionary = DB.skill_list.filter(func(z: Dictionary) -> bool: return z.rar == rar).pick_random(); var from := int(k.own.get(d.id, 0)); var full := from >= 5; var ch := int(DB.gacha.REFUND[str(rar)]) if full else 0
		if full: s.chips += ch
		else: k.own[d.id] = from + 1
		out.append({"id": d.id, "rar": rar, "from": from, "lv": from if full else from + 1, "chips": ch})
	store(); return out
