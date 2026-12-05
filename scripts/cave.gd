extends RefCounted
## Пещера босса: узкий вход на склоне -> тоннель -> огромный зал (телепорт «больше внутри, чем снаружи»).
## Когда игрок входит в зал, бревно падает и запирает проход до победы над боссом.

const BossScript = preload("res://scripts/boss.gd")
const ARENA_C := Vector3(1000.0, 0.0, 0.0)
const PILLARS := [Vector2(6.94, 26.09), Vector2(26.07, 7.04), Vector2(19.13, -19.06), Vector2(-6.94, -26.09), Vector2(-26.07, -7.04), Vector2(-19.13, 19.06)]
const BONE_MOUNDS := [[-30.0, -12.0, 9.0, 5.0, 8.0], [31.0, -10.0, 9.0, 6.0, 8.0], [-14.0, 40.0, 6.0, 4.0, 5.0]]
const LOG_Z := -38.5

var g
var boss
var interior: Node3D
var in_cave := false
var locked := false
var fight_started := false
var env_out: Environment
var env_cave: Environment
var mouth_pos := Vector3.ZERO
var mouth_yaw := 0.0
var trigger := Vector3.ZERO
var log_node: Node3D
var log_state := 0      # 0 наверху, 1 падает, 2 лежит, 3 поднимается
var log_t := 0.0
var fade_state := 0     # 0 нет, 1 затемнение, 3 проявление
var fade_a := 0.0
var fade_next := ""
var flames: Array = []


func setup(main) -> void:
	g = main
	env_out = g.wenv.environment
	_build_env()
	_build_mouth()
	_build_interior()
	boss = BossScript.new()
	boss.setup(g, ARENA_C + Vector3(0, 0, 22), ARENA_C)


func busy() -> bool:
	return fade_state != 0


func _build_env() -> void:
	env_cave = Environment.new()
	env_cave.background_mode = Environment.BG_COLOR
	env_cave.background_color = Color(0.03, 0.02, 0.05)
	env_cave.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_cave.ambient_light_color = Color(0.55, 0.45, 0.65)
	env_cave.ambient_light_energy = 0.55
	env_cave.fog_enabled = true
	env_cave.fog_light_color = Color(0.06, 0.04, 0.09)
	env_cave.fog_density = 0.012
	env_cave.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env_cave.glow_enabled = true
	env_cave.glow_intensity = 0.7
	env_cave.glow_bloom = 0.08
	env_cave.glow_hdr_threshold = 1.0
	env_cave.adjustment_enabled = true
	env_cave.adjustment_saturation = 1.15


func _build_mouth() -> void:
	mouth_pos = Vector3(g.CAVE_POS.x, g.cave_h, g.CAVE_POS.z)
	mouth_yaw = atan2(-mouth_pos.x, -mouth_pos.z)
	var n: Node3D = g._inst(g._ld(g.MODELS + "cave_mouth.glb"))
	g._style(n, g.mat_prop)
	n.position = mouth_pos
	n.rotation.y = mouth_yaw
	var b := Basis(Vector3.UP, mouth_yaw)
	trigger = mouth_pos + b * Vector3(0, 0, -1.8)
	for o in [Vector3(3.9, 0, 2.3), Vector3(-3.9, 0, 2.3), Vector3(0, -11.5, 7.5), Vector3(-9, -4, 4.4), Vector3(9, -4, 4.4)]:
		var w: Vector3 = mouth_pos + b * Vector3(o.x, 0, o.y)
		g.obstacles.append(Vector3(w.x, w.z, o.z))


func _build_interior() -> void:
	interior = Node3D.new()
	interior.position = ARENA_C
	g.world.add_child(interior)
	var a: Node3D = g._ld(g.MODELS + "cave_arena.glb").instantiate()
	g._style(a, g.mat_prop)
	interior.add_child(a)
	for p in PILLARS:
		g.obstacles.append(Vector3(ARENA_C.x + p.x, ARENA_C.z + p.y, 2.7))
	var cu: Node3D = g._ld(g.MODELS + "cushion.glb").instantiate()
	g._style(cu, g.mat_prop)
	cu.position = Vector3(0, 0, 22)
	interior.add_child(cu)
	# черепа на кучах костей (MultiMesh)
	var tmp: Node = g._ld(g.MODELS + "skull.glb").instantiate()
	var smesh: Mesh = g._first_mesh(tmp)
	tmp.free()
	var xfs: Array[Transform3D] = []
	for m in BONE_MOUNDS:
		for i in 85:
			var ph := randf_range(0.0, 1.3)
			var th := randf() * TAU
			var d := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			var pt := Vector3(m[0] + m[2] * d.x * 0.97, m[3] * 0.5 + m[3] * d.y * 0.97, m[1] + m[4] * d.z * 0.97)
			var up := Vector3.RIGHT if absf(d.y) > 0.95 else Vector3.UP
			var bas := Basis.looking_at(-d, up).scaled(Vector3.ONE * randf_range(1.6, 2.8))
			xfs.append(Transform3D(bas, pt))
	for i in 40:
		var a2 := randf() * TAU
		var r2 := randf_range(4.0, 30.0)
		var pt2 := Vector3(cos(a2) * r2, 0.1, sin(a2) * r2)
		if Vector2(pt2.x, pt2.z - 22.0).length() < 6.0:
			continue
		xfs.append(Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(1.5, 2.4)), pt2))
	g._make_mm(smesh, xfs, Vector3.ZERO, g.mat_prop, 400.0, interior)
	# жаровни с огнём
	var spots: Array[Vector3] = []
	for k in 6:
		var an := deg_to_rad(k * 60.0 + 30.0)
		spots.append(Vector3(sin(an) * 33.0, 0, cos(an) * 33.0))
	spots.append(Vector3(-9, 0, 19))
	spots.append(Vector3(9, 0, 19))
	var ramp: Gradient = g._ramp(Color(1.0, 0.85, 0.4, 0.9), Color(1.0, 0.4, 0.1, 0.6), Color(0.6, 0.1, 0.05, 0.0))
	for s in spots:
		var br: Node3D = g._ld(g.MODELS + "brazier.glb").instantiate()
		g._style(br, g.mat_prop)
		br.position = s
		interior.add_child(br)
		var fl: CPUParticles3D = g._particles(26, 0.7, 0.12, 1.0, 2.4, 0.5, ramp, Vector3(0, 1.2, 0), true)
		fl.spread = 18.0
		fl.position = s + Vector3(0, 1.45, 0)
		interior.add_child(fl)
		var lt := OmniLight3D.new()
		lt.light_color = Color(1.0, 0.65, 0.3)
		lt.light_energy = 1.3
		lt.omni_range = 20.0
		lt.position = s + Vector3(0, 2.4, 0)
		interior.add_child(lt)
		flames.append(lt)
	var cl := OmniLight3D.new()
	cl.light_color = Color(1.0, 0.85, 0.6)
	cl.light_energy = 0.9
	cl.omni_range = 80.0
	cl.position = Vector3(0, 24, 10)
	interior.add_child(cl)
	interior.visible = false
	log_node = g._inst(g._ld(g.MODELS + "log.glb"))
	g._style(log_node, g.mat_prop)
	log_node.position = ARENA_C + Vector3(0, 14, LOG_Z)
	log_node.visible = false


# ---------- Логика ----------
func update(dt: float) -> void:
	_fade(dt)
	if not in_cave and fade_state == 0 and not g.p_dead:
		if Vector2(g.pos.x - trigger.x, g.pos.z - trigger.z).length() < 1.5:
			_begin("enter")
	if in_cave:
		var rel := Vector2(g.pos.x - ARENA_C.x, g.pos.z)
		if not fight_started and rel.y > -27.0 and fade_state == 0:
			start_fight()
		elif not locked and rel.y < -61.0 and fade_state == 0 and not g.p_dead:
			_begin("exit")
		boss.update(dt)
		for i in flames.size():
			(flames[i] as OmniLight3D).light_energy = 1.2 + 0.25 * sin(g.idle_t * 9.0 + i * 1.7) + 0.1 * sin(g.idle_t * 23.0 + i)
	_log(dt)


func _begin(kind: String) -> void:
	fade_state = 1
	fade_next = kind


func _fade(dt: float) -> void:
	if fade_state == 1:
		fade_a = minf(fade_a + dt * 3.0, 1.0)
		if fade_a >= 1.0:
			if fade_next == "enter":
				_do_enter()
			else:
				_do_exit()
			fade_state = 3
	elif fade_state == 3:
		fade_a = maxf(fade_a - dt * 2.0, 0.0)
		if fade_a <= 0.0:
			fade_state = 0
	g.fade_rect.color.a = fade_a


func _do_enter() -> void:
	in_cave = true
	fight_started = false
	locked = false
	interior.visible = true
	log_node.visible = true
	g.pos = ARENA_C + Vector3(0, 0, -60)
	g.prev_pos = g.pos
	g.vel_s = Vector3.ZERO
	g.yaw = PI
	g.pitch = -0.1
	g.model.rotation.y = 0.0
	g.wenv.environment = env_cave
	g.sun.visible = false


func _do_exit() -> void:
	in_cave = false
	interior.visible = false
	log_node.visible = false
	var b := Basis(Vector3.UP, mouth_yaw)
	g.pos = mouth_pos + b * Vector3(0, 0, 6.5)
	g.pos.y = g.hgt(g.pos.x, g.pos.z)
	g.prev_pos = g.pos
	g.vel_s = Vector3.ZERO
	g.yaw = mouth_yaw + PI
	g.model.rotation.y = mouth_yaw
	g.wenv.environment = env_out
	g.sun.visible = true


func start_fight() -> void:
	if fight_started:
		return
	fight_started = true
	locked = true
	log_state = 1
	log_t = 0.0
	boss.wake()
	g.show_msg("Проход закрыт!", 2.5)


func boss_defeated() -> void:
	locked = false
	log_state = 3
	log_t = 0.0
	g.show_msg("БОСС ПОВЕРЖЕН — проход открыт", 5.0)


## Полный сброс боя (игрок погиб).
func reset_all() -> void:
	locked = false
	fight_started = false
	log_state = 0
	log_node.position = ARENA_C + Vector3(0, 14, LOG_Z)
	boss.reset()
	if in_cave:
		_do_exit()
	fade_state = 0
	fade_a = 0.0
	g.fade_rect.color.a = 0.0


func _log(dt: float) -> void:
	if log_state == 1:
		log_t += dt
		var u := clampf(log_t / 0.55, 0.0, 1.0)
		log_node.position = ARENA_C + Vector3(0, lerpf(14.0, 1.95, u * u), LOG_Z)
		if u >= 1.0:
			log_state = 2
			g.shake = 1.6
			g._dust(ARENA_C + Vector3(0, 0.2, LOG_Z + 1.5), 24, 2.0)
	elif log_state == 3:
		log_t += dt
		var u2 := clampf(log_t / 1.2, 0.0, 1.0)
		log_node.position = ARENA_C + Vector3(0, lerpf(1.95, 14.0, smoothstep(0.0, 1.0, u2)), LOG_Z)
		if u2 >= 1.0:
			log_state = 0


func clamp_pos(p: Vector3) -> Vector3:
	var rx := p.x - ARENA_C.x
	var rz := p.z
	if rz < -38.5:
		rx = clampf(rx, -1.55, 1.55)
		rz = maxf(rz, -61.5)
	else:
		var v := Vector2(rx, rz)
		if v.length() > 40.0:
			v = v.normalized() * 40.0
		rx = v.x
		rz = v.y
	if locked:
		rz = maxf(rz, -34.0)
	return Vector3(ARENA_C.x + rx, p.y, rz)


func clamp_cam(p: Vector3) -> Vector3:
	var rx := p.x - ARENA_C.x
	var rz := p.z
	var y := p.y
	if rz < -38.0:
		rx = clampf(rx, -1.4, 1.4)
		rz = maxf(rz, -63.5)
		y = clampf(y, 0.6, 3.6)
	else:
		var v := Vector2(rx, rz)
		if v.length() > 42.5:
			v = v.normalized() * 42.5
		rx = v.x
		rz = v.y
		y = minf(y, 27.0)
	return Vector3(ARENA_C.x + rx, y, rz)
