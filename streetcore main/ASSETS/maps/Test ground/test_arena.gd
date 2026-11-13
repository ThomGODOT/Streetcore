extends Node3D
class_name SVD_TestArena

#@export var car_scene: PackedScene
#@export var camera_rig_scene: PackedScene
#@export var spawn_position: Vector3 = Vector3(0, 1.0, 0)
@export var add_environment: bool = true
## Build the built-in simple arena from code. Turn off when the scene already contains its own world.
@export var build_world: bool = true

var car: SVD_BODY
var _vfx: SVD_VFX
var _rig: CameraRig
var _fallback_cam: Camera3D
var _info: Label
var _spawns: Array[Node3D] = []
var _spawn_index: int = 0

static var _tex_checker: ImageTexture

func _ready() -> void:
	if add_environment:
		_build_environment()
	if build_world:
		_build_world()
	_collect_spawns()
	_build_ui()
	#_spawn_car()


# ----------------------------------------------------------------------------------------------
# World
# ----------------------------------------------------------------------------------------------

func _build_environment() -> void:
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = false
	add_child(sun)

func _build_world() -> void:
	_box(Vector3(800, 1, 800), Vector3(0, -0.5, 0), Vector3.ZERO, Color(0.55, 0.55, 0.58))

	var strips: Array = [
		["dirt", Color(0.50, 0.37, 0.24), -120.0],
		["gravel", Color(0.60, 0.57, 0.52), -92.0],
		["sand", Color(0.82, 0.72, 0.50), -64.0],
		["grass", Color(0.30, 0.50, 0.22), -36.0],
	]
	for s: Array in strips:
		_box(Vector3(24, 0.04, 150), Vector3(s[2], 0.02, 75), Vector3.ZERO, s[1], "surface_" + str(s[0]))
		_sign(str(s[0]).to_upper(), Vector3(s[2], 4.0, 8.0))

	_ramp(Vector3(0, 0, 60), 16.0, 12.0, 8.0, Color(0.85, 0.55, 0.15))
	_sign("BIG JUMP", Vector3(0, 6.5, 52))
	_ramp(Vector3(0, 0, 130), 10.0, 8.0, 8.0, Color(0.85, 0.75, 0.15))
	_sign("SMALL JUMP", Vector3(0, 4.5, 124))

	_box(Vector3(70, 4, 1), Vector3(0, 2, 230), Vector3.ZERO, Color(0.70, 0.70, 0.72))
	_sign("HEAD-ON WALL", Vector3(0, 7.0, 222))
	_box(Vector3(1, 3, 110), Vector3(24, 1.5, 150), Vector3.ZERO, Color(0.70, 0.70, 0.72))
	_sign("SCRAPE WALL", Vector3(20, 5.5, 100))

	var centre := Vector3(70, 0, -50)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 0.4
	cone.height = 0.8
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.4, 0.05)
	cone.material = cone_mat
	for i: int in range(20):
		var a: float = TAU * float(i) / 20.0
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.position = centre + Vector3(cos(a), 0.4, sin(a)) * 28.0
		add_child(mi)
	_sign("DRIFT RING", centre + Vector3(0, 4.0, 0))


func _box(size: Vector3, pos: Vector3, rot_deg: Vector3, color: Color, group: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = _get_checker()
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.1, 0.1, 0.1)
	mat.roughness = 0.9
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	body.add_child(mi)
	body.position = pos
	body.rotation_degrees = rot_deg
	if group != "":
		body.add_to_group(group)
	add_child(body)
	return body


## A ramp whose low edge sits at ground level. base = centre of the ramp footprint on the ground.
func _ramp(base: Vector3, length: float, angle_deg: float, width: float, color: Color) -> void:
	var t: float = 0.5
	var a: float = deg_to_rad(angle_deg)
	var y_c: float = (length * 0.5) * sin(a) - (t * 0.5) * cos(a)
	_box(Vector3(width, t, length), base + Vector3(0, y_c, 0), Vector3(-angle_deg, 0, 0), color)


func _sign(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.02
	l.outline_size = 24
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	add_child(l)


static func _get_checker() -> ImageTexture:
	if _tex_checker != null:
		return _tex_checker
	var size: int = 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		for x: int in range(size):
			var dark: bool = ((x >> 5) + (y >> 5)) % 2 == 0
			var v: float = 0.80 if dark else 1.0
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	img.generate_mipmaps()
	_tex_checker = ImageTexture.create_from_image(img)
	return _tex_checker

# ----------------------------------------------------------------------------------------------
# Car, camera, UI
# ----------------------------------------------------------------------------------------------

#func _spawn_car() -> void:
	#if car_scene == null:
		#_info.text = "Assign car_scene on the TestArena node."
		#push_error("TestArena: car_scene is not set.")
		#return
	#car = car_scene.instantiate() as SVD_BODY
	#if car == null:
		#_info.text = "car_scene root must be an SVD_BODY."
		#push_error("TestArena: car_scene root is not an SVD_BODY.")
		#return
	#add_child(car)
	#car.global_transform = _spawn_transform()
	#_vfx = _find_vfx(car)

	#if camera_rig_scene != null:
		#_rig = camera_rig_scene.instantiate() as CameraRig
		#if _rig != null:
			#add_child(_rig)
			#_rig.set_car(car)
	#if _rig == null:
		#_fallback_cam = Camera3D.new()
		#add_child(_fallback_cam)
		#_fallback_cam.current = true

func _collect_spawns() -> void:
	_spawns.clear()
	for n: Node in get_tree().get_nodes_in_group("spawn_point"):
		if n is Node3D and is_ancestor_of(n):
			_spawns.append(n as Node3D)
	_spawns.sort_custom(func(a: Node3D, b: Node3D) -> bool: return String(a.name) < String(b.name))


func _spawn_transform() -> Transform3D:
	#if _spawns.is_empty():
		#return Transform3D(Basis.IDENTITY, spawn_position)
	var m: Node3D = _spawns[_spawn_index]
	return Transform3D(m.global_transform.basis.orthonormalized(), m.global_position)

func _next_spawn() -> void:
	if _spawns.is_empty():
		return
	_spawn_index = (_spawn_index + 1) % _spawns.size()
	_reset_car()

func _find_vfx(n: Node) -> SVD_VFX:
	if n is SVD_VFX:
		return n as SVD_VFX
	for c: Node in n.get_children():
		var r: SVD_VFX = _find_vfx(c)
		if r != null:
			return r
	return null


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	_info = Label.new()
	_info.position = Vector2(16, 12)
	_info.add_theme_font_size_override("font_size", 22)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 6)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_info)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.offset_left = -560
	row.offset_right = -12
	row.offset_top = 12
	row.offset_bottom = 72
	row.add_theme_constant_override("separation", 8)
	layer.add_child(row)
	for entry: Array in [["Reset", _reset_car], ["Next spot", _next_spawn], ["Repair", _repair_car], ["Lights", _toggle_lights]]:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(120, 60)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(entry[1])
		row.add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_reset_car()


func _reset_car() -> void:
	if car == null:
		return
	var rid: RID = car.get_rid()
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM, _spawn_transform())
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)


func _repair_car() -> void:
	if _vfx != null:
		_vfx.repair()


func _toggle_lights() -> void:
	if _vfx != null:
		_vfx.set_headlights(not _vfx.LIGHTS_HeadlightsOn)


func _process(delta: float) -> void:
	if car == null:
		return

	if _fallback_cam != null:
		var fwd: Vector3 = car.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		var target: Vector3 = car.global_position - fwd * 9.0 + Vector3.UP * 3.5
		_fallback_cam.global_position = _fallback_cam.global_position.lerp(target, 1.0 - exp(-delta * 4.0))
		_fallback_cam.look_at(car.global_position + Vector3.UP * 1.0, Vector3.UP)

	var txt: String = "%d km/h" % int(car.speed_kmh)
	if not _spawns.is_empty():
		txt += "\nSpot: %s" % String(_spawns[_spawn_index].name)
	if _vfx != null:
		txt += "\nDamage: %.2f" % _vfx.get_damage()
	var surface: String = ""
	var brake_max: float = 0.0
	for w in car.wheels:
		var sw: SVD_WHEEL = w as SVD_WHEEL
		if sw == null:
			continue
		if surface == "":
			surface = String(sw.STATE_surface)
		var bt: Variant = sw.get("BRAKE_temperature")
		if bt != null:
			brake_max = maxf(brake_max, float(bt))
	txt += "\nSurface: %s\nHottest brake: %d C" % [surface, int(brake_max)]
	txt += "\nEngine: %d C" % int(car.ENGT_Temperature)
	_info.text = txt
