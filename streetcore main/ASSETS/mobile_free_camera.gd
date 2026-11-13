extends Camera3D
class_name MobileFreeCamera

signal boost_changed(active: bool)
signal mode_changed(mode: int)

enum Mode { FREE, ORBIT, TRACK }

@export_group("Movement")
@export var move_speed := 12.0
@export var vertical_speed := 10.0
@export var boost_multiplier := 3.0
@export var acceleration := 10.0
@export var vertical_decay := 6.0
@export var max_vertical_input := 1.5
@export var dolly_sensitivity := 0.03

@export_group("Look")
@export var look_sensitivity := 1.0
@export_range(0.0, 30.0) var look_smoothing := 0.0
@export var pitch_min_deg := -89.0
@export var pitch_max_deg := 89.0
@export var invert_y := false
@export var roll_limit_deg := 45.0

@export_group("Target Modes")
@export var target_offset := Vector3(0.0, 0.9, 0.0)
@export var orbit_distance_min := 2.0
@export var orbit_distance_max := 25.0
@export var orbit_pitch_max_deg := 25.0
@export var orbit_stick_speed := 1.4
@export var follow_smoothing := 10.0
@export var track_smoothing := 8.0
@export var framing_limit_deg := 35.0

@export_group("Touch Layout")
@export var joystick_max_radius := 120.0
@export_range(0.0, 0.5) var joystick_deadzone := 0.1
@export_range(0.1, 0.9) var screen_split_ratio := 0.5
@export var boost_tap_ms := 300
@export var haptics := true

@export_group("Desktop and Gamepad")
@export var desktop_controls := true
@export var gamepad_controls := true
@export var mouse_look_sensitivity := 1.0

@export_group("Collision")
@export var collision_enabled := true
@export var collision_radius := 0.4
@export var collision_margin := 0.02
@export_flags_3d_physics var collision_mask := 1

@export_group("Session")
@export var start_active := false
@export var pause_game_while_active := true

var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var velocity := Vector3.ZERO
var vertical_input := 0.0
var boost_active := false
var mode: Mode = Mode.FREE
var target: Node3D
var orbit_distance := 8.0
var focus_lift := 0.0

var roll_deg: float:
	get:
		return rad_to_deg(roll)
	set(value):
		roll = deg_to_rad(clampf(value, -roll_limit_deg, roll_limit_deg))
		if _active:
			_apply_rotation()

var _active := false
var _was_paused := false

var _yaw_goal := 0.0
var _pitch_goal := 0.0
var _frame_yaw := 0.0
var _frame_pitch := 0.0
var _vertical_axis := 0.0

var _touches: Dictionary = {}
var _look_fingers: Array[int] = []
var _move_index := -1
var _move_start := Vector2.ZERO
var _pinch_distance := 0.0
var _rmb_down := false

var _multi_start_ms := 0
var _multi_travel := 0.0

var _shape := SphereShape3D.new()
var _target_rids: Array[RID] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	yaw = global_rotation.y
	pitch = global_rotation.x
	_yaw_goal = yaw
	_pitch_goal = pitch
	_set_processing(false)
	if start_active:
		activate()

func activate() -> void:
	if _active:
		return
	_active = true
	current = true
	_was_paused = get_tree().paused
	if pause_game_while_active:
		get_tree().paused = true
	if mode != Mode.FREE and not is_instance_valid(target):
		mode = Mode.FREE
	_set_processing(true)

func deactivate() -> void:
	if not _active:
		return
	_active = false
	current = false
	get_tree().paused = _was_paused
	_reset_input_state()
	_set_processing(false)

func set_world_paused(value: bool) -> void:
	if _active:
		get_tree().paused = value

func is_world_paused() -> bool:
	return is_inside_tree() and get_tree().paused

func toggle_boost() -> void:
	_set_boost(not boost_active)

func snap_to(pos: Vector3, from_rotation: Vector3) -> void:
	global_position = pos
	yaw = from_rotation.y
	pitch = clampf(from_rotation.x, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	_yaw_goal = yaw
	_pitch_goal = pitch
	_frame_yaw = 0.0
	_frame_pitch = 0.0
	_apply_rotation()
	velocity = Vector3.ZERO
	vertical_input = 0.0

func snap_to_camera(cam: Camera3D) -> void:
	snap_to(cam.global_position, cam.global_rotation)

# ---------- Target and modes ----------

func set_target(node: Node3D) -> void:
	target = node
	_target_rids.clear()
	if node == null:
		if mode != Mode.FREE:
			set_mode(Mode.FREE)
		return
	if node is CollisionObject3D:
		_target_rids.append((node as CollisionObject3D).get_rid())
	for child in node.find_children("*", "CollisionObject3D", true, false):
		_target_rids.append((child as CollisionObject3D).get_rid())

func set_mode(new_mode: Mode) -> void:
	if new_mode != Mode.FREE and not is_instance_valid(target):
		new_mode = Mode.FREE
	mode = new_mode
	velocity = Vector3.ZERO
	_frame_yaw = 0.0
	_frame_pitch = 0.0
	if mode == Mode.ORBIT:
		var from_focus := global_position - _focus_point()
		orbit_distance = clampf(from_focus.length(), orbit_distance_min, orbit_distance_max)
		if from_focus.length() > 0.01:
			var angles := _angles_to(-from_focus.normalized())
			yaw = angles.x
			pitch = clampf(angles.y, deg_to_rad(pitch_min_deg), deg_to_rad(orbit_pitch_max_deg))
			_yaw_goal = yaw
			_pitch_goal = pitch
	mode_changed.emit(mode)

func aim_at_target() -> void:
	if not is_instance_valid(target):
		return
	var dir := _focus_point() - global_position
	if dir.length_squared() < 0.0001:
		return
	var angles := _angles_to(dir.normalized())
	_yaw_goal = angles.x
	_pitch_goal = clampf(angles.y, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))

func distance_to_target() -> float:
	if not is_instance_valid(target):
		return 0.0
	return global_position.distance_to(_focus_point())

func set_orbit_target(node: Node3D) -> void:
	set_target(node)

func can_orbit() -> bool:
	return is_instance_valid(target)

func autofocus_distance(max_distance := 150.0) -> float:
	var from := global_position
	var params := PhysicsRayQueryParameters3D.create(from, from - global_transform.basis.z * max_distance)
	var hit := get_world_3d().direct_space_state.intersect_ray(params)
	if hit.is_empty():
		return -1.0
	var point: Vector3 = hit["position"]
	return from.distance_to(point)

func _focus_point() -> Vector3:
	if is_instance_valid(target):
		return target.global_position + target_offset + Vector3.UP * focus_lift
	return global_position - global_transform.basis.z * orbit_distance

func _angles_to(dir: Vector3) -> Vector2:
	return Vector2(atan2(-dir.x, -dir.z), asin(clampf(dir.y, -1.0, 1.0)))

# ---------- State ----------

func _set_processing(enabled: bool) -> void:
	set_process(enabled)
	set_process_unhandled_input(enabled)

func _reset_input_state() -> void:
	_touches.clear()
	_look_fingers.clear()
	_move_index = -1
	_rmb_down = false
	velocity = Vector3.ZERO
	vertical_input = 0.0
	_vertical_axis = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_reset_input_state()

func _apply_rotation() -> void:
	global_rotation = Vector3(pitch, yaw, roll)

func _set_boost(value: bool) -> void:
	boost_active = value
	boost_changed.emit(value)
	if haptics:
		Input.vibrate_handheld(40)

func _is_boosting() -> bool:
	return boost_active or (desktop_controls and Input.is_physical_key_pressed(KEY_SHIFT))

# ---------- Touch input ----------

func has_move_touch() -> bool:
	return _move_index != -1 and _touches.has(_move_index)

func get_move_origin() -> Vector2:
	return _move_start

func get_move_stick() -> Vector2:
	if not has_move_touch():
		return _move_start
	return _move_start + (_touches[_move_index] - _move_start).limit_length(joystick_max_radius)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif desktop_controls and (event is InputEventMouseButton or event is InputEventMouseMotion):
		_on_mouse(event)
	elif gamepad_controls and event is InputEventJoypadButton:
		if event.pressed and event.button_index == JOY_BUTTON_LEFT_STICK:
			toggle_boost()

func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_touches[event.index] = event.position

		if _touches.size() == 3:
			_multi_start_ms = Time.get_ticks_msec()
			_multi_travel = 0.0

		var split_x := get_viewport().get_visible_rect().size.x * screen_split_ratio
		if _move_index == -1 and event.position.x < split_x:
			_move_index = event.index
			_move_start = event.position
		else:
			_look_fingers.append(event.index)
			if _look_fingers.size() == 2:
				_pinch_distance = _look_distance()
	else:
		if not _touches.has(event.index):
			return

		if _touches.size() == 3 and _multi_travel < 20.0 \
				and Time.get_ticks_msec() - _multi_start_ms < boost_tap_ms:
			toggle_boost()

		_touches.erase(event.index)
		_look_fingers.erase(event.index)
		if event.index == _move_index:
			_move_index = -1

func _on_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	_touches[event.index] = event.position

	if _touches.size() >= 3:
		_multi_travel += event.relative.length()

	if event.index == _move_index:
		return

	if _look_fingers.size() >= 2:
		vertical_input = clampf(
			vertical_input - event.relative.y * 0.005,
			-max_vertical_input, max_vertical_input)
		var distance := _look_distance()
		_apply_pinch(distance - _pinch_distance)
		_pinch_distance = distance
	else:
		_handle_look(event.relative)

func _look_distance() -> float:
	if _look_fingers.size() < 2:
		return 0.0
	return (_touches[_look_fingers[0]] - _touches[_look_fingers[1]]).length()

func _apply_pinch(amount: float) -> void:
	if absf(amount) < 0.01:
		return
	if mode == Mode.ORBIT:
		orbit_distance = clampf(orbit_distance * (1.0 - amount * 0.004), orbit_distance_min, orbit_distance_max)
	else:
		_move_with_collision(-global_transform.basis.z * amount * dolly_sensitivity)

func _handle_look(relative: Vector2, scale := 1.0) -> void:
	var s := 0.0025 * look_sensitivity * scale
	var pitch_delta := relative.y * s * (-1.0 if invert_y else 1.0)
	if mode == Mode.TRACK:
		var limit := deg_to_rad(framing_limit_deg)
		_frame_yaw = clampf(_frame_yaw - relative.x * s, -limit, limit)
		_frame_pitch = clampf(_frame_pitch - pitch_delta, -limit, limit)
		return
	var pitch_max := orbit_pitch_max_deg if mode == Mode.ORBIT else pitch_max_deg
	_yaw_goal = wrapf(_yaw_goal - relative.x * s, -PI, PI)
	_pitch_goal = clampf(_pitch_goal - pitch_delta, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max))

func _get_joystick_vector() -> Vector2:
	if not has_move_touch():
		return Vector2.ZERO
	var offset: Vector2 = (_touches[_move_index] - _move_start).limit_length(joystick_max_radius)
	return _apply_deadzone(offset / joystick_max_radius, joystick_deadzone)

func _apply_deadzone(v: Vector2, deadzone: float) -> Vector2:
	var mag := v.length()
	if mag < deadzone:
		return Vector2.ZERO
	return v.normalized() * ((mag - deadzone) / (1.0 - deadzone))

# ---------- Desktop and gamepad ----------

func _on_mouse(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				_rmb_down = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				_wheel(1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				_wheel(-1.0)
	elif event is InputEventMouseMotion and _rmb_down:
		_handle_look(event.relative, mouse_look_sensitivity)

func _wheel(direction: float) -> void:
	if mode == Mode.ORBIT:
		orbit_distance = clampf(orbit_distance * (1.0 - 0.08 * direction), orbit_distance_min, orbit_distance_max)
	else:
		move_speed = clampf(move_speed * (1.0 + 0.1 * direction), 1.0, 80.0)

func _get_move_input() -> Vector2:
	var move := Vector2(_get_joystick_vector().x, -_get_joystick_vector().y)
	_vertical_axis = 0.0
	if desktop_controls:
		move.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		move.y += float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		_vertical_axis += float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	if gamepad_controls:
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			var pad: int = pads[0]
			var stick := _apply_deadzone(Vector2(
				Input.get_joy_axis(pad, JOY_AXIS_LEFT_X),
				-Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)), 0.15)
			move += stick
			_vertical_axis += Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT)
	return move.limit_length(1.0)

func _apply_gamepad_look(dt: float) -> void:
	if not gamepad_controls:
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	var pad: int = pads[0]
	var look := _apply_deadzone(Vector2(
		Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y)), 0.15)
	if look != Vector2.ZERO:
		_handle_look(look * 800.0 * dt)

# ---------- Update ----------

func _process(delta: float) -> void:
	var dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
	var move := _get_move_input()
	_apply_gamepad_look(dt)

	if mode == Mode.TRACK:
		if is_instance_valid(target):
			var dir := _focus_point() - global_position
			if dir.length_squared() > 0.0001:
				var angles := _angles_to(dir.normalized())
				_yaw_goal = wrapf(angles.x + _frame_yaw, -PI, PI)
				_pitch_goal = clampf(angles.y + _frame_pitch, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
		else:
			set_mode(Mode.FREE)

	var smoothing := track_smoothing if mode == Mode.TRACK else look_smoothing
	var blend := 1.0 if smoothing <= 0.0 else 1.0 - exp(-smoothing * dt)
	yaw = wrapf(lerp_angle(yaw, _yaw_goal, blend), -PI, PI)
	pitch = lerpf(pitch, _pitch_goal, blend)

	if mode == Mode.ORBIT:
		_process_orbit(dt, move)
	else:
		_process_free(dt, move)
	_apply_rotation()

func _process_free(dt: float, move: Vector2) -> void:
	var move_dir := Vector3.ZERO
	if move != Vector2.ZERO:
		move_dir = (-global_transform.basis.z * move.y) + (global_transform.basis.x * move.x)
		if move_dir.length() > 1.0:
			move_dir = move_dir.normalized()

	var speed := move_speed * (boost_multiplier if _is_boosting() else 1.0)
	var target_velocity := move_dir * speed
	target_velocity += Vector3.UP * (vertical_input + _vertical_axis) * vertical_speed
	vertical_input = move_toward(vertical_input, 0.0, vertical_decay * dt)

	velocity = velocity.lerp(target_velocity, 1.0 - exp(-acceleration * dt))
	_depenetrate()
	_move_with_collision(velocity * dt)

func _process_orbit(dt: float, move: Vector2) -> void:
	if not is_instance_valid(target):
		set_mode(Mode.FREE)
		return
	if move.x != 0.0:
		_yaw_goal = wrapf(_yaw_goal + move.x * orbit_stick_speed * dt, -PI, PI)
	if move.y != 0.0:
		var speed := move_speed * 0.4 * (boost_multiplier if _is_boosting() else 1.0)
		orbit_distance = clampf(orbit_distance - move.y * speed * dt, orbit_distance_min, orbit_distance_max)
	focus_lift = clampf(focus_lift + (vertical_input + _vertical_axis) * 2.0 * dt, -1.5, 4.0)
	vertical_input = move_toward(vertical_input, 0.0, vertical_decay * dt)

	var focus := _focus_point()
	var arm := Basis.from_euler(Vector3(pitch, yaw, 0.0)).z
	var desired := _arm_cast(focus, focus + arm * orbit_distance)
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_smoothing * dt))

# ---------- Collision ----------

func _make_params() -> PhysicsShapeQueryParameters3D:
	_shape.radius = collision_radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _shape
	params.collision_mask = collision_mask
	params.margin = collision_margin
	return params

func _depenetrate() -> void:
	if not collision_enabled:
		return
	var params := _make_params()
	params.margin = 0.0
	params.transform = Transform3D(Basis.IDENTITY, global_position)
	var contacts := get_world_3d().direct_space_state.collide_shape(params, 8)
	if contacts.size() < 2:
		return
	var push := Vector3.ZERO
	var pairs := 0
	for i in range(0, contacts.size() - 1, 2):
		var on_camera: Vector3 = contacts[i]
		var on_world: Vector3 = contacts[i + 1]
		push += on_world - on_camera
		pairs += 1
	if pairs > 0:
		global_position += push / pairs

func _arm_cast(from: Vector3, to: Vector3) -> Vector3:
	if not collision_enabled:
		return to
	var length := from.distance_to(to)
	if length < 0.01:
		return to
	var params := _make_params()
	params.exclude = _target_rids
	params.transform = Transform3D(Basis.IDENTITY, from)
	params.motion = to - from
	var result := get_world_3d().direct_space_state.cast_motion(params)
	if result.size() < 2:
		return to
	var fraction := maxf(result[0], minf(0.8 / length, 1.0))
	return from.lerp(to, fraction)

func _move_with_collision(motion: Vector3) -> void:
	if not collision_enabled or motion.length_squared() < 0.000001:
		global_position += motion
		return

	var space := get_world_3d().direct_space_state
	var params := _make_params()
	var remaining := motion
	for i in 3:
		params.transform = Transform3D(Basis.IDENTITY, global_position)
		params.motion = remaining
		var result := space.cast_motion(params)
		if result.size() < 2 or result[0] >= 1.0:
			global_position += remaining
			return

		global_position += remaining * result[0]
		remaining *= 1.0 - result[0]

		params.transform = Transform3D(Basis.IDENTITY, global_position)
		params.motion = Vector3.ZERO
		var rest := space.get_rest_info(params)
		if rest.is_empty():
			return
		var normal: Vector3 = rest["normal"]
		if remaining.dot(normal) >= 0.0:
			global_position += remaining
			return
		velocity = velocity.slide(normal)
		remaining = remaining.slide(normal)
