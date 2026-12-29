extends Node
## 單項耗時（微秒）
func _ready() -> void:
	Sv.s = Sv.blank(); Sv.s.set.sfx = 0.0; var B := Battle.new(); add_child(B); B.setup(Sv.make_cfg({"kind": "mission", "id": "m1", "diff": 0})); await B.warm(false); B.spawn("grunt", 3); for i in 300: B.update(1 / 60.0, {"mx": 0, "mz": 0, "lx": 0, "ly": 0, "boost": false, "dash": false, "jump": false, "right": false, "left": false, "shoulder": false, "cast": -1, "od": false, "lock": false, "reload": false})
	var P := B.player.center(); var F := B.fx; var e: Unit = B.foes(0)[0]
	var T := {"explode1.6": func() -> void: F.explode(P, 1.6), "explode.6": func() -> void: F.explode(P, .6), "p": func() -> void: F.p(P, P, 1, 1, 1, Color.WHITE), "hit": func() -> void: F.hit(P, Color.RED, 1.9), "muzzle": func() -> void: F.muzzle(P, Vector3.UP, Color.RED, 2), "beam": func() -> void: F.beam(P, P * 2, Color.RED), "scorch": func() -> void: F.scorch(1, 1, 3), "ray": func() -> void: B.arena.ray(P, Vector3(.7, .01, .7), 300), "sees": func() -> void: B.arena.sees(P, e.center()), "push": func() -> void: B.arena.push(P, 2), "floor": func() -> void: B.arena.floor_at(P.x, P.z, P.y), "foes": func() -> void: B.foes(0), "rig": func() -> void: B.player.rig.update(.016), "mech": func() -> void: B.player.tick(.001), "fx.update": func() -> void: F.update(.016), "camera": func() -> void: B._camera(.016), "fly": func() -> void: B._fly(.016), "sparks16": func() -> void: F.sparks(P, 16), "wreck": func() -> void: F.wreck(P, 13), "au": func() -> void: Au.play("boom", P), "make": func() -> void: B._make("grunt", 1, 1).free(), "smoke": func() -> void: F.smoke(P, P, 1, 1, 1, Color.WHITE), "dmg": func() -> void: B.damage(e, 1, 0, "kin", B.player, P)}
	for k: String in T:
		var n := 200; var t0 := Time.get_ticks_usec(); for i in n: T[k].call()
		print("%-12s %7.1f us" % [k, (Time.get_ticks_usec() - t0) / float(n)])
	print("boxes ", B.arena.boxes.size()); get_tree().quit()
