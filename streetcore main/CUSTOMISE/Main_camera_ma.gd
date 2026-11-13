extends Marker3D
class_name CameraRig

@export var mobile_controls: NodePath
@export var follow_distance := 4.5

@export_group("Touch")
@export var orbit_sensitivity := 0.5
@export var pitch_sensitivity := 0.35
@export var invert_pitch := false
@export var zoom_sensitivity := 0.005
@export var drag_deadzone := 5.0
@export var double_tap_ms := 300

@export_group("Orbit limits (camera elevation, degrees)")
@export var min_pitch_deg := -10.0
@export var max_pitch_deg := 80.0

@export_group("Zoom limits (multiplier of default distance)")
@export var min_zoom_scale := 0.5
@export var max_zoom_scale := 2.0

@export_group("Collision")
@export var collision_enabled := true
@export_flags_3d_physics var collision_mask := 1
@export var collision_radius := 0.25
@export var min_distance := 0.8
@export var collision_recover_speed := 3.0
@export var ignore_bodies: Array[CollisionObject3D] = []

@export_group("Orbit auto-return")
@export var auto_return_orbit := true
@export var auto_return_delay := 1.5
@export var auto_return_speed := 3.0
@export var auto_return_min_speed := 1.0

@export_group("Speed feel")
@export var fov_kick := true
@export var fov_max_extra := 12.0
@export var fov_full_speed := 60.0
@export var speed_pullback := 0.8

@export_group("Shake")
@export var shake_enabled := true
@export var max_shake_angle_deg := 3.0
@export var max_shake_offset := 0.15
@export var shake_frequency := 18.0
@export var trauma_decay := 1.2
@export var impact_speed_change := 3.0
@export var impact_full_change := 12.0

var car: SVD_BODY
var trauma := 0.0

@onready var _duck: Node3D = $duck
@onready var _cam: Camera3D = $duck/Camera
var _controls: CanvasItem

var _offset0 := Vector3(0.0, 2.0, 5.0)
var _look_offset := Vector3(0.0, 1.0, 0.0)
var _base_fov := 75.0

var _yaw := 0.0
var _pitch := 0.0
var _zoom := 1.0
var _force_return := false
var _speed_ratio := 0.0
var _pullback := 0.0

var _touches := {}
var _pinch_dist := 0.0
var _drag_accum := Vector2.ZERO
var _unlocked := false
var _moved := false
var _last_tap_ms := 0
var _last_touch_ms := 0

var _safe_ratio := 1.0
var _ratio := 1.0
var _probe := SphereShape3D.new()

var _bump := 0.0
var _bump_vel := 0.0
var _shake_time := 0.0
var _was_shaking := false
var _shake_basis := Basis.IDENTITY
var _prev_velocity := Vector3.ZERO
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_base_fov = _cam.fov
	_noise.seed = randi()
	_noise.frequency = 1.0
	if not mobile_controls.is_empty():
		_controls = get_node_or_null(mobile_controls) as CanvasItem

	var pivot0 := Vector3(0.0, 0.0, -follow_distance)
	var cam_in_rig := _duck.transform * _cam.transform
	_offset0 = cam_in_rig.origin - pivot0

	var fwd := -cam_in_rig.basis.z
	var t := (pivot0 - cam_in_rig.origin).dot(fwd)
	if t > 0.5:
		_look_offset = cam_in_rig.origin + fwd * t - pivot0
	if _look_offset.length() > 3.0:
		_look_offset = Vector3(0.0, 1.0, 0.0)

	_duck.rotation = Vector3.ZERO


func set_car(vehicle: SVD_BODY) -> void:
	car = vehicle
	_prev_velocity = vehicle.linear_velocity if vehicle else Vector3.ZERO
	_ratio = 1.0
	_safe_ratio = 1.0


func reset_view(instant := false) -> void:
	if instant:
		_yaw = 0.0
		_pitch = 0.0
		_zoom = 1.0
		_force_return = false
	else:
		_force_return = true


func _process(delta: float) -> void:
	if not car:
		return

	_follow_target()
	_handle_keyboard(delta)
	_update_auto_return(delta)
	_clamp_pitch()
	_update_speed(delta)
	_update_bump(delta)
	_update_shake(delta)
	_apply_camera(delta)


func _physics_process(_delta: float) -> void:
	if not car:
		return
	var v := car.linear_velocity
	var lost := (_prev_velocity - v).length()
	_prev_velocity = v
	if shake_enabled and lost > impact_speed_change:
		var t := clampf(inverse_lerp(impact_speed_change, impact_full_change, lost), 0.0, 1.0)
		add_trauma(lerpf(0.3, 1.0, t))
	_update_collision()


func _follow_target() -> void:
	var target := car.global_position
	var dir := target - global_position
	if dir.length_squared() > 0.0001 and absf(dir.normalized().y) < 0.99:
		look_at(target, Vector3.UP)
	global_position = target
	translate_object_local(Vector3(0, 0, follow_distance))
	_duck.global_position = target


func _look_point() -> Vector3:
	return car.global_position + global_transform.basis * _look_offset


func _base_elevation() -> float:
	var base := global_transform.basis * _offset0
	return atan2(base.y, Vector2(base.x, base.z).length())


func _clamp_pitch() -> void:
	var e0 := _base_elevation()
	var e := clampf(e0 + _pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_pitch = e - e0


func _orbit_offset() -> Vector3:
	var base := global_transform.basis * _offset0
	var az := atan2(base.x, base.z) + _yaw
	var e := _base_elevation() + _pitch
	var d := base.length() * _zoom + _pullback
	return Vector3(sin(az) * cos(e), sin(e), cos(az) * cos(e)) * d


func _update_collision() -> void:
	if not collision_enabled or not is_inside_tree():
		_safe_ratio = 1.0
		return
	var look := _look_point()
	var motion := car.global_position + _orbit_offset() - look
	if motion.length_squared() < 0.0001:
		_safe_ratio = 1.0
		return

	_probe.radius = collision_radius
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _probe
	params.transform = Transform3D(Basis.IDENTITY, look)
	params.motion = motion
	params.collision_mask = collision_mask
	params.collide_with_areas = false

	var exclude: Array[RID] = []
	var body := car as CollisionObject3D
	if body:
		exclude.append(body.get_rid())
	for b in ignore_bodies:
		if is_instance_valid(b):
			exclude.append(b.get_rid())
	params.exclude = exclude

	var result := get_world_3d().direct_space_state.cast_motion(params)
	_safe_ratio = result[0] if result.size() > 0 else 1.0


func _apply_camera(delta: float) -> void:
	var look := _look_point()
	var motion := car.global_position + _orbit_offset() - look
	var length := motion.length()

	var target_ratio := 1.0
	if collision_enabled and length > 0.001:
		target_ratio = clampf(maxf(_safe_ratio, min_distance / length), 0.0, 1.0)
	var rate := 30.0 if target_ratio < _ratio else collision_recover_speed
	_ratio = lerpf(_ratio, target_ratio, 1.0 - exp(-rate * delta))

	var pos := look + motion * _ratio + Vector3.UP * _bump
	var forward := look - pos
	if forward.length_squared() < 0.0001:
		forward = -global_transform.basis.z
	forward = forward.normalized()
	var up := Vector3.UP if absf(forward.y) < 0.999 else Vector3.FORWARD
	var look_basis := Basis.looking_at(forward, up)

	_cam.global_transform = Transform3D(look_basis * _shake_basis, pos)


func _update_speed(delta: float) -> void:
	var ratio := clampf(car.linear_velocity.length() / fov_full_speed, 0.0, 1.0)
	_speed_ratio = lerpf(_speed_ratio, ratio, 1.0 - exp(-3.0 * delta))
	_pullback = speed_pullback * _speed_ratio
	if fov_kick:
		_cam.fov = _base_fov + fov_max_extra * _speed_ratio


func add_bump(amount: float) -> void:
	_bump_vel = -absf(amount) * 8.0


func _update_bump(delta: float) -> void:
	if _bump == 0.0 and _bump_vel == 0.0:
		return
	_bump_vel += (-120.0 * _bump - 14.0 * _bump_vel) * delta
	_bump += _bump_vel * delta
	if absf(_bump) < 0.0005 and absf(_bump_vel) < 0.005:
		_bump = 0.0
		_bump_vel = 0.0


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func _update_shake(delta: float) -> void:
	if not shake_enabled or trauma <= 0.0:
		if _was_shaking:
			_shake_basis = Basis.IDENTITY
			_cam.h_offset = 0.0
			_cam.v_offset = 0.0
			_was_shaking = false
		return

	_was_shaking = true
	trauma = maxf(trauma - trauma_decay * delta, 0.0)
	_shake_time += delta * shake_frequency

	var strength := trauma * trauma
	var angle := deg_to_rad(max_shake_angle_deg) * strength
	_shake_basis = Basis.from_euler(Vector3(
		angle * _noise.get_noise_2d(_shake_time, 0.0),
		angle * _noise.get_noise_2d(_shake_time, 100.0),
		angle * _noise.get_noise_2d(_shake_time, 200.0)))
	_cam.h_offset = max_shake_offset * strength * _noise.get_noise_2d(_shake_time, 300.0)
	_cam.v_offset = max_shake_offset * strength * _noise.get_noise_2d(_shake_time, 400.0)


func _handle_keyboard(delta: float) -> void:
	if _action("zoom_out"):
		_set_zoom(_zoom + 0.8 * delta)
	elif _action("zoom_in"):
		_set_zoom(_zoom - 0.8 * delta)

	var orbiting := false
	if _action("CAM_orbit_left"):
		_yaw += deg_to_rad(60.0) * delta
		orbiting = true
	elif _action("CAM_orbit_right"):
		_yaw -= deg_to_rad(60.0) * delta
		orbiting = true
	if _action("CAM_orbit_up"):
		_pitch += deg_to_rad(40.0) * delta
		orbiting = true
	elif _action("CAM_orbit_down"):
		_pitch -= deg_to_rad(40.0) * delta
		orbiting = true

	if orbiting:
		_yaw = wrapf(_yaw, -PI, PI)
		_force_return = false
		_last_touch_ms = Time.get_ticks_msec()

	if _action("CAM_orbit_reset"):
		reset_view()


func _action(action_name: StringName) -> bool:
	return InputMap.has_action(action_name) and Input.is_action_pressed(action_name)


func _update_auto_return(delta: float) -> void:
	if not _touches.is_empty():
		return
	if not _force_return:
		if not auto_return_orbit:
			return
		if Time.get_ticks_msec() - _last_touch_ms < int(auto_return_delay * 1000.0):
			return
		if car.linear_velocity.length() < auto_return_min_speed:
			return

	var weight := 1.0 - exp(-auto_return_speed * delta)
	_yaw = lerp_angle(_yaw, 0.0, weight)
	_pitch = lerpf(_pitch, 0.0, weight)
	if _force_return:
		_zoom = lerpf(_zoom, 1.0, weight)
		if absf(_yaw) < 0.005 and absf(_pitch) < 0.005 and absf(_zoom - 1.0) < 0.005:
			reset_view(true)


func _set_zoom(value: float) -> void:
	_zoom = clampf(value, minf(min_zoom_scale, max_zoom_scale), maxf(min_zoom_scale, max_zoom_scale))


# ---touch input --

func _unhandled_input(event: InputEvent) -> void:
	if _controls and not _controls.is_visible_in_tree():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event)
		else:
			_touch_up(event)
	elif event is InputEventScreenDrag:
		_touch_drag(event)
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_orbit_by(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_zoom - 0.08)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(_zoom + 0.08)


func _touch_on_buttons(pos: Vector2) -> bool:
	if not _controls:
		return false
	for child in _controls.get_children():
		if child is BaseButton:
			if child.is_visible_in_tree() and child.get_global_rect().has_point(pos):
				return true
		elif child is TouchScreenButton:
			if child.is_visible_in_tree() and _point_in_touch_button(child, pos):
				return true
	return false


func _point_in_touch_button(button: TouchScreenButton, pos: Vector2) -> bool:
	var local := button.get_global_transform_with_canvas().affine_inverse() * pos
	var rect_shape := button.shape as RectangleShape2D
	if rect_shape:
		var rect := Rect2(Vector2.ZERO, rect_shape.size)
		if button.shape_centered:
			rect = Rect2(-rect_shape.size * 0.5, rect_shape.size)
		return rect.has_point(local)
	if button.texture_normal:
		return Rect2(Vector2.ZERO, button.texture_normal.get_size()).has_point(local)
	return false


func _pinch_distance() -> float:
	if _touches.size() < 2:
		return 0.0
	var keys := _touches.keys()
	return (_touches[keys[0]] - _touches[keys[1]]).length()


func _touch_down(event: InputEventScreenTouch) -> void:
	if _touch_on_buttons(event.position):
		return
	if _touches.is_empty():
		_drag_accum = Vector2.ZERO
		_unlocked = false
		_moved = false
	_touches[event.index] = event.position
	if _touches.size() >= 2:
		_moved = true
	_pinch_dist = _pinch_distance()
	_force_return = false
	_last_touch_ms = Time.get_ticks_msec()


func _touch_up(event: InputEventScreenTouch) -> void:
	if not _touches.has(event.index):
		return
	_touches.erase(event.index)
	_pinch_dist = _pinch_distance()
	var now := Time.get_ticks_msec()
	_last_touch_ms = now
	if not _touches.is_empty() or _moved:
		return

	if now - _last_tap_ms <= double_tap_ms:
		reset_view()
		_last_tap_ms = 0
	else:
		_last_tap_ms = now


func _touch_drag(event: InputEventScreenDrag) -> void:
	if not _touches.has(event.index):
		return
	_touches[event.index] = event.position
	_last_touch_ms = Time.get_ticks_msec()

	if _touches.size() >= 2:
		var d := _pinch_distance()
		if _pinch_dist > 0.0:
			_set_zoom(_zoom - (d - _pinch_dist) * zoom_sensitivity)
		_pinch_dist = d
		_moved = true
		return

	_drag_accum += event.relative
	if not _unlocked:
		if _drag_accum.length() < drag_deadzone:
			return
		_unlocked = true
	_orbit_by(event.relative)
	_moved = true


func _orbit_by(relative: Vector2) -> void:
	_yaw = wrapf(_yaw - deg_to_rad(relative.x * orbit_sensitivity), -PI, PI)
	var dy := relative.y * pitch_sensitivity
	_pitch += deg_to_rad(-dy if invert_pitch else dy)
	_force_return = false
	_last_touch_ms = Time.get_ticks_msec()
