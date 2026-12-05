extends RefCounted
## Босс: огромный орк в голубой кофточке. Атаки в стиле Elden Ring: долгие замахи с красными телеграфами,
## отложенные удары, прыжок, ударные волны, во второй фазе — камнепад.

const Rig = preload("res://scripts/rig.gd")
const BODY_R := 2.1

var g
var node: Node3D
var rig
var mats: Array = []
var state := "sleep"     # sleep, wake, fight, dead
var hp := 120.0
var max_hp := 120.0
var t := 0.0
var atk := ""
var atk_t := 0.0
var atk_dur := 0.0
var cd := 1.0
var phase := 1
var last_atk := ""
var fired := {}
var flash := 0.0
var spd_now := 0.0
var walk := 0.0
var leap_a := Vector3.ZERO
var leap_b := Vector3.ZERO
var rings: Array = []
var teles: Array = []
var rocks: Array = []
var wake_t := 0.0
var dead_t := 0.0
var step_prev := 0
var zzz: Array = []
var seat := Vector3.ZERO
var arena_c := Vector3.ZERO
var rock_scn: PackedScene
var title := "ГРОМЗДА, ХОЗЯИН ЗОЛОТОЙ ПЕЩЕРЫ"


func setup(main, seat_pos: Vector3, center: Vector3) -> void:
	g = main
	seat = seat_pos
	arena_c = center
	var c: Dictionary = g._spawn_char("boss.glb")
	node = c["node"]
	rig = c["rig"]
	mats = c["mats"]
	rock_scn = g._ld(g.MODELS + "rock.glb")
	if rig.sk:
		var ba := BoneAttachment3D.new()
		rig.sk.add_child(ba)
		ba.bone_name = "HandR"
		var club: Node3D = g._ld(g.MODELS + "boss_club.glb").instantiate()
		g._style_char(club, [])
		ba.add_child(club)
		club.rotation.x = PI * 0.5
	for i in 3:
		var l := Label3D.new()
		l.text = "Z"
		l.font_size = 120
		l.pixel_size = 0.012
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.modulate = Color(0.7, 0.85, 1.0)
		l.outline_size = 20
		node.add_child(l)
		zzz.append(l)
	reset()


func reset() -> void:
	state = "sleep"
	hp = max_hp
	phase = 1
	atk = ""
	cd = 1.0
	last_atk = ""
	t = 0.0
	flash = 0.0
	for r in rings:
		r["n"].queue_free()
	for r in teles:
		r["n"].queue_free()
	for r in rocks:
		if r.get("rock") != null:
			r["rock"].queue_free()
	rings.clear()
	teles.clear()
	rocks.clear()
	node.position = seat
	node.rotation = Vector3(0, PI, 0)
	_set_flash(0.0)


func wake() -> void:
	if state == "sleep":
		state = "wake"
		wake_t = 0.0
		fired.clear()


func ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func active() -> bool:
	return state == "wake" or state == "fight"


func _set_flash(v: float) -> void:
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("flash", v)


## Попадание стрелы: 0 — мимо, 1 — тело, 2 — голова.
func hit_test(p0: Vector3, p1: Vector3) -> int:
	if state == "dead":
		return 0
	var head: Vector3 = node.position + Vector3(0, 4.25, 0)
	var body: Vector3 = node.position + Vector3(0, 2.4, 0)
	if g._seg_dist(p0, p1, head) < 0.9:
		return 2
	if g._seg_dist(p0, p1, body) < 1.9 or g._seg_dist(p0, p1, node.position + Vector3(0, 1.0, 0)) < 1.2:
		return 1
	return 0


func take_damage(d: float) -> void:
	if state == "dead":
		return
	if state == "sleep":
		g.cave.start_fight()
	hp -= d
	flash = 0.15
	if hp <= 0.0:
		_die()


func _die() -> void:
	state = "dead"
	dead_t = 0.0
	atk = ""
	hp = 0.0
	for r in teles:
		r["n"].queue_free()
	teles.clear()
	g.kills += 1
	g.kills_label.text = "Убито: %d" % g.kills
	g.shake = 2.0
	g._burst(node.position + Vector3(0, 3.0, 0), Color(1.0, 0.85, 0.3), 90)
	g.cave.boss_defeated()


func update(dt: float) -> void:
	t += dt
	if flash > 0.0:
		flash = maxf(flash - dt, 0.0)
	_set_flash(maxf(flash / 0.15, 0.18 if phase == 2 else 0.0))
	match state:
		"sleep":
			_anim_sleep()
		"wake":
			_tick_wake(dt)
		"fight":
			_tick_fight(dt)
		"dead":
			_tick_dead(dt)
	_update_rings(dt)
	_update_teles()
	_update_rocks()
	if state != "dead" and not g.p_dead:
		var rel := Vector3(g.pos.x - node.position.x, 0.0, g.pos.z - node.position.z)
		if rel.length() < BODY_R + 0.45 and rel.length() > 0.01:
			var push := rel.normalized() * (BODY_R + 0.45)
			g.pos.x = node.position.x + push.x
			g.pos.z = node.position.z + push.z


# ---------- Позы ----------
func _pose_sit() -> Dictionary:
	var br := sin(t * 1.3)
	var ear := 0.5 + 0.15 * sin(t * 0.8)
	return {
		"Spine": Vector3(0.45 + 0.02 * br, 0, 0), "Chest": Vector3(0.25 + 0.03 * br, 0, 0), "Neck": Vector3(0.3, 0, 0),
		"Head": Vector3(0.55 + 0.03 * br, 0.1 * sin(t * 0.3), 0.08),
		"UpLegL": Vector3(-1.5, 0, 0.25), "LegL": Vector3(0.15, 0, 0), "FootL": Vector3(0.3, 0, 0),
		"UpLegR": Vector3(-1.5, 0, -0.25), "LegR": Vector3(0.15, 0, 0), "FootR": Vector3(0.3, 0, 0),
		"ArmL": Vector3(-0.35, 0, 0.1), "ForeL": Vector3(-1.0, 0, 0), "ArmR": Vector3(-0.35, 0, -0.1), "ForeR": Vector3(-1.0, 0, 0),
		"EarL": Vector3(0, 0, ear), "EarR": Vector3(0, 0, -ear)}


func _pose_stand() -> Dictionary:
	var br := sin(t * 1.6)
	return {
		"Spine": Vector3(0.12 + 0.02 * br, 0, 0), "Chest": Vector3(0.08 + 0.02 * br, 0, 0), "Head": Vector3(-0.1, 0.15 * sin(t * 0.5), 0),
		"ArmR": Vector3(-0.55, 0, -0.2), "ForeR": Vector3(-0.35, 0, 0), "ArmL": Vector3(-0.3, 0, 0.25), "ForeL": Vector3(-0.5, 0, 0),
		"UpLegL": Vector3(-0.12, 0, 0.12), "LegL": Vector3(0.25, 0, 0), "UpLegR": Vector3(-0.12, 0, -0.12), "LegR": Vector3(0.25, 0, 0),
		"EarL": Vector3(0, 0, 0.15 * sin(t * 3.1)), "EarR": Vector3(0, 0, -0.15 * sin(t * 3.1 + 1.0))}


func _add(P: Dictionary, k: String, v: Vector3) -> void:
	var cur: Vector3 = P.get(k, Vector3.ZERO)
	P[k] = cur + v


func _apply(P: Dictionary, hips_y: float) -> void:
	if rig.sk == null:
		return
	rig.clear()
	rig.apply(P)
	rig.off("Hips", Vector3(0, hips_y, 0))


func _anim_sleep() -> void:
	_apply(_pose_sit(), -1.0)
	for i in zzz.size():
		var ph := fmod(t * 0.4 + i * 0.33, 1.0)
		var l: Label3D = zzz[i]
		l.visible = state == "sleep"
		l.position = Vector3(0.6 + ph * 0.9, 4.9 + ph * 1.3, 0.6)
		l.modulate.a = 1.0 - ph


func _tick_wake(dt: float) -> void:
	wake_t += dt
	for l in zzz:
		(l as Label3D).visible = false
	var up := smoothstep(0.2, 1.7, wake_t)
	var P: Dictionary = g._mix(_pose_sit(), _pose_stand(), up)
	var roar := smoothstep(1.9, 2.2, wake_t) * (1.0 - smoothstep(3.0, 3.4, wake_t))
	_add(P, "Head", Vector3(-0.7 * roar, 0, 0))
	_add(P, "Chest", Vector3(-0.3 * roar, 0, 0))
	_add(P, "ArmL", Vector3(-0.2 * roar, 0, 0.7 * roar))
	_add(P, "ArmR", Vector3(-0.2 * roar, 0, -0.7 * roar))
	if wake_t > 2.0 and not fired.has("roar"):
		fired["roar"] = true
		g.shake = 1.4
		g._dust(node.position + Vector3(0, 0.2, 2.0), 14, 1.2)
	_apply(P, lerpf(-1.0, 0.0, up))
	if wake_t >= 3.4:
		state = "fight"
		cd = 0.6


func _tick_dead(dt: float) -> void:
	dead_t += dt
	var f := smoothstep(0.2, 1.5, dead_t)
	node.rotation.x = lerpf(0.0, -1.45, f)
	var P := {
		"ArmL": Vector3(-0.2, 0, 0.9), "ArmR": Vector3(-0.2, 0, -0.9), "Head": Vector3(0.4, 0, 0.3),
		"UpLegL": Vector3(0, 0, 0.3), "UpLegR": Vector3(0, 0, -0.3), "EarL": Vector3(0, 0, 0.6), "EarR": Vector3(0, 0, -0.6)}
	_apply(P, 0.0)


# ---------- Боевая логика ----------
func _flat_to_player() -> Vector3:
	return Vector3(g.pos.x - node.position.x, 0.0, g.pos.z - node.position.z)


func _face(dt: float, rate: float) -> void:
	var to := _flat_to_player()
	if to.length() < 0.1:
		return
	var diff := angle_difference(node.rotation.y, atan2(to.x, to.z))
	node.rotation.y += clampf(diff, -rate * dt, rate * dt)


func _tick_fight(dt: float) -> void:
	if hp <= max_hp * 0.5 and phase == 1 and atk != "roar":
		_start("roar")
	if atk != "":
		_tick_attack(dt)
		return
	var to := _flat_to_player()
	var d := to.length()
	cd -= dt
	_face(dt, 2.2)
	var spd := 0.0
	if d > 9.0 and not g.p_dead:
		spd = 4.8 if phase == 2 else 3.8
		var step: Vector3 = to / maxf(d, 0.01) * spd * dt
		node.position += step
		node.position = _clamp_arena(node.position)
	spd_now = lerpf(spd_now, spd, 1.0 - exp(-6.0 * dt))
	walk += spd_now * dt * 1.1
	var wk := smoothstep(0.1, 2.0, spd_now)
	var P: Dictionary = g._mix(_pose_stand(), g._pose_loco(walk, 0.35, 1.0, 0.0), wk)
	P["ArmR"] = Vector3(-0.55 - 0.15 * wk, 0, -0.2)
	P["ForeR"] = Vector3(-0.35, 0, 0)
	_add(P, "Spine", Vector3(0.1, 0, 0))
	_apply(P, 0.06 * cos(2.0 * walk) * wk)
	var sp := int(floor(walk / PI))
	if sp != step_prev and spd_now > 1.5:
		step_prev = sp
		g.shake = maxf(g.shake, 0.18)
		g._dust(node.position + Vector3(0.0, 0.1, 0.0) + Vector3(sin(node.rotation.y), 0, cos(node.rotation.y)) * 0.4, 5, 0.8)
	if cd <= 0.0 and not g.p_dead:
		_pick_attack(d)


func _clamp_arena(p: Vector3) -> Vector3:
	var rel := Vector2(p.x - arena_c.x, p.z - arena_c.z)
	if rel.length() > 37.0:
		rel = rel.normalized() * 37.0
	var z := maxf(rel.y, -31.0)
	return Vector3(arena_c.x + rel.x, p.y, arena_c.z + z)


func _pick_attack(d: float) -> void:
	var opts: Array = []
	if d > 14.0:
		opts = ["leap", "leap", "stomp"]
	elif d > 8.0:
		opts = ["leap", "combo3", "slam", "stomp"]
	else:
		opts = ["slam", "sweep", "combo3", "stomp", "sweep"]
	if phase == 2 and d <= 20.0:
		opts.append("rocks")
	opts = opts.filter(func(a): return a != last_atk)
	if opts.is_empty():
		opts = ["slam"]
	_start(opts[randi() % opts.size()])


func _start(name: String) -> void:
	atk = name
	atk_t = 0.0
	fired.clear()
	atk_dur = {"slam": 2.5, "sweep": 3.0, "combo3": 5.0, "leap": 3.6, "stomp": 2.9, "rocks": 5.4, "roar": 2.6}[name]
	last_atk = name
	if name == "roar":
		phase = 2
		g.shake = 1.0


func _end_attack() -> void:
	atk = ""
	cd = randf_range(0.8, 1.4) if phase == 1 else randf_range(0.45, 0.9)


func _ph(a: float, b: float) -> float:
	return smoothstep(a, b, atk_t)


func _at(key: String, tt: float) -> bool:
	if not fired.has(key) and atk_t >= tt:
		fired[key] = true
		return true
	return false


func _track(dt: float, a: float, b: float) -> void:
	if atk_t >= a and atk_t <= b:
		_face(dt, 2.4)


func _fwd() -> Vector3:
	return Vector3(sin(node.rotation.y), 0, cos(node.rotation.y))


func _hit_circle(center: Vector3, r: float, dmg: float) -> void:
	if g.p_dead:
		return
	var rel := Vector3(g.pos.x - center.x, 0.0, g.pos.z - center.z)
	if rel.length() < r + 0.3 and g.pos.y - g.hgt(g.pos.x, g.pos.z) < 1.4:
		g._hurt_player(dmg, rel.normalized() if rel.length() > 0.01 else Vector3.FORWARD)


func _hit_cone(origin: Vector3, dir: Vector3, half_deg: float, rng: float, dmg: float) -> void:
	if g.p_dead:
		return
	var rel := Vector3(g.pos.x - origin.x, 0.0, g.pos.z - origin.z)
	var d := rel.length()
	if d < rng and d > 0.01 and rad_to_deg(dir.angle_to(rel / d)) < half_deg and g.pos.y - g.hgt(g.pos.x, g.pos.z) < 1.4:
		g._hurt_player(dmg, rel / d)


func _tick_attack(dt: float) -> void:
	atk_t += dt * (1.15 if phase == 2 else 1.0)
	var f := _fwd()
	var pos := node.position
	var P: Dictionary = _pose_stand()
	var hy := 0.0
	match atk:
		"slam":
			_track(dt, 0.0, 0.8)
			var w := _ph(0.0, 1.05)
			var s := _ph(1.05, 1.17)
			var r := _ph(1.5, 2.4)
			var arm := lerpf(-0.55, -3.0, w)
			arm = lerpf(arm, -0.15, s)
			arm = lerpf(arm, -0.55, r)
			var sp := lerpf(0.12, -0.35, w)
			sp = lerpf(sp, 0.7, s)
			sp = lerpf(sp, 0.12, r)
			P["ArmR"] = Vector3(arm, 0, -0.1)
			P["ForeR"] = Vector3(lerpf(-0.35, -0.8, w * (1.0 - s)), 0, 0)
			P["ArmL"] = Vector3(lerpf(-0.3, -2.6, w * (1.0 - s)), 0, 0.2)
			P["Spine"] = Vector3(sp, 0, 0)
			P["Chest"] = Vector3(sp * 0.7, 0, 0)
			P["Head"] = Vector3(lerpf(-0.1, -0.3, w) + 0.5 * s * (1.0 - r), 0, 0)
			var crouch := w * (1.0 - s)
			for sd in ["L", "R"]:
				P["UpLeg" + sd] = Vector3(-0.3 * crouch - 0.12, 0, 0.12 if sd == "L" else -0.12)
				P["Leg" + sd] = Vector3(0.6 * crouch + 0.25, 0, 0)
			hy = -0.15 * w - 0.35 * s * (1.0 - r)
			if _at("tele", 0.1):
				_tele(pos + f * 6.5, 4.0, 1.0)
			if _at("hit", 1.1):
				_hit_circle(pos + f * 6.5, 4.0, 36.0)
				_spawn_ring(pos + f * 6.5, 16.0, 11.0, 14.0)
				g.shake = 0.9
				g._dust(pos + f * 6.5, 16, 1.4)
		"sweep":
			_track(dt, 0.0, 0.7)
			_track(dt, 1.1, 1.4)
			var ry := lerpf(0.0, -1.0, _ph(0.0, 0.85))
			ry = lerpf(ry, 1.2, _ph(0.85, 1.0))
			ry = lerpf(ry, 1.35, _ph(1.1, 1.5))
			ry = lerpf(ry, -1.1, _ph(1.5, 1.68))
			ry = lerpf(ry, 0.0, _ph(2.1, 3.0))
			P["Spine"] = Vector3(0.12, ry * 0.5, 0)
			P["Chest"] = Vector3(0.08, ry * 0.5, 0)
			P["ArmR"] = Vector3(-1.45, ry * 0.2, -0.4)
			P["ForeR"] = Vector3(-0.2, 0, 0)
			P["ArmL"] = Vector3(-0.8, 0, 0.9)
			hy = -0.1
			if _at("t1", 0.1):
				_tele(pos, 9.5, 0.8)
			if _at("t2", 1.05):
				_tele(pos, 9.5, 0.55)
			if _at("h1", 0.92):
				_hit_cone(pos, f, 85.0, 9.5, 30.0)
				g.shake = 0.6
			if _at("h2", 1.62):
				_hit_cone(pos, f, 85.0, 9.5, 30.0)
				g.shake = 0.6
		"combo3":
			_track(dt, 0.0, 0.6)
			_track(dt, 1.0, 1.3)
			_track(dt, 2.0, 2.7)
			var a1 := lerpf(-0.55, -2.4, _ph(0.0, 0.8))
			a1 = lerpf(a1, -0.15, _ph(0.8, 0.92))
			a1 = lerpf(a1, -0.55, _ph(1.0, 1.4))
			a1 = lerpf(a1, -3.0, _ph(2.2, 3.3))
			a1 = lerpf(a1, -0.15, _ph(3.3, 3.45))
			a1 = lerpf(a1, -0.55, _ph(4.0, 5.0))
			var ry := lerpf(0.0, -0.9, _ph(1.3, 1.5))
			ry = lerpf(ry, 1.1, _ph(1.5, 1.75))
			ry = lerpf(ry, 0.0, _ph(1.9, 2.3))
			var big := _ph(2.2, 3.3) * (1.0 - _ph(3.3, 3.45))
			P["ArmR"] = Vector3(a1, ry * 0.3, -0.15)
			P["ForeR"] = Vector3(-0.5 * big - 0.3, 0, 0)
			P["ArmL"] = Vector3(-0.3 - 2.0 * big, 0, 0.3)
			var sp := 0.12 + 0.55 * _ph(3.3, 3.45) * (1.0 - _ph(4.0, 5.0)) - 0.45 * big
			P["Spine"] = Vector3(sp, ry * 0.5, 0)
			P["Chest"] = Vector3(sp * 0.6, ry * 0.5, 0)
			hy = -0.3 * _ph(3.3, 3.45) * (1.0 - _ph(4.0, 5.0)) - 0.1 * big
			if _at("t1", 0.1):
				_tele(pos + f * 5.0, 3.2, 0.7)
			if _at("h1", 0.9):
				_hit_circle(pos + f * 5.0, 3.2, 26.0)
				g.shake = 0.5
			if _at("t2", 1.2):
				_tele(pos, 7.5, 0.5)
			if _at("h2", 1.7):
				_hit_cone(pos, f, 50.0, 7.5, 26.0)
				g.shake = 0.5
			if _at("t3", 2.3):
				_tele(pos + f * 6.5, 5.0, 1.1)
			if _at("h3", 3.4):
				_hit_circle(pos + f * 6.5, 5.0, 46.0)
				_spawn_ring(pos + f * 6.5, 20.0, 12.0, 20.0)
				g.shake = 1.1
				g._dust(pos + f * 6.5, 20, 1.6)
		"leap":
			_track(dt, 0.0, 0.9)
			var c := _ph(0.0, 0.9)
			var a := clampf((atk_t - 1.0) / 0.9, 0.0, 1.0)
			var air := atk_t > 1.0 and atk_t < 1.9
			P["ArmL"] = Vector3(lerpf(-0.3, 0.5, c) - 2.2 * (1.0 if air else 0.0), 0, 0.3)
			P["ArmR"] = Vector3(lerpf(-0.55, 0.4, c) - 2.4 * (1.0 if air else 0.0), 0, -0.2)
			for sd in ["L", "R"]:
				P["UpLeg" + sd] = Vector3(-0.9 * c * (1.0 - 0.3 * a) - 0.12, 0, 0.1 if sd == "L" else -0.1)
				P["Leg" + sd] = Vector3(1.3 * c, 0, 0)
			P["Spine"] = Vector3(0.3 * c, 0, 0)
			hy = -0.7 * c * (1.0 - a)
			if _at("target", 0.9):
				leap_a = node.position
				var to: Vector3 = g.pos
				var rel := Vector2(to.x - arena_c.x, to.z - arena_c.z)
				if rel.length() > 33.0:
					rel = rel.normalized() * 33.0
				leap_b = Vector3(arena_c.x + rel.x, node.position.y, maxf(arena_c.z + rel.y, -29.0))
				_tele(leap_b, 7.0, 1.0)
			if air:
				node.position = leap_a.lerp(leap_b, a) + Vector3(0, 6.0 * sin(a * PI), 0)
				node.rotation.y = atan2(leap_b.x - leap_a.x, leap_b.z - leap_a.z)
			if _at("land", 1.9):
				node.position = leap_b
				_hit_circle(leap_b, 7.0, 42.0)
				_spawn_ring(leap_b, 20.0, 12.0, 22.0)
				g.shake = 1.3
				g._dust(leap_b, 22, 1.8)
		"stomp":
			_track(dt, 0.0, 0.9)
			var l := _ph(0.0, 1.05)
			var s := _ph(1.05, 1.15)
			var r := _ph(1.6, 2.8)
			P["UpLegL"] = Vector3(lerpf(-0.12, -1.45, l) * (1.0 - s) - 0.1 * s, 0, 0.12)
			P["LegL"] = Vector3(lerpf(0.25, 1.2, l) * (1.0 - s) + 0.3 * s, 0, 0)
			P["ArmR"] = Vector3(lerpf(-0.55, -1.3, l) * (1.0 - s * 0.7), 0, -0.2)
			P["ArmL"] = Vector3(lerpf(-0.3, -1.1, l), 0, 0.3)
			P["Spine"] = Vector3(lerpf(0.12, -0.25, l) + 0.5 * s * (1.0 - r), 0, 0)
			hy = -0.3 * s * (1.0 - r)
			if _at("tele", 0.1):
				_tele(pos, 3.5, 1.0)
			if _at("r1", 1.1):
				_spawn_ring(pos, 32.0, 11.0, 30.0)
				g.shake = 1.0
				g._dust(pos, 18, 1.5)
			if phase == 2 and _at("r2", 1.7):
				_spawn_ring(pos, 32.0, 11.0, 30.0)
				g.shake = 0.8
			if phase == 2 and _at("r3", 2.3):
				_spawn_ring(pos, 32.0, 11.0, 30.0)
				g.shake = 0.8
		"rocks":
			var roar := _ph(0.0, 0.6) * (1.0 - _ph(1.1, 1.5))
			P["Head"] = Vector3(-0.7 * roar, 0, 0)
			P["Chest"] = Vector3(-0.3 * roar, 0, 0)
			P["ArmL"] = Vector3(-2.0 * roar - 0.3, 0, 0.9 * roar + 0.25)
			P["ArmR"] = Vector3(-2.2 * roar - 0.55, 0, -0.9 * roar - 0.2)
			if _at("roar", 0.5):
				g.shake = 0.9
			if _at("w1", 1.3):
				_rock_wave(7, 14.0, true)
			if _at("w2", 2.8):
				_rock_wave(5, 8.0, true)
		"roar":
			var roar := _ph(0.0, 0.7) * (1.0 - _ph(1.9, 2.4))
			P["Head"] = Vector3(-0.8 * roar, 0, 0)
			P["Chest"] = Vector3(-0.35 * roar, 0, 0)
			P["ArmL"] = Vector3(-0.3 * roar, 0, 1.0 * roar + 0.25)
			P["ArmR"] = Vector3(-2.4 * roar - 0.55, 0, -0.3)
			P["EarL"] = Vector3(0, 0, 0.8 * roar)
			P["EarR"] = Vector3(0, 0, -0.8 * roar)
			if _at("shout", 0.9):
				g.shake = 1.6
				g._dust(node.position + Vector3(0, 0.2, 0), 26, 2.2)
	_apply(P, hy)
	if atk_t >= atk_dur:
		_end_attack()


# ---------- Телеграфы, волны, камни ----------
func _tele(center: Vector3, r: float, dur: float) -> void:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.04
	cm.radial_segments = 40
	cm.rings = 1
	m.mesh = cm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = _flat_mat(Color(1.0, 0.1, 0.05, 0.22))
	var inner := MeshInstance3D.new()
	inner.mesh = cm
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner.material_override = _flat_mat(Color(1.0, 0.2, 0.1, 0.35))
	inner.scale = Vector3(0.01, 1.0, 0.01)
	inner.position = Vector3(0, 0.02, 0)
	m.add_child(inner)
	m.scale = Vector3(r, 1.0, r)
	m.position = Vector3(center.x, g.hgt(center.x, center.z) + 0.06, center.z)
	g.world.add_child(m)
	teles.append({"n": m, "in": inner, "t0": t, "dur": dur})


func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _update_teles() -> void:
	for i in range(teles.size() - 1, -1, -1):
		var e: Dictionary = teles[i]
		var p := (t - float(e["t0"])) / float(e["dur"])
		if p >= 1.0:
			(e["n"] as Node).queue_free()
			teles.remove_at(i)
		else:
			var inner: Node3D = e["in"]
			inner.scale = Vector3(maxf(p, 0.01), 1.0, maxf(p, 0.01))


func _spawn_ring(center: Vector3, maxr: float, speed: float, dmg: float) -> void:
	var m := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 8
	m.mesh = tm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.75, 0.3, 0.9)
	m.material_override = mat
	m.position = Vector3(center.x, g.hgt(center.x, center.z) + 0.2, center.z)
	m.scale = Vector3(0.5, 5.0, 0.5)
	g.world.add_child(m)
	rings.append({"n": m, "r": 0.5, "speed": speed, "max": maxr, "dmg": dmg, "hit": false, "c": center})


func _update_rings(dt: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		var e: Dictionary = rings[i]
		e["r"] = float(e["r"]) + float(e["speed"]) * dt
		var r: float = e["r"]
		var m: Node3D = e["n"]
		m.scale = Vector3(r, 5.0, r)
		if not e["hit"] and not g.p_dead:
			var c: Vector3 = e["c"]
			var rel := Vector3(g.pos.x - c.x, 0.0, g.pos.z - c.z)
			if absf(rel.length() - r) < 1.4 and g.pos.y - g.hgt(g.pos.x, g.pos.z) < 0.7:
				e["hit"] = true
				g._hurt_player(float(e["dmg"]), rel.normalized() if rel.length() > 0.01 else Vector3.FORWARD)
		if r > float(e["max"]):
			m.queue_free()
			rings.remove_at(i)


func _rock_wave(n: int, spread: float, at_player: bool) -> void:
	for k in n:
		var p := Vector3(g.pos.x, 0.0, g.pos.z)
		if k > 0:
			var a := randf() * TAU
			p += Vector3(cos(a), 0, sin(a)) * randf_range(2.0, spread)
		var rel := Vector2(p.x - arena_c.x, p.z - arena_c.z)
		if rel.length() > 36.0:
			rel = rel.normalized() * 36.0
		p = Vector3(arena_c.x + rel.x, 0.0, maxf(arena_c.z + rel.y, -29.0))
		_tele(p, 3.0, 1.3)
		rocks.append({"pos": p, "hit_at": t + 1.3, "rock": null})


func _update_rocks() -> void:
	for i in range(rocks.size() - 1, -1, -1):
		var e: Dictionary = rocks[i]
		var left := float(e["hit_at"]) - t
		var p: Vector3 = e["pos"]
		if left < 0.5 and e["rock"] == null:
			var r: Node3D = rock_scn.instantiate()
			g._style(r, g.mat_prop)
			r.scale = Vector3.ONE * 2.2
			g.world.add_child(r)
			e["rock"] = r
		if e["rock"] != null:
			var rn: Node3D = e["rock"]
			rn.position = Vector3(p.x, maxf(left, 0.0) / 0.5 * 20.0, p.z)
			rn.rotation.y += 0.1
		if left <= 0.0:
			_hit_circle(p, 3.0, 32.0)
			g.shake = maxf(g.shake, 0.5)
			g._dust(p, 10, 1.0)
			g._burst(p + Vector3(0, 0.5, 0), Color(0.8, 0.7, 0.6), 12)
			if e["rock"] != null:
				(e["rock"] as Node).queue_free()
			rocks.remove_at(i)
