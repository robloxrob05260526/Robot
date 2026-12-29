extends Node
## 自訂資料檢查：驗證、存檔往返、舊存檔轉換、解鎖、數值不受外觀影響。godot --headless --path . res://tests/custom.tscn
var bad := 0
func ok(n: String, v: bool) -> void:
	print("%s  %s" % ["通過" if v else "失敗", n]); if not v: bad += 1
func _ready() -> void:
	Sv.s = Sv.blank(); var s: Dictionary = Sv.s; var js := func(v: Variant) -> Variant: return JSON.parse_string(JSON.stringify(v))
	ok("空白外觀經 JSON 往返不變", JSON.stringify(Look.clean(js.call(Look.blank()))) == JSON.stringify(Look.clean(Look.blank())))
	var L := Look.blank(); L.on = true; L.reg.head = Look.scheme(4); L.reg.erase("gun"); L.num = "A7Z"; L.mark = {"armR": 0, "chest": 105, "back": 215}; L.part = {"head": "samurai", "legs": "titanx", "right": "railgun", "left": "tachi"}; L.add = {"back": "backtwin", "ant": "mast"}; L.beam = Look.BEAM[2][1]
	var C := Look.clean(js.call(L)); ok("完整外觀往返", JSON.stringify(js.call(C)) == JSON.stringify(js.call(L)) and not C.reg.has("gun"))
	var junk := [null, 3, "x", [], {"reg": 4, "mark": [], "part": "a", "add": 1}, {"on": 5, "reg": {"all": {"pri": "red", "k": 99, "fin": -4, "ks": 1e9, "wear": -1}, "head": 7}, "num": "<script>9", "mcol": -5, "beam": 12345, "mark": {"armR": 150, "x": 1, "chest": "0"}, "part": {"arms": "grunt", "head": "../x", "right": "funnel"}, "add": {"back": "whip"}}]
	for j: Variant in junk: var c := Look.clean(j); ok("壞資料 %s" % str(j).left(24), c.reg.all.k < Look.PAT.size() and c.reg.all.fin >= 0 and c.reg.all.ks <= 2.5 and c.part.is_empty() and c.add.is_empty() and c.mark.is_empty() and c.beam == -1)
	var f0: Dictionary = Sv.frame(); s.look = C; ok("外觀不影響戰力與血量", Sv.frame().power == f0.power and Sv.frame().ap == f0.ap)
	var sp := Sv.spec(); ok("外型套用到組裝資料", sp.head == "samurai" and sp.core == "titan" and sp.legs == "titanx" and sp.right == "railgun" and sp.left == "tachi")
	var cf := Sv.make_cfg({"kind": "mission", "id": "m1", "diff": 0}); ok("彈道光色套用且不污染資料庫", int(cf.frame.right.color) == C.beam and int(DB.parts.r_rifle.weapon.color) != C.beam)
	s.looks[1] = C.duplicate(true); var t := Sv.sanitize(js.call(s)); ok("整份存檔往返", JSON.stringify(js.call(t.look)) == JSON.stringify(js.call(C)) and t.looks[1] != null and t.looks[0] == null)
	var old: Dictionary = js.call(Sv.blank()); for k in ["look", "looks", "look_got", "look_seen"]: old.erase(k)
	old.custom = true; old.paint = {"pri": 0x2c62b8, "sec": 0xe4e8ec, "acc": 0, "glow": 0x7effe6}; var o := Sv.sanitize(old); ok("舊存檔的三色塗裝保留", o.look.on and o.look.reg.all.pri == 0x2c62b8); old.custom = false; ok("舊存檔的原廠塗裝保留", not Sv.sanitize(old).look.on)
	Sv.s = Sv.blank(); ok("新玩家的解鎖", Look.open("part:van") and not Look.open("part:yak") and Look.gun_open("rifle") and not Look.gun_open("plasma")); Sv.s.look_got = ["part:yak", "gun:plasma"]; ok("取得過的外型永久保留", Look.open("part:yak") and Look.gun_open("plasma"))
	for k: String in Look.BODY: ok("解鎖說明 " + k, Look.why(Look.BODY[k][2]) != "")
	for k: String in Look.ADD: if Look.why(Look.ADD[k][2]) == "" or not ResourceLoader.exists("res://assets/ui/x_%s.webp" % k): ok("外掛 " + k, false)
	print("全部通過" if bad == 0 else "%d 項失敗" % bad); get_tree().quit(bad)
