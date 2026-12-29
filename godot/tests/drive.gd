extends Node
## 操控測試：用真正的鍵盤滑鼠事件駕駛，印出起步、煞車、轉向、瞬衝、改鍵與視角切換的結果
var M: Node; var n := 0; var bad := 0
func key(k: int, on: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e); Input.flush_buffered_events()
func btn(b: int, on: bool) -> void: var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = on; e.position = Vector2(300, 300); Input.parse_input_event(e); Input.flush_buffered_events()
func wait(s: float) -> void: for i in int(s * 60): await get_tree().process_frame
func ok(t: String, c: bool, v: Variant) -> void:
	print("%s %s　%s" % ["OK" if c else "NG", t, v]); bad += 0 if c else 1
func sp() -> float: var v: Vector3 = M.battle.player.vel; return Vector2(v.x, v.z).length()
func _ready() -> void:
	RenderingServer.render_loop_enabled = false; seed(4); Sv.s = Sv.blank(); Sv.s.set.sfx = 0.0; Sv.s.set.music = 0.0; Sv.s.tut = true; M = load("res://main.tscn").instantiate(); add_child(M); await wait(.1); M.start({"kind": "mission", "id": "m5", "diff": 0})
	while M.loading or M.battle.t < 3.4: await get_tree().process_frame
	var B: Battle = M.battle; var p := B.player; p.position = Vector3(0, 0, -20); B.spawn_q.clear(); p.max_hp = 1e7; p.hp = 1e7
	for u: Unit in B.units: if u.team == 1: u.gone = true
	btn(1, true); btn(1, false); ok("第一下點擊只取回滑鼠", M.pad.held.is_empty(), M.pad.held)
	key(KEY_W, true); var a := []; for i in 6: await wait(.1); a.append(snappedf(sp(), .1))
	ok("起步加速", a[0] > 8 and a[5] > p.st.boost * .8, a); var y0 := p.position; key(KEY_W, false); a = []; for i in 6: await wait(.1); a.append(snappedf(sp(), .1))
	ok("放開後滑行減速", a[0] > 20 and a[5] < 12, a); ok("滑行距離", p.position.distance_to(y0) > 5, snappedf(p.position.distance_to(y0), .1)); await wait(.6)
	key(KEY_SHIFT, true); await wait(.05); ok("瞬衝", sp() > p.st.boost * 1.2, snappedf(sp(), .1)); key(KEY_SHIFT, false); await wait(1.0)
	p.energy = 100; key(KEY_W, true); key(KEY_SHIFT, true); await wait(.6); ok("按住瞬衝鍵突進飛行", p.rushing and sp() > p.st.boost * 1.3, [p.rushing, snappedf(sp(), .1), p.st.boost]); key(KEY_SHIFT, false); await wait(.1); ok("放開停止突進", not p.rushing, p.rushing); key(KEY_W, false); await wait(1.2)
	B.lock = null; B.opt.autoLock = false; B.cy = wrapf(B.cy + 1.5, -PI, PI); a = []; for i in 5: await wait(.08); a.append(snappedf(absf(wrapf(B.cy - p.yaw, -PI, PI)), .01))
	ok("上身轉向有重量", a[0] > .4 and a[4] < .25, a); var h: float = absf(wrapf(p.rig._hw - p.yaw, -PI, PI)); await wait(1.0); ok("下盤隨後踏步跟上", h > .3 and absf(wrapf(p.rig._hw - p.yaw, -PI, PI)) < .52, [snappedf(h, .01), snappedf(absf(wrapf(p.rig._hw - p.yaw, -PI, PI)), .01)])
	key(KEY_V, true); key(KEY_V, false); await wait(.5); ok("切換駕駛艙", B.fpv > .9 and B.cockpit.visible, B.fpv); key(KEY_V, true); key(KEY_V, false); await wait(.5); ok("切回機外", B.fpv < .1, B.fpv)
	Sv.s.set.keys = {"jump": KEY_X}; Pad.rebind(); key(KEY_X, true); await wait(.4); ok("改鍵後升空", p.position.y > 3, snappedf(p.position.y, .1)); key(KEY_X, false); var tr := []; for i in 10: await wait(.2); tr.append([snappedf(p.position.y, .1), snappedf(p.vel.y, .1), snappedf(sp(), .1)])
	ok("落地", p.grounded, tr)
	p.position = Vector3(0, B.arena.floor_at(0, -20, 90), -20); p.vel = Vector3.ZERO; await wait(.3); key(KEY_C, true); key(KEY_C, false); key(KEY_D, true); await wait(1.0); ok("步行模式", sp() < p.st.speed * 1.15 and sp() > 5, [snappedf(sp(), .1), p.st.speed]); key(KEY_D, false)
	M.pad.free_mouse = true; btn(1, true); await wait(.3); ok("左鍵射擊", p.right.ammo < p.right.w.mag, [p.right.ammo, p.right.rel, p.stag_t, M.pad.held, p.melee, B.units.size(), p.broken]); btn(1, false); key(KEY_R, true); key(KEY_R, false); await wait(.1); ok("R 裝填", p.right.rel > 0, p.right.rel)
	B._born("heavy"); await wait(.5)
	for e: Unit in B.units: if e.team == 1 and e is Mech and not e.gone:
		var n0: int = e.broken.size(); e.max_hp = 5000; e.hp = 5000; for i in 12: B.damage(e, 330, 10, "kin", p, e.center() + Vector3([-3, 3, 0][i % 3], 2, 0), false, true)
		ok("部位破壞", e.broken.size() > n0, [e.broken, e.breakable, e.hp, e.name, e.inv, e.guard_on]); break
	key(KEY_ESCAPE, true); await wait(.1); ok("Esc 暫停", B.paused, B.paused); print("失敗 %d 項" % bad); get_tree().quit()
