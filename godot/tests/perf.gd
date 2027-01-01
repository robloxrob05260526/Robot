extends "res://tests/battle.gd"
## 效能測試：列出邏輯最慢的影格與平均耗時（可搭配繪圖測首次出現的卡頓）
var top := []; var go := false
func _ready() -> void: super(); var t0 := Time.get_ticks_msec(); await B.warm(); print("預熱 %d ms" % (Time.get_ticks_msec() - t0)); go = true; RenderingServer.render_loop_enabled = OS.get_cmdline_user_args().has("draw=1")
func _process(_dt: float) -> void:
	if not go: return
	var n0 := B.units.size(); var t0 := Time.get_ticks_usec(); B.update(1 / 60.0, bot()); var t1 := Time.get_ticks_usec(); RenderingServer.force_draw(false) if RenderingServer.render_loop_enabled else null; var u := (t1 - t0) / 1000.0; var g := (Time.get_ticks_usec() - t1) / 1000.0; ms += int(u * 1000); fr += 1; top.append([u, g, snappedf(B.t, .01), B.units.size() - n0, B.shots.size(), B.units.size()])
	if B.t > lim or B.state == "done":
		var s := top.map(func(x: Array) -> float: return x[0]); s.sort(); print("邏輯 平均 %.2f 中位 %.2f p99 %.2f 最大 %.2f ms，%d 影格" % [ms / 1000.0 / fr, s[s.size() / 2], s[int(s.size() * .99)], s[-1], fr]); top.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0]); print("最慢邏輯 ", top.slice(0, 12)); top.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1]); print("最慢繪圖 ", top.slice(0, 14)); get_tree().quit()
