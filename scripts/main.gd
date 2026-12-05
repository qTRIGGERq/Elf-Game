extends Node3D
## Elf Meadow — стилизованный экшен: toon-графика, скелетная анимация, лук с IK, враги с ИИ.

const R := 250.0
const CELL := 2.5
const MODELS := "res://assets/models/"
const SHADERS := "res://shaders/"
const MAX_HP := 100.0
const FOE_TARGET := 16
const AIM_TURN := 1.1
const GRASS_CHUNK := 40.0
const ST_IDLE := 0
const ST_INVEST := 1
const ST_CHASE := 2
const Rig = preload("res://scripts/rig.gd")
const CaveScript = preload("res://scripts/cave.gd")
const CAVE_POS := Vector3(-125.0, 0.0, 100.0)


class Foe:
	var node: Node3D
	var rig
	var kind := "wolf"
	var hp := 3
	var max_hp := 3
	var speed := 5.0
	var dmg := 10.0
	var reach := 1.4
	var radius := 0.7
	var cy := 0.6
	var aggro := 18.0
	var atk_len := 0.35
	var hit_at := 0.12
	var state := 0
	var cd := 0.0
	var atk := 0.0
	var pending := false
	var stun := 0.0
	var hit := 0.0
	var alert := 0.0
	var inv_t := 0.0
	var exclaim := 0.0
	var target := Vector3.ZERO
	var kb := Vector3.ZERO
	var flash := 0.0
	var dead := false
	var t := 0.0
	var walk := 0.0
	var wt := 0.0
	var wdir := Vector3.ZERO
	var spd_now := 0.0
	var mats: Array = []
	var mark: Label3D
	var bar_t := 0.0
	var bar_bg: MeshInstance3D
	var bar_fill: MeshInstance3D


var sh_toon: Shader
var sh_outline: Shader
var sh_grass: Shader
var sh_sky: Shader
var mat_outline: ShaderMaterial
var mat_terrain: ShaderMaterial
var mat_prop: ShaderMaterial
var mat_tree: ShaderMaterial
var mat_grass: ShaderMaterial
var mat_flower: ShaderMaterial

var noise := FastNoiseLite.new()
var world: Node3D
var sun: DirectionalLight3D
var obstacles: Array[Vector3] = []   # x, z, радиус
var foes: Array[Foe] = []
var arrows: Array = []

var model: Node3D
var rig: Rig
var bow: Node3D
var nocked: Node3D
var pivot: Node3D
var cam: Camera3D

var yaw := 0.0
var pitch := -0.2
var dist := 4.5
var cur_dist := 4.5
var cur_off := 0.0
var cur_fov := 65.0
var pos := Vector3.ZERO
var prev_pos := Vector3.ZERO
var vel_s := Vector3.ZERO
var vy := 0.0
var on_ground := true

var walk_phase := 0.0
var idle_t := 0.0
var aw := 0.0
var airw := 0.0
var land_t := 0.0
var hit_p := 0.0
var hair_a := Vector2.ZERO
var hair_b := Vector2.ZERO
var jump_lead := "L"
var air_t := 0.0
var air_total := 0.67
var soft_tex: GradientTexture2D
var streak_tex: GradientTexture2D
var bow_fx: CPUParticles3D
var nock_fx: CPUParticles3D

var hp := MAX_HP
var kills := 0
var p_dead := false
var regen_t := 0.0
var hurt_t := 0.0
var aiming := false
var drawing := false
var charge := 0.0
var fire_cd := 0.0
var foe_t := 6.0

var cave
var cave_h := 0.0
var wenv: WorldEnvironment
var shake := 0.0
var cam_y := 0.0
var pose_s := {}
var hips_s := 0.0
var inv_t := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector3.ZERO
var skid_t := 0.0
var skid_dir := Vector3.ZERO
var skid_v := 0.0
var skid_dust_t := 0.0
var run_t := 0.0
var last_dir := Vector3.ZERO
var last_speed := 0.0
var step_ph_prev := 0
var fade_rect: ColorRect
var msg_label: Label
var msg_t := 0.0
var boss_name: Label
var boss_bar_bg: ColorRect
var boss_bar_fill: ColorRect
var boss_tick: ColorRect

var hp_fill: ColorRect
var kills_label: Label
var hint_label: Label
var death_label: Label
var hurt_rect: ColorRect
var charge_bar: ColorRect
var cross: Array[ColorRect] = []


func _ready() -> void:
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	cave_h = _hgt_raw(CAVE_POS.x, CAVE_POS.z)
	world = self
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_make_fx_textures()
	sh_toon = load(SHADERS + "toon.gdshader")
	sh_outline = load(SHADERS + "outline.gdshader")
	sh_grass = load(SHADERS + "grass.gdshader")
	sh_sky = load(SHADERS + "sky.gdshader")
	mat_outline = ShaderMaterial.new()
	mat_outline.shader = sh_outline
	mat_terrain = _toon_mat(0.0, 0.0, 0.0, false)
	mat_prop = _toon_mat(0.1, 0.0, 0.0, false)
	mat_tree = _toon_mat(0.1, 0.0, 1.0, false)
	mat_grass = ShaderMaterial.new()
	mat_grass.shader = sh_grass
	mat_flower = ShaderMaterial.new()
	mat_flower.shader = sh_grass
	mat_flower.set_shader_parameter("tint_a", Vector3.ONE)
	mat_flower.set_shader_parameter("tint_b", Vector3.ONE)
	mat_flower.set_shader_parameter("wind_strength", 0.06)
	_setup_environment()
	_build_terrain()
	_build_mountains()
	_scatter()
	_build_player()
	_build_hud()
	cave = CaveScript.new()
	cave.setup(self)
	for i in 9:
		_spawn_foe("wolf", _rand_pos(35.0, 140.0))
	for i in 7:
		_spawn_foe("goblin", _rand_pos(35.0, 140.0))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("Elf Meadow: мир построен, препятствий: ", obstacles.size(), ", врагов: ", foes.size())


# ---------- Материалы ----------
func _toon_mat(rim: float, emit: float, sway: float, outline: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh_toon
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("emit_amount", emit)
	m.set_shader_parameter("sway", sway)
	if outline:
		m.next_pass = mat_outline
	return m


func _style(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = m
	for c in n.get_children():
		_style(c, m)


func _style_char(n: Node, mats: Array) -> void:
	if n is MeshInstance3D:
		var face := String(n.name).begins_with("Face")
		var m := _toon_mat(0.05 if face else 0.4, 0.3 if face else 0.0, 0.0, not face)
		n.material_override = m
		mats.append(m)
	for c in n.get_children():
		_style_char(c, mats)


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null


func _ld(path: String) -> PackedScene:
	var res = load(path)
	if res is PackedScene:
		return res
	push_error("Elf Meadow: не удалось загрузить модель " + path + " (проверь вкладку Импорт)")
	var fallback := PackedScene.new()
	fallback.pack(Node3D.new())
	return fallback


func _inst(scn: PackedScene) -> Node3D:
	var n: Node3D = scn.instantiate()
	world.add_child(n)
	return n


func _spawn_char(file: String) -> Dictionary:
	var n := _inst(_ld(MODELS + file))
	var mats: Array = []
	_style_char(n, mats)
	var r := Rig.new()
	var sk := _find_skeleton(n)
	if sk:
		r.setup(sk)
	return {"node": n, "rig": r, "mats": mats}


func _first_mesh(n: Node) -> Mesh:
	if n is MeshInstance3D:
		return n.mesh
	for c in n.get_children():
		var m := _first_mesh(c)
		if m:
			return m
	return null


# ---------- Окружение ----------
func _setup_environment() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -40, 0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.directional_shadow_max_distance = 85.0
	world.add_child(sun)

	var sm := ShaderMaterial.new()
	sm.shader = sh_sky
	sm.set_shader_parameter("sun_dir", sun.transform.basis.z)
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.95)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.88, 0.98)
	env.fog_density = 0.0022
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.18
	var we := WorldEnvironment.new()
	we.environment = env
	wenv = we
	world.add_child(we)


# ---------- Земля ----------
func _hgt_raw(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	var h := noise.get_noise_2d(x, z) * 6.0 * smoothstep(8.0, 35.0, d)
	h += smoothstep(100.0, 215.0, d) * 40.0 + maxf(d - 215.0, 0.0) * 0.3
	return h


func _path_x(z: float) -> float:
	return 7.0 * sin(z * 0.021) + 3.0 * sin(z * 0.057 + 1.3)


func _on_path(x: float, z: float, m: float) -> bool:
	return absf(z) < 195.0 and absf(x - _path_x(z)) < m


func _ground_col(p: Vector3, n: Vector3) -> Color:
	var g := noise.get_noise_2d(p.x * 2.3 + 50.0, p.z * 2.3)
	var base := Color("62b043").lerp(Color("92d25c"), clampf(g * 1.5 + 0.5, 0.0, 1.0))
	var low := noise.get_noise_2d(p.x * 0.4 - 30.0, p.z * 0.4 + 80.0)
	base = base.lerp(Color("3f8c41"), clampf(low * 1.2, 0.0, 0.5))
	if noise.get_noise_2d(p.x * 0.9 + 10.0, p.z * 0.9 - 5.0) > 0.35:
		base = base.lerp(Color("bad65e"), 0.5)
	base = base.lerp(Color("8f8c98"), smoothstep(0.18, 0.4, 1.0 - n.y))
	if absf(p.z) < 195.0:
		var dp := absf(p.x - _path_x(p.z))
		base = base.lerp(Color("d8bf8e"), 1.0 - smoothstep(1.1, 2.4, dp))
	base = base.lerp(Color("7f9fa0"), smoothstep(130.0, 210.0, Vector2(p.x, p.z).length()))
	return base.srgb_to_linear()


func _build_terrain() -> void:
	var gn := int(R * 2.0 / CELL) + 1
	var hmap := PackedFloat32Array()
	hmap.resize(gn * gn)
	for i in gn:
		for j in gn:
			hmap[i * gn + j] = hgt(-R + i * CELL, -R + j * CELL)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(gn * gn)
	normals.resize(gn * gn)
	colors.resize(gn * gn)
	for i in gn:
		for j in gn:
			var k := i * gn + j
			var x := -R + i * CELL
			var z := -R + j * CELL
			var hl := hmap[maxi(i - 1, 0) * gn + j]
			var hr := hmap[mini(i + 1, gn - 1) * gn + j]
			var hd := hmap[i * gn + maxi(j - 1, 0)]
			var hu := hmap[i * gn + mini(j + 1, gn - 1)]
			var nr := Vector3(hl - hr, 2.0 * CELL, hd - hu).normalized()
			verts[k] = Vector3(x, hmap[k], z)
			normals[k] = nr
			colors[k] = _ground_col(verts[k], nr)
	var idx := PackedInt32Array()
	for i in gn - 1:
		for j in gn - 1:
			var a := i * gn + j
			var b := (i + 1) * gn + j
			var c := i * gn + j + 1
			var d := (i + 1) * gn + j + 1
			idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat_terrain
	world.add_child(mi)


func _build_mountains() -> void:
	# Горы стоят далеко за игровой зоной (радиус 190) — пройти сквозь них нельзя.
	var scenes: Array[PackedScene] = []
	for i in range(1, 4):
		scenes.append(_ld(MODELS + "mountain%d.glb" % i))
	var count := 26
	for i in count:
		var a := TAU * i / count + randf_range(-0.08, 0.08)
		var r := randf_range(400.0, 450.0)
		var m := _inst(scenes[i % 3])
		_style(m, mat_prop)
		m.position = Vector3(cos(a) * r, 12.0, sin(a) * r)
		m.rotation.y = randf() * TAU
		var sxz := randf_range(1.0, 1.5)
		m.scale = Vector3(sxz * randf_range(0.9, 1.2), randf_range(1.1, 1.9), sxz)


func _rand_pos(r0: float, r1: float) -> Vector2:
	var a := randf() * TAU
	var r := sqrt(lerpf(r0 * r0, r1 * r1, randf()))
	return Vector2(cos(a) * r, sin(a) * r)


func _scatter() -> void:
	seed(11)
	var pine := _ld(MODELS + "pine.glb")
	var oak := _ld(MODELS + "oak.glb")
	var rock := _ld(MODELS + "rock.glb")
	var placed := 0
	var tries := 0
	while placed < 150 and tries < 600:
		tries += 1
		var p := _rand_pos(12.0, 175.0)
		if _on_path(p.x, p.y, 4.0) or _near_cave(p.x, p.y, 17.0):
			continue
		var t := _inst(pine if randf() < 0.55 else oak)
		_style(t, mat_tree)
		var s := randf_range(0.8, 1.5)
		t.position = Vector3(p.x, hgt(p.x, p.y) - 0.1, p.y)
		t.rotation.y = randf() * TAU
		t.scale = Vector3.ONE * s
		obstacles.append(Vector3(p.x, p.y, 0.45 * s))
		placed += 1
	for i in 50:
		var p := _rand_pos(8.0, 160.0)
		if _on_path(p.x, p.y, 3.0) or _near_cave(p.x, p.y, 17.0):
			continue
		var r := _inst(rock)
		_style(r, mat_prop)
		var s := randf_range(0.6, 1.8)
		r.position = Vector3(p.x, hgt(p.x, p.y) - 0.1, p.y)
		r.rotation.y = randf() * TAU
		r.scale = Vector3(s, s * randf_range(0.7, 1.2), s)
		obstacles.append(Vector3(p.x, p.y, 0.9 * s))
	_scatter_ground_cover()
	randomize()


## Трава и цветы по всей карте: чанки по 40 м, дальние чанки скрываются по дистанции.
func _scatter_ground_cover() -> void:
	var tmp_g: Node = _ld(MODELS + "grass.glb").instantiate()
	var gmesh := _first_mesh(tmp_g)
	tmp_g.free()
	var tmp_f: Node = _ld(MODELS + "flowers.glb").instantiate()
	var fmesh := _first_mesh(tmp_f)
	tmp_f.free()
	var half := 190.0
	var n := int(ceil(half * 2.0 / GRASS_CHUNK))
	for ci in n:
		for cj in n:
			var ox := -half + (ci + 0.5) * GRASS_CHUNK
			var oz := -half + (cj + 0.5) * GRASS_CHUNK
			var xg: Array[Transform3D] = []
			var xf: Array[Transform3D] = []
			for k in 640:
				var x := ox + randf_range(-0.5, 0.5) * GRASS_CHUNK
				var z := oz + randf_range(-0.5, 0.5) * GRASS_CHUNK
				if Vector2(x, z).length() > 190.0 or _on_path(x, z, 1.5):
					continue
				var h := hgt(x, z)
				if h > 14.0:
					continue
				var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.7))
				xg.append(Transform3D(b, Vector3(x - ox, h, z - oz)))
				if k % 9 == 0:
					var bf := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.3))
					xf.append(Transform3D(bf, Vector3(x - ox + 0.5, h, z - oz + 0.5)))
			_make_mm(gmesh, xg, Vector3(ox, 0, oz), mat_grass, 105.0)
			_make_mm(fmesh, xf, Vector3(ox, 0, oz), mat_flower, 85.0)


func _make_mm(mesh: Mesh, xfs: Array[Transform3D], at: Vector3, mat: Material, vis: float, parent: Node = null) -> void:
	if xfs.is_empty() or mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = at
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis
	(parent if parent != null else world).add_child(mi)


## Выталкивает точку из деревьев и камней.
func _push(p: Vector3, rad: float) -> Vector3:
	for o in obstacles:
		var dx := p.x - o.x
		var dz := p.z - o.y
		var m := o.z + rad
		var d2 := dx * dx + dz * dz
		if d2 < m * m:
			var d := sqrt(d2)
			if d > 0.001:
				p.x = o.x + dx / d * m
				p.z = o.y + dz / d * m
			else:
				p.x = o.x + m
	return p


# ---------- Игрок ----------
func _build_player() -> void:
	var c := _spawn_char("elf.glb")
	model = c["node"]
	rig = c["rig"]
	model.rotation.y = PI
	pos = Vector3(_path_x(0.0), hgt(_path_x(0.0), 0.0), 0.0)
	prev_pos = pos
	bow = _inst(_ld(MODELS + "bow.glb"))
	_style_char(bow, [])
	bow.visible = false
	nocked = _inst(_ld(MODELS + "arrow.glb"))
	_style(nocked, mat_prop)
	nocked.visible = false
	var fx_ramp := _ramp(Color(0.85, 1, 1, 1), Color(0.55, 0.4, 1, 0.8), Color(0.4, 0.15, 1, 0))
	bow_fx = _particles(18, 1.4, 0.4, 0.05, 0.3, 0.06, fx_ramp, Vector3(0, 0.3, 0), true)
	bow_fx.emitting = false
	bow.add_child(bow_fx)
	nock_fx = _particles(36, 0.6, 0.02, 0.1, 0.5, 0.09, fx_ramp, Vector3.ZERO, true)
	nock_fx.position = Vector3(0, 0, 0.4)
	nock_fx.emitting = false
	nocked.add_child(nock_fx)
	pivot = Node3D.new()
	world.add_child(pivot)
	cam = Camera3D.new()
	cam.fov = 65.0
	cam.near = 0.08
	cam.far = 900.0
	pivot.add_child(cam)


# ---------- Интерфейс ----------
func _rect(parent: Node, col: Color, p: Vector2, s: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = p
	r.size = s
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _label(parent: Node, text: String, p: Vector2, fsize: int) -> Label:
	var l := Label.new()
	l.text = text
	l.position = p
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.2))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hurt_rect = _rect(layer, Color(0.8, 0.0, 0.05, 0.0), Vector2.ZERO, Vector2(1920, 1080))
	_rect(layer, Color(0.1, 0.05, 0.2, 0.6), Vector2(24, 24), Vector2(328, 34))
	hp_fill = _rect(layer, Color(0.9, 0.3, 0.45), Vector2(28, 28), Vector2(320, 26))
	kills_label = _label(layer, "Убито: 0", Vector2(28, 66), 24)
	hint_label = _label(layer, "WASD — ходьба · Shift — бег · Пробел — прыжок · Ctrl — уклонение · ПКМ — прицел · ЛКМ (держать) — тетива, отпустить — выстрел · F11 — экран · Esc — курсор", Vector2(24, 1040), 18)
	death_label = _label(layer, "ТЫ ПОГИБЛА\n\nR — возродиться", Vector2.ZERO, 56)
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_label.visible = false
	for i in 4:
		cross.append(_rect(layer, Color(1, 1, 1, 0.9), Vector2.ZERO, Vector2(2, 2)))
	charge_bar = _rect(layer, Color(0.75, 0.45, 1.0, 0.9), Vector2.ZERO, Vector2(0, 6))
	# полоска здоровья босса сверху экрана (как у Дракона Края / Визера)
	boss_name = _label(layer, "", Vector2.ZERO, 26)
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_bar_bg = _rect(layer, Color(0.08, 0.03, 0.12, 0.85), Vector2.ZERO, Vector2(920, 30))
	boss_bar_fill = _rect(layer, Color(0.75, 0.15, 0.35), Vector2.ZERO, Vector2(912, 22))
	boss_tick = _rect(layer, Color(1, 1, 1, 0.55), Vector2.ZERO, Vector2(3, 30))
	for c in [boss_name, boss_bar_bg, boss_bar_fill, boss_tick]:
		c.visible = false
	msg_label = _label(layer, "", Vector2.ZERO, 44)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.visible = false
	fade_rect = _rect(layer, Color(0, 0, 0, 0.0), Vector2.ZERO, Vector2(1920, 1080))


func _update_hud(is_aim: bool, dt: float) -> void:
	var sz := get_viewport().get_visible_rect().size
	var c := sz / 2.0
	hurt_rect.size = sz
	fade_rect.size = sz
	hurt_t = maxf(hurt_t - dt, 0.0)
	hurt_rect.color.a = clampf(hurt_t, 0.0, 0.5) * 0.8
	hp_fill.size.x = 320.0 * clampf(hp / MAX_HP, 0.0, 1.0)
	hint_label.position.y = sz.y - 40.0
	death_label.size = sz
	death_label.visible = p_dead
	cross[0].position = Vector2(c.x - 1, c.y - 16)
	cross[0].size = Vector2(2, 10)
	cross[1].position = Vector2(c.x - 1, c.y + 6)
	cross[1].size = Vector2(2, 10)
	cross[2].position = Vector2(c.x - 16, c.y - 1)
	cross[2].size = Vector2(10, 2)
	cross[3].position = Vector2(c.x + 6, c.y - 1)
	cross[3].size = Vector2(10, 2)
	for r in cross:
		r.visible = is_aim
	charge_bar.visible = drawing and not p_dead
	charge_bar.position = Vector2(c.x - 40, c.y + 26)
	charge_bar.size = Vector2(80.0 * charge, 6)
	var show_boss: bool = cave != null and cave.in_cave and cave.boss.active()
	var bx := (sz.x - 920.0) * 0.5
	for n in [boss_name, boss_bar_bg, boss_bar_fill, boss_tick]:
		n.visible = show_boss
	if show_boss:
		var b = cave.boss
		boss_name.text = b.title
		boss_name.position = Vector2(bx, 12)
		boss_name.size = Vector2(920, 36)
		boss_bar_bg.position = Vector2(bx, 54)
		boss_bar_fill.position = Vector2(bx + 4, 58)
		boss_bar_fill.size = Vector2(912.0 * b.ratio(), 22)
		boss_bar_fill.color = Color(0.75, 0.15, 0.35) if b.phase == 1 else Color(1.0, 0.35 + 0.2 * sin(idle_t * 8.0), 0.1)
		boss_tick.position = Vector2(bx + 460, 54)
	msg_t = maxf(msg_t - dt, 0.0)
	msg_label.visible = msg_t > 0.0
	msg_label.position = Vector2(0, sz.y * 0.26)
	msg_label.size = Vector2(sz.x, 70)
	msg_label.modulate.a = clampf(msg_t, 0.0, 1.0)


# ---------- Ввод ----------
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.003
		pitch = clampf(pitch - e.relative.y * 0.003, -1.1, 0.5)
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(2.5, dist - 0.4)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(10.0, dist + 0.4)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if e.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				if not p_dead:
					drawing = true
					charge = 0.0
			elif drawing:
				drawing = false
				_fire()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			aiming = e.pressed
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif e.keycode == KEY_R and p_dead:
			_respawn_player()
		elif e.keycode == KEY_CTRL:
			_try_dash()
		elif e.keycode == KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _key(code: Key) -> bool:
	return Input.is_physical_key_pressed(code)


# ---------- Главный цикл ----------
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	fire_cd = maxf(fire_cd - dt, 0.0)
	shake = maxf(shake - dt * 2.5, 0.0)
	if drawing and not p_dead:
		charge = minf(charge + dt / 0.8, 1.0)
	var is_aim := (aiming or drawing) and not p_dead
	_update_player(dt, is_aim)
	_animate_player(dt, is_aim)
	_update_camera(dt, is_aim)
	bow_fx.emitting = bow.visible
	nock_fx.emitting = drawing and nocked.visible
	_update_arrows(dt)
	_update_foes(dt)
	if cave != null:
		cave.update(dt)
	_update_hud(is_aim, dt)


func _update_player(dt: float, is_aim: bool) -> void:
	inv_t = maxf(inv_t - dt, 0.0)
	dash_cd = maxf(dash_cd - dt, 0.0)
	var frozen: bool = cave != null and cave.busy()
	var in_cave: bool = cave != null and cave.in_cave
	if not p_dead and not frozen:
		if dash_t > 0.0:
			dash_t -= dt
			var k := 0.4 + 0.6 * clampf(dash_t / 0.42, 0.0, 1.0)
			pos += dash_dir * 10.0 * k * dt
			model.rotation.y = lerp_angle(model.rotation.y, atan2(dash_dir.x, dash_dir.z), minf(20.0 * dt, 1.0))
		elif skid_t > 0.0:
			skid_t -= dt
			var k2 := clampf(skid_t / 0.42, 0.0, 1.0)
			pos += skid_dir * skid_v * k2 * k2 * dt * 2.2
			model.rotation.y = lerp_angle(model.rotation.y, atan2(skid_dir.x, skid_dir.z), minf(15.0 * dt, 1.0))
			skid_dust_t -= dt
			if skid_dust_t <= 0.0:
				skid_dust_t = 0.06
				_dust(Vector3(pos.x, pos.y + 0.05, pos.z), 3, 0.55)
			if _move_input() != Vector3.ZERO:
				skid_t = 0.0
		else:
			_move_normal(dt, is_aim)
		pos = _push(pos, 0.45)
		if in_cave:
			pos = cave.clamp_pos(pos)
		else:
			var flat := Vector2(pos.x, pos.z)
			if flat.length() > 190.0:
				flat = flat.normalized() * 190.0
				pos.x = flat.x
				pos.z = flat.y
		regen_t -= dt
		if regen_t <= 0.0:
			hp = minf(hp + 3.0 * dt, MAX_HP)
	var gy := hgt(pos.x, pos.z)
	if on_ground and not p_dead and not frozen and dash_t <= 0.0 and _key(KEY_SPACE):
		vy = 6.0
		on_ground = false
		air_t = 0.0
		air_total = 2.0 * vy / 18.0
		jump_lead = "R" if jump_lead == "L" else "L"
		land_t = 0.0
		skid_t = 0.0
	if on_ground:
		pos.y = gy
	else:
		air_t += dt
		vy -= 18.0 * dt
		pos.y += vy * dt
		if pos.y <= gy:
			pos.y = gy
			if vy < -4.0:
				land_t = 0.25
				_dust(Vector3(pos.x, pos.y + 0.05, pos.z), 6, 0.7)
			vy = 0.0
			on_ground = true
	var v := (pos - prev_pos) / maxf(dt, 0.0001)
	v.y = 0.0
	vel_s = vel_s.lerp(v, 1.0 - exp(-12.0 * dt))
	prev_pos = pos
	model.position = pos
	model.rotation.x = lerpf(model.rotation.x, -1.45 if p_dead else 0.0, minf(5.0 * dt, 1.0))


# ---------- Анимация персонажа ----------
func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var out := {}
	for k in a:
		var va: Vector3 = a[k]
		var vb: Vector3 = b.get(k, Vector3.ZERO)
		out[k] = va.lerp(vb, w)
	for k in b:
		if not a.has(k):
			var vb2: Vector3 = b[k]
			out[k] = Vector3.ZERO.lerp(vb2, w)
	return out


func _pose_idle(tm: float) -> Dictionary:
	var br := sin(tm * 1.7)
	var sw := sin(tm * 0.5)
	return {
		"Chest": Vector3(0.015 * br, 0, 0), "Spine": Vector3(0.01 * br, 0.02 * sw, 0),
		"Head": Vector3(0.02 * sin(tm * 0.6), 0.05 * sin(tm * 0.4), 0),
		"ArmL": Vector3(0.02 * br, 0, -0.30), "ArmR": Vector3(-0.02 * br, 0, 0.30),
		"ForeL": Vector3(-0.12, 0, 0), "ForeR": Vector3(-0.12, 0, 0),
		"Hips": Vector3(0, 0, 0.03 * sw), "UpLegL": Vector3(0, 0, -0.03 * sw), "UpLegR": Vector3(0, 0, -0.03 * sw)}


func _pose_loco(p: float, t: float, fz: float, fx: float) -> Dictionary:
	var P := {}
	var amp := 0.38 + 0.47 * t
	var kf := 0.45 + 0.85 * t
	var fl := amp * sin(p)
	var fr := amp * sin(p + PI)
	for sd in ["L", "R"]:
		var left: bool = sd == "L"
		var ph: float = p if left else p + PI
		var f: float = fl if left else fr
		var flex := kf * pow(maxf(0.0, cos(ph)), 1.2) + 0.06
		P["UpLeg" + sd] = Vector3(-f * fz, 0, f * fx * 0.8)
		P["Leg" + sd] = Vector3(flex, 0, 0)
		P["Foot" + sd] = Vector3((f * fz - flex) * 0.6, 0, 0)
		var sg := 1.0 if left else -1.0
		var pha: float = p + PI if left else p
		var fa := (0.28 + 0.42 * t) * sin(pha) * fz
		P["Arm" + sd] = Vector3(-fa, 0, -sg * (0.26 + 0.05 * t))
		P["Fore" + sd] = Vector3(-(0.25 + 0.65 * t) - 0.15 * t * sin(pha), 0, 0)
		P["Hand" + sd] = Vector3(-0.1, 0, 0)
	P["Hips"] = Vector3(0, -0.10 * sin(p), 0)
	P["Spine"] = Vector3(0.05 + 0.20 * t, 0.05 * sin(p), 0)
	P["Chest"] = Vector3(0.04 + 0.08 * t, 0.13 * sin(p), 0)
	P["Neck"] = Vector3(-0.06 - 0.08 * t, -0.04 * sin(p), 0)
	P["Head"] = Vector3(-0.04 - 0.06 * t, -0.05 * sin(p), 0)
	P["SkirtF"] = Vector3(-0.55 * maxf(0.0, maxf(fl, fr)), 0, 0)
	P["SkirtB"] = Vector3(0.35 * maxf(0.0, maxf(-fl, -fr)), 0, 0)
	P["SkirtL"] = Vector3(0, 0, -0.05)
	P["SkirtR"] = Vector3(0, 0, 0.05)
	return P


## Прыжок. u — фаза полёта 0..1; mv — движение (0: на месте, обе ноги подтягиваются; 1: «припрыжка», ведущая нога меняется с каждым прыжком).
func _pose_jump(u: float, mv: float, lead: String) -> Dictionary:
	var P := {}
	var trail := "R" if lead == "L" else "L"
	var up_s := smoothstep(0.0, 0.3, u)
	var down_s := smoothstep(0.65, 1.0, u)
	var ip_th := lerpf(lerpf(-0.25, -0.95, up_s), -0.35, down_s)
	var ip_kn := lerpf(lerpf(0.25, 1.35, up_s), 0.3, down_s)
	var us := smoothstep(0.0, 0.25, u)
	var ld_th := lerpf(lerpf(-0.35, -1.0, us), -0.5, down_s)
	var ld_kn := lerpf(lerpf(0.15, 0.75, us), 0.15, down_s)
	var tr_th := lerpf(lerpf(0.25, 0.5, us), 0.15, down_s)
	var tr_kn := lerpf(lerpf(0.25, 1.25, us), 0.5, down_s)
	var arms_up := up_s * (1.0 - smoothstep(0.6, 1.0, u))
	for sd in ["L", "R"]:
		var sg := 1.0 if sd == "L" else -1.0
		var is_lead: bool = sd == lead
		var th := ld_th if is_lead else tr_th
		var kn := ld_kn if is_lead else tr_kn
		P["UpLeg" + sd] = Vector3(lerpf(ip_th, th, mv), 0, 0.06 * sg)
		P["Leg" + sd] = Vector3(lerpf(ip_kn, kn, mv), 0, 0)
		P["Foot" + sd] = Vector3(0.35, 0, 0)
		var ip_arm := Vector3(lerpf(0.1, -1.0, arms_up), 0, sg * (0.2 + 0.25 * arms_up))
		var mv_arm := Vector3(-0.95 * arms_up - 0.1 if sd != lead else 0.5 * arms_up + 0.1, 0, sg * 0.05)
		P["Arm" + sd] = ip_arm.lerp(mv_arm, mv)
		P["Fore" + sd] = Vector3(-(0.35 + 0.4 * mv * arms_up), 0, 0)
	P["Spine"] = Vector3(0.04 + 0.1 * mv, 0, 0)
	P["Chest"] = Vector3(0.03 + 0.06 * mv, 0, 0)
	P["Head"] = Vector3(-0.05 - 0.05 * mv, 0, 0)
	P["Hips"] = Vector3(0, -0.05 * mv * (1.0 if lead == "L" else -1.0), 0)
	return P


## Юбка следует за ногами. Коэффициенты подобраны перебором: минимум растяжения ткани и пересечений с ногами.
func _skirt_follow(P: Dictionary) -> void:
	var ul: Vector3 = P.get("UpLegL", Vector3.ZERO)
	var ur: Vector3 = P.get("UpLegR", Vector3.ZERO)
	var al := -ul.x
	var ar := -ur.x
	P["SkirtF"] = Vector3(-0.32 * maxf(0.0, maxf(al, ar)) - 0.03, 0, 0)
	P["SkirtB"] = Vector3(0.43 * maxf(0.0, maxf(-al, -ar)) - 0.31 * maxf(0.0, minf(al, ar)), 0, 0)
	P["SkirtL"] = Vector3(-0.455 * al, 0, 0.69 * maxf(0.0, ul.z))
	P["SkirtR"] = Vector3(-0.455 * ar, 0, -0.69 * maxf(0.0, -ur.z))


func _pose_aim(dl: Vector3) -> Dictionary:
	var elev := asin(clampf(dl.y, -1.0, 1.0))
	var dyaw := atan2(dl.x, dl.z)
	return {
		"Spine": Vector3(-elev * 0.25, 0.459, 0), "Chest": Vector3(-elev * 0.25, 0.5, 0),
		"Neck": Vector3(-elev * 0.2, 0.10, 0), "Head": Vector3(-elev * 0.35, clampf(dyaw - 0.96, -0.7, 0.7) * 0.8, 0),
		"UpLegL": Vector3(-0.12, 0, -0.10), "LegL": Vector3(0.15, 0, 0), "UpLegR": Vector3(0.22, 0, 0.10), "LegR": Vector3(0.2, 0, 0),
		"ArmL": Vector3(0, 0, -0.3), "ArmR": Vector3(0, 0, 0.3)}


func _animate_player(dt: float, is_aim: bool) -> void:
	if rig.sk == null:
		return
	var spd := vel_s.length()
	var vl := model.global_transform.basis.inverse() * vel_s
	var fz := vl.z / maxf(spd, 0.01)
	var fx := vl.x / maxf(spd, 0.01)
	walk_phase += spd * 1.9 * dt
	idle_t += dt
	var t := clampf((spd - 1.0) / 6.5, 0.0, 1.0)
	var wk := smoothstep(0.05, 1.2, spd)
	var aim_on := is_aim and dash_t <= 0.0
	aw = lerpf(aw, 1.0 if aim_on else 0.0, 1.0 - exp(-9.0 * dt))
	airw = lerpf(airw, 0.0 if on_ground else 1.0, 1.0 - exp(-20.0 * dt))
	land_t = maxf(land_t - dt, 0.0)
	hit_p = maxf(hit_p - dt * 3.0, 0.0)

	var P: Dictionary = _mix(_pose_idle(idle_t), _pose_loco(walk_phase, t, fz, fx), wk)
	var u := clampf(air_t / air_total, 0.0, 1.0)
	P = _mix(P, _pose_jump(u, smoothstep(1.0, 3.0, spd), jump_lead), airw)
	var dw := -cam.global_transform.basis.z
	var dl := (rig.sk.global_transform.basis.inverse() * dw).normalized()
	if aw > 0.01:
		P = _mix(P, _pose_aim(dl), aw)
	var hips_y := (-(0.02 + 0.03 * t) + (0.012 + 0.023 * t) * cos(2.0 * walk_phase)) * wk * (1.0 - aw * 0.7) * (1.0 - airw)
	hips_y -= 0.07 * (land_t / 0.25)
	if skid_t > 0.0:
		P = _mix(P, _pose_skid(), smoothstep(0.0, 0.1, skid_t))
		hips_y = -0.12
	if dash_t > 0.0:
		var du := 1.0 - dash_t / 0.42
		P = _pose_dash(du)
		hips_y = -0.3 * sin(du * PI)
	if p_dead:
		P = {"ArmL": Vector3(0, 0, 0.9), "ArmR": Vector3(0, 0, -0.9), "UpLegL": Vector3(0, 0, 0.15), "UpLegR": Vector3(0, 0, -0.15), "Head": Vector3(-0.2, 0, 0)}
		hips_y = 0.0
	_skirt_follow(P)
	# вторичное движение волос (пружина)
	var tgt := Vector2(clampf(vl.z * 0.05, -0.6, 0.6) + 0.04 * sin(idle_t * 1.7) + airw * 0.3, clampf(-vl.x * 0.05, -0.5, 0.5))
	hair_a = hair_a.lerp(tgt, 1.0 - exp(-7.0 * dt))
	hair_b = hair_b.lerp(hair_a, 1.0 - exp(-5.0 * dt))
	P["HairB1"] = Vector3(hair_a.x, 0, hair_a.y)
	P["HairB2"] = Vector3(hair_b.x * 0.8, 0, hair_b.y * 0.8)
	var sp: Vector3 = P.get("Spine", Vector3.ZERO)
	P["Spine"] = sp + Vector3(-0.35 * hit_p, 0, 0)
	var hd: Vector3 = P.get("Head", Vector3.ZERO)
	P["Head"] = hd + Vector3(-0.3 * hit_p, 0, 0)

	# Сглаживание поз: убирает «дрожание» при сериях прыжков и резких сменах состояния.
	var ks := 1.0 - exp(-24.0 * dt)
	for k in P:
		var tv: Vector3 = P[k]
		var cur: Vector3 = pose_s.get(k, tv)
		pose_s[k] = cur.lerp(tv, ks)
	for k in pose_s.keys():
		if not P.has(k):
			var old: Vector3 = pose_s[k]
			pose_s[k] = old.lerp(Vector3.ZERO, ks)
	hips_s = lerpf(hips_s, hips_y, ks)
	rig.clear()
	rig.apply(pose_s)
	rig.off("Hips", Vector3(0, hips_s, 0))
	if aw > 0.01 and not p_dead:
		_aim_ik(dl)
	else:
		bow.visible = false
		nocked.visible = false
	# облачка пыли при беге: на каждом касании стопы
	if on_ground and spd > 5.5 and dash_t <= 0.0 and skid_t <= 0.0:
		var sph := int(floor(walk_phase / PI))
		if sph != step_ph_prev:
			step_ph_prev = sph
			var foot := rig.wpos("FootL" if sph % 2 == 0 else "FootR")
			_dust(Vector3(foot.x, pos.y + 0.05, foot.z), 4, 0.5)
	else:
		step_ph_prev = int(floor(walk_phase / PI))


func _aim_ik(dl: Vector3) -> void:
	var sk := rig.sk
	if absf(dl.y) > 0.98:
		return
	var sl := sk.get_bone_global_pose(rig.idx["ArmL"]).origin
	var sr := sk.get_bone_global_pose(rig.idx["ArmR"]).origin
	var side := Vector3.UP.cross(dl).normalized()
	var upv := dl.cross(side)
	# Параметры подобраны перебором так, чтобы руки не заходили в торс, голову и колчан.
	var wl := sl + dl * 0.50 + side * -0.007 + upv * 0.0385
	var wr := wl - dl * (0.219 + 0.224 * charge) + side * -0.041 + upv * 0.0366
	rig.ik2("ArmL", "ForeL", "HandL", wl, sl + side * 0.360 + upv * -0.062 + dl * 0.021, aw)
	rig.ik2("ArmR", "ForeR", "HandR", wr, sr + side * -0.585 + upv * -0.130 + dl * -0.008, aw)
	var dw := -cam.global_transform.basis.z
	if aw > 0.3 and absf(dw.y) < 0.98:
		var bx := Vector3.UP.cross(dw).normalized()
		var by := dw.cross(bx)
		var bas := Basis(bx, by, dw)
		bow.global_transform = Transform3D(bas, rig.wpos("HandL") + dw * (0.035 - 0.13))
		bow.visible = true
		nocked.global_transform = Transform3D(bas, rig.wpos("HandR") + dw * 0.35)
		nocked.visible = true
	else:
		bow.visible = false
		nocked.visible = false


func _update_camera(dt: float, is_aim: bool) -> void:
	var k := 1.0 - exp(-10.0 * dt)
	var in_c: bool = cave != null and cave.in_cave
	var tgt_dist := 2.0 if is_aim else dist
	if in_c and pos.z < -36.0:
		tgt_dist = minf(tgt_dist, 2.2)
	cur_dist = lerpf(cur_dist, tgt_dist, k)
	cur_off = lerpf(cur_off, 0.55 if is_aim else 0.0, k)
	cur_fov = lerpf(cur_fov, 52.0 if is_aim else 65.0, k)
	cam.fov = cur_fov
	cam_y = lerpf(cam_y, pos.y, 1.0 - exp(-14.0 * dt))
	if absf(cam_y - pos.y) > 4.0:
		cam_y = pos.y
	pivot.global_position = Vector3(pos.x, cam_y + 1.35, pos.z)
	pivot.rotation = Vector3(pitch, yaw, 0)
	cam.position = Vector3(cur_off, 0, cur_dist)
	cam.rotation = Vector3.ZERO
	var cp := cam.global_position
	if in_c:
		var cc: Vector3 = cave.clamp_cam(cp)
		if cc != cp:
			cam.global_position = cc
			cam.look_at(pivot.global_position)
	else:
		var gmin := hgt(cp.x, cp.z) + 0.6
		if cp.y < gmin:
			cam.global_position = Vector3(cp.x, gmin, cp.z)
			cam.look_at(pivot.global_position)
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.12
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.12


# ---------- Магические эффекты ----------
func _make_fx_textures() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	soft_tex = GradientTexture2D.new()
	soft_tex.gradient = g
	soft_tex.fill = GradientTexture2D.FILL_RADIAL
	soft_tex.fill_from = Vector2(0.5, 0.5)
	soft_tex.fill_to = Vector2(1.0, 0.5)
	soft_tex.width = 64
	soft_tex.height = 64
	var g2 := Gradient.new()
	g2.colors = PackedColorArray([Color(0.75, 1.0, 1.0, 1.0), Color(0.55, 0.35, 1.0, 0.5), Color(0.4, 0.1, 1.0, 0.0)])
	g2.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	streak_tex = GradientTexture2D.new()
	streak_tex.gradient = g2
	streak_tex.fill = GradientTexture2D.FILL_LINEAR
	streak_tex.fill_from = Vector2(0, 0)
	streak_tex.fill_to = Vector2(0, 1)
	streak_tex.width = 8
	streak_tex.height = 64


func _ramp(a: Color, b: Color, c: Color) -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([a, b, c])
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	return g


func _particles(amount: int, life: float, radius: float, vmin: float, vmax: float, size: float, ramp: Gradient, grav: Vector3, world_space: bool, add_blend: bool = true, grow: bool = false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = not world_space
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = grav
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add_blend else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = soft_tex
	p.material_override = m
	p.color_ramp = ramp
	var c := Curve.new()
	if grow:
		c.add_point(Vector2(0, 0.4))
		c.add_point(Vector2(1, 1.5))
	else:
		c.add_point(Vector2(0, 1.0))
		c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	return p


## Магия стрелы в полёте: световой шлейф, искры, перекрёстные ленты и свет на окружении.
func _arrow_fx(n: Node3D) -> Dictionary:
	var ramp := _ramp(Color(0.85, 1, 1, 1), Color(0.6, 0.4, 1, 0.8), Color(0.4, 0.15, 1, 0))
	var trail := _particles(70, 0.8, 0.03, 0.05, 0.35, 0.16, ramp, Vector3(0, 0.3, 0), true)
	trail.position = Vector3(0, 0, -0.2)
	n.add_child(trail)
	var sparks := _particles(24, 1.1, 0.25, 0.2, 0.9, 0.07, ramp, Vector3(0, -0.5, 0), true)
	n.add_child(sparks)
	var streaks: Array = []
	for k in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.16, 1.8)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = streak_tex
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.basis = Basis(Vector3(0, 0, 1), PI * 0.5 * k) * Basis(Vector3(1, 0, 0), PI * 0.5)
		mi.position = Vector3(0, 0, -0.9)
		n.add_child(mi)
		streaks.append(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(0.6, 0.75, 1.0)
	light.light_energy = 1.6
	light.omni_range = 6.0
	n.add_child(light)
	return {"trail": trail, "sparks": sparks, "streaks": streaks, "light": light}


func _burst(at: Vector3, col: Color, amount: int) -> void:
	var ramp := _ramp(Color(1, 1, 1, 1), col, Color(col.r, col.g, col.b, 0.0))
	var p := _particles(amount, 0.6, 0.05, 1.5, 4.5, 0.12, ramp, Vector3(0, -5, 0), true)
	p.one_shot = true
	p.explosiveness = 1.0
	p.position = at
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


# ---------- Стрельба ----------
func _fire() -> void:
	if fire_cd > 0.0 or charge < 0.15 or p_dead:
		charge = 0.0
		return
	var forward := -cam.global_transform.basis.z
	var aim_pt := cam.global_position + forward * 60.0
	var origin := nocked.global_position if nocked.visible else pos + Vector3(0, 1.3, 0) + forward * 0.5
	var dir := (aim_pt - origin).normalized()
	var n := _inst(_ld(MODELS + "arrow.glb"))
	_style(n, mat_prop)
	n.position = origin
	_orient(n, dir)
	arrows.append({"node": n, "vel": dir * (28.0 + 32.0 * charge), "charge": charge, "life": 8.0, "stuck": false, "origin": pos, "fx": _arrow_fx(n)})
	fire_cd = 0.25
	charge = 0.0


func _orient(n: Node3D, dir: Vector3) -> void:
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	n.look_at(n.position - dir, up)   # наконечник модели смотрит в +Z


func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (a + ab * t).distance_to(p)


func _update_arrows(dt: float) -> void:
	for i in range(arrows.size() - 1, -1, -1):
		var a: Dictionary = arrows[i]
		var n: Node3D = a["node"]
		a["life"] = float(a["life"]) - dt
		if float(a["life"]) <= 0.0:
			n.queue_free()
			arrows.remove_at(i)
			continue
		if a["stuck"]:
			var lt: OmniLight3D = a["fx"]["light"]
			lt.light_energy = lerpf(lt.light_energy, 0.0, 1.0 - exp(-3.0 * dt))
			continue
		var v: Vector3 = a["vel"]
		v.y -= 9.0 * dt
		a["vel"] = v
		var p0 := n.position
		var p1 := p0 + v * dt
		var hit := false
		var dmg := 2 + int(float(a["charge"]) * 3.2)
		for f in foes:
			if f.dead:
				continue
			if _seg_dist(p0, p1, f.node.position + Vector3(0, f.cy, 0)) < f.radius:
				_damage_foe(f, dmg, v.normalized(), a["origin"])
				hit = true
				break
		if not hit and cave != null and cave.in_cave:
			var bh: int = cave.boss.hit_test(p0, p1)
			if bh > 0:
				cave.boss.take_damage(float(dmg) * (1.5 if bh == 2 else 1.0))
				hit = true
		if hit:
			_burst(p1, Color(0.6, 0.9, 1.0), 26)
			n.queue_free()
			arrows.remove_at(i)
			continue
		var stuck := p1.y <= hgt(p1.x, p1.z)
		if not stuck:
			for o in obstacles:
				if Vector2(p1.x - o.x, p1.z - o.y).length() < o.z and p1.y < hgt(o.x, o.y) + 3.5:
					stuck = true
					break
		n.position = p1
		_orient(n, v.normalized())
		if stuck:
			a["stuck"] = true
			a["life"] = 6.0
			_burst(p1, Color(0.75, 0.55, 1.0), 14)
			var fx: Dictionary = a["fx"]
			(fx["trail"] as CPUParticles3D).emitting = false
			(fx["sparks"] as CPUParticles3D).emitting = false
			for s in fx["streaks"]:
				(s as MeshInstance3D).visible = false


# ---------- Враги ----------
func _bar_mat(col: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.render_priority = prio
	return m


func _spawn_foe(kind: String, p: Vector2) -> void:
	var f := Foe.new()
	f.kind = kind
	var c := _spawn_char(kind + ".glb")
	f.node = c["node"]
	f.rig = c["rig"]
	f.mats = c["mats"]
	var top := 1.3
	var sc := 1.5
	if kind == "wolf":
		sc = 1.6
		f.hp = 8
		f.speed = 6.0
		f.dmg = 12.0
		f.reach = 2.3
		f.radius = 1.1
		f.cy = 0.95
		f.aggro = 20.0
		f.atk_len = 0.35
		f.hit_at = 0.12
		top = 1.15
	else:
		sc = 1.5
		f.hp = 14
		f.speed = 3.0
		f.dmg = 20.0
		f.reach = 2.6
		f.radius = 0.85
		f.cy = 1.05
		f.aggro = 14.0
		f.atk_len = 0.55
		f.hit_at = 0.2
		top = 1.5
		if f.rig.sk:
			var ba := BoneAttachment3D.new()
			f.rig.sk.add_child(ba)
			ba.bone_name = "HandR"
			var club: Node3D = _ld(MODELS + "club.glb").instantiate()
			_style_char(club, [])
			ba.add_child(club)
			club.rotation.x = 0.9
	f.node.scale = Vector3.ONE * sc
	f.max_hp = f.hp
	f.mark = Label3D.new()
	f.mark.text = "!"
	f.mark.font_size = 96
	f.mark.pixel_size = 0.006
	f.mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.mark.no_depth_test = true
	f.mark.outline_size = 18
	f.mark.position = Vector3(0, top + 0.35, 0)
	f.mark.visible = false
	f.node.add_child(f.mark)
	var qb := QuadMesh.new()
	qb.size = Vector2(0.64, 0.1)
	f.bar_bg = MeshInstance3D.new()
	f.bar_bg.mesh = qb
	f.bar_bg.material_override = _bar_mat(Color(0.1, 0.05, 0.2, 0.75), 0)
	f.bar_bg.position = Vector3(0, top + 0.1, 0)
	f.bar_bg.visible = false
	f.node.add_child(f.bar_bg)
	var qf := QuadMesh.new()
	qf.size = Vector2(0.6, 0.07)
	f.bar_fill = MeshInstance3D.new()
	f.bar_fill.mesh = qf
	f.bar_fill.material_override = _bar_mat(Color(0.95, 0.3, 0.4), 1)
	f.bar_fill.position = Vector3(0, top + 0.1, 0)
	f.bar_fill.visible = false
	f.node.add_child(f.bar_fill)
	f.node.position = Vector3(p.x, hgt(p.x, p.y), p.y)
	f.node.rotation.y = randf() * TAU
	foes.append(f)


func _update_foes(dt: float) -> void:
	foe_t -= dt
	if foe_t <= 0.0:
		foe_t = 7.0
		var alive := 0
		for f in foes:
			if not f.dead:
				alive += 1
		if alive < FOE_TARGET:
			var p := _rand_pos(50.0, 150.0)
			if Vector2(p.x - pos.x, p.y - pos.z).length() > 35.0:
				_spawn_foe("wolf" if randf() < 0.55 else "goblin", p)
	for i in range(foes.size() - 1, -1, -1):
		var f := foes[i]
		_update_foe(f, dt)
		if f.dead and f.t > 4.0:
			f.node.queue_free()
			foes.remove_at(i)


func _update_foe(f: Foe, dt: float) -> void:
	var n := f.node
	f.t += dt
	if f.flash > 0.0:
		f.flash = maxf(f.flash - dt, 0.0)
		for m in f.mats:
			(m as ShaderMaterial).set_shader_parameter("flash", clampf(f.flash / 0.15, 0.0, 1.0))
	if f.dead:
		n.rotation.z = lerpf(n.rotation.z, PI * 0.5, minf(6.0 * dt, 1.0))
		f.mark.visible = false
		f.bar_bg.visible = false
		f.bar_fill.visible = false
		return
	f.cd = maxf(f.cd - dt, 0.0)
	f.atk = maxf(f.atk - dt, 0.0)
	f.stun = maxf(f.stun - dt, 0.0)
	f.alert = maxf(f.alert - dt, 0.0)
	f.hit = maxf(f.hit - dt * 3.0, 0.0)
	f.exclaim = maxf(f.exclaim - dt, 0.0)
	f.bar_t = maxf(f.bar_t - dt, 0.0)
	var to_p := Vector3(pos.x - n.position.x, 0.0, pos.z - n.position.z)
	var d := to_p.length()

	# Восприятие: зона преследования (lose) шире зоны обнаружения (detect).
	var detect := f.aggro * (1.6 if f.alert > 0.0 else 1.0)
	var lose := f.aggro * 1.9
	if not p_dead:
		if f.state != ST_CHASE and d < detect:
			f.state = ST_CHASE
			f.exclaim = 1.2
		elif f.state == ST_CHASE and d > lose:
			f.state = ST_INVEST
			f.inv_t = 5.0
	elif f.state == ST_CHASE:
		f.state = ST_IDLE
	if f.state == ST_CHASE:
		f.target = Vector3(pos.x, 0.0, pos.z)

	var dir := Vector3.ZERO
	var spd := 0.0
	if f.stun > 0.0 or f.atk > 0.0:
		pass
	elif f.state == ST_CHASE:
		if d > f.reach * 0.75:
			dir = to_p / maxf(d, 0.01)
			spd = f.speed
		else:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(to_p.x, to_p.z), minf(10.0 * dt, 1.0))
		if d <= f.reach and f.cd <= 0.0:
			f.cd = f.atk_len + 0.9
			f.atk = f.atk_len
			f.pending = true
	elif f.state == ST_INVEST:
		var to_t := Vector3(f.target.x - n.position.x, 0.0, f.target.z - n.position.z)
		if to_t.length() > 2.0:
			dir = to_t.normalized()
			spd = f.speed * 0.9
		else:
			f.inv_t -= dt * 2.0
		f.inv_t -= dt
		if f.inv_t <= 0.0:
			f.state = ST_IDLE
	else:
		f.wt -= dt
		if f.wt <= 0.0:
			f.wt = randf_range(2.0, 5.0)
			f.wdir = Vector3(randf() - 0.5, 0, randf() - 0.5).normalized() if randf() < 0.6 else Vector3.ZERO
		dir = f.wdir
		spd = f.speed * 0.3

	if f.pending and f.atk <= f.hit_at:
		f.pending = false
		if not p_dead and d <= f.reach * 1.35:
			_hurt_player(f.dmg, to_p / maxf(d, 0.01))

	f.kb = f.kb.move_toward(Vector3.ZERO, 14.0 * dt)
	var p := n.position + (dir * spd + f.kb) * dt
	p = _push(p, f.radius * 0.6)
	var flat := Vector2(p.x, p.z)
	if flat.length() > 185.0:
		flat = flat.normalized() * 185.0
		p.x = flat.x
		p.z = flat.y
	p.y = hgt(p.x, p.z)
	if f.atk > 0.0 and f.kind == "wolf":
		p.y += sin((1.0 - f.atk / f.atk_len) * PI) * 0.3
	n.position = p
	if dir.length() > 0.01:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.z), minf(8.0 * dt, 1.0))
	f.spd_now = lerpf(f.spd_now, spd, 1.0 - exp(-10.0 * dt))

	# значки состояния и полоска здоровья
	if f.state == ST_CHASE and f.exclaim > 0.0:
		f.mark.text = "!"
		f.mark.modulate = Color(1.0, 0.3, 0.25)
		f.mark.visible = true
	elif f.state == ST_INVEST:
		f.mark.text = "?"
		f.mark.modulate = Color(1.0, 0.85, 0.3)
		f.mark.visible = true
	else:
		f.mark.visible = false
	var show_bar := f.bar_t > 0.0
	f.bar_bg.visible = show_bar
	f.bar_fill.visible = show_bar
	if show_bar:
		var ratio := clampf(float(f.hp) / float(f.max_hp), 0.0, 1.0)
		(f.bar_fill.mesh as QuadMesh).size = Vector2(0.6 * maxf(ratio, 0.001), 0.07)
		(f.bar_fill.mesh as QuadMesh).center_offset = Vector3(-0.3 * (1.0 - ratio), 0, 0)

	if d < 90.0:
		if f.kind == "wolf":
			_anim_wolf(f, dt)
		else:
			_anim_goblin(f, dt)


func _anim_wolf(f: Foe, dt: float) -> void:
	var r: Rig = f.rig
	if r.sk == null:
		return
	var spd := f.spd_now
	var t := clampf(spd / 6.0, 0.0, 1.0)
	var wk := smoothstep(0.05, 1.0, spd)
	f.walk += spd * 2.6 * dt
	var p := f.walk
	var amp := 0.45 + 0.35 * t
	var kf := 0.5 + 0.5 * t
	var P := {}
	for sd in ["L", "R"]:
		var left: bool = sd == "L"
		var ph_f: float = p if left else p + PI
		var ph_b: float = p + PI if left else p
		var ff := amp * sin(ph_f) * wk
		var fb := amp * sin(ph_b) * wk
		var flex_f := kf * maxf(0.0, cos(ph_f)) * wk
		var flex_b := kf * maxf(0.0, cos(ph_b)) * wk
		P["FUp" + sd] = Vector3(-ff, 0, 0)
		P["FLo" + sd] = Vector3(flex_f + 0.1, 0, 0)
		P["FPaw" + sd] = Vector3((ff - flex_f) * 0.5, 0, 0)
		P["BUp" + sd] = Vector3(-fb - 0.18, 0, 0)
		P["BLo" + sd] = Vector3(flex_b * 0.9 + 0.35, 0, 0)
		P["BPaw" + sd] = Vector3((fb - flex_b) * 0.4 - 0.15, 0, 0)
	var tm := f.t
	var sl := sin(p)
	P["Pelvis"] = Vector3(0, -0.08 * sl * wk, 0)
	P["Spine"] = Vector3(0.04 * sin(2.0 * p) * wk, 0.12 * sl * wk, 0)
	P["Chest"] = Vector3(0.02 * sin(tm * 1.8), -0.10 * sl * wk, 0)
	P["Neck"] = Vector3(-0.10 - 0.10 * t, -0.05 * sl * wk, 0)
	var look := 0.0 if f.state != ST_IDLE else 0.35 * sin(tm * 0.4)
	P["Head"] = Vector3(0.05 * sin(2.0 * p) * wk, look - 0.05 * sl * wk, 0)
	P["Jaw"] = Vector3(0.05, 0, 0)
	P["Tail1"] = Vector3(-0.25 - 0.25 * t, 0.3 * sin(p * 0.5 + tm * 0.8) * (0.4 + wk), 0)
	P["Tail2"] = Vector3(-0.1, 0.35 * sin(p * 0.5 + tm * 0.8 - 0.8) * (0.4 + wk), 0)
	P["Tail3"] = Vector3(-0.05, 0.35 * sin(p * 0.5 + tm * 0.8 - 1.6) * (0.4 + wk), 0)
	if f.atk > 0.0:
		var lunge := sin((1.0 - f.atk / f.atk_len) * PI)
		P["Spine"] = Vector3(-0.3 * lunge, 0, 0)
		P["Chest"] = Vector3(-0.25 * lunge, 0, 0)
		P["Head"] = Vector3(0.35 * lunge, 0, 0)
		P["Jaw"] = Vector3(0.9 * lunge, 0, 0)
		P["FUpL"] = Vector3(-0.6 * lunge, 0, 0)
		P["FUpR"] = Vector3(-0.6 * lunge, 0, 0)
	if f.hit > 0.0:
		var h := f.hit
		var ch: Vector3 = P["Chest"]
		P["Chest"] = ch + Vector3(-0.35 * h, 0.2 * h, 0)
		P["Head"] = Vector3(-0.5 * h, 0, 0)
		P["Jaw"] = Vector3(0.5 * h, 0, 0)
	r.clear()
	r.apply(P)
	r.off("Pelvis", Vector3(0, 0.02 * cos(2.0 * p) * wk, 0))


func _anim_goblin(f: Foe, dt: float) -> void:
	var r: Rig = f.rig
	if r.sk == null:
		return
	var spd := f.spd_now
	var t := clampf((spd - 0.5) / 6.0, 0.0, 1.0) * 0.8
	var wk := smoothstep(0.05, 1.0, spd)
	f.walk += spd * 2.2 * dt
	var p := f.walk
	var P: Dictionary = _mix(_pose_idle(f.t * 1.1), _pose_loco(p, t, 1.0, 0.0), wk)
	var ps: Vector3 = P.get("Spine", Vector3.ZERO)
	var pc: Vector3 = P.get("Chest", Vector3.ZERO)
	var pn: Vector3 = P.get("Neck", Vector3.ZERO)
	var ph: Vector3 = P.get("Head", Vector3.ZERO)
	var pa: Vector3 = P.get("Hips", Vector3.ZERO)
	P["Spine"] = ps + Vector3(0.30, 0, 0)
	P["Chest"] = pc + Vector3(0.20, 0, 0)
	P["Neck"] = pn + Vector3(-0.30, 0, 0)
	P["Head"] = ph + Vector3(-0.15, 0, 0)
	P["Hips"] = pa + Vector3(0, 0, 0.07 * sin(p) * wk)
	if f.atk > 0.0:
		var a := 1.0 - f.atk / f.atk_len
		var u1 := smoothstep(0.0, 0.45, a)
		var u2 := smoothstep(0.45, 0.7, a)
		var u3 := smoothstep(0.7, 1.0, a)
		var arm := lerpf(-0.2, -2.6, u1)
		arm = lerpf(arm, 0.2, u2)
		arm = lerpf(arm, -0.2, u3)
		var sp := lerpf(0.3, -0.2, u1)
		sp = lerpf(sp, 0.75, u2)
		sp = lerpf(sp, 0.3, u3)
		P["ArmR"] = Vector3(arm, 0, 0)
		P["ForeR"] = Vector3(-0.6 * (u1 - u2), 0, 0)
		P["Spine"] = Vector3(sp, 0, 0)
		P["Chest"] = Vector3(sp * 0.6, 0, 0)
	if f.hit > 0.0:
		var h := f.hit
		var sp2: Vector3 = P["Spine"]
		P["Spine"] = sp2 + Vector3(-0.5 * h, 0.2 * h, 0)
		P["Head"] = Vector3(-0.5 * h, 0, 0)
		P["ArmL"] = Vector3(-0.5 * h, 0, 0.4 * h)
	r.clear()
	r.apply(P)
	r.off("Hips", Vector3(0, (-0.03 + 0.015 * cos(2.0 * p)) * wk, 0))


func _damage_foe(f: Foe, dmg: int, dir: Vector3, origin: Vector3) -> void:
	if f.dead:
		return
	f.hp -= dmg
	f.flash = 0.15
	f.hit = 1.0
	f.stun = 0.35
	f.alert = 8.0
	f.bar_t = 3.5
	f.kb = Vector3(dir.x, 0, dir.z).normalized() * 3.2
	# Реакция: враг разворачивается и идёт туда, откуда прилетел урон.
	if f.state != ST_CHASE:
		var o := Vector3(origin.x, 0, origin.z)
		f.state = ST_INVEST
		f.target = o
		f.inv_t = 6.0
		var to_o := o - Vector3(f.node.position.x, 0, f.node.position.z)
		if to_o.length() > 0.1:
			f.node.rotation.y = atan2(to_o.x, to_o.z)
	if f.hp <= 0 and not f.dead:
		f.dead = true
		f.t = 0.0
		kills += 1
		kills_label.text = "Убито: %d" % kills


func _hurt_player(dmg: float, dir: Vector3) -> void:
	if p_dead or inv_t > 0.0:
		return
	hp -= dmg
	hurt_t = 0.5
	hit_p = 1.0
	regen_t = 6.0
	pos += dir * (0.7 if dmg < 25.0 else 1.6)
	shake = maxf(shake, 0.3 + dmg * 0.01)
	if hp <= 0.0:
		hp = 0.0
		p_dead = true
		drawing = false
		aiming = false
		charge = 0.0
		dash_t = 0.0
		skid_t = 0.0


func _respawn_player() -> void:
	if cave != null:
		cave.reset_all()
	hp = MAX_HP
	p_dead = false
	pos = Vector3(_path_x(0.0), hgt(_path_x(0.0), 0.0), 0.0)
	prev_pos = pos
	vel_s = Vector3.ZERO
	model.rotation.x = 0.0
	on_ground = true
	dash_t = 0.0
	skid_t = 0.0
	inv_t = 1.0


func hgt(x: float, z: float) -> float:
	if x > 500.0:
		return 0.0
	var h := _hgt_raw(x, z)
	var dc := Vector2(x - CAVE_POS.x, z - CAVE_POS.z).length()
	if dc < 18.0:
		h = lerpf(cave_h, h, smoothstep(9.0, 18.0, dc))
	return h


func _near_cave(x: float, z: float, r: float) -> bool:
	return Vector2(x - CAVE_POS.x, z - CAVE_POS.z).length() < r


func show_msg(text: String, dur: float) -> void:
	msg_label.text = text
	msg_t = dur
	msg_label.visible = true


func _try_dash() -> void:
	if p_dead or dash_cd > 0.0 or not on_ground or dash_t > 0.0 or (cave != null and cave.busy()):
		return
	var d := _move_input()
	if d == Vector3.ZERO:
		d = -Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	dash_dir = d
	dash_t = 0.42
	inv_t = 0.45
	dash_cd = 0.9
	skid_t = 0.0
	_dust(Vector3(pos.x, pos.y + 0.05, pos.z), 7, 0.8)


func _move_input() -> Vector3:
	var ix := float(_key(KEY_D) or _key(KEY_RIGHT)) - float(_key(KEY_A) or _key(KEY_LEFT))
	var iz := float(_key(KEY_W) or _key(KEY_UP)) - float(_key(KEY_S) or _key(KEY_DOWN))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var d := fwd * iz + right * ix
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


func _move_normal(dt: float, is_aim: bool) -> void:
	var dir := _move_input()
	if dir != Vector3.ZERO:
		var speed := 7.5 if _key(KEY_SHIFT) else 3.5
		if is_aim:
			speed = 2.2
		pos += dir * speed * dt
		if not is_aim:
			model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), minf(12.0 * dt, 1.0))
		last_dir = dir
		last_speed = speed
		run_t = run_t + dt if speed > 6.0 else 0.0
	else:
		# Остановка после бега: скольжение с облаком пыли (как у Кли)
		if run_t > 0.35 and on_ground and last_speed > 6.0:
			skid_t = 0.42
			skid_dir = last_dir
			skid_v = last_speed
			skid_dust_t = 0.0
			_dust(Vector3(pos.x, pos.y + 0.05, pos.z), 9, 1.1)
		run_t = 0.0
	if is_aim:
		model.rotation.y = lerp_angle(model.rotation.y, yaw + PI - AIM_TURN, minf(12.0 * dt, 1.0))


func _pose_skid() -> Dictionary:
	return {
		"Spine": Vector3(-0.25, 0, 0), "Chest": Vector3(-0.15, 0, 0), "Head": Vector3(0.1, 0, 0),
		"UpLegL": Vector3(-0.9, 0, 0.12), "LegL": Vector3(0.9, 0, 0), "FootL": Vector3(0.1, 0, 0),
		"UpLegR": Vector3(0.4, 0, -0.1), "LegR": Vector3(0.3, 0, 0), "FootR": Vector3(0.6, 0, 0),
		"ArmL": Vector3(-0.3, 0, 0.9), "ForeL": Vector3(-0.3, 0, 0), "ArmR": Vector3(-0.2, 0, -0.9), "ForeR": Vector3(-0.3, 0, 0)}


func _pose_dash(u: float) -> Dictionary:
	var c := sin(u * PI)
	return {
		"Spine": Vector3(0.9 * c + 0.2, 0, 0), "Chest": Vector3(0.5 * c, 0, 0), "Neck": Vector3(-0.4 * c, 0, 0), "Head": Vector3(-0.5 * c, 0, 0),
		"UpLegL": Vector3(-1.3 * c - 0.2, 0, 0.1), "LegL": Vector3(1.5 * c, 0, 0), "UpLegR": Vector3(-0.6 * c, 0, -0.1), "LegR": Vector3(1.2 * c, 0, 0),
		"ArmL": Vector3(-0.4, 0, 0.4), "ForeL": Vector3(-1.2 * c, 0, 0), "ArmR": Vector3(-0.4, 0, -0.4), "ForeR": Vector3(-1.2 * c, 0, 0)}


## Облачко пыли (бег, прыжки, скольжение, удары босса).
func _dust(at: Vector3, amount: int, size: float) -> void:
	var ramp := _ramp(Color(0.84, 0.76, 0.62, 0.65), Color(0.84, 0.76, 0.62, 0.4), Color(0.84, 0.76, 0.62, 0.0))
	var p := _particles(amount, 0.7, 0.2 * size, 0.4, 1.6 * size, 0.45 * size, ramp, Vector3(0, 0.25, 0), true, false, true)
	p.one_shot = true
	p.explosiveness = 0.9
	p.spread = 80.0
	p.position = at
	world.add_child(p)
	p.emitting = true
	get_tree().create_timer(1.3).timeout.connect(p.queue_free)
