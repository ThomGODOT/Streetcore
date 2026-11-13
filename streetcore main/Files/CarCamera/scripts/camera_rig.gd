extends Marker3D

@export var car: NodePath
@export var enabled: bool = true

@export var self_align: bool = true

@export_group("Follow")
@export var follow_distance: float = 4.5
@export var height_offset: float = 1.4
@export var look_height_offset: float = 0.6
@export var position_smoothing: float = 8.0
@export var rotation_smoothing: float = 6.0

@export var flip_follow_side: bool = false

@export_group("Speed Effects")
## Leave empty to auto-detect a Camera3D child.
@export var camera_node: NodePath
## OFF by default - the camera stays at a fixed FOV/distance regardless of speed.
@export var fov_effect_enabled: bool = false
@export var base_fov: float = 70.0
@export var max_fov: float = 85.0
## Speed (m/s) at which FOV reaches max_fov. ~40 m/s = ~144 km/h.
@export var fov_speed_reference: float = 40.0
@export var shake_enabled: bool = true

@export_group("Look Ahead")
## 0 = disabled. Small values (0.5-1.5) nudge the look target sideways
## based on the car's turn rate, for a subtle "looking into the corner" feel.
@export var look_ahead_amount: float = 0.0

var _car_node: SVD_BODY
var _camera: Camera3D

var _smoothed_position: Vector3
var _smoothed_basis: Basis
var _initialized: bool = false

var _manual_mode: bool = false
var _manual_yaw: float = 0.0

var _shake_time_left: float = 0.0
var _shake_strength: float = 0.0

func _ready() -> void:
	if not car.is_empty():
		_car_node = get_node(car)
	_camera = get_node_or_null(camera_node) if not camera_node.is_empty() else _find_camera_child()
	if _camera == null:
		push_warning("CameraRig: no Camera3D found as a child - FOV/shake effects won't apply, but positioning still works.")
	elif not fov_effect_enabled:
		_camera.fov = base_fov  # lock to a fixed FOV, no speed-based changes

func _find_camera_child() -> Camera3D:
	for child in get_children():
		if child is Camera3D:
			return child
	return null


func _physics_process(delta: float) -> void:
	if not enabled or _car_node == null:
		return
	_update_transform(delta)
	if fov_effect_enabled:
		_update_fov(delta)

func _process(delta: float) -> void:
	_update_shake(delta)

func _update_transform(delta: float) -> void:
	var target_pos: Vector3 = _car_node.wheels_position

	var desired_yaw: float
	if _manual_mode:
		desired_yaw = _manual_yaw
	elif self_align:
		desired_yaw = _car_node.global_transform.basis.get_euler().y
	else:
		desired_yaw = _smoothed_basis.get_euler().y if _initialized else 0.0

	var rot := Basis(Vector3.UP, desired_yaw)
	var side_sign: float = -1.0 if flip_follow_side else 1.0
	var offset := rot * Vector3(0, height_offset, follow_distance * side_sign)
	var desired_position: Vector3 = target_pos + offset

	var look_target: Vector3 = target_pos + Vector3(0, look_height_offset, 0)
	if look_ahead_amount > 0.0 and not _manual_mode:
		var lateral: Vector3 = rot.x  # local right axis of the follow rotation
		look_target += lateral * (-_car_node.angular_velocity.y) * look_ahead_amount

	if not _initialized:
		_smoothed_position = desired_position
		_smoothed_basis = Transform3D(Basis.IDENTITY, desired_position).looking_at(look_target, Vector3.UP).basis
		_initialized = true
	else:
		var pos_w: float = 1.0 - exp(-position_smoothing * delta)
		_smoothed_position = _smoothed_position.lerp(desired_position, pos_w)

		var desired_basis: Basis = Transform3D(Basis.IDENTITY, _smoothed_position).looking_at(look_target, Vector3.UP).basis
		var rot_w: float = 1.0 - exp(-rotation_smoothing * delta)
		_smoothed_basis = _smoothed_basis.slerp(desired_basis, rot_w)

	global_position = _smoothed_position + _current_shake_offset()
	global_transform.basis = _smoothed_basis

func _update_fov(_delta: float) -> void:
	if _camera == null or _car_node == null:
		return
	var speed: float = _car_node.linear_velocity.length()
	var t: float = clampf(speed / fov_speed_reference, 0.0, 1.0)
	var target_fov: float = lerpf(base_fov, max_fov, t)
	_camera.fov = lerpf(_camera.fov, target_fov, 0.1)

## Call this from anywhere (e.g. on a hard landing or wall hit) to shake the camera.
## Example: camera_rig.trigger_shake(0.6, 0.3)
func trigger_shake(strength: float, duration: float) -> void:
	if not shake_enabled:
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time_left = maxf(_shake_time_left, duration)

func _update_shake(delta: float) -> void:
	if _shake_time_left <= 0.0:
		return
	_shake_time_left = maxf(_shake_time_left - delta, 0.0)


func _current_shake_offset() -> Vector3:
	if _shake_time_left <= 0.0:
		return Vector3.ZERO
	var falloff: float = _shake_time_left
	return Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		0.0
	) * _shake_strength * falloff * 0.08

# ---------------------------------------------------------------------------
# Touch-rotation API - called by CameraTouchControl.gd
# ---------------------------------------------------------------------------

func set_manual_mode(active: bool) -> void:
	_manual_mode = active
	if active and _car_node:
		_manual_yaw = _car_node.global_transform.basis.get_euler().y

func apply_manual_rotation(delta_yaw: float) -> void:
	_manual_yaw += delta_yaw
