class_name Unit extends Node3D
## 戰場單位基底：血量、姿態條、失衡、受擊與死亡

var team := 1; var vel := Vector3.ZERO; var yaw := 0.0; var hp := 1.0; var max_hp := 1.0; var r := 2.0; var h := 8.0; var uname := ""; var boss := false; var ace := false; var alive := true; var gone := false; var dead_t := 0.0
var def := {"kin": 0.0, "eng": 0.0, "exp": 0.0}; var stag := 0.0; var stag_max := 200.0; var stag_t := 0.0; var stag_hold := 0.0; var inv := 0.0; var dmg := 1.0; var score := 0; var target: Unit; var solid := false; var last_hit := -9.0
var phase := 0; var phases := 1; var objective := false; var spawn_t := 0.0; var flash := 0.0; var burn := 0.0; var d := {}; var B: Battle; var mats: Array[ShaderMaterial] = []; var ai := {}; var see := false; var jit := 0.0; var ward := 0.0


func center() -> Vector3: return Vector3(position.x, position.y + h * .56, position.z)
func muz(_i := 0) -> Vector3: return center()
func forward() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))
func guard(_a: float, _from: Unit) -> float: return 1.0
func on_stagger() -> void: pass
## 受傷後檢查有沒有部位該被打斷
func wear(_from: Vector3) -> void: pass
func tick(_dt: float) -> void: pass


func setp(n: String, v: Variant) -> void:
	for m in mats: m.set_shader_parameter(n, v)
func base_tick(dt: float) -> void:
	inv = maxf(0, inv - dt); spawn_t += dt; ward = maxf(0, ward - dt)
	if stag_t > 0:
		stag_t -= dt
		if stag_t <= 0: stag = 0
	else:
		stag_hold -= dt
		if stag_hold <= 0: stag = maxf(0, stag - stag_max * .22 * dt)
	flash = lerpf(flash, 0, 1 - exp(-14 * dt)); var b := clampf(.9 - hp / max_hp, 0, .75) if alive else 1.0; burn = lerpf(burn, b, 1 - exp(-3 * dt)); setp("flash", flash); setp("burn", burn); setp("rim", Color(1, .7, .2) * (.5 + .4 * sin(spawn_t * 30)) if stag_t > 0 and alive else Color.BLACK)
	if alive and hp < max_hp * .35 and randf() < dt * 7: B.fx.smoke(center() + Fx.rnd(r * .5), Vector3(0, 5, 0), 1.6, 5, 1.2, Color(.13, .12, .12), .4)
func die() -> void:
	alive = false; var c := center(); B.fx.explode(c, 2.6 if boss else 1.3 * maxf(1, h / 9)); B.fx.wreck(c, 40 if boss else 13, 1.9 if boss else 1.0); Au.play("bigboom" if boss else "boom", position); B.shake(1.0 if boss else .35, position); B.fx.burn(Vector3(position.x, B.arena.floor_at(position.x, position.z, position.y) + .2, position.z), 3.0 if boss else 1.7, 9.0)
