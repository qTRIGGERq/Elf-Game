extends Node3D
## Elf Meadow — полянка в духе Gothic 1 / Zelda 64. Вид от третьего лица.

const R := 220.0
const CELL := 4.0

var noise := FastNoiseLite.new()
var world: Node3D
var vmat: StandardMaterial3D
var obstacles: Array[Vector3] = []   # x, z, радиус

var model: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var bow: Node3D
var shadow: MeshInstance3D
var pivot: Node3D
var cam: Camera3D

var yaw := 0.0
var pitch := -0.2
var dist := 5.5
var pos := Vector3.ZERO
var vy := 0.0
var on_ground := true
var walk_t := 0.0


func _ready() -> void:
	noise.seed = 7
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	vmat = StandardMaterial3D.new()
	vmat.vertex_color_use_as_albedo = true
	vmat.roughness = 1.0
	_setup_viewport()
	_setup_environment()
	_build_terrain()
	_build_mountains()
	_scatter()
	_build_player()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------- Окружение ----------
func _setup_viewport() -> void:
	# Рендерим в низком разрешении и растягиваем без сглаживания — "пиксельный" look N64.
	var layer := CanvasLayer.new()
	add_child(layer)
	var c := SubViewportContainer.new()
	layer.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.stretch = true
	c.stretch_shrink = 3
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	c.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)


func _setup_environment() -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.20, 0.26, 0.36)
	sm.sky_horizon_color = Color(0.60, 0.62, 0.58)
	sm.ground_horizon_color = Color(0.60, 0.62, 0.58)
	sm.ground_bottom_color = Color(0.25, 0.27, 0.25)
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.52, 0.60)
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.58, 0.61, 0.60)
	env.fog_density = 0.0035
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -40, 0)
	sun.light_color = Color(1.0, 0.84, 0.64)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	world.add_child(sun)


# ---------- Земля ----------
func hgt(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	var h := noise.get_noise_2d(x, z) * 5.0 * smoothstep(8.0, 35.0, d)
	h += smoothstep(100.0, 215.0, d) * 40.0 + maxf(d - 215.0, 0.0) * 0.3
	return h


func _vtx(x: float, z: float) -> Vector3:
	return Vector3(x, hgt(x, z), z)


func _ground_col(p: Vector3) -> Color:
	var g := noise.get_noise_2d(p.x * 3.1 + 50.0, p.z * 3.1)
	var base := Color("4f7a3a").lerp(Color("3a6030"), clampf(g * 2.0 + 0.5, 0.0, 1.0))
	if noise.get_noise_2d(p.x * 1.3 - 90.0, p.z * 1.3 + 40.0) > 0.25:
		base = base.lerp(Color("6b5a3a"), 0.7)
	var d := Vector2(p.x, p.z).length()
	base = base.lerp(Color("5c5c58"), smoothstep(120.0, 200.0, d))
	return base.srgb_to_linear()


func _add_tri(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3) -> void:
	st.set_color(_ground_col((p + q + r) / 3.0))
	st.add_vertex(p)
	st.add_vertex(q)
	st.add_vertex(r)


func _build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(R * 2.0 / CELL)
	for i in n:
		for j in n:
			var x := -R + i * CELL
			var z := -R + j * CELL
			var a := _vtx(x, z)
			var b := _vtx(x + CELL, z)
			var c := _vtx(x, z + CELL)
			var d := _vtx(x + CELL, z + CELL)
			_add_tri(st, a, b, c)
			_add_tri(st, b, d, c)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = vmat
	world.add_child(mi)


func _build_mountains() -> void:
	var scenes: Array[PackedScene] = []
	for i in range(1, 4):
		scenes.append(load("res://assets/models/mountain%d.glb" % i))
	var count := 22
	for i in count:
		var a := TAU * i / count + randf_range(-0.1, 0.1)
		var r := randf_range(300.0, 350.0)
		var m := _inst(scenes[i % 3])
		m.position = Vector3(cos(a) * r, 12.0, sin(a) * r)
		m.rotation.y = randf() * TAU
		var s := randf_range(1.3, 2.2)
		m.scale = Vector3(s * randf_range(1.0, 1.4), s * randf_range(1.0, 1.5), s)


func _rand_pos(r0: float, r1: float) -> Vector2:
	var a := randf() * TAU
	var r := sqrt(lerpf(r0 * r0, r1 * r1, randf()))
	return Vector2(cos(a) * r, sin(a) * r)


func _scatter() -> void:
	seed(11)
	var pine: PackedScene = load("res://assets/models/pine.glb")
	var oak: PackedScene = load("res://assets/models/oak.glb")
	var rock: PackedScene = load("res://assets/models/rock.glb")
	for i in 150:
		var p := _rand_pos(12.0, 175.0)
		var t := _inst(pine if randf() < 0.6 else oak)
		var s := randf_range(0.8, 1.5)
		t.position = Vector3(p.x, hgt(p.x, p.y) - 0.1, p.y)
		t.rotation.y = randf() * TAU
		t.scale = Vector3.ONE * s
		obstacles.append(Vector3(p.x, p.y, 0.4 * s))
	for i in 50:
		var p := _rand_pos(8.0, 160.0)
		var r := _inst(rock)
		var s := randf_range(0.6, 1.8)
		r.position = Vector3(p.x, hgt(p.x, p.y) - 0.1, p.y)
		r.rotation.y = randf() * TAU
		r.scale = Vector3(s, s * randf_range(0.7, 1.2), s)
		obstacles.append(Vector3(p.x, p.y, 0.9 * s))
	# трава через MultiMesh
	var tmp: Node = (load("res://assets/models/grass.glb") as PackedScene).instantiate()
	var gm := _first_mesh(tmp)
	tmp.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = gm
	mm.instance_count = 2500
	for i in mm.instance_count:
		var p := _rand_pos(0.0, 70.0)
		var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.7, 1.6))
		mm.set_instance_transform(i, Transform3D(b, Vector3(p.x, hgt(p.x, p.y), p.y)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = vmat
	world.add_child(mi)
	randomize()


func _first_mesh(n: Node) -> Mesh:
	if n is MeshInstance3D:
		return n.mesh
	for c in n.get_children():
		var m := _first_mesh(c)
		if m:
			return m
	return null


func _apply_mat(n: Node) -> void:
	if n is MeshInstance3D:
		n.material_override = vmat
	for c in n.get_children():
		_apply_mat(c)


func _inst(scn: PackedScene) -> Node3D:
	var n: Node3D = scn.instantiate()
	_apply_mat(n)
	world.add_child(n)
	return n


# ---------- Игрок ----------
func _build_player() -> void:
	model = _inst(load("res://assets/models/elf.glb"))
	arm_l = model.find_child("ArmL", true, false)
	arm_r = model.find_child("ArmR", true, false)
	leg_l = model.find_child("LegL", true, false)
	leg_r = model.find_child("LegR", true, false)
	bow = model.find_child("Bow", true, false)
	model.rotation.y = PI
	pos = Vector3(0, hgt(0, 0), 0)

	# "Блоб"-тень под ногами, как в старых играх
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 0.02
	cm.radial_segments = 10
	cm.rings = 1
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0, 0, 0, 0.45)
	shadow = MeshInstance3D.new()
	shadow.mesh = cm
	shadow.material_override = sm
	world.add_child(shadow)

	pivot = Node3D.new()
	world.add_child(pivot)
	cam = Camera3D.new()
	cam.fov = 65.0
	cam.far = 1500.0
	pivot.add_child(cam)


func _build_hud() -> void:
	var l := Label.new()
	l.text = "WASD — ходить   Shift — бежать   Пробел — прыжок   Мышь — камера   Колесо — приближение   Esc — отпустить курсор"
	l.position = Vector2(16, 12)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	get_child(0).add_child(l)  # CanvasLayer


func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.003
		pitch = clampf(pitch - e.relative.y * 0.003, -1.1, 0.45)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(2.5, dist - 0.4)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(10.0, dist + 0.4)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _key(code: Key) -> bool:
	return Input.is_physical_key_pressed(code)


func _process(dt: float) -> void:
	var ix := float(_key(KEY_D) or _key(KEY_RIGHT)) - float(_key(KEY_A) or _key(KEY_LEFT))
	var iz := float(_key(KEY_W) or _key(KEY_UP)) - float(_key(KEY_S) or _key(KEY_DOWN))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var dir := fwd * iz + right * ix
	var speed := 0.0
	if dir.length() > 0.01:
		dir = dir.normalized()
		speed = 7.5 if _key(KEY_SHIFT) else 3.5
		pos += dir * speed * dt
		model.rotation.y = lerp_angle(model.rotation.y, atan2(dir.x, dir.z), 12.0 * dt)

	# столкновения с деревьями/камнями и границы мира
	for o in obstacles:
		var off := Vector2(pos.x - o.x, pos.z - o.y)
		var m := o.z + 0.45
		if off.length() < m:
			var push := off.normalized() * m if off.length() > 0.001 else Vector2(m, 0)
			pos.x = o.x + push.x
			pos.z = o.y + push.y
	var flat := Vector2(pos.x, pos.z)
	if flat.length() > 190.0:
		flat = flat.normalized() * 190.0
		pos.x = flat.x
		pos.z = flat.y

	# прыжок и земля
	var gy := hgt(pos.x, pos.z)
	if on_ground and _key(KEY_SPACE):
		vy = 6.5
		on_ground = false
	if on_ground:
		pos.y = gy
	else:
		vy -= 18.0 * dt
		pos.y += vy * dt
		if pos.y <= gy:
			pos.y = gy
			vy = 0.0
			on_ground = true
	model.position = pos
	shadow.position = Vector3(pos.x, gy + 0.05, pos.z)
	shadow.scale = Vector3.ONE * clampf(1.0 - (pos.y - gy) * 0.2, 0.4, 1.0)

	# анимация шага
	walk_t += speed * dt * 2.0
	var s := sin(walk_t) * (0.0 if speed == 0.0 else (0.65 if speed < 5.0 else 0.9))
	var k := minf(15.0 * dt, 1.0)
	leg_l.rotation.x = lerpf(leg_l.rotation.x, s, k)
	leg_r.rotation.x = lerpf(leg_r.rotation.x, -s, k)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, -s * 0.9, k)
	arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.6 + s * 0.25, k)
	bow.rotation.x = -arm_l.rotation.x

	# камера от третьего лица
	pivot.global_position = pos + Vector3(0, 1.5, 0)
	pivot.rotation = Vector3(pitch, yaw, 0)
	cam.position = Vector3(0, 0, dist)
	cam.rotation = Vector3.ZERO
	var cp := cam.global_position
	var gmin := hgt(cp.x, cp.z) + 0.6
	if cp.y < gmin:
		cam.global_position = Vector3(cp.x, gmin, cp.z)
		cam.look_at(pivot.global_position)
